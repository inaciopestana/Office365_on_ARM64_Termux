# 04 — Desktop XFCE com Termux:X11

## Uso

```sh
start                 # desktop (sobe PulseAudio, Termux:X11 e XFCE)
WAKE=1 start          # mantém o wake-lock do Termux durante o desktop
start run apt update  # root no chroot
start root            # shell root
start stop            # desmonta tudo
```

Para sair: encerre a sessão no XFCE (logout) ou `Ctrl+C` no Termux. Os *mounts* continuam; `start stop` desmonta.

## O que o `desktop` faz a cada execução

1. Monta o chroot (idempotente), reescreve `/usr/local/bin/start-desktop` (mudanças no script valem sem reinstalar), limpa restos da sessão anterior.
2. Instala `x11-xkb-utils` e `gnome-themes-extra` se faltarem.
3. Liga a ponte do `sudo` ([03](03-chroot-ubuntu-2604.md)).
4. Sobe o servidor Termux:X11 como root e abre o app; abre o XFCE como o usuário do chroot.

## Padrões do `start-desktop`

- Interface em **inglês** (`en_US.UTF-8`), teclado **ABNT2** (`setxkbmap -model abnt2 -layout br`, reaplicado por autostart), tema **Adwaita-dark** (aplicado 1× e depois é seu).
- **Compositor do xfwm4 DESLIGADO** (com Zink/Turnip no Termux:X11 costuma deixar a tela branca; os apps continuam com GPU). Para ligar: `touch ~/.comp`.
- `touch ~/.nogpu` → renderização por software (llvmpipe), sem KGSL.
- GPU: `MESA_LOADER_DRIVER_OVERRIDE=kgsl`, `TU_DEBUG=noconform`; Vulkan com `VK_LOADER_DRIVERS_DISABLE='*lvp*'` (esconde o llvmpipe para o Wine/DXVK usarem o Turnip).
- `perf`: governor `performance` é **opt-in** (`touch /data/local/ubuntu/perf` ou `start perf on`).
- Saída do desktop vai para `~/.desktop.log` **sem** os avisos inofensivos `glXGetMscRateOML` e `XFree86-VidModeExtension`
  (o Chrome/Electron os despejavam sem parar no terminal do Termux).

## Dicas (respondidas durante o desenvolvimento; **sem confirmação de resultado no aparelho**)

- **Janelas centralizadas** (o padrão do xfwm4 põe janelas grandes no canto): 
  `xfconf-query -c xfwm4 -p /general/placement_mode -n -t string -s center` e
  `xfconf-query -c xfwm4 -p /general/placement_ratio -n -t int -s 100`; há um bug conhecido do xfconf que reverte
  no boot (reaplicar por autostart). Apps que definem a própria posição (Chrome) podem ignorar.
- **Volumes de rede no Thunar:** `start run apt-get install -y gvfs gvfs-backends`; conecte com `Ctrl+L` →
  `smb://servidor/pasta` ou `sftp://...`. A lista de rede provavelmente fica vazia sem `avahi`; o `gvfs-fuse` não
  funciona (não há `/dev/fuse` no chroot).
- **Câmera:** na prática não (precisaria do módulo de kernel `v4l2loopback`); use o app/Chrome do próprio Android.
- **Logout:** o ruído `can't open /proc/PID/cmdline` foi corrigido invertendo a ordem do redirecionamento.
