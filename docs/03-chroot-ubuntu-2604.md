# 03 — Chroot Ubuntu 26.04 (`scripts/ubuntu-chroot.sh`)

Tudo é feito por **um único script POSIX `sh`**, que roda como root (`su -c "sh ~/ubuntu-chroot.sh <comando>"`).
O comando `start` do Termux é só um atalho para ele (ver [04](04-desktop-xfce-termux-x11.md)).

## Comandos

| Comando | Root? | O que faz |
|---|---|---|
| `fetch` | **não** (Termux normal) | Baixa o rootfs `ubuntu-base 26.04 arm64` (confere o SHA256 oficial) e o Mesa KGSL (confere o *digest* do GitHub). Vai para `~/ubuntu-dl/` |
| `check` | sim | uid, kernel, SELinux, busybox, `/data`, `/dev/kgsl-3d0`, se os downloads existem |
| `install [usuario]` | sim | Extrai em `/data/local/ubuntu/rootfs`, configura rede/hostname/locale/fuso, cria o usuário (padrão `tab`), instala base + Mesa e **segura** os pacotes do Mesa |
| `desktop-install` | sim | Instala XFCE e utilitários |
| `desktop` | sim | Sobe Termux:X11 como root e o XFCE como o usuário do chroot (é o que o `start` faz) |
| `start [usuario\|root]` | sim | Shell no chroot |
| `run <cmd>` / `root` | sim | Comando/shell **como root** do chroot |
| `stop` | sim | Mata processos do chroot e desmonta tudo |
| `status` | sim | Mostra os *mounts* e o SELinux |
| `perf on\|off\|status` | sim | *Governor* `performance` da CPU (só sysfs; volta no reboot). Opt-in |
| `purge` | sim | Apaga o rootfs (recusa se houver algo montado; pede "SIM") |

Variáveis úteis: `BIND_SDCARD=0`, `BIND_EXTSD=0`, `SDCARD_SRC=/caminho` (ver [06](06-armazenamento-e-audio.md)); `X11_BIND_TERMUX=1` (raro).

## Instalação passo a passo

```sh
# Termux, sem root
sh ~/ubuntu-chroot.sh fetch

# com root temporário ativo
su -c "sh $HOME/ubuntu-chroot.sh check"
su -c "sh $HOME/ubuntu-chroot.sh install"          # demora; no fim pede a senha do usuário 'tab'
su -c "sh $HOME/ubuntu-chroot.sh desktop-install"  # XFCE
```

Para outro nome de usuário: `install meunome`. O nome fica gravado em `/data/local/ubuntu/user`.
*Padrões brasileiros embutidos* (mude no script se precisar): locales `en_US.UTF-8` e `pt_BR.UTF-8` (padrão do
sistema `pt_BR`; a interface do desktop sobe em inglês), fuso `America/Sao_Paulo`, teclado ABNT2, DNS `1.1.1.1`/`8.8.8.8`.

## Decisões de segurança (por que é assim)

- Tudo em `/data/local/ubuntu` (diretório comum de `/data`); `guard_path` recusa qualquer outro lugar.
- **Nenhum remount** de `/`, `/system`, `/vendor`, `/product` ou `/data`. O único remount é do *bind* do próprio
  rootfs, para liberar `suid` só nele.
- `/dev` do chroot é um **tmpfs mínimo**: `null zero full random urandom tty`, `kgsl-3d0`/`kgsl`/`ion`, `dma_heap`,
  `pts`, `shm`. **Não existe `/dev/block`**: dentro do chroot não dá para `dd`/`mkfs` nas partições.
- `/sys` entra **somente leitura**; `/proc` com `nosuid,nodev,noexec`.
- `purge` se recusa a apagar enquanto houver algo montado (apagar com `/dev` real montado seria perigoso).
- Ao reiniciar, tudo desmonta sozinho; o rootfs continua em `/data`.
- Se o servidor X não subir com o SELinux em *Enforcing*, o `desktop` tenta `setenforce 0` (vale até o reboot), como
  pede o README do Termux:X11 para chroot. É uma redução de segurança temporária; saiba disso.

## O `sudo` não funciona (Samsung DEFEX) — a "ponte"

O DEFEX do Samsung mata processos que tentam virar root por *setuid* dentro do chroot (o `sudo` real dá "Killed").
Solução: com o desktop aberto, um pequeno daemon **fora do chroot** atende pedidos do **usuário do desktop** por um
FIFO e roda o comando como root **dentro do chroot** (não como root do Android). O `sudo` do usuário vira esse cliente
(`/usr/local/lib/rootbridge-sudo`, registrado nas *alternatives*; os `sudo` reais perdem o *setuid*). Sem desktop
aberto, use `start run <comando>`.

## Instalado por padrão

- Pacotes base: `sudo nano locales tzdata ca-certificates curl wget less iproute2 iputils-ping procps psmisc xz-utils zstd`.
- `/etc/apt/apt.conf.d/01android`: `APT::Sandbox::User "root"` (o usuário `_apt` não tem rede no Android).
- `policy-rc.d` que impede serviços de subirem (não há systemd).
- Grupos do Android: `aid_inet` (3003), `aid_net_raw` (3004), `aid_graphics` (1003); o usuário entra neles (e em `sudo video render`).
