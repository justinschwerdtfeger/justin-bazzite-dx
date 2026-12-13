#!/bin/bash

set -ouex pipefail

if [[ "$(uname -m)" != x86_64 ]]; then
  echo "The Dux Shell prebuilt release only supports Linux x86_64." >&2
  exit 1
fi

case "${DESKTOP:-gnome}" in
  gnome|kde) ;;
  *) echo "Unsupported desktop: $DESKTOP (expected gnome or kde)" >&2; exit 1 ;;
esac

script_dir=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
# shellcheck source=build_files/packages/gnome.sh
source "$script_dir/packages/${DESKTOP:-gnome}.sh"

copr_install() {
  local repo="$1"
  shift
  dnf5 -y copr enable "$repo"
  dnf5 -y install "$@"
  dnf5 -y copr disable "$repo"
}

# Keep Terra disabled so all installs resolve from Fedora and explicit Coprs.
dnf5 -y config-manager setopt terra.enabled=0 terra-extras.enabled=0 terra-mesa.enabled=0

# Dux Shell uses the prebuilt custom release; install its runtime dependencies.
copr_install duxlabs/dux-repo \
  cava \
  dankcalendar \
  dgop \
  danksearch \
  matugen \
  qt6ct-kde \
  quickshell

# Shared Fedora packages, CLI tools, and Niri desktop utilities.
dnf5 -y --refresh install \
  firefox \
  iotop \
  bat \
  ripgrep \
  fd-find \
  neovim \
  tree-sitter-cli \
  chezmoi \
  accountsservice \
  brightnessctl \
  foot \
  qt5ct \
  qt6-qtmultimedia \
  wl-clipboard \
  wl-mirror \
  wlsunset \
  xdg-desktop-portal-gtk \
  xdg-desktop-portal-gnome

if (( ${#DESKTOP_PACKAGES[@]} )); then
  dnf5 -y install "${DESKTOP_PACKAGES[@]}"
fi

dnf5 -y group install "c-development"

# Third-party Copr packages (each Copr is enabled only for its own packages).
copr_install atim/starship starship
copr_install imput/helium helium-bin
copr_install quadratech188/vicinae vicinae
copr_install yalter/niri niri xwayland-satellite
copr_install alternateved/keyd keyd
copr_install yuezk/globalprotect-openconnect globalprotect-openconnect

# Install Google Chrome from its official repository.
dnf5 config-manager addrepo --id="google-chrome" \
  --set=name="Google Chrome" \
  --set=baseurl="https://dl.google.com/linux/chrome/rpm/stable/x86_64" \
  --set=gpgkey="https://dl.google.com/linux/linux_signing_key.pub" \
  --set=gpgcheck=1
dnf5 -y install google-chrome-stable
dnf5 config-manager setopt google-chrome.enabled=0

# Do not autostart Steam on login.
rm -f /etc/xdg/autostart/steam.desktop

if (( ${#DESKTOP_REMOVE_PACKAGES[@]} )); then
  dnf5 -y remove "${DESKTOP_REMOVE_PACKAGES[@]}"
fi

# Enforce Cosign signature verification for ghcr.io/justinschwerdtfeger images.
jq '.transports.docker["ghcr.io/justinschwerdtfeger"] = [{
  "type": "sigstoreSigned",
  "keyPath": "/etc/pki/containers/justin-bazzite-dx.pub",
  "signedIdentity": { "type": "matchRepository" }
}]' /etc/containers/policy.json > /tmp/policy.json
install -Dm644 /tmp/policy.json /etc/containers/policy.json
rm -f /tmp/policy.json

# Fedora 45 moved vendor repos here, but Bootc Image Builder's DNF4 solver
# only reads /etc/yum.repos.d from the source image. Preserve local overrides.
mkdir -p /etc/yum.repos.d
for repo in /usr/share/dnf5/repos.d/*.repo; do
  [[ -f "$repo" ]] || continue
  target="/etc/yum.repos.d/${repo##*/}"
  if [[ ! -e "$target" && ! -L "$target" ]]; then
    cp "$repo" "$target"
  fi
done
