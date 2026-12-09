$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
Start-Transcript -Path (Join-Path $PSScriptRoot 'docs/demo-output.txt') -Force
try {
    function Compose([string[]]$Arguments) {
        Write-Host "docker compose $Arguments"
        & docker compose @Arguments
        if ($LASTEXITCODE -ne 0) { throw 'Docker Compose failed' }
    }
    function Api($method, $url, $body) {
        Write-Host "curl $method $url $body"
        $params = @('-fsS', '--max-time', '10', '-X', $method, $url)
        if ($body) {
            $result = $body | curl.exe @params -H 'Content-Type: application/json' --data-binary '@-'
        } else {
            $result = curl.exe @params
        }
        if ($LASTEXITCODE -ne 0) { throw "API failed: $url" }
        Write-Host ($result -join '')
        if ($result) { return ($result | ConvertFrom-Json) }
    }
    function Wait-Api($url) {
        for ($i = 0; $i -lt 45; $i++) {
            $code = curl.exe -s -o NUL -w '%{http_code}' --max-time 2 $url
            if ($code -in '200','404') { return }
            Start-Sleep 1
        }
        throw "API readiness timeout: $url"
    }
    $player = [DateTime]::UtcNow.Ticks
    $dose = "http://127.0.0.1:8081/players/$player/dose"
    $pending = "http://127.0.0.1:8082/players/$player/pending"
    $card = "http://127.0.0.1:8083/players/$player"
    Compose @('up','--build','-d')
    Wait-Api $dose
    Wait-Api $pending
    Wait-Api $card
    Compose @('ps')
    Api PUT $dose '{"value":37.5}'
    $before = Api GET $card
    if ($before.dose -ne 37.5) { throw 'Unexpected initial dose' }
    $queued = Api POST "$card/reset"
    $job = Api GET $pending
    if (!$queued.commandId -or $queued.commandId -ne $job.commandId) { throw 'Missing reset command' }
    Compose @('down')
    Compose @('up','-d')
    Wait-Api $card
    $saved = Api GET $card
    if ($saved.dose -ne 37.5 -or $saved.pendingCommandId -ne $job.commandId) { throw 'Persistence check failed' }
    Api PUT $dose '{"value":0}'
    Api POST "http://127.0.0.1:8082/commands/$($job.commandId)/ack"
    $after = Api GET $card
    if ($after.dose -ne 0 -or $null -ne $after.pendingCommandId) { throw 'Reset check failed' }
    Compose @('ps')
    Write-Host 'PASS: dose and command persisted; game reset acknowledged.'
} finally {
    Stop-Transcript
    Pop-Location
}
