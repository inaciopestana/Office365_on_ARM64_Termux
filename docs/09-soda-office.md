# 09 — Soda (Wine) modificado + Office 365 — **a documentar**

Esta parte será acrescentada em outra sessão. Este arquivo existe para marcar o ponto de continuação e listar o
que **já se sabe** (resumo, sem instruções de instalação ainda).

## Escopo previsto

1. Instalação do **Bottles** (compilado do fonte; o Flatpak não serve no chroot) e do runner **Soda** (Wine + FEX, ARM64EC).
2. **Soda modificado** (fork com *patches* do desenrolador de exceções ARM64, PAC, composição, rede/OneDrive etc.) e como compilá-lo no GitHub Actions.
3. Instalação do **Office 365** (pt-BR) com o *Office Deployment Tool*; prefixos, lançadores, escala de 150%.
4. Login da conta Microsoft (identity bridge) e o chaveiro ([08](08-keyring.md)).

## Já conhecido (resumo)

- Os apps de Office não abriam janela por um laço infinito no desenrolador de exceções ARM64 do Wine: registros
  `.pdata` do tipo *link* (Flag=3) eram tratados como dados empacotados. A correção está num *patch* para `dlls/ntdll/unwind.c`.
- A CPU tem `paca`/`pacg` mas não `fpac`; foi necessário também um ajuste de autenticação PAC.
- Mesa 27.0.0-devel com threads do driver pode congelar o Word (`GALLIUM_THREAD=0` como contorno); veja [05](05-gpu-mesa-kgsl.md).
- Fork de trabalho do autor: `github.com/inaciopestana/soda_arm64`.

*Nada aqui foi reproduzido a partir deste repositório ainda. Não use este arquivo como roteiro de instalação.*
