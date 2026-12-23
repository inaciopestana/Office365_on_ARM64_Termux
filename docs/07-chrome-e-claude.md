# 07 — Chrome e Claude no chroot

> **Estado: parcialmente em aberto.** Aqui está só o que foi confirmado. Falta registrar **como o Chrome e o
> Claude foram instalados** (pacote/repositório/versão); isso não estava disponível quando este documento foi escrito.

## Chrome — o único comando que funciona bem

```sh
/usr/bin/google-chrome-stable --no-sandbox --test-type %U
```

- `--no-sandbox`: o chroot não oferece o sandbox do Chrome (sem *user namespaces*/suid utilizável aqui).
- `--test-type`: tira o aviso do `--no-sandbox` na barra do navegador.
- **Abra o Chrome somente assim.** Abrir por outra via (navegador padrão do XFCE → `exo-open`, `xdg-open`, `Gio`)
  usa um ambiente diferente e **quebra as chaves guardadas no chaveiro** (ver [08](08-keyring.md)).
- Para scripts e programas que precisam abrir uma URL fora do terminal do desktop, use o utilitário
  [`scripts/chroot/chrome-certo`](../scripts/chroot/chrome-certo): ele copia o ambiente do painel/sessão XFCE
  (`DISPLAY`, `DBUS_SESSION_BUS_ADDRESS`…) e abre o Chrome com o comando exato acima.
  ```sh
  install -D -m 755 scripts/chroot/chrome-certo ~/.local/bin/chrome-certo
  chrome-certo https://exemplo.com
  ```
  Ele só aceita endereços e caminhos de arquivo (nada que comece com `-` vira opção do Chrome).

### Mensagens no terminal do Termux

Chrome e Electron despejavam `glXGetMscRateOML` e `XFree86-VidModeExtension` repetidamente no terminal do Termux
(e o autor suspeitou de gasto de bateria). O `start-desktop` agora redireciona a saída do desktop para
`~/.desktop.log` filtrando essas duas mensagens ([04](04-desktop-xfce-termux-x11.md)). Se algo não abrir, olhe esse log.

### Em aberto (Chrome)

- [ ] Como o Chrome foi instalado no chroot (arm64): fonte, versão, comandos.
- [ ] Se há um `.desktop`/atalho personalizado no menu com o comando acima (`%U`).

## Claude no chroot

- [ ] Em aberto: **o que foi instalado** (app Electron/AppImage/.deb ou Claude Code no terminal), versão e
  parâmetros de execução necessários (por exemplo `--no-sandbox`, variáveis de GPU).
- O que se sabe: ao usar o Chrome **ou o Claude** (Electron) no chroot surgiam as mensagens de EGL/Xlib acima — o mesmo filtro cobre os dois.

*Preencher em outra sessão: comandos de instalação, atalhos, e testes de login.*
