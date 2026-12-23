#!/data/data/com.termux/files/usr/bin/sh
# Mostra build, kernel e o que mais importa para reproduzir este setup. Sem root.
# Uso: sh scripts/termux/info-dispositivo.sh | tee ~/info-dispositivo.txt
# (rode no Termux, nao dentro do chroot: o chroot nao tem getprop)
p() { getprop "$1" 2>/dev/null; }
echo "modelo=$(p ro.product.model)"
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
echo "selinux=$(getenforce 2>/dev/null || echo '(getenforce so responde com root)')"
grep -m1 Features /proc/cpuinfo 2>/dev/null
echo "kgsl=$(ls /dev/kgsl-3d0 2>&1)"
