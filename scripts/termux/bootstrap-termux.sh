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
# O pkg sorteia um espelho a cada vez, e as vezes o sorteado recusa ("429 Too Many Requests"): nesse caso usa o principal.
# Para escolher outro depois: termux-change-repo
# Atualiza tudo antes de instalar: num Termux recem-instalado, um pacote novo com bibliotecas antigas nao abre
# ("CANNOT LINK EXECUTABLE ... libcrypto.so"). --force-confold: nao para para perguntar sobre arquivos de configuracao.
atualiza() { pkg "$@" upgrade -y -o Dpkg::Options::=--force-confold; }
principal() {
  M=$PREFIX/etc/termux
  [ -f "$M/mirrors/default" ] || return 1
  echo "O espelho sorteado falhou; usando o principal do Termux."
  ln -sfn "$M/mirrors/default" "$M/chosen_mirrors" && atualiza --check-mirror
}
{ atualiza || principal; } && pkg install -y curl tar busybox pulseaudio unzip || { echo "ERRO: pkg falhou"; exit 1; }
echo
echo "OK. Proximo passo: sh scripts/termux/instalar.sh"
echo "Apps necessarios fora do Termux: Termux:X11 (APK) e o gerenciador de root (KernelSU) do passo 0."
