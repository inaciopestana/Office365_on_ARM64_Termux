# Office 365 no ARM64 via Termux — Galaxy Tab S9 (SM-X710)

Este repositório registra, passo a passo e com scripts, como rodar um **Ubuntu 26.04 arm64 em chroot** no
**Galaxy Tab S9 Wi-Fi (SM-X710)** com desktop XFCE (Termux:X11) e **GPU Adreno acelerada** (Mesa Turnip/KGSL),
sem desbloquear o bootloader. O objetivo final é rodar o **Microsoft 365 (Word/Excel/PowerPoint)** dentro dele
com Wine/Soda (ARM64EC + FEX).

| Parte | Conteúdo | Estado |
|---|---|---|
| **1** | Root temporário → Termux → chroot Ubuntu 26.04 → XFCE → GPU → Chrome/Claude | documentada aqui (veja *Estado de verificação*) |
| **2** | Soda (Wine) modificado + Office 365 | **em preparação** (será acrescentada em outra sessão; ver [docs/09](docs/09-soda-office.md)) |

> **Aviso.** Isto usa uma falha de kernel (root *temporário*) e `chroot` com acesso a `/dev/kgsl-3d0`. Nada aqui
> mexe em partições do sistema, mas **você assume o risco** pelo seu aparelho. O root some a cada reinicialização.
> Os scripts foram escritos para este tablet e firmware; em outro aparelho, confira tudo antes de rodar.

---

## Passo 0 — tudo começa com o dFroot (root temporário)

Sem root não há `chroot` nem acesso à GPU. O tablet tem o **bootloader travado** (a opção *OEM unlock* não está
disponível), então o caminho é um **root temporário** por exploit de kernel instalando o KernelSU em memória:
**DFRoot** (família DirtyFrag) ou, para este firmware, o **Root My Galaxy** — veja
[docs/01-root-temporario-dfroot.md](docs/01-root-temporario-dfroot.md). O root vale **até o próximo reboot**;
depois é só repetir o procedimento.

## Dispositivo de referência (medido no tablet do autor)

| Item | Valor |
|---|---|
| Modelo | Galaxy Tab S9 Wi-Fi, `SM-X710` (Snapdragon 8 Gen 2, Adreno 740) |
| Build (`ro.build.display.id`) | `BP4A.251205.006.X710XXS6EZF1` |
| Firmware / bootloader | `X710XXS6EZF1` (o `S6` é o **binário 6** do bootloader) |
| Android / One UI | Android 16 (SDK 36), One UI 8.5 |
| Patch de segurança | 2026-06-05 |
| CSC | `ZTO` |
| **Kernel** | `5.15.189-android13-8-33413632-abX710XXS6EZF1` — `#1 SMP PREEMPT Thu Jun 18 02:34:07 UTC 2026` |
| Arquitetura | `aarch64`, páginas de **4 KB**, com `paca pacg` (sem `fpac`) e `i8mm`, `bf16`, `bti` |

Mais detalhes e como coletar o seu: [docs/DISPOSITIVO.md](docs/DISPOSITIVO.md).
**Não atualize o firmware** (desligue as atualizações automáticas): o root temporário depende do build exato.

## Início rápido

```sh
# --- Termux (sem root) ---
pkg update -y && pkg install -y git
git clone https://github.com/inaciopestana/Office365_on_ARM64_Termux
cd Office365_on_ARM64_Termux
sh scripts/termux/bootstrap-termux.sh        # curl, tar, busybox, pulseaudio
sh scripts/termux/instalar.sh                # instala ~/ubuntu-chroot.sh, start e chroot-audio
sh scripts/termux/info-dispositivo.sh        # confira build/kernel
sh ~/ubuntu-chroot.sh fetch                  # baixa rootfs Ubuntu 26.04 e Mesa KGSL (confere sha256)

# --- com o root temporário ativo e o Termux autorizado no KernelSU ---
su -c "sh $HOME/ubuntu-chroot.sh check"
su -c "sh $HOME/ubuntu-chroot.sh install"            # extrai, instala base + Mesa; pede a senha do usuário 'tab'
su -c "sh $HOME/ubuntu-chroot.sh desktop-install"    # XFCE (demora)

# --- uso diário ---
start                # abre o desktop XFCE no Termux:X11
start run apt update # comando como root no chroot
start stop           # desmonta tudo (faça antes de tirar o cartão SD)
```

Detalhes: [03 – chroot](docs/03-chroot-ubuntu-2604.md) · [04 – desktop](docs/04-desktop-xfce-termux-x11.md) ·
[05 – GPU/Mesa](docs/05-gpu-mesa-kgsl.md).

## Mapa do repositório

| Caminho | O que é |
|---|---|
| `docs/01-root-temporario-dfroot.md` | Passo 0: root temporário |
| `docs/02-apps-e-termux.md` | Termux, Termux:X11, KernelSU e como preparar |
| `docs/03-chroot-ubuntu-2604.md` | Como o chroot é montado, com as decisões de segurança |
| `docs/04-desktop-xfce-termux-x11.md` | XFCE, teclado, tema, sudo "ponte", ajustes |
| `docs/05-gpu-mesa-kgsl.md` | Mesa/Turnip sobre KGSL (versão, como verificar, como atualizar) |
| `docs/06-armazenamento-e-audio.md` | Armazenamento interno/SD no chroot e PulseAudio |
| `docs/07-chrome-e-claude.md` | Chrome (comando exato) e Claude no chroot — **parcialmente em aberto** |
| `docs/08-keyring.md` | Chaveiro (gnome-keyring) — **parcialmente em aberto** |
| `docs/09-soda-office.md` | Soda + Office 365 — **a documentar em outra sessão** |
| `docs/SOLUCAO-DE-PROBLEMAS.md` | Mensagens comuns e o que fazer |
| `scripts/ubuntu-chroot.sh` | Gerenciador do chroot (roda como root via `su`) |
| `scripts/termux/` | `start`, `chroot-audio`, instaladores, `bootstrap-termux.sh`, `info-dispositivo.sh` |
| `scripts/chroot/` | Utilitários para rodar **dentro** do chroot (`chrome-certo`, `info-gpu.sh`) |

## Estado de verificação

- **Medido no aparelho do autor:** a tabela do dispositivo acima; o chroot, o desktop XFCE com GPU, o sudo "ponte"
  e o armazenamento/áudio foram usados no dia a dia pelo autor ao longo do desenvolvimento.
- **Verificado só por simulação** (nesta documentação): sintaxe de todos os scripts (`sh -n`/`bash -n`), o
  instalador sem root e o comando `start` com `su` simulado. As versões finais dos *patches* (armazenamento,
  filtro de avisos, correção do logout) foram testadas com *mocks*; **não foram refeitas num tablet limpo**.
- **Não testado:** instalação do zero por outra pessoa, outros modelos/firmwares, microfone (`module-sles-source`).
- **Em aberto:** itens marcados nos docs 07, 08 e 09.

## Fontes e créditos

- Mesa com KGSL para containers: [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container).
- Termux:X11: [termux/termux-x11](https://github.com/termux/termux-x11).
- Root temporário: [DFRoot](https://github.com/diabl0w/DFRoot), [Root My Galaxy](https://github.com/BuSung-dev/Root-My-Galaxy),
  lista [awesome-temporary-root](https://github.com/fynks/awesome-temporary-root).
- Wine/Soda: [bottlesdevs/wine](https://github.com/bottlesdevs/wine) (parte 2).

Licença: ainda não definida pelo autor.
