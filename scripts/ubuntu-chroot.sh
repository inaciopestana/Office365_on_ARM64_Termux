#!/system/bin/sh
# ubuntu-chroot.sh -- chroot Ubuntu 26.04 (resolute) no Galaxy Tab S9 (SM-X710)
# com acesso a GPU Adreno via /dev/kgsl-3d0 (Mesa Turnip/KGSL).
#
# SEGURANCA (pensado para temp root):
#  - tudo vive em /data/local/ubuntu (diretorio comum em /data; nada de bloco/particao)
#  - nenhum remount de /, /system, /vendor, /product, /data ...; o unico "remount"
#    e do bind do proprio rootfs (para liberar suid/sudo)
#  - /dev do chroot e um tmpfs MINIMO: so null/zero/random/tty/pts + GPU.
#    NAO existe /dev/block dentro do chroot (nao da pra dar dd/mkfs nas particoes)
#  - /sys entra somente leitura
#  - 'purge' se recusa a apagar enquanto houver algo montado no rootfs
#  - ao reiniciar o tablet tudo desmonta sozinho; o rootfs continua em /data
#
# USO:
#   (Termux, SEM root)  sh ~/ubuntu-chroot.sh fetch
#   (root)              su -c "sh $HOME/ubuntu-chroot.sh check"
#                       su -c "sh $HOME/ubuntu-chroot.sh install [usuario]"
#                       su -c "sh $HOME/ubuntu-chroot.sh start [usuario|root]"
#                       su -c "sh $HOME/ubuntu-chroot.sh desktop-install"  (1x: XFCE no chroot)
#                       su -c "sh $HOME/ubuntu-chroot.sh desktop"          (Termux:X11 + XFCE + KGSL)
#                       su -c "sh $HOME/ubuntu-chroot.sh apps"             (menu: glmark2, Chrome, Claude, Thunar, docklike...)
#                       su -c "sh $HOME/ubuntu-chroot.sh teclado"          (layout do teclado; padrao ABNT2)
#                       su -c "sh $HOME/ubuntu-chroot.sh chrome-idioma"    (idioma do Chrome; padrao pt-BR)
#                       su -c "sh $HOME/ubuntu-chroot.sh xfce-config"      (config de XFCE do autor: painel, DPI 150%...)
#                       su -c "sh $HOME/ubuntu-chroot.sh x11-prefs"        (ajustes recomendados do Termux:X11)
#                       su -c "sh $HOME/ubuntu-chroot.sh office"           (dependencias do Office 365; o resto roda sozinho no desktop)
#                       su -c "sh $HOME/ubuntu-chroot.sh run apt update"   (comando como root no chroot)
#                       su -c "sh $HOME/ubuntu-chroot.sh root"             (shell root no chroot)
#                       su -c "sh $HOME/ubuntu-chroot.sh stop"
#                       su -c "sh $HOME/ubuntu-chroot.sh status"
#                       su -c "sh $HOME/ubuntu-chroot.sh perf on|off|status"  (governor performance)
#                       su -c "sh $HOME/ubuntu-chroot.sh purge"

set -u

TERMUX=/data/data/com.termux/files
TBIN=$TERMUX/usr/bin
DL=$TERMUX/home/ubuntu-dl
FILES=$TERMUX/home/tab-chroot-files   # apps/teclado/config do XFCE (copiados pelo instalar.sh)

ROOT_DIR=/data/local/ubuntu
R=$ROOT_DIR/rootfs
BR=$R/run/rootbridge
DEFAULT_USER=tab

# opcoes por variavel de ambiente (use: su -c "BIND_SDCARD=0 sh ... start")
# BIND_SDCARD: armazenamento interno do Android em /mnt/sdcard (1 = ligado, padrao; 0 = desliga)
# BIND_EXTSD:  cartao SD / USB (volumes removiveis) em /mnt/ext/<UUID>, se presentes (1 = padrao; 0 = desliga)
# SDCARD_SRC:  forca a origem do interno (ex.: /data/media/0) se a deteccao automatica nao servir
BIND_SDCARD=${BIND_SDCARD:-1}
BIND_EXTSD=${BIND_EXTSD:-1}
SDCARD_SRC=${SDCARD_SRC:-}

unset LD_PRELOAD
PATH=/system/bin:/system/xbin:$TBIN:$PATH

BB=$TBIN/busybox
[ -x "$BB" ] || BB=/system/bin/toybox

die()  { echo "ERRO: $*" >&2; exit 1; }
info() { echo "==> $*"; }

need_root() { [ "$(id -u)" = 0 ] || die "precisa ser root. Rode: su -c \"sh $0 $*\""; }

guard_path() {
  case "$R" in
    /data/local/*) ;;
    *) die "rootfs fora de /data/local: $R" ;;
  esac
  [ -n "$R" ] && [ "$R" != "/" ] || die "caminho do rootfs invalido"
}

is_mnt() { grep -q " $1 " /proc/mounts; }

# ---------------------------------------------------------------- fetch (sem root)
cmd_fetch() {
  [ "$(id -u)" != 0 ] || info "aviso: o fetch deve rodar no Termux normal (sem su)"
  command -v curl >/dev/null 2>&1 || die "instale: pkg install curl"
  mkdir -p "$DL" || die "nao consegui criar $DL"

  # --- rootfs Ubuntu 26.04 arm64 (ubuntu-base)
  base="" f=""
  for u in https://cdimage.ubuntu.com/ubuntu-base/releases/26.04/release \
           https://cdimage.ubuntu.com/ubuntu-base/releases/resolute/release; do
    f=$(curl -fsSL "$u/" 2>/dev/null | grep -o 'ubuntu-base-26\.04[0-9.]*-base-arm64\.tar\.gz' | sort -Vu | tail -n1)
    if [ -n "$f" ]; then base=$u; break; fi
  done
  if [ -z "$f" ]; then
    info "release 26.04 nao listada; usando build diaria do resolute"
    base=https://cdimage.ubuntu.com/ubuntu-base/resolute/daily/current
    f=resolute-base-arm64.tar.gz
  fi
  info "baixando $f"
  curl -fL --retry 3 -o "$DL/rootfs.tar.gz.part" "$base/$f" || die "download do rootfs falhou"
  want=$(curl -fsSL "$base/SHA256SUMS" | grep -F "$f" | head -n1 | cut -d' ' -f1)
  got=$(sha256sum "$DL/rootfs.tar.gz.part" | cut -d' ' -f1)
  [ -n "$want" ] || die "nao consegui obter o SHA256 oficial de $f"
  [ "$want" = "$got" ] || die "SHA256 do rootfs NAO confere (esperado $want, obtido $got)"
  mv "$DL/rootfs.tar.gz.part" "$DL/rootfs.tar.gz"
  info "rootfs ok (sha256 verificado)"

  # --- Mesa com Turnip/KGSL para containers (build ubuntu_resolute_arm64)
  # MESA_TARBALL=/caminho/mesa-...tar.gz usa um tarball local (ex.: o do repositorio, pasta mesa/) em vez de baixar o mais novo;
  # MESA_SHA256=<hash> (opcional) confere o hash desse arquivo.
  if [ -n "${MESA_TARBALL:-}" ]; then
    [ -f "$MESA_TARBALL" ] || die "MESA_TARBALL nao existe: $MESA_TARBALL"
    mgot=$(sha256sum "$MESA_TARBALL" | cut -d' ' -f1)
    if [ -n "${MESA_SHA256:-}" ] && [ "$MESA_SHA256" != "$mgot" ]; then
      die "SHA256 do MESA_TARBALL NAO confere (esperado $MESA_SHA256, obtido $mgot)"
    fi
    cp "$MESA_TARBALL" "$DL/mesa.tar.gz" || die "nao consegui copiar o tarball do mesa"
    info "mesa local em uso (sha256 $mgot)"
    info "pronto. Proximo passo (root): su -c \"sh $0 install\""
    return 0
  fi
  api='https://api.github.com/repos/lfdevs/mesa-for-android-container/releases?per_page=30'
  blk=$(curl -fsSL "$api" | grep -m1 -B6 'browser_download_url.*mesa-for-android-container_[^"]*ubuntu_resolute_arm64\.tar\.gz')
  murl=$(echo "$blk" | grep -o 'https://[^"]*ubuntu_resolute_arm64\.tar\.gz' | head -n1)
  mdig=$(echo "$blk" | grep '"digest"' | grep -o '[0-9a-f]\{64\}' | head -n1)
  [ -n "$murl" ] || die "nao achei o pacote ubuntu_resolute_arm64 do mesa-for-android-container"
  info "baixando $(basename "$murl")"
  curl -fL --retry 3 -o "$DL/mesa.tar.gz.part" "$murl" || die "download do mesa falhou"
  mgot=$(sha256sum "$DL/mesa.tar.gz.part" | cut -d' ' -f1)
  if [ -n "$mdig" ]; then
    [ "$mdig" = "$mgot" ] || die "SHA256 do mesa NAO confere"
    info "mesa ok (sha256 verificado)"
  else
    info "aviso: GitHub nao informou digest; sha256 obtido: $mgot"
  fi
  mv "$DL/mesa.tar.gz.part" "$DL/mesa.tar.gz"

  info "pronto. Proximo passo (root): su -c \"sh $0 install\""
}

# ---------------------------------------------------------------- check
cmd_check() {
  echo "uid:      $(id -u)"
  echo "kernel:   $(uname -r)"
  echo "selinux:  $(getenforce 2>/dev/null || echo '?')"
  echo "busybox:  $BB"
  echo "/data:    $(grep ' /data ' /proc/mounts | head -n1)"
  df -h /data 2>/dev/null | tail -n1
  ls -l /dev/kgsl-3d0 2>&1
  ls -ld /dev/dma_heap /dev/ion 2>&1
  [ -f "$DL/rootfs.tar.gz" ] && echo "rootfs.tar.gz: ok" || echo "rootfs.tar.gz: falta (rode fetch)"
  [ -f "$DL/mesa.tar.gz" ]   && echo "mesa.tar.gz:   ok" || echo "mesa.tar.gz:   falta (rode fetch)"
}

# ---------------------------------------------------------------- mount / umount
do_mount() {
  guard_path
  # rootfs como mountpoint proprio; /data e nosuid/nodev, entao liberamos suid
  # SO nesse bind (nao mexe no /data de verdade)
  if ! is_mnt "$R"; then
    $BB mount -o bind "$R" "$R" || die "bind do rootfs falhou"
    $BB mount -o remount,bind,suid,dev "$R" 2>/dev/null \
      || info "aviso: nao consegui liberar suid (sudo nao vai funcionar; use 'start root')"
  fi

  mkdir -p "$R/proc" "$R/sys" "$R/dev" "$R/tmp" "$R/run" "$R/mnt"

  is_mnt "$R/proc" || $BB mount -t proc -o nosuid,nodev,noexec proc "$R/proc" \
    || die "mount proc falhou"
  # sysfs somente leitura: leitura basta pro KGSL, e protege o kernel host
  is_mnt "$R/sys" || $BB mount -t sysfs -o ro,nosuid,nodev,noexec sysfs "$R/sys" \
    || info "aviso: sysfs nao montou"

  # /dev minimo (tmpfs), sem /dev/block
  is_mnt "$R/dev" || $BB mount -t tmpfs -o mode=755,nosuid,size=16m tmpfs "$R/dev" \
    || die "mount tmpfs em /dev falhou"

  for d in null zero full random urandom tty kgsl-3d0 kgsl ion; do
    [ -e "/dev/$d" ] || continue
    [ -e "$R/dev/$d" ] || : > "$R/dev/$d"
    is_mnt "$R/dev/$d" || $BB mount -o bind "/dev/$d" "$R/dev/$d" \
      || info "aviso: bind de /dev/$d falhou"
  done
  for d in dma_heap; do
    [ -d "/dev/$d" ] || continue
    mkdir -p "$R/dev/$d"
    is_mnt "$R/dev/$d" || $BB mount -o bind "/dev/$d" "$R/dev/$d" \
      || info "aviso: bind de /dev/$d falhou"
  done

  mkdir -p "$R/dev/pts" "$R/dev/shm"
  if ! is_mnt "$R/dev/pts"; then
    if $BB mount -t devpts -o rw,nosuid,noexec,gid=5,mode=620,ptmxmode=666,newinstance devpts "$R/dev/pts" 2>/dev/null; then
      [ -e "$R/dev/ptmx" ] || ln -s pts/ptmx "$R/dev/ptmx"
    else
      # fallback: usa o devpts do Android
      $BB mount -o bind /dev/pts "$R/dev/pts" || info "aviso: pts nao montou"
      rm -f "$R/dev/ptmx"; : > "$R/dev/ptmx"
      $BB mount -o bind /dev/ptmx "$R/dev/ptmx" || true
    fi
  fi
  is_mnt "$R/dev/shm" || $BB mount -t tmpfs -o mode=1777,nosuid,nodev,size=50% tmpfs "$R/dev/shm"
  # -n: nao entrar no symlink que ja existe (senao cria dev/fd/fd e falha na 2a execucao)
  ln -sfn /proc/self/fd   "$R/dev/fd"
  ln -sfn /proc/self/fd/0 "$R/dev/stdin"
  ln -sfn /proc/self/fd/1 "$R/dev/stdout"
  ln -sfn /proc/self/fd/2 "$R/dev/stderr"

  is_mnt "$R/tmp" || $BB mount -t tmpfs -o mode=1777,nosuid,nodev tmpfs "$R/tmp"
  is_mnt "$R/run" || $BB mount -t tmpfs -o mode=755,nosuid,nodev tmpfs "$R/run"
  # dirs de socket do X/ICE: dono root + sticky (evita "Owner of /tmp/.ICE-unix should be set to root")
  mkdir -p "$R/tmp/.ICE-unix" "$R/tmp/.X11-unix"
  chown 0:0 "$R/tmp/.ICE-unix" "$R/tmp/.X11-unix" 2>/dev/null
  chmod 1777 "$R/tmp/.ICE-unix" "$R/tmp/.X11-unix"

  # opcional (X11_BIND_TERMUX=1): usar o socket de um termux-x11 iniciado no proprio Termux.
  # O comando 'desktop' NAO usa isso: ele sobe o servidor X ja apontando para o /tmp do chroot.
  if [ "${X11_BIND_TERMUX:-0}" = 1 ] && [ -d "$TERMUX/usr/tmp/.X11-unix" ]; then
    mkdir -p "$R/tmp/.X11-unix"
    is_mnt "$R/tmp/.X11-unix" || $BB mount -o bind "$TERMUX/usr/tmp/.X11-unix" "$R/tmp/.X11-unix" || true
  fi

  # armazenamento do Android: interno em /mnt/sdcard, cartao SD/USB em /mnt/ext/<UUID>
  bind_storage
}

# Procura uma origem que realmente liste arquivos: depende do namespace de montagem do su,
# e uma visao vazia (so o ponto de montagem) nao serve.
find_sdcard_src() {
  for c in $SDCARD_SRC /storage/emulated/0 /mnt/pass_through/0/emulated/0 /data/media/0; do
    [ -d "$c" ] || continue
    if [ -n "$(ls -A "$c" 2>/dev/null | head -n 1)" ]; then echo "$c"; return 0; fi
  done
  return 1
}

bind_internal() {
  is_mnt "$R/mnt/sdcard" && return 0
  src=$(find_sdcard_src) || {
    info "aviso: nao achei o armazenamento interno do Android (tentei /storage/emulated/0, /mnt/pass_through/0/emulated/0, /data/media/0); use SDCARD_SRC=/caminho"
    return 0
  }
  mkdir -p "$R/mnt/sdcard"
  $BB mount -o bind "$src" "$R/mnt/sdcard" || { info "aviso: bind de $src falhou"; return 0; }
  # flags so deste bind (nao toca no armazenamento de verdade)
  $BB mount -o remount,bind,nosuid,nodev "$R/mnt/sdcard" 2>/dev/null || true
  info "armazenamento interno: $src -> /mnt/sdcard (atalho: ~/sdcard)"
}

# Volumes removiveis (cartao SD, pendrive OTG) que o Android ja montou: /storage/<UUID> (visao
# com permissoes do Android) ou /mnt/media_rw/<UUID> (bruta). So monta o que ESTA montado.
# Cartao inserido depois: rode start/desktop de novo. Antes de tirar o cartao: 'stop'.
bind_external() {
  seen=" "
  for d in /storage/* /mnt/media_rw/*; do
    [ -d "$d" ] || continue
    n=${d##*/}
    case "$n" in emulated|self|sdcard*|'*'|*[!A-Za-z0-9_.-]*) continue ;; esac
    case "$seen" in *" $n "*) continue ;; esac
    for c in "/storage/$n" "/mnt/media_rw/$n"; do
      [ -d "$c" ] && is_mnt "$c" || continue
      seen="$seen$n "
      tgt="$R/mnt/ext/$n"
      if ! is_mnt "$tgt"; then
        mkdir -p "$tgt"
        $BB mount -o bind "$c" "$tgt" || { info "aviso: bind de $c falhou"; break; }
        $BB mount -o remount,bind,nosuid,nodev "$tgt" 2>/dev/null || true
        info "volume removivel: $c -> /mnt/ext/$n (atalho: ~/ext)"
      fi
      break
    done
  done
}

# Dentro do chroot: grupos do Android que dao acesso ao armazenamento ao usuario comum
# (media_rw=1023, sdcard_rw=1015) e os atalhos ~/sdcard e ~/ext. Idempotente; so mexe no rootfs.
storage_access() {
  sa_user=$(cat "$ROOT_DIR/user" 2>/dev/null)
  [ -n "$sa_user" ] && [ "$sa_user" != root ] || return 0
  [ -x "$R/usr/sbin/groupadd" ] || return 0
  enter root /bin/bash -c '
u=$1
id "$u" >/dev/null 2>&1 || exit 0
for pair in aid_media_rw:1023 aid_sdcard_rw:1015; do
  g=${pair%%:*}; n=${pair##*:}
  getent group "$g" >/dev/null || groupadd -g "$n" "$g" || continue
  id -nG "$u" | tr " " "\n" | grep -qx "$g" || usermod -aG "$g" "$u"
done
h=/home/$u
[ -d "$h" ] || exit 0
for pair in sdcard:/mnt/sdcard ext:/mnt/ext; do
  l=$h/${pair%%:*}
  [ -e "$l" ] || [ -L "$l" ] || { ln -s "${pair#*:}" "$l" && chown -h "$u:" "$l"; }
done
exit 0' _ "$sa_user" || true
}

bind_storage() {
  [ "$BIND_SDCARD" = 1 ] && bind_internal
  [ "$BIND_EXTSD" = 1 ] && bind_external
  if [ "$BIND_SDCARD" = 1 ] || [ "$BIND_EXTSD" = 1 ]; then storage_access; fi
  return 0
}

kill_chroot_procs() {
  for sig in TERM KILL; do
    found=0
    for p in /proc/[0-9]*; do
      [ "$($BB readlink "$p/root" 2>/dev/null)" = "$R" ] || continue
      found=1
      kill -"$sig" "${p#/proc/}" 2>/dev/null
    done
    [ "$found" = 1 ] && sleep 1
  done
}

do_umount() {
  guard_path
  stop_bridge
  kill_chroot_procs
  # filhos antes dos pais (ordem reversa)
  for m in $(grep -Eo " $R(/[^ ]*)? " /proc/mounts | tr -d ' ' | sort -r); do
    $BB umount "$m" 2>/dev/null || $BB umount -l "$m" 2>/dev/null \
      || info "aviso: nao consegui desmontar $m"
  done
}

busy() { grep -Eq " $R( |/)" /proc/mounts; }

# ---------------------------------------------------------------- enter
enter() { # enter <usuario|root> <comando...>
  eu=$1; shift   # variavel propria: NAO sobrescrever $u do chamador
  home=/root; [ "$eu" = root ] || home=/home/$eu
  $BB chroot "$R" /usr/bin/env -i \
    HOME="$home" USER="$eu" LOGNAME="$eu" TERM="${TERM:-xterm-256color}" LANG=C.UTF-8 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    "$@"
}

# ---------------------------------------------------------------- script que roda DENTRO do chroot
write_inside_script() {
  cat > "$R/root/setup-inside.sh" <<'INSIDE_EOF'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
phase=$1; U=${2:-tab}

if [ "$phase" = base ]; then
  # apt sem sandbox: o usuario _apt do Android nao tem rede
  echo 'APT::Sandbox::User "root";' > /etc/apt/apt.conf.d/01android
  # sem init/systemd: nao tentar subir servicos
  printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d
  chmod +x /usr/sbin/policy-rc.d

  apt-get update
  apt-get -y upgrade
  apt-get -y install --no-install-recommends sudo nano locales tzdata ca-certificates \
      curl wget less iproute2 iputils-ping procps psmisc xz-utils zstd

  locale-gen en_US.UTF-8 pt_BR.UTF-8
  update-locale LANG=pt_BR.UTF-8
  ln -sf /usr/share/zoneinfo/America/Sao_Paulo /etc/localtime
  echo America/Sao_Paulo > /etc/timezone

  # grupos do Android (rede e graficos para usuario nao-root)
  getent group aid_inet     >/dev/null || groupadd -g 3003 aid_inet
  getent group aid_net_raw  >/dev/null || groupadd -g 3004 aid_net_raw
  getent group aid_graphics >/dev/null || groupadd -g 1003 aid_graphics

  if id ubuntu >/dev/null 2>&1; then userdel -r ubuntu 2>/dev/null || true; fi
  if ! id "$U" >/dev/null 2>&1; then
    G=""
    for g in sudo aid_inet aid_net_raw aid_graphics video render; do
      getent group "$g" >/dev/null && G="$G,$g"
    done
    useradd -m -s /bin/bash -G "${G#,}" "$U"
  fi
  echo "Defina a senha do usuario '$U':"
  until passwd "$U"; do :; done
fi

if [ "$phase" = gpu-pre ]; then
  apt-get update
  apt-get -y install --no-install-recommends --reinstall \
      libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0 mesa-libgallium mesa-vulkan-drivers \
      libvulkan1 libegl1 vulkan-tools mesa-utils mesa-utils-bin
fi

if [ "$phase" = gpu-post ]; then
  ldconfig
  # impede o apt de sobrescrever o Mesa com KGSL
  apt-mark hold libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0 mesa-libgallium mesa-vulkan-drivers
fi
INSIDE_EOF
  chmod 755 "$R/root/setup-inside.sh"
}

# ---------------------------------------------------------------- install
cmd_install() {
  need_root install
  guard_path
  U=${1:-$DEFAULT_USER}
  [ -f "$DL/rootfs.tar.gz" ] || die "falta $DL/rootfs.tar.gz (rode: sh $0 fetch, no Termux sem root)"
  [ -f "$DL/mesa.tar.gz" ]   || die "falta $DL/mesa.tar.gz (rode: sh $0 fetch)"
  [ ! -e "$R/etc" ] || die "ja existe rootfs em $R (use 'purge' para refazer)"
  [ -x "$TBIN/tar" ] || die "instale o tar do Termux: pkg install tar"

  avail=$(df -k /data 2>/dev/null | tail -n1 | tr -s ' ' | cut -d' ' -f4)
  case $avail in ''|*[!0-9]*) ;; *) [ "$avail" -ge 3000000 ] || die "menos de 3 GB livres em /data" ;; esac

  info "extraindo rootfs em $R"
  mkdir -p "$R" && chmod 755 "$ROOT_DIR" "$R"
  "$TBIN/tar" -xpf "$DL/rootfs.tar.gz" -C "$R" --numeric-owner || die "falha ao extrair o rootfs"

  info "configuracao basica"
  rm -f "$R/etc/resolv.conf"
  printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > "$R/etc/resolv.conf"
  echo ubuntu-tab > "$R/etc/hostname"
  printf '127.0.0.1 localhost\n127.0.1.1 ubuntu-tab\n::1 localhost ip6-localhost\n' > "$R/etc/hosts"
  mkdir -p "$R/root" "$R/etc/profile.d"
  echo "$U" > "$ROOT_DIR/user"

  # variaveis do Mesa/KGSL (profile.d para shells de login; /etc/environment para o resto)
  cat > "$R/etc/profile.d/10-kgsl.sh" <<'KGSL_EOF'
export MESA_LOADER_DRIVER_OVERRIDE=kgsl
export TU_DEBUG=noconform
KGSL_EOF
  printf 'MESA_LOADER_DRIVER_OVERRIDE=kgsl\nTU_DEBUG=noconform\n' >> "$R/etc/environment"

  write_inside_script
  do_mount

  info "instalando pacotes base"
  enter root /bin/bash /root/setup-inside.sh base "$U" || { do_umount; die "setup base falhou"; }

  info "instalando Mesa do Ubuntu + sobrepondo o Mesa com KGSL"
  enter root /bin/bash /root/setup-inside.sh gpu-pre || { do_umount; die "gpu-pre falhou"; }
  "$TBIN/tar" -xzpf "$DL/mesa.tar.gz" -C "$R" --numeric-owner --no-overwrite-dir \
    || { do_umount; die "falha ao extrair o Mesa KGSL"; }
  enter root /bin/bash /root/setup-inside.sh gpu-post || { do_umount; die "gpu-post falhou"; }

  do_umount
  : > "$ROOT_DIR/instalado"   # marca de fim, usada pelo instalar-tudo.sh
  info "instalado. Entre com: su -c \"sh $0 start\""
  info "teste da GPU (dentro do chroot): vulkaninfo --summary | grep -i -E 'deviceName|driverName'"
}

# ---------------------------------------------------------------- start / stop / status / purge
cmd_start() {
  need_root start
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs nao instalado (rode install)"
  u=${1:-}
  if [ -z "$u" ]; then u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo root); fi
  do_mount
  info "dentro do chroot como '$u' (exit para sair; 'stop' desmonta tudo)"
  if [ "$u" = root ]; then
    enter root /bin/bash -l
  else
    enter root /bin/su -l "$u"
  fi
}

# ---------------------------------------------------------------- desktop (Termux:X11 + XFCE)
write_desktop_script() {
  cat > "$R/root/setup-desktop.sh" <<'DESKTOP_EOF'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
apt-get update
apt-get -y install --no-install-recommends xfce4 xfce4-terminal dbus-x11 xauth \
    x11-xserver-utils x11-utils x11-xkb-utils xkb-data xfonts-base fonts-dejavu-core \
    adwaita-icon-theme xdg-utils libpulse0 pulseaudio-utils
DESKTOP_EOF
  chmod 755 "$R/root/setup-desktop.sh"
}

# reescrito a CADA 'desktop', entao mudancas aqui valem sem reinstalar nada
write_start_desktop() {
  mkdir -p "$R/usr/local/bin"
  cat > "$R/usr/local/bin/start-desktop" <<'SD_EOF'
#!/bin/bash
# roda como o usuario do chroot; chamado pelo 'desktop' do ubuntu-chroot.sh
# opcoes (crie o arquivo vazio na home do usuario):
#   ~/.nogpu  -> renderizacao por software (llvmpipe), sem KGSL
#   ~/.comp   -> liga o compositor do xfwm4 (por padrao fica DESLIGADO: com Zink/Turnip
#                no Termux:X11 ele costuma deixar a tela branca; os apps seguem usando KGSL)
export DISPLAY=:0
# interface em ingles (o locale en_US.UTF-8 e gerado no install)
unset LC_ALL
export LANG=en_US.UTF-8 LANGUAGE=en_US:en
export XDG_RUNTIME_DIR=/tmp/runtime-$(id -u)
rm -rf "$XDG_RUNTIME_DIR"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
export XDG_SESSION_TYPE=x11 GDK_BACKEND=x11
if [ -f "$HOME/.nogpu" ]; then
  unset MESA_LOADER_DRIVER_OVERRIDE VK_LOADER_DRIVERS_DISABLE
  export LIBGL_ALWAYS_SOFTWARE=1
else
  export MESA_LOADER_DRIVER_OVERRIDE=kgsl TU_DEBUG=noconform
  # Vulkan: esconde o llvmpipe (CPU) para o Wine/DXVK usarem o Turnip (Adreno) e nao a CPU
  [ -e /dev/kgsl-3d0 ] && export VK_LOADER_DRIVERS_DISABLE='*lvp*'
fi
# estado velho de sessao/ICE pode deixar a 2a execucao com tela vazia
rm -f "$HOME/.ICEauthority"
rm -rf "$HOME/.cache/sessions"
if [ ! -f "$HOME/.comp" ]; then
  XF="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
  if [ ! -f "$XF" ]; then
    mkdir -p "$(dirname "$XF")"
    cat > "$XF" <<'XML_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
XML_EOF
  else
    dbus-run-session -- xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s false >/dev/null 2>&1 || true
  fi
fi
# tema escuro (Adwaita-dark) como padrao, aplicado 1x; depois voce muda como quiser.
# Para reaplicar: rm ~/.config/.dark-applied
if [ ! -f "$HOME/.config/.dark-applied" ]; then
  mkdir -p "$HOME/.config/gtk-3.0"
  cat > "$HOME/.config/gtk-3.0/settings.ini" <<'GTK_EOF'
[Settings]
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Adwaita
gtk-application-prefer-dark-theme=1
GTK_EOF
  if dbus-run-session -- sh -c 'xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark && xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Adwaita' >/dev/null 2>&1; then
    touch "$HOME/.config/.dark-applied"
  fi
fi
# teclado: padrao ABNT2 (br). Para trocar: su -c "sh ubuntu-chroot.sh teclado" (grava ~/.config/tab-chroot/kbd = "modelo layout [variante]").
# aplica agora e de novo no autostart da sessao (depois do xfsettingsd)
KBD="abnt2 br"
if [ -r "$HOME/.config/tab-chroot/kbd" ]; then
  K=$(head -n1 "$HOME/.config/tab-chroot/kbd")
  case "$K" in *[!A-Za-z0-9_\ -]*|"") ;; *) KBD=$K ;; esac
fi
set -- $KBD
SETXKB="setxkbmap -model $1 -layout $2${3:+ -variant $3}"
$SETXKB >/dev/null 2>&1
mkdir -p "$HOME/.config/autostart"
rm -f "$HOME/.config/autostart/abnt2.desktop"     # nome antigo (versoes anteriores deste script)
cat > "$HOME/.config/autostart/teclado.desktop" <<ABNT_EOF
[Desktop Entry]
Type=Application
Name=Keyboard layout
Exec=$SETXKB
X-GNOME-Autostart-enabled=true
ABNT_EOF
# o Chrome/Electron enchem o terminal do Termux com avisos inofensivos de EGL/Xlib: filtra e guarda o resto em ~/.desktop.log
exec > >(grep --line-buffered -v -e glXGetMscRateOML -e XFree86-VidModeExtension > "$HOME/.desktop.log") 2>&1
exec dbus-launch --exit-with-session startxfce4
SD_EOF
  chmod 755 "$R/usr/local/bin/start-desktop"
}

# som: os programas do chroot falam com o PulseAudio do Termux (chroot-audio) em 127.0.0.1.
# Se ja houver um default-server escolhido em /etc/pulse, nao mexe.
audio_client() {
  enter root /bin/bash -c '
[ -d /etc/pulse ] || exit 0
grep -qsE "^[[:space:]]*default-server" /etc/pulse/client.conf /etc/pulse/client.conf.d/*.conf && exit 0
mkdir -p /etc/pulse/client.conf.d && echo "default-server = 127.0.0.1" > /etc/pulse/client.conf.d/10-termux.conf' \
    || info "aviso: nao consegui configurar o som do chroot (docs/06)"
}

cmd_desktop_install() {
  need_root desktop-install
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs nao instalado (rode install)"
  write_desktop_script
  write_start_desktop
  do_mount
  info "instalando XFCE (pode demorar)"
  enter root /bin/bash /root/setup-desktop.sh || { do_umount; die "instalacao do XFCE falhou"; }
  audio_client
  do_umount
  info "XFCE instalado."
  # apps basicos/opcionais (menu; padrao = todos). Pode ser feito depois: su -c "sh $0 apps"
  if [ -t 0 ] && [ -f "$FILES/chroot/tab-apps" ]; then
    printf 'Instalar agora os apps basicos/opcionais (Chrome, Claude, Thunar, glmark2...)? [S/n] '
    read -r r || r=n
    case "$r" in n|N) info "ok; depois rode: su -c \"sh $0 apps\"" ;; *) cmd_apps ;; esac
  else
    info "apps opcionais: su -c \"sh $0 apps\""
  fi
  info "pronto. Agora: su -c \"sh $0 desktop\""
}

# ---------------------------------------------------------------- apps, teclado, idioma, config do XFCE
# Os arquivos vem do repositorio (scripts/chroot e config/xfce), copiados pelo instalar.sh para
# ~/tab-chroot-files. Aqui eles sao colocados no rootfs e executados la dentro.

install_helpers() {
  guard_path
  for f in chroot/tab-apps chroot/tab-sessao-init chroot/chrome-certo; do
    [ -f "$FILES/$f" ] || { echo "ERRO: falta $FILES/$f (rode sh scripts/termux/instalar.sh a partir do repositorio)" >&2; return 1; }
  done
  [ -f "$FILES/xfce/xsettings.xml" ] || { echo "ERRO: falta $FILES/xfce (rode instalar.sh)" >&2; return 1; }
  mkdir -p "$R/usr/local/bin" "$R/usr/local/share/tab-chroot/xfce"
  tr -d '\r' < "$FILES/chroot/tab-apps"        > "$R/usr/local/bin/tab-apps"
  tr -d '\r' < "$FILES/chroot/tab-sessao-init" > "$R/usr/local/bin/tab-sessao-init"
  tr -d '\r' < "$FILES/chroot/chrome-certo"    > "$R/usr/local/share/tab-chroot/chrome-certo"
  chmod 755 "$R/usr/local/bin/tab-apps" "$R/usr/local/bin/tab-sessao-init" "$R/usr/local/share/tab-chroot/chrome-certo"
  mkdir -p "$R/usr/local/share/tab-chroot/xfce/autostart"
  cp "$FILES"/xfce/*.xml "$FILES"/xfce/*.rc "$R/usr/local/share/tab-chroot/xfce/"
  cp "$FILES"/xfce/autostart/* "$R/usr/local/share/tab-chroot/xfce/autostart/"
  chmod 644 "$R"/usr/local/share/tab-chroot/xfce/*.xml "$R"/usr/local/share/tab-chroot/xfce/*.rc "$R"/usr/local/share/tab-chroot/xfce/autostart/*
}

# run_tab <subcomando>: roda /usr/local/bin/tab-apps <subcomando> como root no chroot.
# Repassa APPS, KB, CHROME_LANG, XFCE_DPI e ASSUME_YES se estiverem definidos (su -c "APPS=chrome sh ... apps").
run_tab() {
  sub=$1
  need_root "$sub"
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs nao instalado (rode install)"
  [ -x "$R/usr/bin/startxfce4" ] || die "XFCE nao instalado (rode: su -c \"sh $0 desktop-install\")"
  tab_u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo "")
  [ -n "$tab_u" ] && [ "$tab_u" != root ] || die "usuario do chroot nao definido (rode install)"
  install_helpers || die "nao consegui preparar os arquivos do repositorio"
  do_mount
  set -- "TAB_USER=$tab_u"
  [ -n "${APPS:-}" ]        && set -- "$@" "APPS=$APPS"
  [ -n "${KB:-}" ]          && set -- "$@" "KB=$KB"
  [ -n "${CHROME_LANG:-}" ] && set -- "$@" "CHROME_LANG=$CHROME_LANG"
  [ -n "${XFCE_DPI:-}" ]    && set -- "$@" "XFCE_DPI=$XFCE_DPI"
  [ -n "${ASSUME_YES:-}" ]  && set -- "$@" "ASSUME_YES=$ASSUME_YES"
  # sem desmontar no fim (como 'run'): se o desktop estiver aberto, ele continua funcionando
  enter root "$@" /bin/bash /usr/local/bin/tab-apps "$sub"
}
cmd_apps()          { run_tab apps; }
cmd_teclado()       { run_tab teclado; }
cmd_chrome_idioma() { run_tab chrome-idioma; }
cmd_xfce_config()   { run_tab xfce-config; }

# ---------------------------------------------------------------- Office 365 (Word, Excel, PowerPoint 2108)
# Como root: copia a pasta office/ do repositorio para o rootfs, instala as dependencias e deixa um autostart que,
# ao abrir o desktop, roda 'office365 instalar' num terminal (o login precisa do Chrome e do cofre de senhas da sessao).
# OFFICE_IDIOMA=en-US muda o idioma do Office (padrao pt-BR). OFFICE_AUTO=0 nao cria o autostart.
cmd_office() {
  need_root office
  guard_path
  [ -x "$R/usr/bin/startxfce4" ] || die "XFCE nao instalado (rode: su -c \"sh $0 desktop-install\")"
  of_u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo "")
  [ -n "$of_u" ] && [ "$of_u" != root ] || die "usuario do chroot nao definido (rode install)"
  [ -f "$FILES/office/office365.py" ] || die "falta $FILES/office (rode sh scripts/termux/instalar.sh a partir do repositorio)"
  of_i=${OFFICE_IDIOMA:-pt-BR}
  case $of_i in [a-z][a-z]-[A-Z][A-Z]|[a-z][a-z][a-z]-[A-Z][A-Z]) ;; *) die "OFFICE_IDIOMA invalido: $of_i (ex.: pt-BR, en-US)" ;; esac
  of_livre=$(df -k "$R" | awk 'END {print $(NF-2)}')
  # com o Office ja instalado, isto so atualiza os arquivos: nao precisa do espaco
  [ ! -e "$R/home/$of_u/.wine-office365/drive_c/Program Files/Microsoft Office/root/Office16/POWERPNT.EXE" ] || of_livre=
  case $of_livre in ''|*[!0-9]*) ;; *) [ "$of_livre" -ge 14000000 ] || die "o Office precisa de uns 14 GB livres em /data" ;; esac
  install_helpers || die "nao consegui preparar os arquivos do repositorio"
  D=$R/usr/local/share/tab-chroot/office
  [ ! -d "$D" ] || rm -rf "${D:?}"
  mkdir -p "$D" && cp -r "$FILES/office/." "$D/" || die "nao consegui copiar a pasta office"
  chown -R 0:0 "$D"; chmod -R a+rX "$D"
  do_mount
  info "instalando as dependencias do Office"
  enter root /bin/bash /usr/local/share/tab-chroot/office/dependencias.sh "$of_i" || die "as dependencias do Office falharam"
  if [ "${OFFICE_AUTO:-1}" = 1 ]; then
    enter root /bin/bash /usr/local/share/tab-chroot/office/primeira-vez.sh preparar "$of_u" "$of_i" || die "nao consegui preparar a primeira abertura"
    info "pronto. Abra o desktop com 'start': a instalacao do Office comeca sozinha num terminal"
  else
    info "pronto. No terminal do desktop: python3 /usr/local/share/tab-chroot/office/office365.py instalar --idioma $of_i"
  fi
}

# ---------------------------------------------------------------- ajustes do Termux:X11 (qualquer APK)
# Grava no arquivo de preferencias do app (como root) os valores usados no tablet do autor.
# Os mesmos valores ja vem como PADRAO no APK do fork (docs/02b), mas padrao so vale em instalacao nova;
# este comando serve para o nightly oficial ou para quem ja tinha o app configurado.
X11_PREFS_B='showAdditionalKbd=false showIMEWhileExternalConnected=false preferScancodes=true hardwareKbdScancodesWorkaround=false dexMetaKeyCapture=true pauseKeyInterceptingWithEsc=true pointerCapture=true tapToMove=false zoomFollowsCursor=false fullscreen=true'
X11_PREFS_S='transformCapturedPointer=at'

cmd_x11_prefs() {
  need_root x11-prefs
  D=/data/data/com.termux.x11
  [ -d "$D" ] || die "Termux:X11 nao esta instalado (rode instalar.sh)"
  PF=$D/shared_prefs/com.termux.x11_preferences.xml
  info "isto grava os ajustes recomendados em $PF (backup .bak-<data> ao lado)"
  info "o app do Termux:X11 sera fechado agora"
  am force-stop com.termux.x11 >/dev/null 2>&1
  own=$(stat -c %u "$D" 2>/dev/null) || die "nao consegui ler o dono de $D"
  mkdir -p "$D/shared_prefs"
  TMPF=$D/shared_prefs/.tab-prefs.$$
  chown "$own:$own" "$D/shared_prefs" 2>/dev/null
  if [ -f "$PF" ]; then
    cp -p "$PF" "$PF.bak-$(date +%Y%m%d%H%M%S)" || die "backup falhou"
    cp "$PF" "$TMPF"
  else
    : > "$TMPF"
  fi
  # tira as chaves antigas, o fechamento </map> e o <map /> vazio; depois acrescenta as novas
  pat=""
  for kv in $X11_PREFS_B $X11_PREFS_S; do pat="$pat -e name=\"${kv%%=*}\""; done
  # shellcheck disable=SC2086
  grep -v -e '</map>' -e '<map />' -e '<?xml' -e '^<map>' $pat "$TMPF" > "$TMPF.2"
  {
    echo "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>"
    echo "<map>"
    cat "$TMPF.2"
    for kv in $X11_PREFS_B; do echo "    <boolean name=\"${kv%%=*}\" value=\"${kv#*=}\" />"; done
    for kv in $X11_PREFS_S; do echo "    <string name=\"${kv%%=*}\">${kv#*=}</string>"; done
    echo "</map>"
  } > "$TMPF"
  rm -f "$TMPF.2"
  mv "$TMPF" "$PF" || die "nao consegui gravar $PF"
  chown "$own:$own" "$PF"; chmod 660 "$PF"
  restorecon "$PF" 2>/dev/null
  info "pronto. Abra o Termux:X11 e confira em Preferencias (docs/02b)."
  grep -E 'name="(fullscreen|pointerCapture|transformCapturedPointer|preferScancodes)"' "$PF"
}

stop_x() {
  am broadcast -a com.termux.x11.ACTION_STOP -p com.termux.x11 >/dev/null 2>&1
  for p in /proc/[0-9]*; do
    case "$(tr '\0' ' ' 2>/dev/null < "$p/cmdline")" in
      *com.termux.x11.CmdEntryPoint*) kill "${p#/proc/}" 2>/dev/null ;;
    esac
  done
  # app do Termux:X11 reiniciado do zero: evita ficar ligado ao servidor X antigo
  am force-stop com.termux.x11 >/dev/null 2>&1
}

# mata restos da sessao XFCE anterior (so processos do usuario do desktop)
clean_session() {
  enter root /usr/bin/pkill -u "$u" -f \
    'xfce4-session|xfwm4|xfsettingsd|xfdesktop|xfce4-panel|Thunar|xfconfd|xfce4-notifyd|dbus-daemon|dbus-launch|at-spi|gvfs|xiccd' \
    >/dev/null 2>&1
  sleep 1
  rm -rf "$R"/tmp/runtime-* 2>/dev/null
  rm -f "$R"/tmp/.ICE-unix/* 2>/dev/null
}

wait_x_sock() {
  i=0
  while [ "$i" -lt 24 ]; do
    [ -S "$R/tmp/.X11-unix/X0" ] && return 0
    sleep 0.5
    i=$((i + 1))
  done
  return 1
}

# servidor X do Termux:X11 rodando como root, com TMPDIR = /tmp do chroot
# (forma documentada no README do termux-x11 para chroot)
start_x() {
  stop_x
  sleep 1
  rm -f "$R/tmp/.X11-unix/X0" "$R/tmp/.X0-lock"
  mkdir -p "$R/tmp/.X11-unix" && chmod 1777 "$R/tmp/.X11-unix"
  cp_path=$(/system/bin/pm path com.termux.x11 2>/dev/null | head -n1 | cut -d: -f2)
  [ -n "$cp_path" ] || die "app Termux:X11 (com.termux.x11) nao esta instalado"
  (
    unset LD_LIBRARY_PATH
    export CLASSPATH="$cp_path" TMPDIR="$R/tmp" XDG_RUNTIME_DIR="$R/tmp"
    exec nohup /system/bin/app_process / com.termux.x11.CmdEntryPoint :0 -ac \
      > "$ROOT_DIR/x11.log" 2>&1
  ) &
  wait_x_sock || return 1
  chmod 777 "$R/tmp/.X11-unix/X0" 2>/dev/null
  return 0
}

# ---- ponte do sudo (so enquanto o 'desktop' esta ativo)
# O sudo de verdade e morto pelo DEFEX. Entao: o cliente rootbridge-sudo (dentro do chroot) avisa,
# por um FIFO so do usuario do desktop, um daemon que roda FORA do chroot; o daemon chama
# rootbridge-run como root DENTRO do chroot (nada de setuid). So o usuario do desktop pode
# pedir, e o comando roda como root do chroot (nao do Android: sem /dev/block, /sys so leitura).
# O runner abre o terminal do cliente por /proc/PID/fd/N, entao apt/nano/etc funcionam normal.
# ATENCAO: no Ubuntu 26.04 /usr/bin/sudo e um symlink ABSOLUTO (-> /etc/alternatives/sudo). Escrever
# nele do lado de fora (host) seguiria o symlink para o /etc do Android. Por isso o host so escreve em
# /usr/local/lib (diretorio real) e a troca do /usr/bin/sudo e feita DENTRO do chroot (install_bridge_sudo).
write_bridge_files() {
  mkdir -p "$R/usr/local/lib" "$R/usr/local/bin"
  rm -f "$R/usr/local/lib/rootbridge-run" "$R/usr/local/lib/rootbridge-sudo"   # nunca escrever atraves de symlink
  cat > "$R/usr/local/lib/rootbridge-run" <<'RB_EOF'
#!/bin/bash
# roda como ROOT dentro do chroot; chamado pelo daemon do ubuntu-chroot.sh
pid=$1; uid=$2
B=/run/rootbridge; st=$B/st
case "$pid" in ''|*[!0-9]*) exit 1 ;; esac
case "$uid" in ''|*[!0-9]*) exit 1 ;; esac
fin() { echo "$1" > "$st/done.$pid.tmp"; chown "$uid" "$st/done.$pid.tmp"; mv -f "$st/done.$pid.tmp" "$st/done.$pid"; }
: > "$st/ack.$pid"; chown "$uid" "$st/ack.$pid"
[ "$(stat -c %u "/proc/$pid" 2>/dev/null)" = "$uid" ] || { echo "runner: /proc/$pid nao pertence ao uid $uid (dono: $(stat -c %u "/proc/$pid" 2>&1))" >&2; fin 126; exit 0; }
af=/tmp/.sudo-args.$pid
{ [ -f "$af" ] && [ ! -L "$af" ] && [ "$(stat -c %u "$af")" = "$uid" ]; } || { echo "runner: arquivo de argumentos invalido: $af" >&2; fin 126; exit 0; }
mapfile -d '' -t rec < "$af"
cwd=${rec[0]}; term=${rec[1]}; argv=("${rec[@]:2}")
[ "${#argv[@]}" -gt 0 ] || { echo "runner: comando vazio" >&2; fin 2; exit 0; }
# cada fd separado; se o cliente tem um socket/arquivo que nao da pra reabrir, cai no /dev/null
#   (NAO usar "{ exec 2>>x; } 2>/dev/null": o bash desfaz o exec ao sair do grupo e o stderr voltava pro log)
if ( : <"/proc/$pid/fd/0" ) 2>/dev/null; then exec 0<"/proc/$pid/fd/0"; else exec 0</dev/null; fi
if ( : >>"/proc/$pid/fd/1" ) 2>/dev/null; then exec 1>>"/proc/$pid/fd/1"; else exec 1>/dev/null; fi
if ( : >>"/proc/$pid/fd/2" ) 2>/dev/null; then exec 2>>"/proc/$pid/fd/2"; else exec 2>&1; fi
export TERM=${term:-xterm-256color}
cd "$cwd" 2>/dev/null || cd /
# vigia: o cliente cria int.PID no Ctrl-C; entao mandamos TERM ao grupo do comando
setsid -- "${argv[@]}" <&0 &
cpid=$!
(
  while :; do
    sleep 0.2
    if [ -e "$st/int.$pid" ]; then rm -f "$st/int.$pid"; kill -TERM -- "-$cpid" 2>/dev/null; fi
  done
) </dev/null >/dev/null 2>&1 &
wpid=$!
wait "$cpid"; rc=$?
kill "$wpid" 2>/dev/null
fin "$rc"
RB_EOF
  chmod 755 "$R/usr/local/lib/rootbridge-run"

  cat > "$R/usr/local/lib/rootbridge-sudo" <<'SUDO_EOF'
#!/bin/bash
# sudo via ponte (o sudo real e morto pelo Samsung DEFEX). Roda como root DENTRO do chroot.
B=/run/rootbridge
st=$B/st
shell=0; login=0
while [ $# -gt 0 ]; do
  case $1 in
    -E|-H|-n|-S|-k|-K|-b|-A|--preserve-env|--set-home|--non-interactive|--stdin) shift ;;
    -v|--validate) exit 0 ;;
    -s|--shell) shell=1; shift ;;
    -i|--login) login=1; shift ;;
    -u|--user) if [ "${2:-}" = root ]; then shift 2; else echo "sudo: so o usuario root e suportado" >&2; exit 1; fi ;;
    --) shift; break ;;
    -*) echo "sudo: opcao nao suportada: $1" >&2; exit 1 ;;
    *) break ;;
  esac
done
if [ "$shell" = 1 ] || [ "$login" = 1 ]; then
  fl=(); [ "$login" = 1 ] && fl=(-l)
  if [ $# -gt 0 ]; then cmd=(/bin/bash "${fl[@]}" -c "$*"); else cmd=(/bin/bash "${fl[@]}"); fi
else
  cmd=("$@")
fi
[ "${#cmd[@]}" -gt 0 ] || { echo "uso: sudo [-E] [-i|-s] comando [args...]" >&2; exit 1; }
[ -p "$B/req" ] || { echo "sudo: ponte indisponivel (so existe com o desktop aberto pelo 'start'). Fora dele: start run <comando>" >&2; exit 1; }
af=/tmp/.sudo-args.$$
cleanup() { rm -f "$af" "$st/done.$$" "$st/ack.$$" "$st/int.$$" 2>/dev/null; }
trap cleanup EXIT
cleanup
( umask 077; printf '%s\0' "$PWD" "${TERM:-xterm-256color}" "${cmd[@]}" > "$af" ) || exit 1
trap 'touch "$st/int.$$" 2>/dev/null' INT TERM
# timeout: sem daemon lendo o FIFO, o echo travaria para sempre
timeout 3 bash -c 'echo "$1" > "$2"' _ "$$" "$B/req" || { echo "sudo: a ponte nao esta ativa (use: start run <comando>)" >&2; exit 1; }
n=0
while [ ! -e "$st/done.$$" ]; do
  if [ ! -e "$st/ack.$$" ]; then
    n=$((n + 1))
    if [ "$n" -gt 60 ]; then
      echo "sudo: a ponte nao respondeu (reabra o desktop; ou use: start run <comando>)" >&2
      exit 1
    fi
  fi
  sleep 0.1
done
rc=$(cat "$st/done.$$" 2>/dev/null)
case "$rc" in ''|*[!0-9]*) rc=1 ;; esac
if [ "$rc" = 126 ] || [ "$rc" = 2 ]; then
  echo "sudo: a ponte recusou o pedido (codigo $rc). Ultimas linhas de $B/log:" >&2
  tail -n 5 "$B/log" >&2 2>/dev/null
fi
exit "$rc"
SUDO_EOF
  chmod 755 "$R/usr/local/lib/rootbridge-sudo"   # sem setuid
}

# Tudo dentro do chroot (symlinks resolvidos la, nao no host):
#  - /usr/local/bin/sudo -> cliente da ponte (/usr/local/bin vem primeiro no PATH)
#  - alternatives: /usr/bin/sudo passa a apontar para o cliente (prioridade 100 > sudo-rs 50 > sudo.ws 40)
#  - tira o setuid dos sudo de verdade (sudo-rs/sudo.ws) de forma que sobrevive a upgrades (statoverride),
#    assim ninguem aciona por engano o setuid que o DEFEX mata ("Killed")
install_bridge_sudo() {
  enter root /bin/bash -c '
ln -sf /usr/local/lib/rootbridge-sudo /usr/local/bin/sudo
update-alternatives --install /usr/bin/sudo sudo /usr/local/lib/rootbridge-sudo 100 >/dev/null 2>&1
update-alternatives --set sudo /usr/local/lib/rootbridge-sudo >/dev/null 2>&1
for f in /usr/lib/cargo/bin/sudo /usr/bin/sudo.ws; do
  [ -f "$f" ] || continue
  dpkg-statoverride --list "$f" >/dev/null 2>&1 || dpkg-statoverride --update --add root root 0755 "$f" >/dev/null 2>&1 || chmod u-s "$f"
done
true
' || info "aviso: nao consegui ativar o sudo da ponte (use 'start run <cmd>')"
}

stop_bridge() {
  bp=$(cat "$R/run/bridge.pid" 2>/dev/null)
  case "$bp" in
    ''|*[!0-9]*) ;;
    *) case "$(tr '\0' ' ' 2>/dev/null < "/proc/$bp/cmdline")" in
         *ubuntu-chroot*) kill "$bp" 2>/dev/null ;;
       esac ;;
  esac
  rm -f "$R/run/bridge.pid" 2>/dev/null
  rm -rf "$BR" 2>/dev/null
  return 0
}

start_bridge() { # start_bridge <uid do usuario do desktop>
  stop_bridge
  rm -rf "$BR"
  mkdir -p "$BR/st" || return 1
  chmod 755 "$BR"; chmod 1777 "$BR/st"
  mkfifo "$BR/req" || return 1
  chown "$1" "$BR/req"; chmod 600 "$BR/req"
  : > "$BR/log"; chmod 644 "$BR/log"
  (
    exec 3<>"$BR/req"
    while read -r bpid <&3; do
      case "$bpid" in ''|*[!0-9]*) continue ;; esac
      echo "$(date +%T) pedido do pid $bpid" >> "$BR/log"
      ( enter root /usr/local/lib/rootbridge-run "$bpid" "$1" </dev/null >>"$BR/log" 2>&1 & )
    done
  ) </dev/null >/dev/null 2>&1 &
  echo $! > "$R/run/bridge.pid"
}

# ---- desempenho (so sysfs do kernel: nada de particao; tudo volta no reboot). OPT-IN.
GOVSAVE=$ROOT_DIR/gov.saved

perf_on() {
  : > "$GOVSAVE.tmp"
  for g in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor; do
    [ -w "$g" ] || continue
    grep -qw performance "${g%scaling_governor}scaling_available_governors" 2>/dev/null || continue
    old=$(cat "$g" 2>/dev/null)
    [ -n "$old" ] && [ "$old" != performance ] || continue
    echo "$g $old" >> "$GOVSAVE.tmp"
    echo performance > "$g" 2>/dev/null
  done
  [ -s "$GOVSAVE.tmp" ] && cat "$GOVSAVE.tmp" >> "$GOVSAVE"
  rm -f "$GOVSAVE.tmp"
  info "CPU governor: $(cat /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor 2>/dev/null | sort | uniq -c | tr -s ' ' | tr '\n' ';')"
}

perf_off() {
  [ -f "$GOVSAVE" ] || return 0
  while read -r g old; do
    case "$g" in
      /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_governor) ;;
      *) continue ;;
    esac
    [ -n "$old" ] && { echo "$old" > "$g"; } 2>/dev/null
  done < "$GOVSAVE"
  rm -f "$GOVSAVE"
  return 0
}

cmd_perf() {
  need_root perf
  case "${1:-status}" in
    on)  perf_on ;;
    off) perf_off; info "governors restaurados" ;;
    status)
      for d in /sys/devices/system/cpu/cpufreq/policy[0-9]*; do
        [ -r "$d/scaling_governor" ] || continue
        echo "$(basename "$d"): cpus=$(cat "$d/related_cpus" 2>/dev/null) gov=$(cat "$d/scaling_governor") cur=$(cat "$d/scaling_cur_freq" 2>/dev/null) max=$(cat "$d/scaling_max_freq" 2>/dev/null) [$(cat "$d/scaling_available_governors" 2>/dev/null)]"
      done ;;
    *) die "uso: perf on|off|status" ;;
  esac
}

cmd_desktop() {
  need_root desktop
  guard_path
  [ -x "$R/usr/bin/startxfce4" ] || die "XFCE nao instalado (rode: su -c \"sh $0 desktop-install\")"
  u=$(cat "$ROOT_DIR/user" 2>/dev/null || echo "")
  [ -n "$u" ] && [ "$u" != root ] || die "usuario do chroot nao definido (rode install)"
  do_mount
  write_start_desktop
  # shells de login (ex.: 'start' sem desktop): mesma variavel do Vulkan; respeita ~/.nogpu
  mkdir -p "$R/etc/profile.d"
  rm -f "$R/etc/profile.d/11-vulkan.sh"
  cat > "$R/etc/profile.d/11-vulkan.sh" <<'VK_EOF'
# esconde o llvmpipe (CPU) do Vulkan quando ha GPU KGSL (Turnip/Adreno)
if [ -e /dev/kgsl-3d0 ] && [ ! -f "$HOME/.nogpu" ]; then
  export VK_LOADER_DRIVERS_DISABLE='*lvp*'
fi
VK_EOF
  chmod 644 "$R/etc/profile.d/11-vulkan.sh"
  clean_session

  if [ ! -x "$R/usr/bin/setxkbmap" ]; then
    info "instalando x11-xkb-utils (setxkbmap, para o teclado ABNT2)"
    enter root /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get -y install --no-install-recommends x11-xkb-utils xkb-data' \
      || info "aviso: nao consegui instalar; o teclado fica no layout padrao"
  fi

  if [ ! -d "$R/usr/share/themes/Adwaita-dark" ] && [ ! -e "$ROOT_DIR/theme.tried" ]; then
    info "instalando tema Adwaita-dark (gnome-themes-extra)"
    : > "$ROOT_DIR/theme.tried"
    enter root /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get -y install --no-install-recommends gnome-themes-extra' \
      || info "aviso: nao consegui instalar o tema; o modo escuro do GTK3 ainda vale"
  fi

  audio_client

  # governor performance: DESLIGADO por padrao (opt-in: touch /data/local/ubuntu/perf)
  if [ -e "$ROOT_DIR/perf" ]; then perf_on; fi

  # sudo via ponte (ver write_bridge_files)
  uid=$(enter root /usr/bin/id -u "$u" 2>/dev/null)
  case "$uid" in
    ''|*[!0-9]*) info "aviso: nao descobri o uid de '$u'; sudo via ponte desativado" ;;
    *) write_bridge_files
       install_bridge_sudo
       start_bridge "$uid" || info "aviso: ponte do sudo nao subiu (use 'start run <cmd>')" ;;
  esac

  info "iniciando servidor Termux:X11"
  if ! start_x; then
    # o README do termux-x11 pede SELinux permissivo para chroot; so se for preciso
    if [ "$(getenforce 2>/dev/null)" = Enforcing ]; then
      info "servidor X nao subiu com SELinux Enforcing; tentando 'setenforce 0' (vale ate o reboot)"
      setenforce 0 2>/dev/null || info "aviso: setenforce 0 falhou"
      start_x || { echo "--- $ROOT_DIR/x11.log:"; tail -n 20 "$ROOT_DIR/x11.log"; die "servidor X nao subiu"; }
    else
      echo "--- $ROOT_DIR/x11.log:"; tail -n 20 "$ROOT_DIR/x11.log"
      die "servidor X nao subiu"
    fi
  fi

  am start --user 0 -n com.termux.x11/com.termux.x11.MainActivity >/dev/null 2>&1 \
    || info "aviso: nao consegui abrir o app Termux:X11; abra-o manualmente"

  info "XFCE como '$u' (encerre a sessao no XFCE ou Ctrl+C aqui para sair)"
  trap 'perf_off; stop_bridge; stop_x; exit 130' INT TERM
  enter root /bin/su -l "$u" -c /usr/local/bin/start-desktop
  trap - INT TERM
  info "sessao encerrada; parando servidor X (os mounts continuam; use 'stop' para desmontar)"
  perf_off
  stop_bridge
  stop_x
}

# comandos como ROOT dentro do chroot (apt etc). O sudo de dentro do chroot e morto
# pelo Samsung DEFEX (PED mata processo que tenta virar root via setuid), entao use isto.
cmd_run() {
  need_root run
  guard_path
  [ -e "$R/etc/os-release" ] || die "rootfs nao instalado (rode install)"
  do_mount
  if [ $# -gt 0 ]; then
    enter root "$@"
  else
    enter root /bin/bash -l
  fi
}

cmd_stop() {
  need_root stop
  perf_off
  stop_x
  do_umount
  if busy; then die "ainda ha montagens em $R (veja: grep $R /proc/mounts)"; fi
  info "desmontado."
}

cmd_status() {
  grep -E " $R( |/)" /proc/mounts || echo "nada montado em $R"
  echo "SELinux: $(getenforce 2>/dev/null || echo '?')"
}

cmd_purge() {
  need_root purge
  guard_path
  do_umount
  busy && die "ha montagens ativas em $R; NAO vou apagar (isso poderia atingir /dev real)"
  printf 'Apagar %s inteiro? [digite SIM] ' "$ROOT_DIR"
  read -r ans
  [ "$ans" = SIM ] || die "cancelado"
  rm -rf "${R:?}" "${ROOT_DIR:?}/user" "${ROOT_DIR:?}/instalado"
  info "rootfs removido. (Downloads em $DL foram mantidos.)"
}

# ---------------------------------------------------------------- main
cmd=${1:-help}
[ $# -gt 0 ] && shift
case $cmd in
  fetch)   cmd_fetch "$@" ;;
  check)   cmd_check "$@" ;;
  install) cmd_install "$@" ;;
  start)   cmd_start "$@" ;;
  desktop-install) cmd_desktop_install "$@" ;;
  desktop) cmd_desktop "$@" ;;
  apps)    cmd_apps "$@" ;;
  teclado) cmd_teclado "$@" ;;
  chrome-idioma) cmd_chrome_idioma "$@" ;;
  xfce-config) cmd_xfce_config "$@" ;;
  x11-prefs) cmd_x11_prefs "$@" ;;
  office)  cmd_office "$@" ;;
  run)     cmd_run "$@" ;;
  root)    cmd_run ;;
  stop)    cmd_stop "$@" ;;
  perf)    cmd_perf "$@" ;;
  status)  cmd_status "$@" ;;
  purge)   cmd_purge "$@" ;;
  *) sed -n '2,34p' "$0" ;;
esac
