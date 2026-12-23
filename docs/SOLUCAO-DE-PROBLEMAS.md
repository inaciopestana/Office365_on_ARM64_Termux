# Solução de problemas

| Sintoma | Causa / o que fazer |
|---|---|
| `su: not found` / `su -c id` não mostra uid 0 | Sem root: refaça o [passo 0](01-root-temporario-dfroot.md) (some a cada reboot) e autorize o Termux no KernelSU |
| `ERRO: precisa ser root` | Rode via `su -c "sh ~/ubuntu-chroot.sh …"` ou use o `start` |
| `ln: cannot create symbolic link … dev/fd/fd` | Era da 2ª execução; corrigido com `ln -sfn` no script atual |
| `sudo` dá "Killed" | Samsung DEFEX mata *setuid*. Use o `sudo` da ponte (desktop aberto) ou `start run <cmd>` |
| `sudo: a ponte nao esta ativa` | A ponte só existe com o desktop aberto pelo `start`. Fora dele: `start run <cmd>` |
| Servidor X não sobe | Veja `/data/local/ubuntu/x11.log`; o script tenta `setenforce 0` se o SELinux estiver *Enforcing* |
| Tela branca no desktop | Compositor do xfwm4 (fica desligado por padrão; não crie `~/.comp`) |
| 2ª abertura do desktop com tela vazia | O script limpa `~/.ICEauthority` e `~/.cache/sessions`; rode `start` de novo |
| `Owner of /tmp/.ICE-unix should be set to root` | Tratado no `do_mount` (dono root + sticky). Apareceu em logs antigos |
| `can't open /proc/PID/cmdline` ao sair do XFCE | Inofensivo; corrigido (ordem `2>/dev/null < arquivo`) |
| `MESA-LOADER: failed to retrieve device information`, `AT-SPI`, `ConsoleKit`, `No GPG agent`, `pm-is-supported`, `Glycin running without sandbox` | Avisos que apareceram em todos os inícios de desktop do autor, com o desktop funcionando normalmente |
| Terminal do Termux enche de `glXGetMscRateOML`/`XFree86-VidModeExtension` | Filtrado pelo `start-desktop` (log em `~/.desktop.log`) |
| `apt upgrade` quebrou a GPU | O Mesa KGSL está em *hold*; se foi liberado, reinstale o tarball ([05](05-gpu-mesa-kgsl.md)) |
| Cartão SD não aparece em `/mnt/ext` | Só entra o que o Android já montou antes do `start`; `start stop` e `start` de novo |
| Perdi tudo depois do reboot | O root e os *mounts* somem; o rootfs fica em `/data/local/ubuntu`. Refaça o root e rode `start` |
| Quero recomeçar do zero | `su -c "sh ~/ubuntu-chroot.sh purge"` (recusa se houver *mounts*; digite SIM) e refaça `install` |
