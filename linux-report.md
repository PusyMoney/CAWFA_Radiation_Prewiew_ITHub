# Контрольная точка Linux

**Тема:** учёт дозы радиации игроков на сервере DayZ. **Автор:** PussyMoney.

## Окружение

В Oracle VirtualBox 7.2.22 запущена ВМ `CAWFA Ubuntu Linux` из официального образа Ubuntu Server 24.04.5 LTS для amd64. У машины два виртуальных процессора, 2 ГБ оперативной памяти, динамический диск на 16 ГБ и сетевой адаптер NAT. При первом запуске cloud-init создал пользователя `student`. Для защиты достаточно открыть эту ВМ в VirtualBox: локальная консоль `/dev/tty1` входит под `student` автоматически.

![Терминал Ubuntu, версия системы, гипервизор и пользователь](docs/linux/01-ubuntu.png)

## Каталог и файлы проекта

В домашнем каталоге пользователя создана папка `~/projects/cawfa-radiation`. В README записана тема работы, в notes.txt — две строки о снимке дозы и команде сброса. Копия notes.txt сначала получила имя notes.tmp, затем была переименована в notes-copy.txt.

![Рабочий каталог и файлы проекта](docs/linux/02-files.png)

## Права доступа

До изменения права копии были `664` (`-rw-rw-r--`). После `chmod 640` они стали `-rw-r-----`: владелец student может читать и изменять файл, группа student может его читать, у остальных пользователей доступа нет.

![Проверка прав до и после chmod](docs/linux/03-permissions.png)

## Пакет curl

В исходном образе уже был curl. После обновления индекса команда `sudo apt install -y --reinstall curl` загрузила, распаковала и настроила пакет. Проверка `dpkg-query -W curl` вернула версию пакета `8.5.0-2ubuntu10.16`, а `curl --version` — версию программы `8.5.0`.

![Установка curl и проверка версии](docs/linux/04-apt.png)

## История команд

![История команд в терминале Ubuntu](docs/linux/05-history.png)

Основные команды в порядке выполнения:

```bash
grep PRETTY_NAME /etc/os-release
cat /sys/class/dmi/id/product_name
systemd-detect-virt
whoami
tty
hostname
mkdir -p ~/projects/cawfa-radiation
cd ~/projects/cawfa-radiation
pwd
echo '# DayZ radiation tracking' > README.md
echo 'Store the last dose for each player.' > notes.txt
echo 'Queue a reset until the game server confirms it.' >> notes.txt
cp notes.txt notes.tmp
mv notes.tmp notes-copy.txt
ls -la
cat notes-copy.txt
ls -la notes-copy.txt
chmod 640 notes-copy.txt
ls -la notes-copy.txt
stat -c '%a %U %G %n' notes-copy.txt
sudo apt update
sudo apt install -y --reinstall curl
dpkg-query -W curl
curl --version | head -1
history -a
history 40
```
