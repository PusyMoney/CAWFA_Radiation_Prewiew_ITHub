#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
exec > >(tee docs/demo-output.txt) 2>&1

for tool in curl jq; do
    command -v "$tool" >/dev/null || { echo "Требуется $tool" >&2; exit 1; }
done
if docker compose version >/dev/null 2>&1; then
    compose=(docker compose)
elif docker-compose version >/dev/null 2>&1; then
    compose=(docker-compose)
else
    echo "Требуется Docker Compose" >&2
    exit 1
fi

run_compose() {
    echo "+ ${compose[*]} $*"
    "${compose[@]}" "$@"
}

wait_for() {
    local url=$1 expected=$2 status
    for ((attempt=0; attempt<60; attempt++)); do
        status=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "$url") || status=000
        if [[ $status == "$expected" ]]; then return 0; fi
        sleep 1
    done
    echo "Тайм-аут: $url вернул HTTP $status, ожидался $expected" >&2
    return 1
}

api() {
    local expected=$1 method=$2 url=$3 result status
    shift 3
    echo "+ curl -sS -X $method $url $*"
    result=$(curl -sS --max-time 10 -w $'\n%{http_code}' -X "$method" "$url" "$@")
    status=${result##*$'\n'}
    response=${result%$'\n'*}
    printf 'HTTP %s\n%s\n' "$status" "$response"
    [[ $status == "$expected" ]] || { echo "Ожидался HTTP $expected" >&2; return 1; }
}

player=$(date +%s%6N)
gateway=http://127.0.0.1:8080
dose="$gateway/doses/players/$player/dose"
pending="$gateway/commands/players/$player/pending"
card="$gateway/admin/players/$player"

run_compose up --build -d
wait_for "$pending" 200
wait_for "$card" 404
run_compose ps

api 201 POST "$dose" -H 'Content-Type: application/json' -d '{"value":12}'
api 409 POST "$dose" -H 'Content-Type: application/json' -d '{"value":99}'
api 200 GET "$dose"
jq -e '.value == 12' <<<"$response" >/dev/null
api 200 PUT "$dose" -H 'Content-Type: application/json' -d '{"value":37.5}'
api 200 GET "$card"
jq -e '.dose == 37.5' <<<"$response" >/dev/null
api 200 POST "$card/reset" -d ''
command_id=$(jq -er '.commandId | select(type == "number" and . > 0)' <<<"$response")
api 200 GET "$pending"
jq -e --argjson id "$command_id" '.commandId == $id' <<<"$response" >/dev/null

run_compose down
run_compose up -d
wait_for "$card" 200
api 200 GET "$dose"
jq -e '.value == 37.5' <<<"$response" >/dev/null
api 200 GET "$card"
jq -e --argjson id "$command_id" '.dose == 37.5 and .pendingCommandId == $id' <<<"$response" >/dev/null

api 200 PUT "$dose" -H 'Content-Type: application/json' -d '{"value":0}'
api 204 POST "$gateway/commands/commands/$command_id/ack" -d ''
api 200 GET "$card"
jq -e '.dose == 0 and has("pendingCommandId") and .pendingCommandId == null' <<<"$response" >/dev/null
run_compose ps
api 204 DELETE "$dose"
api 404 GET "$dose"
run_compose logs --no-color --tail=80 db doses gateway
echo 'PASS: доза и команда пережили пересоздание контейнеров, сброс подтверждён.'
