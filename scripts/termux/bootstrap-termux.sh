#!/data/data/com.termux/files/usr/bin/sh
# Prepara o Termux (SEM root): pacotes que o ubuntu-chroot.sh e o 'start' usam.
#   curl, tar     -> 'fetch' (baixa rootfs e Mesa) e 'install' (extrai)
#   busybox       -> mount/chroot dentro do script (sem ele cai no toybox do Android; nao testado)
#   pulseaudio    -> som do chroot (chroot-audio)
#   unzip         -> abre o Mesa que vem em mesa/
# Uso: sh scripts/termux/bootstrap-termux.sh
set -u
case "${PREFIX:-}" in
  */com.termux/*) ;;
  *) echo "ERRO: rode isto dentro do Termux"; exit 1 ;;
esac
pkg update -y && pkg install -y curl tar busybox pulseaudio unzip || { echo "ERRO: pkg falhou"; exit 1; }
echo
echo "OK. Proximo passo: sh scripts/termux/instalar.sh"
echo "Apps necessarios fora do Termux: Termux:X11 (APK) e o gerenciador de root (KernelSU) do passo 0."
