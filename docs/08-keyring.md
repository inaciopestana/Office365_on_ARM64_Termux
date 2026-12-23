# 08 — Chaveiro (gnome-keyring / Secret Service)

> **Estado: parcialmente em aberto.** Registrados os fatos conhecidos sobre o comportamento do chaveiro. **Falta
> documentar a instalação e o desbloqueio do chaveiro no chroot** (pacotes, como o `gnome-keyring-daemon` sobe na
> sessão, se há senha) — isso não estava nos registros disponíveis.

## O que se sabe

- O chaveiro é usado por aplicativos via Secret Service (libsecret): Chrome (senhas/chaves) e, na parte 2,
  a *identity bridge* do Bottles para a conta Microsoft do Office.
- **O Chrome precisa ser aberto pelo comando exato** de [07](07-chrome-e-claude.md); abrir por outra via
  (navegador padrão, `xdg-open`) usa outro ambiente de sessão e **quebra as chaves** que o Chrome guardou.
- O ambiente da sessão (`DBUS_SESSION_BUS_ADDRESS`, `DISPLAY`) vem do `dbus-launch --exit-with-session startxfce4`
  do `start-desktop`. Programas lançados fora dessa sessão não enxergam o mesmo chaveiro.
- **Cofre sem senha do gnome-keyring** (arquivo `.keyring` em texto): não consegue **reler valores que contenham barra
  invertida `\`** — o valor volta vazio (0 bytes) quando o arquivo é relido. Reproduzido fora do tablet com
  gnome-keyring 46.1: cofre em texto perde, cofre com senha não perde. Quem grava JSON com `\uXXXX` (acentos) sofre
  com isso; gravar JSON com `ensure_ascii=False` evita a barra. (Isso apareceu na parte 2: conta da Microsoft sumindo do cofre.)
- Mensagem benigna nos logs de início do desktop: `No GPG agent found` / `No SSH authentication agent found`.

## Em aberto

- [ ] Pacotes instalados (`gnome-keyring`, `libsecret-tools`, `dbus-x11`, …) e como o daemon é iniciado/desbloqueado na sessão XFCE.
- [ ] Cofre com ou sem senha; onde fica o arquivo (`~/.local/share/keyrings/`) e como fazer cópia de segurança.
- [ ] Teste de que o Chrome e o Claude guardam/recuperam credenciais após reiniciar o desktop.

*Preencher em outra sessão. A parte do Office (identity bridge, correção do cofre) fica em [09](09-soda-office.md).*
