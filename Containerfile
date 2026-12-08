ARG DESKTOP=gnome

# Upstream names KDE's image bazzite-dx; retain GNOME as the default.
FROM ghcr.io/ublue-os/bazzite-dx-gnome:stable-45 AS base-gnome
FROM ghcr.io/ublue-os/bazzite-dx:stable-45 AS base-kde

# No official Fedora 45 or Dux Copr RPM for qtengine exists yet. Build the
# pinned release against Fedora 45's Qt libraries to keep compilers/headers out
# of the final image; drop this stage once an official F45 RPM is published.
FROM registry.fedoraproject.org/fedora:45 AS qtengine_builder
COPY build_files/qtengine/ /tmp/qtengine/
ARG PACKAGE_REFRESH=local
RUN test -n "$PACKAGE_REFRESH" && \
    dnf5 -y --setopt=install_weak_deps=False install rpm-build dnf5-plugins curl && \
    dnf5 -y --setopt=install_weak_deps=False builddep /tmp/qtengine/qtengine.spec && \
    mkdir -p /tmp/qtengine/rpmbuild/SOURCES && \
    curl --fail --location --retry 3 \
      https://github.com/kossLAN/qtengine/archive/167e7d9a27cdc8005ef2bd4d5d317b9da01b853f.tar.gz \
      -o /tmp/qtengine/rpmbuild/SOURCES/qtengine-0.2.2.tar.gz && \
    rpmbuild -bb --define '_topdir /tmp/qtengine/rpmbuild' /tmp/qtengine/qtengine.spec && \
    mkdir /rpms && cp /tmp/qtengine/rpmbuild/RPMS/*/qtengine-0.2.2-*.rpm /rpms/

# Select the desktop base; every customization below is shared.
FROM base-${DESKTOP} AS final
ARG DESKTOP
LABEL io.github.justinschwerdtfeger.desktop="${DESKTOP}"

# Make /opt immutable so RPMs installing there (Google Chrome, Helium) persist across updates.
RUN rm /opt && mkdir /opt

# Copy package scripts and rebuilt QtEngine RPMs so Buildah tracks changes natively.
# CI changes PACKAGE_REFRESH daily so cached installs still pick up repository updates.
ARG PACKAGE_REFRESH=local
COPY build_files/build.sh /ctx/build.sh
COPY build_files/packages /ctx/packages
COPY --from=qtengine_builder /rpms /ctx/qtengine-rpms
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
