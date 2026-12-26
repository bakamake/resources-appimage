#!/usr/bin/env bash
set -euo pipefail

output_dir=$(cd -- "$(dirname -- "$0")" && pwd)
tools="$output_dir/../Anylinux-AppImages/useful-tools"
work=$(mktemp -d /tmp/resources-appimage.XXXXXXXX)

cleanup() {
	rm -rf -- "$work"
}
trap cleanup EXIT

git clone https://gitlab.gnome.org/GNOME/Incubator/resources.git "$work/src"
src="$work/src"

cp -- "$tools/quick-sharun.sh" "$work/quick-sharun"
cp -- "$tools/get-debloated-pkgs.sh" "$work/get-debloated-pkgs.sh"
chmod +x "$work/quick-sharun"

cat > "$work/build-in-archbox.sh" <<'BUILD'
#!/usr/bin/env bash
set -euo pipefail
work=$1
src=$2
# ~/.pixi/bin/find is fd, which breaks quick-sharun
export PATH=/usr/sbin:/usr/bin:/sbin:/bin:$PATH

missing=0
for cmd in meson cc pkg-config cargo git; do
	command -v "$cmd" >/dev/null || missing=1
done
if [ "$missing" = 1 ]; then
	sudo -n pacman -S --needed --noconfirm meson gcc pkgconf gtk4 libadwaita gettext desktop-file-utils appstream git
fi

# debloated mesa must be installed after any pacman -S
sudo -n sh "$work/get-debloated-pkgs.sh" --add-mesa --prefer-nano

# Resources looks up its helpers under a hardcoded libexecdir. Installing them
# under /usr/lib lets quick-sharun relocate that path into the AppDir.
# The pixi rustc is stable and rejects meson's -Z threads, hence RUSTC_BOOTSTRAP.
cd "$work"
RUSTC_BOOTSTRAP=1 meson setup build "$src" --prefix=/usr --libexecdir=lib -Dprofile=release
RUSTC_BOOTSTRAP=1 meson compile -C build
sudo -n meson install -C build

version=$(git -C "$src" describe --tags --always)
mkdir -p "$work/pkg"
cd "$work/pkg"
export APPDIR="$work/pkg/AppDir"
export OUTPATH="$work/pkg"
export VERSION="$version"
export OUTNAME="Resources-${version}-x86_64.AppImage"
export DESKTOP=/usr/share/applications/org.gnome.Resources.desktop
export ICON=/usr/share/icons/hicolor/scalable/apps/org.gnome.Resources.svg
"$work/quick-sharun" /usr/bin/resources /usr/lib/resources /usr/share/resources /usr/share/hwdata
"$work/quick-sharun" --make-appimage
"$work/quick-sharun" --test "$OUTPATH/$OUTNAME"
test -s "$OUTPATH/$OUTNAME"

# remove what meson installed into archbox
grep '^/' "$work/build/meson-logs/install-log.txt" | while read -r f; do
	if [ -f "$f" ]; then sudo -n rm -f -- "$f"; fi
done
sudo -n rm -f /usr/share/locale/*/LC_MESSAGES/resources.mo
sudo -n rmdir /usr/lib/resources /usr/share/resources 2>/dev/null || true
BUILD

distrobox enter archbox -- bash "$work/build-in-archbox.sh" "$work" "$src"

image=$(basename -- "$work"/pkg/*.AppImage)
mv -- "$work/pkg/$image" "$output_dir/$image"
chmod +x "$output_dir/$image"
sha256sum "$output_dir/$image"
printf '打包完成：%s\n' "$output_dir/$image"
