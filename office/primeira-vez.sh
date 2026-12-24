#!/bin/bash
# Liga a instalacao do Office a primeira abertura do desktop.
#   primeira-vez.sh preparar USUARIO IDIOMA    (root, chamado por 'ubuntu-chroot.sh office')
#   primeira-vez.sh rodar IDIOMA               (usuario, num terminal aberto pelo autostart)
set -u
AQUI="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  preparar)
    [ "$(id -u)" = 0 ] || { echo "ERRO: rode como root" >&2; exit 1; }
    U="$2"; I="$3"; UH="$(getent passwd "$U" | cut -d: -f6)"
    [ -n "$UH" ] || { echo "ERRO: usuario $U nao existe" >&2; exit 1; }
    A="$UH/.config/autostart"
    install -d -o "$U" -g "$(id -gn "$U")" "$UH/.config" "$A"
    cat > "$A/office365-instalar.desktop" <<EOT
[Desktop Entry]
Type=Application
Name=Office 365 - first setup
Exec=xfce4-terminal --title="Office 365" -x bash $AQUI/primeira-vez.sh rodar $I
X-GNOME-Autostart-enabled=true
EOT
    chown "$U:$(id -gn "$U")" "$A/office365-instalar.desktop"
    ;;
  rodar)
    F="$HOME/.config/autostart/office365-instalar.desktop"
    echo "Vou instalar o Office 365 agora. Primeiro uma pergunta; depois ele baixa uns 3 GB e pode ficar em segundo plano."
    echo "No fim, o Chrome abre para voce entrar na sua conta Microsoft."
    for _ in $(seq 30); do pgrep -u "$(id -u)" -x xfce4-panel >/dev/null && break; sleep 1; done
    if python3 "$AQUI/office365.py" instalar --idioma "${2:-pt-BR}"; then
      rm -f "$F"
    else
      echo; echo "Nao terminou. O que ja foi feito fica guardado. Para continuar: python3 $AQUI/office365.py instalar --idioma ${2:-pt-BR}"
      printf 'Tentar de novo sozinho na proxima vez que o desktop abrir? [S/n] '
      read -r r || r=s
      case "$r" in n|N) rm -f "$F" ;; esac
    fi
    printf 'Enter fecha esta janela. '; read -r _ || true
    ;;
  *) sed -n '2,4p' "$0"; exit 1 ;;
esac
