ARG DESKTOP=gnome

# Upstream names KDE's image bazzite-dx; retain GNOME as the default.
FROM ghcr.io/ublue-os/bazzite-dx-gnome:stable-45 AS base-gnome
FROM ghcr.io/ublue-os/bazzite-dx:stable-45 AS base-kde

# Select the desktop base; every customization below is shared.
FROM base-${DESKTOP} AS final
ARG DESKTOP
LABEL io.github.justinschwerdtfeger.desktop="${DESKTOP}"

# Make /opt immutable so RPMs installing there (Google Chrome, Helium) persist across updates.
RUN rm /opt && mkdir /opt

# Copy package scripts so Buildah tracks changes natively.
# CI changes PACKAGE_REFRESH daily so cached installs still pick up repository updates.
ARG PACKAGE_REFRESH=local
COPY build_files/build.sh /ctx/build.sh
COPY build_files/packages /ctx/packages
RUN --mount=type=cache,dst=/var/cache,sharing=locked \
    --mount=type=cache,dst=/var/log,sharing=locked \
    --mount=type=tmpfs,dst=/tmp \
    test -n "$PACKAGE_REFRESH" && bash /ctx/build.sh && rm -rf /ctx

# Copy custom system files before dracut so Plymouth artwork lands in the initramfs.
COPY system_files /

COPY build_files/build-initramfs.sh /ctx/build-initramfs.sh
RUN --mount=type=cache,dst=/var/cache,sharing=locked \
    --mount=type=cache,dst=/var/log,sharing=locked \
    --mount=type=tmpfs,dst=/tmp \
    bash /ctx/build-initramfs.sh && rm -rf /ctx

# Refresh the prebuilt Dux Shell after dracut so it doesn't invalidate the initramfs.
# Lint in the same RUN to avoid another filesystem scan/commit of the OS image.
ARG DUX_SHELL_REFRESH=local
COPY build_files/install-dux-shell.sh /ctx/install-dux-shell.sh
RUN --mount=type=tmpfs,dst=/tmp \
    test -n "$DUX_SHELL_REFRESH" && bash /ctx/install-dux-shell.sh && \
    rm -rf /ctx && \
    bootc container lint
