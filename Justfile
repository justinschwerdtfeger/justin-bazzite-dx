# DESKTOP selects defaults; the third positional argument can override it.
export desktop := env("DESKTOP", "gnome")
export image_name := env("IMAGE_NAME", "justin-bazzite-dx-" + desktop)
export default_tag := env("DEFAULT_TAG", "latest")
export bib_image := env("BIB_IMAGE", "ghcr.io/osbuild/bootc-image-builder:latest")

alias build-vm := build-qcow2
alias rebuild-vm := rebuild-qcow2
alias run-vm := run-vm-qcow2

[private]
default:
    @just --list

# Check Just Syntax
[group('Just')]
check:
    #!/usr/bin/bash
    set -euo pipefail
    find . -type f -name "*.just" | while read -r file; do
    	echo "Checking syntax: $file"
    	just --unstable --fmt --check -f "$file"
    done
    echo "Checking syntax: Justfile"
    just --unstable --fmt --check -f Justfile

# Fix Just Syntax
[group('Just')]
fix:
    #!/usr/bin/bash
    set -euo pipefail
    find . -type f -name "*.just" | while read -r file; do
    	echo "Formatting: $file"
    	just --unstable --fmt -f "$file"
    done
    echo "Formatting: Justfile"
    just --unstable --fmt -f Justfile

# Clean Repo
[group('Utility')]
clean:
    #!/usr/bin/bash
    set -eoux pipefail
    rm -rf _build_* _build-* output/

# Sudo Clean Repo
[group('Utility')]
[private]
sudo-clean:
    just sudoif just clean

# sudoif bash function
[group('Utility')]
[private]
sudoif command *args:
    #!/usr/bin/bash
    function sudoif(){
        if [[ "${UID}" -eq 0 ]]; then
            "$@"
        elif [[ "$(command -v sudo)" && -n "${SSH_ASKPASS:-}" ]] && [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]]; then
            /usr/bin/sudo --askpass "$@" || exit 1
        elif [[ "$(command -v sudo)" ]]; then
            /usr/bin/sudo "$@" || exit 1
        else
            exit 1
        fi
    }
    sudoif {{ command }} {{ args }}

# Build an image; existing target_image/tag positions are unchanged.
# Examples: just build; DESKTOP=kde just build; just build my-kde latest kde
build $target_image=image_name $tag=default_tag $variant=desktop:
    #!/usr/bin/env bash
    set -euo pipefail
    case "$variant" in
        gnome|kde) ;;
        *) echo "Unsupported desktop: $variant (expected gnome or kde)" >&2; exit 1 ;;
    esac
    [[ $(uname -m) == x86_64 ]] || { echo "Dux Shell requires x86_64." >&2; exit 1; }

    podman build \
        --platform linux/amd64 \
        --pull=newer \
        --build-arg "DESKTOP=$variant" \
        --build-arg "PACKAGE_REFRESH=$(date -u +%Y%m%d)" \
        --build-arg "DUX_SHELL_REFRESH=$(date -u +%s%N)" \
        --tag "${target_image}:${tag}" \
        .

# BIB runs rootful and must see the local image. A stream avoids SSH/scp setup.
_rootful_load_image $target_image=image_name $tag=default_tag:
    #!/usr/bin/env bash
    set -euo pipefail
    if podman image exists "${target_image}:${tag}"; then
        user_id=$(podman image inspect --format '{{ '{{.Id}}' }}' "${target_image}:${tag}")
        root_id=$(just sudoif podman image inspect --format '{{ '{{.Id}}' }}' "${target_image}:${tag}" 2>/dev/null || true)
        if [[ "$root_id" != "$user_id" ]]; then
            podman save "${target_image}:${tag}" | just sudoif podman load
        fi
    else
        just sudoif podman pull "${target_image}:${tag}"
    fi

# Convert a local image using the template's privileged Bootc Image Builder flow.
_build-bib $target_image $tag $type $config $variant=desktop: (_rootful_load_image target_image tag)
    #!/usr/bin/env bash
    set -euo pipefail
    case "$variant" in
        gnome|kde) ;;
        *) echo "Unsupported desktop: $variant (expected gnome or kde)" >&2; exit 1 ;;
    esac
    [[ $(uname -m) == x86_64 ]] || { echo "Dux Shell requires x86_64." >&2; exit 1; }
    BUILDTMP=$(mktemp -p "${PWD}" -d -t _build-bib.XXXXXXXXXX)
    trap 'just sudoif rm -rf -- "$BUILDTMP"' EXIT
    mkdir -p "$BUILDTMP/output"
    config_path=$(realpath -e "$config")

    bib_args=(
        build "${target_image}:${tag}"
        --type "$type"
        --config /config.toml
        --output /output
        --use-librepo
        --rootfs=btrfs
        --chown "${SUDO_UID:-$(id -u)}:${SUDO_GID:-$(id -g)}"
    )
    if [[ "$type" == anaconda-iso ]]; then
        # Work around bootc-image-builder looking up "bazzite-45" instead of falling back to ID_LIKE=fedora.
        bib_args+=(
            --force-repo=https://dl.fedoraproject.org/pub/fedora/linux/releases/45/Everything/x86_64/os/
            --force-repo=https://dl.fedoraproject.org/pub/fedora/linux/updates/45/Everything/x86_64/
        )
    fi

    just sudoif podman run \
        --rm --privileged --pull=newer --net=host \
        --security-opt label=type:unconfined_t \
        -v "$config_path:/config.toml:ro" \
        -v "$BUILDTMP/output:/output" \
        -v /var/lib/containers/storage:/var/lib/containers/storage \
        "$bib_image" "${bib_args[@]}"

    output_dir="output/$variant/${target_image//\//_}/$tag"
    mkdir -p "$output_dir"
    just sudoif cp -a "$BUILDTMP/output/." "$output_dir/"
    just sudoif chown -R "${SUDO_UID:-$(id -u)}:${SUDO_GID:-$(id -g)}" "$output_dir"
    echo "Artifacts: $output_dir"

_rebuild-bib $target_image $tag $type $config $variant=desktop: (build target_image tag variant) && (_build-bib target_image tag type config variant)

# Existing image/tag positional arguments remain first; desktop is third.
[group('Build Virtual Machine Image')]
build-qcow2 $target_image=("localhost/" + image_name) $tag=default_tag $variant=desktop: && (_build-bib target_image tag "qcow2" "disk_config/disk.toml" variant)

[group('Build Virtual Machine Image')]
build-iso $target_image=("localhost/" + image_name) $tag=default_tag $variant=desktop: && (_build-bib target_image tag "anaconda-iso" ("disk_config/iso-" + variant + ".toml") variant)

[group('Build Virtual Machine Image')]
rebuild-qcow2 $target_image=("localhost/" + image_name) $tag=default_tag $variant=desktop: && (_rebuild-bib target_image tag "qcow2" "disk_config/disk.toml" variant)

[group('Build Virtual Machine Image')]
rebuild-iso $target_image=("localhost/" + image_name) $tag=default_tag $variant=desktop: && (_rebuild-bib target_image tag "anaconda-iso" ("disk_config/iso-" + variant + ".toml") variant)

# Run a virtual machine with the specified image type and configuration
_run-vm $target_image $tag $type $config $variant=desktop:
    #!/usr/bin/bash
    set -eoux pipefail

    # Determine the image file based on the type
    output_dir="output/$variant/${target_image//\//_}/$tag"
    image_file=$(find "$output_dir" -type f -name "*.${type}" 2>/dev/null | head -n 1 || true)

    # Build the image if it does not exist
    if [[ -z "${image_file}" || ! -f "${image_file}" ]]; then
        just "build-${type}" "$target_image" "$tag" "$variant"
        image_file=$(find "$output_dir" -type f -name "*.${type}" | head -n 1)
    fi

    # Determine an available port to use
    port=8006
    while grep -q :${port} <<< "$(ss -tunalp)"; do
        port=$(( port + 1 ))
    done
    echo "Using Port: ${port}"
    echo "Connect to http://localhost:${port}"

    # Set up the arguments for running the VM
    run_args=()
    run_args+=(--rm --privileged)
    run_args+=(--pull=newer)
    run_args+=(--publish "127.0.0.1:${port}:8006")
    run_args+=(--env "CPU_CORES=4")
    run_args+=(--env "RAM_SIZE=8G")
    run_args+=(--env "DISK_SIZE=64G")
    run_args+=(--env "TPM=Y")
    run_args+=(--env "GPU=Y")
    run_args+=(--device=/dev/kvm)
    run_args+=(--volume "${PWD}/${image_file}":"/boot.${type}")
    run_args+=(docker.io/qemux/qemu)

    # Run the VM and open the browser to connect
    (sleep 30 && xdg-open http://localhost:"$port") &
    podman run "${run_args[@]}"

# Run a virtual machine from a QCOW2 image
[group('Run Virtual Machine')]
run-vm-qcow2 $target_image=("localhost/" + image_name) $tag=default_tag $variant=desktop: && (_run-vm target_image tag "qcow2" "disk_config/disk.toml" variant)

# Run a virtual machine from an ISO
[group('Run Virtual Machine')]
run-vm-iso $target_image=("localhost/" + image_name) $tag=default_tag $variant=desktop: && (_run-vm target_image tag "iso" ("disk_config/iso-" + variant + ".toml") variant)

# Runs shellcheck on all Bash scripts
lint:
    #!/usr/bin/env bash
    set -eoux pipefail
    if ! command -v shellcheck &> /dev/null; then
        echo "shellcheck could not be found. Please install it."
        exit 1
    fi
    /usr/bin/find . \( -iname "*.sh" -o -path "./system_files/usr/libexec/*" \) -type f -exec shellcheck "{}" +

# Runs shfmt on all Bash scripts
format:
    #!/usr/bin/env bash
    set -eoux pipefail
    if ! command -v shfmt &> /dev/null; then
        echo "shfmt could not be found. Please install it."
        exit 1
    fi
    /usr/bin/find . \( -iname "*.sh" -o -path "./system_files/usr/libexec/*" \) -type f -exec shfmt --write "{}" ';'
