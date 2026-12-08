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

### Install packages

# Install browsers and monitoring tools in one transaction.
dnf5 -y install firefox wireshark iotop
rpm -q firefox

# Packages can be installed from any enabled yum repo on the image.
# RPMfusion repos are available by default in ublue main images
# List of rpmfusion packages can be found here:
# https://mirrors.rpmfusion.org/mirrorlist?path=free/fedora/updates/39/x86_64/repoview/index.html&protocol=https&redirect=1

# Dux Shell uses the prebuilt custom release; keep its runtime dependencies.
dnf5 -y copr enable avengemedia/danklinux
dnf5 -y config-manager setopt terra.enabled=0
dnf5 -y --refresh install \
  cava \
  dankcalendar-git \
  dgop \
  danksearch \
  matugen \
  quickshell \
  accountsservice \
  wl-mirror \
  curl \
  jq \
  tar \
  gzip \
  qt6-qtmultimedia
# Niri is installed below from yalter/niri.
rpm -q quickshell accountsservice cava dankcalendar-git dgop danksearch matugen qt6-qtmultimedia
dnf5 -y copr disable avengemedia/danklinux

# Install development tools and desktop utilities with Terra and the added Coprs
# disabled. One transaction avoids repeating dependency solving and RPM setup.
dnf5 -y install \
  gcc gcc-c++ make ncurses xz perl \
  wlsunset \
  ripgrep fd-find tree-sitter-cli neovim python3-neovim \
  chezmoi \
  pipx python3-devel \
  qt5ct qt6ct \
  brightnessctl \
  foot wl-clipboard \
  xdg-desktop-portal-gtk xdg-desktop-portal-gnome \
  wget file
rpm -q chezmoi
# Niri shares the screen-sharing portal and keyring on both desktops.
# File managers and the file chooser backend follow the desktop variant.
if (( ${#DESKTOP_PACKAGES[@]} )); then
  dnf5 -y install "${DESKTOP_PACKAGES[@]}"
fi
dnf5 -y group install "c-development"

# Install both theme plugins rebuilt against this Fedora release's Qt ABI.
dnf5 -y install /qtengine-rpms/qtengine-*.rpm
rpm -q qt5ct qt6ct qtengine

# Terra packages share a transaction; keep Terra disabled for other installs.
dnf5 -y config-manager setopt terra.enabled=1
# Cached metalinks can disagree with repomd.xml while Terra is publishing.
# Refresh and retry metadata only; never silently skip this required repository.
terra_retry_delays=(15 30 45 60 60 90)
terra_max_attempts=$(( ${#terra_retry_delays[@]} + 1 ))
for (( attempt = 1; attempt <= terra_max_attempts; attempt++ )); do
  if dnf5 --refresh --repo=terra --setopt=terra.skip_if_unavailable=false makecache; then
    break
  fi
  if (( attempt == terra_max_attempts )); then
    echo "Terra metadata is still unavailable after ${terra_max_attempts} attempts." >&2
    exit 1
  fi
  sleep "${terra_retry_delays[attempt - 1]}"
done
dnf5 -y --setopt=terra.skip_if_unavailable=false install noctalia cliphist cursor
dnf5 -y config-manager setopt terra.enabled=0

dnf5 -y copr enable daniel-g-carrasco/wayland-scroll-factor
dnf5 -y install wayland-scroll-factor
dnf5 -y copr disable daniel-g-carrasco/wayland-scroll-factor

# Install Helium from its official Copr
dnf5 -y copr enable imput/helium
dnf5 -y install helium-bin
rpm -q helium-bin
dnf5 -y copr disable imput/helium

# Install Vicinae from Copr
dnf5 -y copr enable quadratech188/vicinae
dnf5 -y install vicinae
dnf5 -y copr disable quadratech188/vicinae

# Install Niri from Copr
dnf5 -y copr enable yalter/niri
dnf5 -y install niri xwayland-satellite
dnf5 -y copr disable yalter/niri

# Install Keyd from Copr
dnf5 -y copr enable alternateved/keyd
dnf5 -y install keyd
dnf5 -y copr disable alternateved/keyd

# Install Google Chrome
dnf5 config-manager addrepo --id="google-chrome" \
  --set=name="Google Chrome" \
  --set=baseurl="https://dl.google.com/linux/chrome/rpm/stable/x86_64" \
  --set=gpgkey="https://dl.google.com/linux/linux_signing_key.pub" \
  --set=gpgcheck=1
# install fetches the new repo's metadata on demand.
dnf5 -y install google-chrome-stable
dnf5 config-manager setopt google-chrome.enabled=0


# Global Protect Open Connect for UTD-VPN
dnf5 -y copr enable yuezk/globalprotect-openconnect
dnf5 -y install globalprotect-openconnect
dnf5 -y copr disable yuezk/globalprotect-openconnect

dnf5 -y copr enable dejan/lazygit
dnf5 -y install lazygit
dnf5 -y copr disable dejan/lazygit

#### Example for enabling a System Unit File

systemctl enable podman.socket

# Do not autostart Steam on login.
rm -f /etc/xdg/autostart/steam.desktop

if (( ${#DESKTOP_REMOVE_PACKAGES[@]} )); then
  dnf5 -y remove "${DESKTOP_REMOVE_PACKAGES[@]}"
fi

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
