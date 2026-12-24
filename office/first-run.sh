#!/bin/bash
# Ties the Office installation to the first time the desktop opens.
#   first-run.sh prepare USER LANGUAGE    (root, called by 'ubuntu-chroot.sh office')
#   first-run.sh run LANGUAGE             (user, in a terminal opened by the autostart)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  prepare)
    [ "$(id -u)" = 0 ] || { echo "ERROR: run as root" >&2; exit 1; }
    U="$2"; L="$3"; UH="$(getent passwd "$U" | cut -d: -f6)"
    [ -n "$UH" ] || { echo "ERROR: the user $U does not exist" >&2; exit 1; }
    G="$(id -gn "$U")"; A="$UH/.config/autostart"
    install -d -o "$U" -g "$G" "$UH/.config" "$A"
    # older versions of the apps menu left these folders owned by root, and then Office cannot be installed
    for d in "$UH/.local" "$UH/.local/share" "$UH/.local/share/applications" "$UH/.local/bin"; do
      [ ! -d "$d" ] || [ -L "$d" ] || chown "$U:$G" "$d"
    done
    rm -f "$A/office365-instalar.desktop"      # name used by older versions
    cat > "$A/office365-setup.desktop" <<EOT
[Desktop Entry]
Type=Application
Name=Office 365 - first setup
Exec=xfce4-terminal --title="Office 365" -x bash $HERE/first-run.sh run $L
X-GNOME-Autostart-enabled=true
EOT
    chown "$U:$G" "$A/office365-setup.desktop"
    ;;
  run)
    F="$HOME/.config/autostart/office365-setup.desktop"
    echo "Office 365 will be installed now. First a question; then it downloads about 3 GB and can stay in the background."
    echo "At the end, Chrome opens for you to sign in to your Microsoft account."
    for _ in $(seq 30); do pgrep -u "$(id -u)" -x xfce4-panel >/dev/null && break; sleep 1; done
    if python3 "$HERE/office365.py" install --language "${2:-pt-BR}"; then
      rm -f "$F"
    else
      echo; echo "It did not finish. What was already done is kept. To continue: python3 $HERE/office365.py install --language ${2:-pt-BR}"
      printf 'Try again by itself the next time the desktop opens? [Y/n] '
      read -r r || r=y
      case "$r" in n|N) rm -f "$F" ;; esac
    fi
    printf 'Press Enter to close this window. '; read -r _ || true
    ;;
  *) sed -n '2,4p' "$0"; exit 1 ;;
esac
