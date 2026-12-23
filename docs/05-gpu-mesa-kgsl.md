# 05 — GPU: Mesa Turnip/KGSL no chroot

O Adreno 740 é acessado por **`/dev/kgsl-3d0`** (driver do Android), não por DRM. O Ubuntu não traz um Mesa com o
backend KGSL; usamos o do projeto [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container)
(fonte original do patch KGSL: Lucas Fryzek/xMeM, mantido por lfdevs).

## Como o script instala

1. `fetch` consulta `releases?per_page=30` do repositório acima e pega o **primeiro** release que tenha o arquivo
   `mesa-for-android-container_*_ubuntu_resolute_arm64.tar.gz`. **A versão não é fixada:** vale o release mais novo
   *no dia do `fetch`* (são *builds* `X.Y.0-devel-AAAAMMDD`, sincronizados com o upstream). O *digest* SHA256 do GitHub é conferido.
2. `install` (fase `gpu-pre`) instala os pacotes do Ubuntu (`libegl-mesa0 libgbm1 libgl1-mesa-dri libglx-mesa0
   mesa-libgallium mesa-vulkan-drivers libvulkan1 libegl1 vulkan-tools mesa-utils`), **extrai o tarball por cima** do
   rootfs (`tar -xzp … --no-overwrite-dir`) e roda `ldconfig`.
3. Fase `gpu-post`: `apt-mark hold` nesses pacotes, para o `apt upgrade` **não** sobrescrever o Mesa KGSL.

Variáveis (em `/etc/profile.d/10-kgsl.sh`, `/etc/environment` e `start-desktop`):
`MESA_LOADER_DRIVER_OVERRIDE=kgsl`, `TU_DEBUG=noconform`, `VK_LOADER_DRIVERS_DISABLE='*lvp*'`.

## Versão em uso

O autor usa atualmente um **Mesa 27.0.0-devel** (informado por ele; o tarball vem do mesmo projeto, com ou sem
correções próprias). A versão/commit exata **não está registrada aqui**:

> ✏️ *A preencher (em outra sessão ou rodando o comando):*
> ```sh
> bash scripts/chroot/info-gpu.sh | tee ~/info-gpu.txt     # dentro do chroot, no XFCE
> ```
> Registre aqui: versão do Mesa, `driverName`/`driverInfo` do Turnip, e de qual *release* do lfdevs veio.

Para o Office a versão do Mesa importa: um congelamento do Word por *fence* foi investigado com o Mesa 27.0.0-devel
(parte 2). Se o travamento voltar, uma das saídas é `GALLIUM_THREAD=0`.

## Verificar que a GPU está em uso

```sh
vulkaninfo --summary | grep -i -E 'deviceName|driverName'    # esperado: Turnip / Adreno 740
glxinfo -B | grep -i -E 'renderer|version'
```

## Atualizar o Mesa (manual)

1. No Termux (sem root): `rm ~/ubuntu-dl/mesa.tar.gz && sh ~/ubuntu-chroot.sh fetch` (rebaixa os dois; o rootfs é conferido de novo).
2. No chroot (como root, `start run bash`): `apt-mark unhold <os pacotes>`, reinstale-os do Ubuntu (`apt-get install --reinstall …`),
   extraia o novo tarball por cima (`tar -xzp -C / -f …`), `ldconfig`, `apt-mark hold …`.
   *(Procedimento derivado do `install`; ainda não existe um subcomando `mesa-update` — a fazer.)*
