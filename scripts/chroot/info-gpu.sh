#!/bin/bash
# Mostra qual Mesa/Turnip esta ativo DENTRO do chroot (rode no terminal do XFCE, como usuario normal).
# Uso: bash info-gpu.sh | tee ~/info-gpu.txt
echo "== pacotes Mesa (dpkg)"
dpkg -l 2>/dev/null | awk '/mesa|libgbm1|libegl1|libvulkan1|vulkan-tools/ {printf "%-28s %s\n", $2, $3}'
echo "== pacotes em hold (o Mesa KGSL nao pode ser sobrescrito pelo apt)"
apt-mark showhold 2>/dev/null
echo "== variaveis"
echo "MESA_LOADER_DRIVER_OVERRIDE=${MESA_LOADER_DRIVER_OVERRIDE:-}  TU_DEBUG=${TU_DEBUG:-}  VK_LOADER_DRIVERS_DISABLE=${VK_LOADER_DRIVERS_DISABLE:-}"
echo "== Vulkan"
vulkaninfo --summary 2>/dev/null | grep -i -E 'deviceName|driverName|driverInfo|apiVersion' | sort -u
echo "== OpenGL"
glxinfo -B 2>/dev/null | grep -i -E 'OpenGL (vendor|renderer|version)|Device'
