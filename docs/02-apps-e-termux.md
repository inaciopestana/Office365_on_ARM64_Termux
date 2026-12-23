# 02 — Apps e preparo do Termux

## Apps necessários

| App | Para quê | Onde baixar |
|---|---|---|
| **Termux** | shell; roda o `start` e o `su` | GitHub/F-Droid do projeto Termux (**não** a versão da Play Store, que é antiga) |
| **Termux:X11** (APK, pacote `com.termux.x11`) | tela do desktop XFCE | [termux/termux-x11](https://github.com/termux/termux-x11) (releases) |
| **Gerenciador do KernelSU** | autorizar o `su` do Termux | o que a ferramenta do [passo 0](01-root-temporario-dfroot.md) indicar |
| *(opcional)* Termux:API | só para tentar o microfone ([06](06-armazenamento-e-audio.md)) | mesma origem do Termux |

O servidor X usado é o **do próprio APK** do Termux:X11: o `ubuntu-chroot.sh` o inicia como root via
`app_process` com `TMPDIR` apontando para o `/tmp` do chroot. **Não** é preciso o pacote `termux-x11` do Termux.

## Pacotes do Termux

```sh
sh scripts/termux/bootstrap-termux.sh     # = pkg install curl tar busybox pulseaudio
```

- `curl` e `tar`: baixar e extrair o rootfs e o Mesa.
- `busybox`: o script usa `busybox mount/chroot`; sem ele cai em `/system/bin/toybox` (**não testado**).
- `pulseaudio`: som do chroot.

## Instalar os scripts

```sh
sh scripts/termux/instalar.sh          # sem root, a partir do repositório clonado no Termux
```

Instala `~/ubuntu-chroot.sh`, `$PREFIX/bin/start` e `$PREFIX/bin/chroot-audio` (com `.bak` dos antigos).
Alternativa por `adb push` (usa root para copiar de `/sdcard/Download`): `scripts/termux/instalar-via-adb.sh`.

## Conferir

```sh
sh scripts/termux/info-dispositivo.sh
su -c "sh $HOME/ubuntu-chroot.sh check"     # uid, kernel, SELinux, /data, /dev/kgsl-3d0, downloads
```

O `check` precisa mostrar `uid: 0` e um `/dev/kgsl-3d0`. Pelo menos **3 GB livres** em `/data` são exigidos pelo `install`.
