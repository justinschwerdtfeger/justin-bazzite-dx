_default:
    @just --list

# Build and smoke-test a local x86_64 image (variant: gnome/gnome-nvidia/kde/kde-nvidia, channel: stable/testing).
build $variant="gnome" $channel="stable":
    #!/usr/bin/bash
    set -euo pipefail
    source ./versions.env
    image="localhost/$IMAGE_PREFIX-$variant:local"
    podman build --platform linux/amd64 --pull=always --tag "$image" \
        --build-arg "VARIANT=$variant" --build-arg "BASE_REGISTRY=$REGISTRY" \
        --build-arg "BASE_IMAGE_PREFIX=$BASE_IMAGE_PREFIX" --build-arg "BASE_TAG=$channel" \
        --build-arg "PACKAGE_REFRESH=$(date -u +%Y%m%d)" .
    podman run --rm --pull=never --network=none --entrypoint /usr/bin/bash \
        -v "$PWD/scripts:/checks:ro,Z" "$image" /checks/smoke.sh \
        "$REGISTRY" "$BASE_IMAGE_PREFIX" "$IMAGE_PREFIX" "$variant"

# Check scripts, config files, public keys, and signing policy.
check:
    ./scripts/check.sh
    just --list > /dev/null
