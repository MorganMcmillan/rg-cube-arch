#!/bin/bash
# Builds an Omarchy SD card image for the RG CubeXX, using TekNix's build system.
# Needs: aarch64 Ubuntu 24.04, sudo, network. Run as a normal user, not root.
set -euo pipefail
TEKNIX_REF=902567e1e952424a6d4d8faf2eca39778dfd3ea0
PACKAGES_REF=d60cfe0ba68753d60f8beeb197fc20c491398dae
ALARM_KEY=68B3537F39A313B3E574D06777193F152BDBE6A6
ROOT=$(cd "$(dirname "$0")" && pwd); W=$ROOT/work; T=$W/teknix
[ "$(uname -m)" = aarch64 ] || { echo "needs an aarch64 host" >&2; exit 1; }
mkdir -p "$W/pkgs" "$W/toolchain"

echo "== host tools"
sudo apt-get update -q
sudo apt-get install -yq bubblewrap libarchive-tools e2fsprogs fdisk uidmap gnupg curl git xz-utils
sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 2>/dev/null || true

echo "== TekNix at $TEKNIX_REF"
[ -d "$T/.git" ] || git init -q "$T"
git -C "$T" fetch -q --depth 1 https://github.com/Yuki-init/teknix "$TEKNIX_REF"
git -C "$T" reset -q --hard FETCH_HEAD

echo "== CubeXX changes"
B=$T/boards/anbernic-h700
# keep the game console mode (the fallback) and add the Omarchy desktop
sed -i 's/^PROFILES="handheld-mini".*/PROFILES="handheld-mini desktop"/; s/^MODEL_DEFAULT=rg35xx-sp/MODEL_DEFAULT=rgcubexx/' "$B/board.conf"
grep -q '^PROFILES="handheld-mini desktop"$' "$B/board.conf"
grep -q '^MODEL_DEFAULT=rgcubexx' "$B/board.conf"
# switching modes must stop the other one
sed -i 's/^Conflicts=getty@tty1.service$/Conflicts=getty@tty1.service teknix-desktop.service/' \
  "$T/profiles/handheld-mini/overlay/etc/systemd/system/teknix-handheld.service"
# TekNix expects an Arch host; Ubuntu keeps chroot in /usr/sbin
sed -i 's|env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/bin HOME=/root|env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin HOME=/root|' "$T/builder/build-image.sh"
grep -q '/usr/bin:/usr/sbin HOME=/root' "$T/builder/build-image.sh"
# Omarchy assumes a large screen: draw at 1x on the 720x720 panel
cat >> "$B/image.sh" <<'HOOK'

user_setup() {
  mkdir -p "$H/.config/hypr"
  printf '%s\n' 'hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })' \
    'hl.env("GDK_SCALE", "1")' >> "$H/.config/hypr/monitors.lua"
  in_root chown -R alarm:alarm /home/alarm/.config/hypr
}
HOOK

echo "== Arch Linux ARM tarball (signature checked)"
TAR=$W/ArchLinuxARM-aarch64-latest.tar.gz
URL=http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz
[ -f "$TAR" ] || curl -fL --retry 3 -o "$TAR" "$URL"
curl -fsSL --retry 3 -o "$TAR.sig" "$URL.sig"
export GNUPGHOME=$W/gnupg; mkdir -p -m 700 "$GNUPGHOME"
gpg -q --keyserver hkps://keyserver.ubuntu.com --recv-keys "$ALARM_KEY"
gpg --status-fd 1 --verify "$TAR.sig" "$TAR" 2>/dev/null | grep -q "VALIDSIG $ALARM_KEY"

echo "== compiler tree"
C=$W/toolchain
if [ ! -x "$C/usr/bin/gcc" ]; then
  sudo bsdtar -xpf "$TAR" -C "$C"
  sudo unshare --mount --pid --fork bash -ec '
    C=$1; mount --bind $C $C; mount -t proc proc $C/proc; mount --rbind /dev $C/dev
    rm -f $C/etc/resolv.conf; cp -L /etc/resolv.conf $C/etc/resolv.conf
    sed -i "s/^CheckSpace/#CheckSpace/" $C/etc/pacman.conf
    run() { chroot $C /usr/bin/env PATH=/usr/bin "$@"; }
    run pacman-key --init; run pacman-key --populate archlinuxarm
    run pacman --noconfirm --disable-sandbox -Rdd linux-aarch64
    run pacman --noconfirm --disable-sandbox -Syu --needed base-devel bc dtc swig python python-setuptools \
      openssl cpio kmod libelf pahole git rsync perl' _ "$C"
fi

echo "== TekNix's own packages, built from its recipes at $PACKAGES_REF"
P=$W/teknix-packages
[ -d "$P/.git" ] || git init -q "$P"
git -C "$P" fetch -q --depth 1 https://github.com/Yuki-init/teknix-packages "$PACKAGES_REF"
git -C "$P" reset -q --hard FETCH_HEAD
sudo unshare --mount --pid --fork bash -ec '
  C=$1; mount --bind $C $C; mount -t proc proc $C/proc; mount --rbind /dev $C/dev
  cp -L /etc/resolv.conf $C/etc/resolv.conf
  mkdir -p $C/recipes $C/out; mount --bind $2 $C/recipes; mount --bind $3 $C/out
  run() { chroot $C /usr/bin/env PATH=/usr/bin "$@"; }
  run pacman --noconfirm --disable-sandbox -S --needed git cmake scdoc fontconfig libxkbcommon wayland pango cairo \
    sdl12-compat sdl_image sdl_ttf sdl_mixer libpng libjpeg-turbo zlib qt6-base qt6-declarative qt6-svg sdl3
  run id builder >/dev/null 2>&1 || run useradd -m builder
  for n in teknix-branding wvkbd simplemenu teknix-frontends teknix-portmaster yukilaunch; do
    echo "-- $n"
    run rm -rf /home/builder/$n; run cp -r /recipes/$n /home/builder/; run chown -R builder: /home/builder/$n
    # -d: runtime dependencies are installed into the image, not needed to package
    run su builder -c "cd /home/builder/$n && makepkg -fd --nocheck --skippgpcheck"
    cp -v $C/home/builder/$n/*.pkg.tar.* $C/out/
  done' _ "$C" "$P" "$W/pkgs"

echo "== bootloader, kernel, image"
mkdir -p "$T/work/dl"; cp "$TAR" "$T/work/dl/"
export TEKNIX_TOOLCHAIN=$C TEKNIX_PACKAGES=$W/pkgs TARBALL_SHA256=$(sha256sum "$TAR" | cut -d' ' -f1)
make -C "$T" anbernic-h700
make -C "$T" h700-kernel
make -C "$T" anbernic-h700-image

mkdir -p "$ROOT/out"
xz -T0 -c "$T/out/anbernic-h700/teknix-anbernic-h700.img" > "$ROOT/out/omarchy-rgcubexx.img.xz"
(cd "$ROOT/out" && sha256sum omarchy-rgcubexx.img.xz > SHA256SUMS)
