# Dispositivo de referência e como coletar o seu

Saída real do `scripts/termux/info-dispositivo.sh` no tablet do autor (23/12/2026, Termux sem root):

```
modelo=SM-X710
build=BP4A.251205.006.X710XXS6EZF1
bootloader=X710XXS6EZF1
pda=X710XXS6EZF1
android=16 sdk=36
oneui=80500
patch=2026-06-05
csc=ZTO
kernel=5.15.189-android13-8-33413632-abX710XXS6EZF1
kernel_build=#1 SMP PREEMPT Thu Jun 18 02:34:07 UTC 2026
arch=aarch64 pagesize=4096
Features : fp asimd evtstrm aes pmull sha1 sha2 crc32 atomics fphp asimdhp cpuid asimdrdm jscvt fcma lrcpc dcpop
           sha3 sm3 sm4 asimddp sha512 asimdfhm dit uscat ilrcpc flagm sb paca pacg dcpodp flagm2 frint i8mm bf16 bti
```

Observações:

- Páginas de **4 KB** (`pagesize=4096`, medido numa segunda coleta, depois de `pkg install getconf`). O `selinux=`
  sai vazio sem root: `getenforce` só responde com root; o `check` do `ubuntu-chroot.sh` (com root) mostra o SELinux.
- **One UI 8.5** = `ro.build.version.oneui=80500`. **Binário 6** = o `6` em `X710XXS6EZF1`.
- A CPU tem `paca pacg` mas **não** `fpac` (relevante para o Wine/ARM64EC, parte 2).
- Uma lista pública de terceiros ([awesome-temporary-root](https://github.com/fynks/awesome-temporary-root/blob/main/docs/devices/samsung.md))
  traz o mesmo firmware `X710XXS6EZF1` com kernel `5.15.189` e o carregador *Root My Galaxy*, marcado como *Tested*.
  O kernel completo acima é o medido no aparelho do autor.

## Como coletar o seu

No **Termux** (não no chroot, que não tem `getprop`):

```sh
sh scripts/termux/info-dispositivo.sh | tee ~/info-dispositivo.txt
```

## Por que isso importa

- O root temporário (docs/01) só funciona em certos **builds/kernels**. Se você atualizar o firmware, pode perdê-lo.
- No histórico do autor, uma atualização acidental para o binário 6 fez sumir a opção *OEM unlock*; por isso o caminho
  é root temporário e **desligar as atualizações automáticas** (*Configurações → Atualização de software →
  Download automático*: desligado).
