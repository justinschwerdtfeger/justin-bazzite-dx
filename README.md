# Justin's Bazzite DX + niri

GNOME and KDE each have default and NVIDIA Open x86_64 images. All four share
the same packages, artwork, niri integration, and prebuilt Dux Shell:

- **GNOME + niri** (default): `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:latest`,
  based on `ghcr.io/ublue-os/bazzite-dx-gnome:stable-45`.
- **KDE Plasma + niri**: `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde:latest`,
  based on `ghcr.io/ublue-os/bazzite-dx:stable-45`.
- **GNOME + niri + NVIDIA Open**:
  `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome-nvidia-open:latest`,
  based on `ghcr.io/ublue-os/bazzite-dx-nvidia-gnome:stable-45`.
- **KDE Plasma + niri + NVIDIA Open**:
  `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde-nvidia-open:latest`,
  based on `ghcr.io/ublue-os/bazzite-dx-nvidia:stable-45`.

Upstream's DX `nvidia` images use NVIDIA's open kernel modules, despite lacking
`open` in their names. These require a supported Turing or newer GPU; older
NVIDIA cards need a different driver variant.

The [upstream Bazzite DX project](https://github.com/ublue-os/bazzite-dx)
uses the unsuffixed image name for KDE. This repository publishes the same
default **GNOME** image as both `justin-bazzite-dx-gnome` (primary) and
`justin-bazzite-dx` (compatibility alias). Both names have identical digests and
are signed; publishing the alias does not build another image.
Only x86_64/amd64 is supported;
the Dux prebuilt release and Google Chrome repository require it.

## Switch back to the published image

After testing a local development image, use the registry image matching your
installed desktop:

```bash
# GNOME
sudo bootc switch --transport registry ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:latest
# KDE
sudo bootc switch --transport registry ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde:latest
# GNOME with NVIDIA Open
sudo bootc switch --transport registry ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome-nvidia-open:latest
# KDE with NVIDIA Open
sudo bootc switch --transport registry ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde-nvidia-open:latest
```

Reboot when ready, then check `sudo bootc status`. Future updates follow that
registry image; `sudo bootc upgrade` stages an update manually. Upstream advises
using the variant matching your installed desktop rather than rebasing between
GNOME and KDE; use the corresponding installer for a new desktop installation.

## Niri with Dux Shell

Select **Niri** at the login screen after installing any variant or rebasing
and rebooting. The native desktop session is also available. First login
initializes `~/.config/niri` (or `$XDG_CONFIG_HOME/niri`) with Dux Shell defaults.
Existing Niri paths and `NIRI_CONFIG` overrides are preserved; image updates
leave user settings alone. To switch an existing setup, run `dms setup`, which
backs up its configuration.

Dux Shell starts through Niri's systemd service, including for users with an
existing Niri configuration. To choose a different shell, run one of these
commands as your desktop user, without sudo:

```bash
ujust niri-shell noctalia
ujust niri-shell dms
ujust niri-shell none
```

The command stops and masks the unselected shell services, and starts the selected
shell immediately if Niri is running. Outside Niri, it saves the choice for the
next Niri login. The selection is per user, survives image updates, and does not
enable either shell for GNOME or KDE sessions. `none` stops both shells and
prevents them from starting; select `dms` or `noctalia` to reverse it.

Your Niri configuration is preserved. The supplied launcher, lock, and other
shell shortcuts call DMS; configure Noctalia shortcuts in your own Niri config
when switching. Remove any custom commands that launch either shell directly;
service masks also block the older default's `systemctl --user start dms.service`
line, but cannot block a direct `dms run` or `noctalia` command.

Each image build uses the installed Niri package's defaults with Dux Shell
integration. Navigation shortcuts and application window rules follow upstream.
**Super+Space** opens the launcher, **Super+Return** opens Foot,
**Super+Ctrl+Comma** opens settings, **Super+Ctrl+V** opens the clipboard,
**Super+E** opens Nautilus on GNOME or Dolphin on KDE, and **Super+Alt+L** locks
the screen. 

Niri uses **oo7** for secrets and selects its Secret portal for sandboxed
applications.
Desktop-specific package additions and removals belong in
[`build_files/packages/gnome.sh`](build_files/packages/gnome.sh) or
[`build_files/packages/kde.sh`](build_files/packages/kde.sh). Most packages remain
in [`build_files/build.sh`](build_files/build.sh). All variants use the same
[`system_files`](system_files) and Dux Shell installer.

## Build locally

Required: `just`, Podman, and standard GNU shell utilities. Disk builds
additionally require privileged rootful Podman and sudo access (or a root shell).
Container builds can use rootless Podman. The recipes do not install host tools.
Run `just lint` with ShellCheck
installed, and `just check` to check Justfile formatting.

```bash
# Default GNOME image: localhost/justin-bazzite-dx-gnome:latest
just build
# KDE image: localhost/justin-bazzite-dx-kde:latest
DESKTOP=kde just build
# NVIDIA Open images: localhost/justin-bazzite-dx-{gnome,kde}-nvidia-open:latest
GPU=nvidia-open just build
DESKTOP=kde GPU=nvidia-open just build

# Existing image/tag positional arguments still work; desktop is optional third.
just build localhost/my-gnome dev
just build localhost/my-kde dev kde
```

Set `DESKTOP=gnome|kde` and `GPU=default|nvidia-open` to choose bases and default
names for all recipes. With neither set, builds use GNOME without the NVIDIA driver.
`IMAGE_NAME`
overrides the default local image name; `DEFAULT_TAG` defaults to `latest`.
An explicit third desktop argument selects the base but leaves your explicit
image name unchanged. Use `just build` so package and initramfs content hashes
are supplied for the bind-mounted build scripts.

### Disk images and VMs

```bash
# Convert the existing local container image.
just build-iso
DESKTOP=kde just build-iso
DESKTOP=kde just build-qcow2
DESKTOP=kde GPU=nvidia-open just build-iso

# Build the container first, then convert it.
DESKTOP=kde just rebuild-iso
just rebuild-qcow2 localhost/my-gnome dev gnome

# qcow2, raw, and iso commands accept the same image/tag/desktop arguments.
DESKTOP=kde just run-vm-qcow2
DESKTOP=kde just run-vm-iso
```

`build-vm`, `rebuild-vm`, and `run-vm` remain aliases for their QCOW2 recipes.
Artifacts are separated by desktop, image name (slashes replaced with `_`), and
tag. For example:

```text
output/gnome/localhost_justin-bazzite-dx-gnome/latest/bootiso/install.iso
output/kde/localhost_justin-bazzite-dx-kde/latest/qcow2/disk.qcow2
output/kde/localhost_justin-bazzite-dx-kde-nvidia-open/latest/bootiso/install.iso
```

`spawn-vm` uses systemd-vmspawn and preserves its first three arguments:
`just spawn-vm 0 qcow2 6G [image] [tag] [desktop]`. The other VM recipes use
QEMU in Podman and require `/dev/kvm`.

Disk builds follow the [Universal Blue image template](https://github.com/ublue-os/image-template):
CI uses its pinned `osbuild/bootc-image-builder-action`, which builds the disk
images and generates checksums. Local Just recipes run the same Bootc Image
Builder container through privileged Podman. Both default to
`quay.io/centos-bootc/bootc-image-builder:latest`; local builds can override that
with `BIB_IMAGE`.
`just build-iso` requests **anaconda-iso**; `iso` remains the friendly recipe name.
The local rootless image is streamed into rootful Podman when needed, without
requiring localhost SSH or Podman scp configuration. A host without working
privileged Podman/sudo can build containers, but cannot run these disk recipes.

Restricted LXC containers may deny the builder's required `devtmpfs` mount even
with `--privileged`. This development LXC does so; both container variants build,
but local ISO generation needs a VM/native host or LXC configuration that permits
that mount. Installing another host package does not resolve this restriction.

### Installer update target

Like the upstream template, we keep separate
[`iso-gnome.toml`](disk_config/iso-gnome.toml) and
[`iso-kde.toml`](disk_config/iso-kde.toml) files, plus matching
[`iso-gnome-nvidia-open.toml`](disk_config/iso-gnome-nvidia-open.toml) and
[`iso-kde-nvidia-open.toml`](disk_config/iso-kde-nvidia-open.toml) files.
All enable installer user and
network configuration: our GNOME base lacks the first-login setup assumed by the
upstream GNOME config. Both local Just recipes and CI select the file for
the requested desktop and GPU. No configuration renderer or Python dependency is needed.

Their Kickstart `bootc switch` commands set the installed system's update source:
GNOME follows `ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:latest`, and KDE follows
`ghcr.io/justinschwerdtfeger/justin-bazzite-dx-kde:latest`. NVIDIA Open installers
follow the corresponding `-gnome-nvidia-open:latest` or `-kde-nvidia-open:latest`
image so updates keep the NVIDIA driver. These targets are fixed
in the selected TOML file, independently of the image name/tag passed to the disk
builder. A local development ISO therefore follows the corresponding published
`latest` image after installation. Edit the selected config's registry target
when publishing a fork or using a different update channel; changing `IMAGE_NAME`
or `DEFAULT_TAG` alone does not change the installer target.

New ISO, QCOW2, and raw deployments install Bazzite's matching GNOME or KDE Flatpak
defaults in the background, starting about two minutes after boot. Setup needs
GitHub and Flathub access; offline boots still reach the desktop. Failed or
interrupted setup retries about every five minutes and after reboot. Downloads may
continue after login. The defaults include Flatpak Firefox alongside this image's
native Firefox package.

Check progress with `journalctl -u justin-flatpak-setup.service` and retry now with
`sudo systemctl start justin-flatpak-setup.service`. Only new deployments get
`/etc/justin-flatpak-setup-pending`; successful setup removes it, so later boots
and updates leave removed apps alone. Existing installations and rebases are not
enrolled by OS image updates. Fixture checks run with
`python3 -B -m unittest discover -s tests -v`.

## CI and build caching

[`build.yml`](.github/workflows/build.yml) builds all four desktop/GPU combinations on amd64.
GNOME publishes to `<repo>-gnome` and `<repo>` from one build; KDE publishes to
`<repo>-kde`. NVIDIA Open images publish to `<repo>-gnome-nvidia-open` and
`<repo>-kde-nvidia-open`, each with its own `-build-cache` package and no alias.
The push step checks that all tags and the default GNOME alias have the
same digest, then signs each published image name. Metadata links still point
to the source repository. Each desktop has a separate cache package; GNOME keeps
`<repo>-build-cache` and KDE keeps `<repo>-kde-build-cache`.
The cache packages must grant this repository's Actions token read/write access.

Only default-branch publishing builds write caches. Same-repository pull requests
can read them; fork pull requests build without reading them. The workflow
checks for newer base images. A daily key refreshes package installation, and a
combined hash of `build_files/build.sh` and **all** desktop package files
invalidates that layer when package settings change. Local Just builds calculate
the same hash. Changes to the shell installer or initramfs script use separate
contexts so they can reuse package installation. Artwork is copied before
dracut runs. Choose **fresh-build** in the container workflow to ignore caches.
Local builds lock the shared package cache and logs while using them, so parallel
desktop builds cannot delete each other's cached RPMs during installation.

Package installs are grouped by repository availability. Each Copr is enabled
only for its own packages, and Terra is disabled for the remaining development
tools. The prebuilt Dux Shell is refreshed after initramfs generation on every
build. The final shell install and `bootc container lint` share a layer. Each
published image digest is signed once for all its tags.

Both desktops include Helium's `helium-bin` RPM from the official
[`imput/helium` Copr](https://helium.surf/download), including its launcher and
icons. Helium updates arrive through image builds; no AppImage is needed.

[`build-disk.yml`](.github/workflows/build-disk.yml) builds QCOW2 and Anaconda ISO
artifacts for both published desktops on amd64, using the explicit `-gnome` and
`-kde` image names. Artifact names and S3 prefixes
include the desktop image name, tag, architecture, and disk type. Disk pull-request
checks use the **already published** `latest` containers, not the pull request's
container changes. Publish both containers before building disks for a new repo.
Same-repository jobs authenticate rootful Podman to read GHCR images. Every disk
artifact includes a checked SHA-256 `-CHECKSUM` file alongside the image.

Choose `anaconda-iso` in the workflow's **disk-type** input to build just
installers. **gpu** defaults to `default`; choose `nvidia-open` for NVIDIA disks
or `all` for both GPU variants. Publish the NVIDIA containers before selecting
them. Disk PR checks continue to use the published default GPU images.
Optional **gnome-digest**, **kde-digest**, **gnome-nvidia-open-digest**, and
**kde-nvidia-open-digest** inputs accept verified
`sha256:...` container digests; without them the workflow uses `latest`.
Each artifact records its source reference in `source-image.txt`.

Fedora 45 ships vendor repository files in `/usr/share/dnf5/repos.d`. Our
container build also copies missing files into `/etc/yum.repos.d` for the disk
builder's DNF4 resolver, preserving existing overrides. After changing this
compatibility setup, rebuild and publish the containers before running disk CI;
disk builds consume the published images.

ISO checks verify BIOS/UEFI boot catalog entries and the embedded desktop update
target, then boot the ISO's own kernel and initrd under QEMU with the ISO attached.
The installer must reach its text installation summary. These checks cover
installer startup, not firmware/GRUB execution or a completed installation.
Boot logs and results are saved as separate `iso-boot-verification` artifacts,
including for failed pull-request checks.

To download an installer, open a successful **Build disk images** workflow run
and select the desktop's `anaconda-iso` artifact. Extract it, run
`sha256sum --check install.iso-CHECKSUM` in its `bootiso` directory, then use
`bootiso/install.iso`. Leave **Upload to S3** disabled for GitHub downloads.

To enable publishing in a fork, generate a Cosign key pair, keep `cosign.pub` in
the repository, and store the unencrypted private key as the `SIGNING_SECRET`
Actions secret. Never commit `cosign.key`. Workflow image names default to your
repository name; adjust local `IMAGE_NAME` and both ISO registry targets for your fork.

Optional S3 uploads use `S3_PROVIDER`, `S3_BUCKET_NAME`, `S3_ACCESS_KEY_ID`,
`S3_SECRET_ACCESS_KEY`, `S3_REGION`, and `S3_ENDPOINT` Actions secrets. Without
S3, disk images are available as Actions artifacts.

## DMS application theming

Both images include `qt5ct`, `qt6ct`, and the Qt5/Qt6 plugins for
[qtengine](https://github.com/kossLAN/qtengine). The container build packages
the pinned 0.2.2 source release against Fedora 45's Qt libraries in a separate
build stage, since the desertedman/qtengine Copr only offers Fedora 44 builds.
The source archive is verified with SHA-256; build dependencies stay out of the
final images. Update `build_files/qtengine/qtengine.spec` and the matching
Containerfile download when changing the pinned release.
The Niri and Dux Shell services select `qtengine` for both Qt versions. It is a
plugin loaded by Qt applications, so there is no `qtengine` command to run.
Enable **Apply Qt Themes** in DMS's **Theme & Colors** settings to generate its
colors. Applications launched directly by Niri or Dux inherit those defaults.

The KDE file picker service uses the `kde` platform theme and Wayland, so it
follows KDE's appearance settings in both Niri and Plasma. On the KDE image,
Niri and Dux also set `XDG_MENU_PREFIX=plasma-` for Dolphin application discovery.
Niri uses the KDE file chooser while retaining GNOME screen sharing.

These are ordinary systemd service overrides. They do not change the user
manager or D-Bus activation environment, and need no logout cleanup. The native
GNOME and Plasma sessions retain their Qt defaults; Dux uses qtengine whenever
its service is started. Separately activated applications use their own service
environment.

To change a service's theme, use `systemctl --user edit niri.service` or
`systemctl --user edit dms.service`, for example:

```ini
[Service]
Environment=QT_QPA_PLATFORMTHEME=kde
Environment=QT_QPA_PLATFORMTHEME_QT6=kde
```

Change both services to keep their launched applications consistent, then log
out and back in. Variables set only in Niri's `environment {}` block do not
reach Dux or portals. Remove old Niri-only assignments from
`~/.config/environment.d/90-dms.conf` if you previously added them there, since
that file applies to other desktops too.

For diagnosis, run `rpm -q qtengine` and `dms doctor` from a Niri terminal. Check
`systemctl --user show niri.service dms.service -p Environment` for the service
defaults. The picker can be inspected with
`systemctl --user cat plasma-xdg-desktop-portal-kde.service`. See the
[DMS application theming guide](https://duxlabs.dev/docs/dankmaterialshell/application-themes/).
