# Justin's Bazzite DX + Niri

Two `x86_64` desktop variants sharing the same packages, artwork, Niri setup, and prebuilt Dux Shell:

- **GNOME + Niri** (default): `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:latest` (also published under compatibility alias `justin-bazzite-dx:latest`), based on `ghcr.io/ublue-os/bazzite-dx-gnome:stable-45`.
- **KDE Plasma + Niri**: `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde:latest`, based on `ghcr.io/ublue-os/bazzite-dx:stable-45`.

## Switch to a published image

```bash
# GNOME
sudo bootc switch --transport registry ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:latest

# KDE
sudo bootc switch --transport registry ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde:latest
```

Reboot, then verify with `sudo bootc status`. Use the variant matching your installed desktop rather than rebasing between GNOME and KDE.

## Niri & Dux Shell

Select **Niri** at login (native GNOME/KDE sessions remain available). First login seeds `~/.config/niri` with Dux Shell defaults without overwriting existing configs or `NIRI_CONFIG` overrides.

Key defaults:
- **Super+Space** / **Super+D**: Launcher
- **Super+Return** / **Super+T**: Foot terminal
- **Super+E**: Nautilus (GNOME) or Dolphin (KDE)
- **Super+Ctrl+Comma**: Shell settings
- **Super+Ctrl+V**: Clipboard manager
- **Super+Alt+L**: Lock screen

Niri uses **oo7** for secrets (with `oo7-portal` on both desktops) and **qtengine** (`QT_QPA_PLATFORMTHEME=qtengine`) via systemd user service drop-ins for `niri.service` and `dms.service`. Enable **Apply Qt Themes** in DMS **Theme & Colors** settings to generate colors; diagnose with `dms doctor`.

Because no official Fedora 45 RPM for `qtengine` is published yet, [Containerfile](Containerfile) builds the pinned release in a separate Fedora 45 stage from [build_files/qtengine/qtengine.spec](build_files/qtengine/qtengine.spec).

## Packages, Flatpaks & Bitwarden Polkit

Shared packages live in [build_files/build.sh](build_files/build.sh); desktop-specific additions/removals live in [build_files/packages/gnome.sh](build_files/packages/gnome.sh) and [build_files/packages/kde.sh](build_files/packages/kde.sh).

- **First-boot Flatpaks (new ISO/QCOW2 installs only):** Installer/disk configs create `/etc/justin-flatpak-setup-pending`, triggering `justin-flatpak-setup.service` (~2 minutes after boot, retrying every 5 minutes until online) to install Bazzite's matching GNOME or KDE Flatpak defaults from Flathub. Once complete, the marker is removed. Check logs with `journalctl -u justin-flatpak-setup.service`.
- **Bitwarden biometrics:** Both images ship `/usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy` so **Unlock with system authentication** works with the Flathub Bitwarden Flatpak (`com.bitwarden.desktop`).

## Local builds & disk images

Requires `just` and Podman (`build-iso` / `build-qcow2` also require rootful Podman via `sudo`).

```bash
# Container images
just build                      # GNOME (localhost/justin-bazzite-dx-gnome:latest)
DESKTOP=kde just build          # KDE   (localhost/justin-bazzite-dx-kde:latest)

# Installer ISO / QCOW2 (writes to output/<desktop>/...)
just build-iso
DESKTOP=kde just build-iso
just rebuild-qcow2

# Checks
just check
just lint
```

ISO update targets are fixed in [disk_config/iso-gnome.toml](disk_config/iso-gnome.toml) and [disk_config/iso-kde.toml](disk_config/iso-kde.toml) to follow the published `:latest` registry images.

## CI

- [build.yml](.github/workflows/build.yml) runs `shellcheck`, builds GNOME and KDE images daily (and on pushes/PRs to `main`), caches layers in GHCR, pushes the GNOME compatibility alias, and signs digests with Cosign.
- [build-disk.yml](.github/workflows/build-disk.yml) builds `anaconda-iso` (default) or `qcow2` artifacts with verified SHA-256 checksums on manual dispatch or `disk_config/**` PRs.
