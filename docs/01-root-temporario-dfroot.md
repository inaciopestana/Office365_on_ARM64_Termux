# 01 — Root temporário (tudo começa com o dFroot)

## O que é e o que não é

- É um **root temporário**: um exploit de kernel carrega o **KernelSU** em memória. **Reiniciou, perdeu**; repete-se o procedimento.
- **Não** desbloqueia o bootloader, não grava nada em partição de sistema e, segundo a imprensa especializada (Android Authority, sobre o Root My Galaxy), não dispara o
  e-fuse do Knox. Não verificado para o DFRoot.
- Funciona só em **firmwares/kernels específicos**. Confira o seu em [DISPOSITIVO.md](DISPOSITIVO.md) e nas listas das ferramentas.

## Ferramentas (qualquer uma que termine em KernelSU com `su` funcionando)

| Ferramenta | Falha explorada | Observação |
|---|---|---|
| [DFRoot](https://github.com/diabl0w/DFRoot) | DirtyFrag (CVE-2026-43284) | Carrega um módulo no kernel; o README pede escolher o gerenciador (KernelSU) e tocar em *Run exploit* |
| [Root My Galaxy](https://github.com/BuSung-dev/Root-My-Galaxy) | GhostLock (CVE-2026-43499) | Instalador de KernelSU para firmwares Samsung listados no *payload feed* |

A lista pública [awesome-temporary-root](https://github.com/fynks/awesome-temporary-root/blob/main/docs/devices/samsung.md)
traz o **SM-X710 `X710XXS6EZF1` (kernel 5.15.189)** como *Tested* com o **Root My Galaxy**. As notas do autor deste
repositório registram o uso do **Root My Galaxy** neste tablet, que falha algumas vezes até pegar depois de cada reboot.
> ✏️ *A confirmar pelo autor:* qual APK/versão exata foi usada em cada reboot (DFRoot ou Root My Galaxy) e a versão do KernelSU.

## Procedimento (resumo; siga o README da ferramenta que você escolher)

1. Instale o **app da ferramenta** e o **gerenciador do KernelSU** que ela indicar (use o fork/versão recomendado por ela).
2. Abra o app da ferramenta, escolha o gerenciador (KernelSU) e rode o exploit. Se falhar, **tente de novo** (é probabilístico).
3. Quando o KernelSU abrir com "root ativo", vá em *Superusuário* e **autorize o Termux** (e só ele).
4. No Termux, teste:
   ```sh
   su -c id        # deve mostrar uid=0(root)
   ```
5. A cada **reboot**, repita os passos 2–4. O chroot em `/data/local/ubuntu` continua lá; só os *mounts* somem.

## Segurança

- Dê `su` **somente ao Termux**. Qualquer app autorizado tem controle total do aparelho.
- O `ubuntu-chroot.sh` foi escrito para **não tocar em partições**: tudo vive em `/data/local/ubuntu`, o `/dev` do
  chroot é um tmpfs mínimo **sem `/dev/block`**, o `/sys` entra somente leitura e o `purge` recusa apagar com algo
  montado. Veja [03](03-chroot-ubuntu-2604.md).
- Não instale módulos do KernelSU sem necessidade; o README do DFRoot avisa que módulos podem causar *bootloop* e traz
  opções para desativá-los.
- **Não atualize o firmware** nem deixe o tablet atualizar sozinho.
