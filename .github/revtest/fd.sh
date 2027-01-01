# builds the file window of Ubuntu for ARM64 and tries it without Wine
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq --no-install-recommends gcc libc6-dev pkg-config libgtk-3-dev libx11-dev xvfb xfwm4 xdotool imagemagick dbus-x11 python3 language-pack-gnome-pt adwaita-icon-theme fonts-dejavu-core x11-utils >/dev/null 2>&1 || exit 1
sysctl -w kernel.apparmor_restrict_unprivileged_userns=0; sudo -u tab bwrap --unshare-all --ro-bind / / true && echo "bwrap ok"
D=$PWD; cd office/source/file-dialog && sh build.sh || exit 1
ls -l file-dialog; file file-dialog 2>/dev/null; ldd file-dialog | grep -c "=>"; readelf -V file-dialog | grep -o "GLIBC_[0-9.]*" | sort -uV | tail -1
install -m 755 file-dialog /usr/local/bin/file-dialog-test
echo "BASE64-BEGIN"; base64 -w 200 file-dialog; echo "BASE64-END"; sha256sum file-dialog
cat > /tmp/go.sh <<'G'
export DISPLAY=:9 LC_ALL=pt_BR.UTF-8 LANGUAGE=pt_BR:pt FD=/usr/local/bin/file-dialog-test HOME=/home/tab
mkdir -p ~/Documents/Aulas; echo x > ~/Documents/A.docx; echo x > ~/Documents/B.docx; echo x > ~/Documents/c.txt
xfwm4 --compositor=off >/dev/null 2>&1 & sleep 2
for i in 1 2 3; do sed "s#/home/tab/Documents#$HOME/Documents#" $R/fd-save.txt > /tmp/s.txt; echo "== save"; timeout 30 python3 $R/fd-drv.py /tmp/s.txt "xdotool key Return" "sleep 1"; done
echo "== open"; timeout 30 python3 $R/fd-drv.py $R/fd-open.txt "import -window root /tmp/fd.png" "xdotool key Down" "xdotool key Return" "sleep 1"
echo "== start to window"; export FILE_DIALOG_LOG=/tmp/fd-times.txt
for i in 1 2 3; do python3 - <<'P'
import subprocess,os,time
t=time.time(); p=subprocess.Popen([os.environ["FD"]],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
p.stdin.write("mode\tsave\nfolder\t/home/tab/Documents\t\n"); p.stdin.flush(); p.stdout.readline(); a=time.time()
p.stdin.write("name\tx.docx\ncontrols\nend\nshow\n"); p.stdin.flush()
while not subprocess.run("xdotool search --onlyvisible --name .",shell=True,capture_output=True,text=True).stdout.strip() and time.time()-t<10: pass
print("ready %.2f s, window %.2f s"%(a-t,time.time()-t)); p.stdin.write("close\n"); p.stdin.flush(); p.wait(); time.sleep(.5)
P
done; cat /tmp/fd-times.txt | grep -E "started|ready|show|drawn"
G
chmod 644 /tmp/go.sh; Xvfb :9 -screen 0 2560x1600x24 >/dev/null 2>&1 & sleep 2
cp -r $D/.github/revtest /tmp/rv; chmod -R a+rX /tmp/rv; sudo -u tab env R=/tmp/rv dbus-launch --exit-with-session bash /tmp/go.sh 2>&1 | grep -v "^$"
convert /tmp/fd.png -resize 900x -quality 60 /tmp/fd.jpg; echo "JPG-BEGIN"; base64 -w 200 /tmp/fd.jpg; echo "JPG-END"
