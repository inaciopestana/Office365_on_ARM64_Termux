#!/data/data/com.termux/files/usr/bin/sh
# Do zero ate o Office 365, em ordem: Termux -> Ubuntu 26.04 -> XFCE -> apps -> Soda -> Word, Excel e PowerPoint.
# Rode no Termux, SEM su, com o root temporario ja ativo (docs/01) e o Termux autorizado no KernelSU:
#     sh scripts/termux/instalar-tudo.sh
# Cada etapa que ja estiver pronta e pulada; se algo falhar, rode de novo que continua dali.
#   MESA=novo              usa o Mesa mais novo do lfdevs em vez do build deste repositorio (docs/05)
#   OFFICE_IDIOMA=en-US    idioma do Office (padrao pt-BR)
#   SEM_OFFICE=1           para antes do Office        SKIP_X11=1   nao mexe no Termux:X11
set -u
case "${PREFIX:-}" in */com.termux/*) ;; *) echo "ERRO: rode isto dentro do Termux (sem su)"; exit 1 ;; esac
[ "$(id -u)" != 0 ] || { echo "ERRO: rode SEM root; o script chama o su quando precisa"; exit 1; }
D=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$D/../.." && pwd); S=$HOME/ubuntu-chroot.sh
R=/data/local/ubuntu/rootfs
morre() { echo; echo "PAROU: $*"; echo "Corrija e rode de novo: sh $0"; exit 1; }
etapa() { echo; echo "######## $*"; }
raiz() { su -c "$1"; }
pronto() { [ "$(raiz "[ -e /data/local/ubuntu/instalado ] || [ -e $R/usr/bin/startxfce4 ] && echo sim")" = sim ]; }
existe() { [ "$(raiz "[ -e $R$1 ] && echo sim")" = sim ]; }

etapa "0/7 conferindo o root temporario"
[ "$(raiz 'id -u' 2>/dev/null)" = 0 ] || morre "sem root: ative o root temporario e autorize o Termux no KernelSU (docs/01)"
echo "ok"

etapa "1/7 pacotes do Termux"
if command -v curl >/dev/null && command -v tar >/dev/null && command -v busybox >/dev/null && command -v pulseaudio >/dev/null && command -v unzip >/dev/null; then echo "ja instalados"
else sh "$D/bootstrap-termux.sh" && pkg install -y unzip || morre "pacotes do Termux"; fi

etapa "2/7 Termux:X11 e comandos"
sh "$D/instalar.sh" || morre "instalar.sh"

etapa "3/7 Ubuntu 26.04 e Mesa"
if pronto; then echo "o Ubuntu ja esta instalado"
else
  if existe /etc; then
    morre "ha uma instalacao do Ubuntu pela metade em $R. Apague-a com: su -c \"sh $S purge\" (digite SIM)"
  fi
  if [ ! -f "$HOME/ubuntu-dl/rootfs.tar.gz" ] || [ ! -f "$HOME/ubuntu-dl/mesa.tar.gz" ]; then
    if [ "${MESA:-}" = novo ]; then sh "$S" fetch || morre "download"
    else
      Z=mesa-for-android-container_27.0.0-devel-20261221_ubuntu_resolute_arm64
      ( cd "$REPO/mesa" && sha256sum -c SHA256SUMS && unzip -oq "$Z.zip" ) || morre "o Mesa do repositorio veio com defeito"
      MESA_TARBALL="$REPO/mesa/$Z.tar.gz" MESA_SHA256=d3a3c239479ceff587c956b472716816a519d0608445fb7167fcf70ee01d6d81 sh "$S" fetch || morre "download"
    fi
  fi
  raiz "sh $S check"
  raiz "sh $S install" || morre "instalacao do Ubuntu"
  pronto || morre "instalacao do Ubuntu"
fi

etapa "4/7 desktop XFCE e apps (Chrome e os outros)"
if existe /usr/bin/startxfce4; then echo "o XFCE ja esta instalado"
else raiz "sh $S desktop-install" || morre "instalacao do XFCE"; existe /usr/bin/startxfce4 || morre "instalacao do XFCE"; fi
if ! existe /usr/bin/google-chrome-stable; then
  echo "O login do Office precisa do Chrome; instalando so ele."
  raiz "APPS=chrome ASSUME_YES=1 sh $S apps" || morre "instalacao do Chrome"
fi

[ "${SEM_OFFICE:-0}" != 1 ] || { echo; echo "Pronto, sem o Office. Abra com: start"; exit 0; }
etapa "5/7 dependencias do Office"
raiz "OFFICE_IDIOMA=${OFFICE_IDIOMA:-pt-BR} sh $S office" || morre "dependencias do Office"

etapa "6/7 e 7/7 Soda, Office e conta Microsoft"
echo "Essas etapas rodam dentro do desktop, porque o login abre o Chrome."
echo "Agora digite:  start"
echo "Um terminal abre sozinho no Ubuntu, pergunta se voce aceita os termos da Microsoft e instala o Soda modificado, o Word, o Excel e o PowerPoint."
