# 06 — Armazenamento compartilhado e áudio

## Armazenamento do Android dentro do chroot

A cada `start`/`desktop` (função `bind_storage` do `ubuntu-chroot.sh`):

- **Interno:** procura a primeira origem que realmente liste arquivos entre `$SDCARD_SRC`, `/storage/emulated/0`,
  `/mnt/pass_through/0/emulated/0` e `/data/media/0` (depende do *namespace* de montagem do `su`) e faz *bind* em
  `/mnt/sdcard` (com `nosuid,nodev` só nesse *bind*).
- **Cartão SD / USB (se presente):** volumes removíveis que o Android **já montou** (`/storage/<UUID>` ou
  `/mnt/media_rw/<UUID>`) entram em `/mnt/ext/<UUID>`.
- Dentro do chroot são criados os grupos `aid_media_rw` (1023) e `aid_sdcard_rw` (1015), o usuário entra neles e
  surgem os atalhos `~/sdcard` e `~/ext`.
- Desligar: `BIND_SDCARD=0` / `BIND_EXTSD=0` (`su -c "BIND_EXTSD=0 sh ~/ubuntu-chroot.sh desktop"`).

Ressalvas: o armazenamento é `noexec`; exFAT não tem permissões nem *symlinks*; cartão inserido **depois** exige
`start` de novo; rode `start stop` **antes de ejetar** o cartão.
*(Testado com simulações; no aparelho do autor foi pedido e entregue, sem registro de teste detalhado.)*

## Áudio (PulseAudio do Termux)

O `chroot-audio` (chamado pelo `start`, exceto em `stop|status|perf`) sobe, se ainda não estiver rodando:

```sh
pulseaudio --start --exit-idle-time=-1 \
  --load="module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1" \
  --load="module-sles-sink"
```

No chroot, o cliente deve apontar para `127.0.0.1`: em `/etc/pulse/client.conf` (ou `~/.config/pulse/client.conf`)
use `default-server = 127.0.0.1` e instale `pulseaudio-utils`/`libpulse0` conforme precisar.
> ✏️ *A confirmar:* os pacotes exatos instalados no chroot para o cliente de áudio (não ficaram registrados nesta sessão).

**Microfone (não testado):** exigiria `module-sles-source` no `chroot-audio`, o app **Termux:API** e a permissão de microfone.
