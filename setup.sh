#!/usr/bin/env bash
set -e

echo "=== 1. Налаштування системної локалі uk_UA.UTF-8 ==="
sudo sed -i 's/^#uk_UA.UTF-8 UTF-8/uk_UA.UTF-8 UTF-8/' /etc/locale.gen
sudo locale-gen
sudo localectl set-locale LANG=uk_UA.UTF-8

echo "=== 2. Фіксація української мови в GRUB ==="
sudo sed -i '/^GRUB_LANG=/d' /etc/default/grub
if ! grep -q '^export LANG=uk_UA.UTF-8' /etc/default/grub; then
    echo 'export LANG=uk_UA.UTF-8' | sudo tee -a /etc/default/grub > /dev/null
fi
sudo update-grub

echo "=== 3. Налаштування розкладки клавіатури (US + UA, Alt+Shift) та KDE ==="
sudo localectl set-x11-keymap us,ua pc105 "" grp:alt_shift_toggle

if command -v kwriteconfig6 >/dev/null; then
    kwriteconfig6 --file kxkbrc --group Layout --key LayoutList "us,ua"
    kwriteconfig6 --file kxkbrc --group Layout --key Model "pc105"
    kwriteconfig6 --file kxkbrc --group Layout --key Options "grp:alt_shift_toggle"
    kwriteconfig6 --file kxkbrc --group Layout --key Use "true"
    
    kwriteconfig6 --file plasma-localerc --group Formats --key LANG "uk_UA.UTF-8"
    kwriteconfig6 --file plasma-localerc --group Translations --key LANGUAGE "uk:en_US"
fi

if command -v plasma-apply-colorscheme >/dev/null; then
    SCHEME=$(plasma-apply-colorscheme -l | grep "(current color scheme)" | awk '{print $2}')
    if [ -n "$SCHEME" ]; then
        plasma-apply-colorscheme -a "#89b4fa" "$SCHEME"
        plasma-apply-colorscheme -a "#89b4fa" "$SCHEME"
    fi
fi

echo "=== 4. Встановлення словників, шрифтів та ImageMagick ==="
sudo pacman -S --needed --noconfirm hunspell-uk noto-fonts noto-fonts-emoji ttf-dejavu imagemagick

echo "=== 5. Налаштування Fastfetch та завантаження дракона ==="
mkdir -p ~/.config/fastfetch ~/.config/fish/functions

if [ -f /usr/share/fastfetch/presets/mokka.jsonc ]; then
    cp /usr/share/fastfetch/presets/mokka.jsonc ~/.config/fastfetch/config.jsonc
    sed -i \
        -e "s/Window Manager/Віконний менеджер/g" \
        -e "s/Login Manager/Менеджер входу/g" \
        -e "s/WM Theme/Тема вікон/g" \
        -e "s/Color Themes/Кольори/g" \
        -e "s/System Icons/Іконки/g" \
        -e "s/System Fonts/Шрифти/g" \
        -e "s/Terminal/Термінал/g" \
        -e "s/Display(s)/Дисплей/g" \
        ~/.config/fastfetch/config.jsonc
fi

HOST_PART="raw.githubusercontent"
DOMAIN_PART="com"
IMG_URL="https://${HOST_PART}.${DOMAIN_PART}/devil6a/garuda_ua/main/dragon_mokka.png"

if curl -fsSL "$IMG_URL" -o ~/.config/fastfetch/dragon_raw.png; then
    magick ~/.config/fastfetch/dragon_raw.png \
        -gravity center -crop 1:1 +repage -resize 512x512 \
        \( +clone -alpha extract -draw "fill black polygon 0,0 0,512 512,512 512,0 fill white circle 256,256 256,0" \) \
        -alpha off -compose CopyOpacity -composite \
        ~/.config/fastfetch/dragon_final.png
    rm -f ~/.config/fastfetch/dragon_raw.png
    sed -i -E "s|\"source\"\s*:\s*\".*\"|\"source\": \"$HOME/.config/fastfetch/dragon_final.png\"|" ~/.config/fastfetch/config.jsonc
fi

if [ -f ~/.config/fish/config.fish ]; then
    sed -i "s|^__garuda_fastfetch|fastfetch -c ~/.config/fastfetch/config.jsonc|" ~/.config/fish/config.fish
fi

echo "=== 6. Створення українізованої команди оновлення upd ==="
sudo tee /usr/local/bin/upd-filter.py > /dev/null << 'EOF'
import sys, re

replacements = [
    (r"Refreshing mirrorlists using rate-mirrors, please be patient\.\.", "Оновлення списку дзеркал через rate-mirrors, зачекайте.."),
    (r"Updating mirrorlist\.\.\.", "Оновлення списку дзеркал..."),
    (r"Failed to update mirrorlist", "Не вдалося оновити список дзеркал"),
    (r"New mirrorlist does not contain enough mirrors\. Skipping mirrorlist update\.", "Новий список дзеркал містить недостатньо дзеркал. Пропуск оновлення списку."),
    (r"\(The Arch Linux project's mirrorlist service is affected by DDoS attacks\. The first connection from your device's IP address may fail\. This can be safely ignored\.\)", "(Сервіс списку дзеркал Arch Linux зазнає DDoS-атак. Перше з'єднання з IP-адреси вашого пристрою може завершитися невдачею. Це можна безпечно проігнорувати.)"),
    (r"Error: failed to connect to", "Помилка: не вдалося підключитися до"),
    (r"error sending request for url", "помилка надсилання запиту для адреси"),
    (r"spawn pacman -Su", "Запуск pacman -Su"),
    (r"Starting full system upgrade\.\.\.", "Початок повного оновлення системи..."),
    (r"there is nothing to do", "немає чого оновлювати"),
    (r"System updated!", "Систему оновлено!"),
    (r"Update notices:", "Примітки до оновлення:"),
    (r"--- System Health Check Report ---", "--- Звіт перевірки стану системи ---"),
    (r"checks run in", "перевірок виконано за"),
    (r"seconds", "сек."),
    (r"Powered by garuda-health", "Працює на базі garuda-health"),
    (r"--- INFO ---", "--- ІНФО ---"),
    (r"A reboot is pending \(update applied since last reboot\)", "Очікується перезавантаження (оновлення застосовано після останнього запуску)"),
    (r"System health check passed\. No issues found\.", "Перевірку стану системи пройдено. Проблем не виявлено."),
    (r"Reboot is recommended", "Рекомендується перезавантаження"),
    (r"You are currently booted into a snapshot", "Ви зараз завантажені зі знімка системи (snapshot)")
]

ansi_escape = re.compile(r"\x1B(?:[@-Z\\-_]|\[[0-?]*[ -/]*[@-~])")

buf = ""
while True:
    ch = sys.stdin.read(1)
    if not ch:
        if buf:
            sys.stdout.write(buf)
        break
    buf += ch
    if ch in ("\n", "\r", ":", "?"):
        clean = ansi_escape.sub("", buf)
        matched = False
        for pattern, repl in replacements:
            if re.search(pattern, clean):
                clean = re.sub(pattern, repl, clean)
                matched = True
        if matched:
            prefix = ""
            m = ansi_escape.match(buf)
            if m:
                prefix = m.group(0)
            buf = prefix + clean
        sys.stdout.write(buf)
        sys.stdout.flush()
        buf = ""
EOF

sudo tee /usr/local/bin/upd-ua > /dev/null << 'EOF'
#!/usr/bin/env bash
SHELL=/bin/sh script -q -e -c "garuda-update $*" /dev/null | python3 -u /usr/local/bin/upd-filter.py
EOF

sudo chmod +x /usr/local/bin/upd-ua

if [ -f ~/.config/fish/config.fish ]; then
    rm -f ~/.config/fish/functions/upd.fish ~/.config/fish/upd_filter.py
    sed -i "/alias upd=/d" ~/.config/fish/config.fish
    echo 'alias upd="/usr/local/bin/upd-ua"' >> ~/.config/fish/config.fish
fi

echo "=== Усе готово! Перезавантажте комп'ютер для застосування всіх змін. ==="
