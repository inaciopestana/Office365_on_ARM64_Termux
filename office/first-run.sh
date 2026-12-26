#!/bin/bash
# Ties the Office installation to the first time the desktop opens.
#   first-run.sh prepare USER LANGUAGE [APPS [TERMS]]   (root, called by 'ubuntu-chroot.sh office')
#   first-run.sh run LANGUAGE [APPS]             (user, in a terminal opened by the autostart)
# APPS: word,excel,powerpoint (without it, the installer asks)
# TERMS: the day the person accepted Microsoft's terms in Termux (without it, the installer asks)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  prepare)
    [ "$(id -u)" = 0 ] || { echo "ERROR: run as root" >&2; exit 1; }
    U="$2"; L="$3"; APPS="${4:-}"; UH="$(getent passwd "$U" | cut -d: -f6)"
    [ -n "$UH" ] || { echo "ERROR: the user $U does not exist" >&2; exit 1; }
    G="$(id -gn "$U")"; A="$UH/.config/autostart"
    install -d -o "$U" -g "$G" "$UH/.config" "$A"
    # Docklike only looks for launchers in the folders that exist when the desktop opens
    [ -d "$UH/.local/share/applications" ] || install -d -o "$U" -g "$G" "$UH/.local" "$UH/.local/share" "$UH/.local/share/applications"
    # older versions of the apps menu left these folders owned by root, and then Office cannot be installed
    for d in "$UH/.local" "$UH/.local/share" "$UH/.local/share/applications" "$UH/.local/bin"; do
      [ ! -d "$d" ] || [ -L "$d" ] || chown "$U:$G" "$d"
    done
    rm -f "$A/office365-instalar.desktop"      # name used by older versions
    cat > "$A/office365-setup.desktop" <<EOT
[Desktop Entry]
Type=Application
Name=Office 365 - first setup
Exec=xfce4-terminal --title="Office 365" -x bash $HERE/first-run.sh run $L $APPS
X-GNOME-Autostart-enabled=true
EOT
    chown "$U:$G" "$A/office365-setup.desktop"
    if [ -n "${5:-}" ]; then
      install -d -o "$U" -g "$G" "$UH/.config/office365"
      echo "$5" > "$UH/.config/office365/terms-accepted"; chown "$U:$G" "$UH/.config/office365/terms-accepted"
    fi
    ;;
  run)
    F="$HOME/.config/autostart/office365-setup.desktop"
    set -- "${2:-pt-BR}" "${3:-}"
    CMD=(python3 "$HERE/office365.py" install --language "$1" ${2:+--apps "$2"})
    if [ -e "$HOME/.config/office365/terms-accepted" ] && [ -n "$2" ]; then echo "Office 365 will be installed now. You can leave the tablet alone."
    else echo "Office 365 will be installed now. If there is a question, answer it; after it you can leave the tablet alone."; fi
    echo "It downloads about 3 GB (the time depends on your internet) and works for about 5 minutes besides that."
    echo "At the end, Chrome opens for you to sign in to your Microsoft account."
    echo
    for _ in $(seq 30); do pgrep -u "$(id -u)" -x xfce4-panel >/dev/null && break; sleep 1; done
    if "${CMD[@]}"; then
      rm -f "$F"
    else
      echo; echo "It did not finish. What was already done is kept. To continue: ${CMD[*]}"
      printf 'Try again by itself the next time the desktop opens? [Y/n] '
      read -r r || r=y
      case "$r" in n|N) rm -f "$F" ;; esac
    fi
    printf 'Press Enter to close this window. '; read -r _ || true
    ;;
  *) sed -n '2,6p' "$0"; exit 1 ;;
esac
