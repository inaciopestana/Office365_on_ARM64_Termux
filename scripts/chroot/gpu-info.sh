#!/bin/bash
# Shows which Mesa/Turnip is active INSIDE the chroot (run it in the XFCE terminal, as the ordinary user).
# Usage: bash gpu-info.sh | tee ~/gpu-info.txt
echo "== Mesa packages (dpkg)"
dpkg -l 2>/dev/null | awk '/mesa|libgbm1|libegl1|libvulkan1|vulkan-tools/ {printf "%-28s %s\n", $2, $3}'
echo "== packages on hold (apt must not overwrite the KGSL Mesa)"
apt-mark showhold 2>/dev/null
echo "== who draws: $(if [ -f ~/.nogpu ] || [ ! -e /dev/kgsl-3d0 ] || [ ! -e /etc/profile.d/10-kgsl.sh ]; then echo 'the processor (software)'; else echo "the GPU, $(cat /sys/class/kgsl/kgsl-3d0/gpu_model 2>/dev/null)"; fi)"
echo "== variables"
echo "MESA_LOADER_DRIVER_OVERRIDE=${MESA_LOADER_DRIVER_OVERRIDE:-}  TU_DEBUG=${TU_DEBUG:-}  VK_LOADER_DRIVERS_DISABLE=${VK_LOADER_DRIVERS_DISABLE:-}  LIBGL_ALWAYS_SOFTWARE=${LIBGL_ALWAYS_SOFTWARE:-}"
echo "== Vulkan"
vulkaninfo --summary 2>/dev/null | grep -i -E 'deviceName|driverName|driverInfo|apiVersion' | sort -u
echo "== OpenGL"
glxinfo -B 2>/dev/null | grep -i -E 'OpenGL (vendor|renderer|version)|Device'
