#!/data/data/com.termux/files/usr/bin/sh
# From a freshly installed Termux to Ubuntu 26.04 with XFCE, Word, Excel and PowerPoint, in one command (root active and
# Termux authorized in its manager, such as KernelSU: docs/01):
#
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/inaciopestana/Office365_on_ARM64_Termux/main/setup.sh)"
#
# It asks everything at the beginning, updates Termux, downloads this repository to ~/Office365_on_ARM64_Termux and runs
# scripts/termux/install-all.sh, which installs all the rest and opens the desktop. If something fails, run the same command again:
# finished stages are skipped and the answers are remembered (ASK=1 before the command asks them again).
set -u
REPO_NAME=Office365_on_ARM64_Termux
REPO_URL=https://github.com/inaciopestana/$REPO_NAME
ANSWERS=$HOME/.office365-setup
GPU=; GPU_MODEL=

quit() { echo; echo "STOPPED: $*"; exit 1; }
as_root() { su -c "$1"; }

check_place() {
  case "${PREFIX:-}" in */com.termux/*) ;; *) quit "run this inside Termux (without su)" ;; esac
  case $(uname -m) in aarch64|arm64) ;; *) quit "this needs a 64-bit ARM device and the 64-bit Termux (the file that ends in arm64-v8a.apk); here it is $(uname -m)" ;; esac
  [ "$(id -u)" != 0 ] || quit "run it WITHOUT root; the script calls su when it needs to"
  [ "$(as_root 'id -u' 2>/dev/null)" = 0 ] || quit "no root. Activate root and authorize Termux in its manager (KernelSU, for example) first: $REPO_URL/blob/main/docs/01-temporary-root-dfroot.md"
}
ubuntu_ready() { [ "$(as_root "[ -e /data/local/ubuntu/installed ] || [ -e /data/local/ubuntu/rootfs/usr/bin/startxfce4 ] && echo yes")" = yes ]; }

# Which driver draws: the same rule of ubuntu-chroot.sh, which is not here yet the first time. Asked only once.
graphics() { # "adreno" or "software", and the model of the GPU if it is an Adreno, in $GPU and $GPU_MODEL
  [ -z "$GPU" ] || return 0
  GPU_MODEL=$(as_root '[ ! -e /dev/kgsl-3d0 ] || { m=$(head -n1 /sys/class/kgsl/kgsl-3d0/gpu_model); echo "${m:-Adreno}"; }' 2>/dev/null)
  case ${GRAPHICS:-} in
    adreno|software) GPU=$GRAPHICS ;;
    '') case $GPU_MODEL in
          '') GPU=software ;;
          *) case $(echo "$GPU_MODEL" | sed 's/^[^0-9]*//; s/[^0-9].*//') in [1-5][0-9][0-9]) GPU=software ;; *) GPU=adreno ;; esac ;;
        esac ;;
    *) quit "invalid GRAPHICS: $GRAPHICS (adreno or software)" ;;
  esac
}
graphics_message() {
  if [ "$GPU" = adreno ]; then echo "Graphics: ${GPU_MODEL:-Adreno}. The GPU draws, with the driver of this repository."
  elif [ -n "${GRAPHICS:-}" ]; then echo "Graphics: the processor draws everything, as you asked with GRAPHICS=software."
  else echo "Graphics: ${GPU_MODEL:-no Adreno GPU here}. The driver of this repository is only for Adreno 6xx, 7xx and 8xx, so the processor"
    echo "          draws everything. It works, but slower."; fi
}
page_size() { sed -n 's/^KernelPageSize: *\([0-9]*\) kB.*/\1/p' /proc/self/smaps 2>/dev/null | head -n1; }   # in KB

# the same rules of ubuntu-chroot.sh, which checks the name again
valid_user() { # valid_user <name>: a new, ordinary Linux user name
  case $1 in
    ''|[!a-z_]*|*[!a-z0-9_-]*) return 1 ;;
    root|daemon|bin|sys|sync|games|man|lp|mail|news|uucp|proxy|www-data|backup|list|irc|nobody|_apt|ubuntu|messagebus|polkitd|systemd*|sudo|video|audio|render|users|staff|input|plugdev|tty|disk|shadow|utmp|crontab|nogroup|aid_*) return 1 ;;
  esac
  [ "${#1}" -le 32 ]
}

ask_user() { # name and password of the Ubuntu user
  U=${UBUNTU_USER:-}
  until valid_user "$U"; do
    [ -z "$U" ] || echo "'$U' cannot be used: lowercase letters, digits, _ or -, starting with a letter, and not a system name."
    printf 'Choose your user name for Ubuntu (lowercase, e.g. maria): '
    read -r U || quit "no user name; you can also set UBUNTU_USER=maria before the command"
  done
  UBUNTU_USER=$U
  [ -t 0 ] && [ -z "${UBUNTU_PASS:-}" ] || return 0      # without a terminal, Ubuntu's own question about the password remains
  trap 'stty echo' EXIT; trap 'stty echo; exit 130' INT TERM
  stty -echo
  while :; do
    printf "Choose a password for %s in Ubuntu (it does not appear while you type): " "$U"; IFS= read -r p1 || p1=; echo
    printf "Type it again: "; IFS= read -r p2 || p2=; echo
    [ -n "$p1" ] || { echo "The password cannot be empty."; continue; }
    [ "$p1" = "$p2" ] && break
    echo "They are different. Try again."
  done
  stty echo; trap - EXIT INT TERM
  UBUNTU_PASS=$p1; p1=; p2=
}

defaults() {
  : "${OFFICE_APPS:=word,excel,powerpoint}" "${OFFICE_LANG:=pt-BR}" "${KB:=br}" "${LOOK:=author}" "${XFCE_DPI:=144}" "${APPS:=all}"
  if [ -z "${X11_CHOICE:-}" ]; then
    X11_CHOICE=nopinch
    [ -z "$(as_root 'pm path com.termux.x11' 2>/dev/null)" ] || X11_CHOICE=skip
  fi
}
check_answers() { # refuses anything unexpected before it goes into a command
  case $OFFICE_APPS in none|*[!a-z,]*) [ "$OFFICE_APPS" = none ] || quit "invalid OFFICE_APPS: $OFFICE_APPS" ;; esac
  case $OFFICE_LANG in [a-z][a-z]-[A-Z][A-Z]|[a-z][a-z][a-z]-[A-Z][A-Z]) ;; *) quit "invalid OFFICE_LANG: $OFFICE_LANG (e.g. pt-BR, en-US)" ;; esac
  case $KB in ''|*[!A-Za-z0-9\ _-]*) quit "invalid KB: $KB" ;; esac
  case $XFCE_DPI in 96|120|144|168|192) ;; *) quit "invalid XFCE_DPI: $XFCE_DPI" ;; esac
  case $LOOK in author|plain) ;; *) quit "invalid LOOK: $LOOK (author or plain)" ;; esac
  case $APPS in ''|*[!a-z0-9,]*) quit "invalid APPS: $APPS" ;; esac
  case $X11_CHOICE in normal|nopinch|nopinch-plain|skip) ;; *) quit "invalid X11_CHOICE: $X11_CHOICE" ;; esac
  # FEX, which runs the x86 part of Office, only works with 4 KB
  case $OFFICE_APPS:$(page_size) in none:*|*:4|*:) ;; *) quit "the kernel of this device uses memory pages of $(page_size) KB, and Office only runs here with 4 KB. For the desktop without Office, put OFFICE_APPS=none before the command" ;; esac
}
pick() { # pick <default> <name...>: reads numbers separated by commas and leaves the names in $PICKED (0 = none)
  pk_d=$1; shift
  while :; do
    read -r pk_r || pk_r=
    [ -n "$pk_r" ] || { PICKED=$pk_d; return; }
    [ "$pk_r" != 0 ] || { PICKED=none; return; }
    PICKED=; pk_ok=1
    for pk_n in $(echo "$pk_r" | tr ',' ' '); do
      case $pk_n in *[!0-9]*) pk_ok=0; break ;; esac
      { [ "$pk_n" -ge 1 ] && [ "$pk_n" -le $# ]; } || { pk_ok=0; break; }
      pk_i=0; for pk_x in "$@"; do pk_i=$((pk_i + 1)); [ "$pk_i" != "$pk_n" ] || PICKED=$PICKED${PICKED:+,}$pk_x; done
    done
    [ "$pk_ok" = 1 ] && [ -n "$PICKED" ] && return
    printf 'Numbers from 1 to %s, please: ' $#
  done
}
PROGRAMS="glmark2 screenshooter mousepad taskmanager thunar docklike fileroller papirus chrome claude xclip zapfast audacious 7zip pdfcraft r rstudio inkscape scrcpy"
split_apps() { # APPS -> $LIST (the other programs) and $OD (the OneDrive folder, which has a question of its own)
  OD=no; LIST=
  case $APPS in all) OD=yes; LIST=all; return ;; none) LIST=none; return ;; esac
  for a in $(echo "$APPS" | tr ',' ' '); do
    if [ "$a" = onedrive ]; then OD=yes; else LIST=$LIST${LIST:+,}$a; fi
  done
  [ "$LIST" != "$(echo "$PROGRAMS" | tr ' ' ',')" ] || LIST=all
  LIST=${LIST:-none}
}
join_apps() { # $LIST and $OD -> APPS
  case $LIST:$OD in
    all:yes) APPS=all ;;
    all:no) APPS=$(echo "$PROGRAMS" | tr ' ' ',') ;;
    none:yes) APPS=onedrive ;;
    *:yes) APPS=$LIST,onedrive ;;
    *) APPS=$LIST ;;
  esac
}
options() { # the list of what will be installed; Enter accepts everything
  split_apps
  echo
  graphics_message
  while :; do
    case $X11_CHOICE in nopinch*) x="author's build (second monitor, touchpad pinch does not zoom), already configured" ;; normal) x="official build" ;; *) x="keep the one already installed" ;; esac
    case $LOOK in author) l="author's: dock, clock, dark theme, wallpaper" ;; *) l="plain XFCE" ;; esac
    echo
    echo "This is what will be installed. Type a number to change it, or just press Enter to go on:"
    echo "  1) Office apps ............. $(echo "$OFFICE_APPS" | sed 's/,/, /g')"
    echo "  2) Language of Office ...... $OFFICE_LANG (Chrome gets the same)"
    echo "  3) Keyboard ................ $KB"
    echo "  4) Look of the desktop ..... $l, scale $((XFCE_DPI * 100 / 96))%"
    echo "  5) Other programs .......... $(echo "$LIST" | sed 's/,/, /g')"
    echo "  6) Termux:X11 (the screen) . $x"
    case $OD in yes) echo "  7) OneDrive in Thunar ...... yes: a folder with your files, downloaded only when you open them" ;; *) echo "  7) OneDrive in Thunar ...... no" ;; esac
    printf 'Change [Enter = go on]: '
    read -r o || o=
    case $o in
      '') break ;;
      1) echo "  1 Word   2 Excel   3 PowerPoint   4 Outlook   5 OneNote   6 Access   7 Publisher      (4 to 7 were never tested here; 0 = no Office)"
         printf 'Numbers separated by commas [1,2,3]: '; pick word,excel,powerpoint word excel powerpoint outlook onenote access publisher; OFFICE_APPS=$PICKED ;;
      2) printf 'Language code (pt-BR, en-US, es-ES, fr-FR, de-DE, it-IT...) [pt-BR]: '; read -r r || r=; r=${r:-pt-BR}
         case $r in [a-z][a-z]-[A-Z][A-Z]|[a-z][a-z][a-z]-[A-Z][A-Z]) OFFICE_LANG=$r ;; *) echo "Not a language code: $r" ;; esac ;;
      3) echo "  1 br (Brazilian ABNT2)   2 us   3 us-intl   4 pt   5 es   6 de   7 fr   8 it   9 gb"
         printf 'Number [1]: '; pick br br us us-intl pt es de fr it gb; case $PICKED in none|*,*) echo "Choose only one." ;; *) KB=$PICKED ;; esac ;;
      4) echo "  1 author's (dock, clock, dark theme, wallpaper)   2 plain XFCE"
         printf 'Number [1]: '; pick author author plain; case $PICKED in author|plain) LOOK=$PICKED ;; esac
         if [ "$LOOK" = author ]; then echo "  Scale:  1 100%   2 125%   3 150%   4 175%   5 200%"; printf 'Number [3]: '; pick 144 96 120 144 168 192
           case $PICKED in none|*,*) ;; *) XFCE_DPI=$PICKED ;; esac; fi ;;
      5) echo "  1 glmark2   2 screenshooter   3 mousepad   4 taskmanager   5 thunar   6 docklike   7 fileroller   8 papirus   9 chrome   10 claude   11 xclip   12 zapfast   13 audacious   14 7zip   15 pdfcraft   16 r   17 rstudio   18 inkscape   19 scrcpy"
         echo "  (0 = none. Chrome is always installed with Office: the sign-in needs it)"
         printf 'Numbers separated by commas [all]: '; pick all $PROGRAMS; LIST=$PICKED; join_apps ;;   # one word for each program
      6) echo "  1 author's build: an external display is a second monitor, a pinch on the touchpad does not zoom; comes configured (recommended)"
         echo "  2 official build   3 keep the one already installed"
         printf 'Number [1]: '; pick nopinch nopinch normal skip; case $PICKED in none|*,*) ;; *) X11_CHOICE=$PICKED ;; esac ;;
      7) echo "  1 yes: installs rclone and puts OneDrive in Thunar's bookmarks; you sign in when you open it for the first time   2 no"
         printf 'Number [1]: '; pick yes yes no; case $PICKED in yes) OD=yes ;; *) OD=no ;; esac; join_apps ;;
      *) echo "Type a number from 1 to 7, or only Enter." ;;
    esac
  done
}
terms_needed() { # not if this Ubuntu already has Office, or the answer
  [ "$OFFICE_APPS" != none ] || return 1
  [ "$(as_root 'cd /data/local/ubuntu/rootfs/home 2>/dev/null && for h in *; do
    if [ -e "$h/.config/office365/terms-accepted" ] || [ -d "$h/.wine-office365/drive_c/Program Files/Microsoft Office/root/Office16" ] ||
       grep -qs "\"terms\"" "$h/.config/office365/config.json"; then echo yes; break; fi; done' 2>/dev/null)" != yes ]
}
ask_terms() { # only a person can accept them, here: the answer is for this installation, never read from outside nor kept with the others
  OFFICE_TERMS=
  { [ -t 0 ] && terms_needed; } || return 0      # without an answer, the desktop asks before installing Office
  t_u=https://www.microsoft.com/useterms
  echo
  echo "Office belongs to Microsoft and needs your own Microsoft 365 subscription. Microsoft's installer will run without a window,"
  echo "so its terms are asked now: $t_u"
  while :; do
    printf "Have you read and do you accept Microsoft's terms for Office? [y = yes, n = no, o = open them in the browser]: "
    read -r t_r || t_r=n
    case $t_r in
      y|Y|yes|Yes|YES) OFFICE_TERMS=$(date +%Y-%m-%d); return 0 ;;
      n|N|no|No|NO) echo "All right. The rest is installed, and the desktop asks again before installing Office."; return 0 ;;
      o|O) termux-open-url "$t_u" 2>/dev/null || echo "The browser did not open. The address is $t_u" ;;
      *) echo "Type y, n or o." ;;
    esac
  done
}
save_answers() { # never the password, nor the acceptance of the terms
  ( umask 077; for v in UBUNTU_USER OFFICE_APPS OFFICE_LANG KB LOOK XFCE_DPI APPS X11_CHOICE; do eval "printf ': \"\${%s:=%s}\"\n' \"$v\" \"\$$v\""; done > "$ANSWERS" )
}
ask_all() { # everything that needs a person before the installation starts
  known=0
  if [ -f "$ANSWERS" ]; then
    . "$ANSWERS"
    [ "${ASK:-0}" = 1 ] || { known=1; echo "Using the answers of the last time (to change them: ASK=1 before the command)."; }
  fi
  defaults
  was_kb=$KB; was_look=$LOOK$XFCE_DPI
  graphics
  ubuntu_ready || ask_user
  [ "$known" = 1 ] || [ ! -t 0 ] || options
  check_answers
  save_answers
  ask_terms
  [ "$KB" = "$was_kb" ] || export KB_CHANGED=1
  [ "$LOOK$XFCE_DPI" = "$was_look" ] || export LOOK_CHANGED=1
  export UBUNTU_USER="${UBUNTU_USER:-}" OFFICE_APPS OFFICE_LANG KB LOOK XFCE_DPI APPS X11_CHOICE OFFICE_TERMS ANSWERED=1
}

get_repo() {
  command -v pkg >/dev/null || quit "pkg not found: is this Termux?"
  if ! command -v git >/dev/null || [ ! -d "$HOME/$REPO_NAME/.git" ]; then
    echo; echo "######## Updating Termux (about 1 minute)"
    # Termux's main mirror: pkg would draw one at random, and some refuse the connection. Everything is updated before installing git:
    # a new package on top of old libraries does not open ("CANNOT LINK EXECUTABLE")
    [ ! -f "$PREFIX/etc/termux/mirrors/default" ] || ln -sfn "$PREFIX/etc/termux/mirrors/default" "$PREFIX/etc/termux/chosen_mirrors"
    pkg --check-mirror upgrade -y -o Dpkg::Options::=--force-confold && pkg install -y git || quit "Termux's packages could not be updated. Check the internet and run the same command again"
  fi
  cd "$HOME" || quit "no access to $HOME"
  if [ -d "$REPO_NAME/.git" ]; then
    echo; echo "######## Updating the scripts"
    git -C "$REPO_NAME" pull --ff-only || echo "The scripts could not be updated; using the ones that are already here."
  else
    echo; echo "######## Downloading the scripts (about 20 MB)"
    git clone --depth 1 "$REPO_URL" || quit "the repository could not be downloaded. Run the same command again"
  fi
}

main() {
  check_place
  ask_all
  get_repo
  export UBUNTU_PASS="${UBUNTU_PASS:-}"      # only now: no other program receives it
  exec sh "$HOME/$REPO_NAME/scripts/termux/install-all.sh"
}
[ -n "${SETUP_LIB:-}" ] || main
