#!/usr/bin/bash
set -euo pipefail
cd /ctx
# shellcheck source=versions.env
source ./versions.env
[[ $(uname -m) == x86_64 && $DUX_SHELL_RELEASE =~ ^[A-Za-z0-9._-]+$ ]]
[[ $DUX_SHELL_SHA256 =~ ^[0-9a-f]{64}$ ]]

dnf5 -y config-manager setopt terra.enabled=0 terra-extras.enabled=0 terra-mesa.enabled=0
dnf5 -y --refresh install chezmoi libheif-tools

# Trial applications only. Keep the variant's existing display manager.
dnf5 -y --enable-repo=copr:copr.fedorainfracloud.org:duxlabs:dux-repo install dux-files dux-edit dux-icons dux-greeter

dnf5 -y copr enable atim/starship
dnf5 -y install starship
dnf5 -y copr disable atim/starship

dnf5 -y copr enable imput/helium
dnf5 -y install helium-bin
dnf5 -y copr disable imput/helium

dnf5 -y copr enable quadratech188/vicinae
dnf5 -y install vicinae
dnf5 -y copr disable quadratech188/vicinae

dnf5 -y copr enable alternateved/keyd
dnf5 -y install keyd
dnf5 -y copr disable alternateved/keyd

dnf5 -y copr enable yuezk/globalprotect-openconnect
dnf5 -y install globalprotect-openconnect
dnf5 -y copr disable yuezk/globalprotect-openconnect

dnf5 config-manager addrepo --id=google-chrome \
  --set=name="Google Chrome" \
  --set=baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64 \
  --set=gpgkey=https://dl.google.com/linux/linux_signing_key.pub \
  --set=gpgcheck=1
dnf5 -y install google-chrome-stable
dnf5 config-manager setopt google-chrome.enabled=0

# Replace upstream Dux Shell RPMs with the pinned custom build while keeping shared deps.
dnf5 -y remove --noautoremove dms dms-cli
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
# Dux Cast launches Doubletake on demand for AirPlay.
archive="doubletake-$DOUBLETAKE_RELEASE-linux-x86_64.tar.gz"
curl -fsSL --retry 3 \
  "https://github.com/omarroth/doubletake/releases/download/$DOUBLETAKE_RELEASE/$archive" \
  -o "$stage/$archive"
printf '%s  %s\n' "$DOUBLETAKE_SHA256" "$stage/$archive" | sha256sum --check --strict
tar -xzf "$stage/$archive" --directory / --no-same-owner --no-overwrite-dir

archive="dms-$DUX_SHELL_RELEASE-linux-amd64.tar.gz"
curl -fsSL --retry 3 \
  "https://github.com/$DUX_SHELL_REPO/releases/download/$DUX_SHELL_RELEASE/$archive" \
  -o "$stage/$archive"
printf '%s  %s\n' "$DUX_SHELL_SHA256" "$stage/$archive" | sha256sum --check --strict
tar -xzf "$stage/$archive" --directory / --no-same-owner
jq -n --arg repo "$DUX_SHELL_REPO" --arg release "$DUX_SHELL_RELEASE" \
  --arg archive "$archive" --arg sha256 "$DUX_SHELL_SHA256" \
  '{repository: $repo, release: $release, archive: $archive, sha256: $sha256, platform: "linux-amd64"}' \
  > "$stage/metadata.json"
install -Dm644 "$stage/metadata.json" /usr/share/dux-shell/metadata.json

jq -e --arg registry "$REGISTRY" --arg prefix "$IMAGE_PREFIX" \
  -f build_files/policy.jq /etc/containers/policy.json > /tmp/policy.json
install -m644 /tmp/policy.json /etc/containers/policy.json

# Keep the base's credits and variant information in the updater.
about=/usr/share/bazzite-updater/KAboutData_OS.json
jq -e --arg owner "Justin's" '
  .displayName = ($owner + " " + .displayName) |
  .homepage = "https://github.com/justinschwerdtfeger/justin-bazzite-dx" |
  .bugAddress = (.homepage + "/issues")
' "$about" > /tmp/about.json
install -m644 /tmp/about.json "$about"
