#!/data/data/com.termux/files/usr/bin/sh
# Shows the build, the kernel and what else matters to reproduce this setup. Root is only used, if there is any, to read the model of the GPU.
# Usage: sh scripts/termux/device-info.sh | tee ~/device-info.txt
# (run it in Termux, not inside the chroot: the chroot has no getprop)
p() { getprop "$1" 2>/dev/null; }
echo "model=$(p ro.product.model)"
echo "build=$(p ro.build.display.id)"
echo "bootloader=$(p ro.boot.bootloader)"
echo "pda=$(p ro.build.PDA)"
echo "android=$(p ro.build.version.release) sdk=$(p ro.build.version.sdk)"
echo "oneui=$(p ro.build.version.oneui)"
echo "patch=$(p ro.build.version.security_patch)"
echo "csc=$(p ro.csc.sales_code)"
echo "kernel=$(uname -r)"
echo "kernel_build=$(uname -v)"
if command -v getconf >/dev/null 2>&1; then ps=$(getconf PAGESIZE); else ps="(pkg install getconf)"; fi
echo "arch=$(uname -m) pagesize=$ps"
echo "selinux=$(getenforce 2>/dev/null || echo '(getenforce only answers with root)')"
grep -m1 Features /proc/cpuinfo 2>/dev/null
echo "kgsl=$(ls /dev/kgsl-3d0 2>&1)"
echo "gpu=$({ cat /sys/class/kgsl/kgsl-3d0/gpu_model || su -c 'cat /sys/class/kgsl/kgsl-3d0/gpu_model'; } 2>/dev/null | head -n1)"
