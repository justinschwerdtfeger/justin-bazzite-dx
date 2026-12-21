# justin-bazzite-dx

My personal x86_64 layer on top of [bazzite-dx-niri](https://github.com/justinschwerdtfeger/bazzite-dx-niri).

Everything shared (Niri, upstream Dux Shell, portals, dev tools, `c-development`, first-boot Flatpaks, `ujust` helpers, and ISOs) lives upstream in `bazzite-dx-niri`. This repo stays thin and adds only my personal fork of [Dux Shell](https://github.com/justinschwerdtfeger/dux-shell) (pinned in [versions.env](versions.env)) and the personal host RPMs I want baked into the OS image:

- `chezmoi`, `starship`
- `helium-bin`, `google-chrome-stable` (with `/opt` made a real directory so their payloads persist across updates)
- `vicinae`, `keyd`, `globalprotect-openconnect`

This testing branch adds Dux Files (`dfiles`), Edit (`dedit`), Icons (`dux-icons`) and Greeter (`dms-greeter`). The existing display manager stays enabled. GOP, Calendar and Search come from the base image.

Dux Cast uses Fedora's `libheif-tools` and [Doubletake](https://github.com/omarroth/doubletake), pinned by version and SHA-256 in `versions.env`.

User configs and fast-changing `/etc` tweaks live separately in my [dotfiles](https://github.com/justinschwerdtfeger/dotfiles) (`chezmoi`).

## Variants & Channels

All images publish under `ghcr.io/justinschwerdtfeger`:

| Variant | Base (`bazzite-dx-niri`) | Published image |
| --- | --- | --- |
| `gnome` | `bazzite-dx-niri-gnome:<channel>` | `justin-bazzite-dx-gnome:<channel>` (+ `justin-bazzite-dx:<channel>` alias) |
| `gnome-nvidia` | `bazzite-dx-niri-gnome-nvidia:<channel>` | `justin-bazzite-dx-gnome-nvidia:<channel>` |
| `kde` | `bazzite-dx-niri-kde:<channel>` | `justin-bazzite-dx-kde:<channel>` |
| `kde-nvidia` | `bazzite-dx-niri-kde-nvidia:<channel>` | `justin-bazzite-dx-kde-nvidia:<channel>` |

Two channels mirror `bazzite-dx-niri`:

- **`stable`** (plus `:latest` alias) — built from `main` on top of `bazzite-dx-niri-<variant>:stable`. Existing machines tracking `justin-bazzite-dx:latest` stay on `stable` automatically with normal `sudo bootc upgrade`.
- **`testing`** — built from `testing` (or `main` when `testing` has no unmerged commits) on top of `bazzite-dx-niri-<variant>:testing`.

## Setting up a new machine

1. Install the matching variant from a [bazzite-dx-niri](https://github.com/justinschwerdtfeger/bazzite-dx-niri) ISO.
2. Switch to your matching variant (`gnome`, `gnome-nvidia`, `kde`, or `kde-nvidia`) and channel (`stable` or `testing`), then reboot. This brings in `justin-bazzite-dx.pub` and the scoped signing policy alongside `bazzite-dx-niri`:

```bash
sudo bootc switch ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:stable
```

3. After rebooting, enable signature enforcement for future updates and reboot once more:

```bash
sudo bootc switch --enforce-container-sigpolicy ghcr.io/justinschwerdtfeger/justin-bazzite-dx-gnome:stable
```

*(Note: the inherited `ujust bazzite-dx-niri-switch-channel` recipe switches back to `bazzite-dx-niri`; use Bazzite's updater or `bootc` directly to stay on `justin-bazzite-dx`.)*

## Local checks & CI

```bash
just check                    # lint scripts, keys, and config files
just build                    # build + smoke-test gnome on stable
just build kde-nvidia testing # build another variant/channel
```

[.github/workflows/build.yml](.github/workflows/build.yml) runs daily at `11:05 UTC` (an hour after `bazzite-dx-niri`). It builds and smoke-tests all four variants, signs each digest with Cosign v3 + legacy `.sig` attachments, verifies both signatures, and promotes `:stable` (plus `:latest` alias) and `:testing`.

## License

Licensed under [Apache-2.0](LICENSE). Upstream packages keep their own licenses.
