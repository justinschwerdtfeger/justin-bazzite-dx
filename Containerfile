ARG VARIANT=gnome
ARG BASE_REGISTRY=ghcr.io/justinschwerdtfeger
ARG BASE_IMAGE_PREFIX=bazzite-dx-niri
ARG BASE_TAG=stable
FROM ${BASE_REGISTRY}/${BASE_IMAGE_PREFIX}-${VARIANT}:${BASE_TAG}

# Keep browser RPM payloads in the image instead of /var/opt.
RUN if [ -L /opt ]; then rm /opt; fi && mkdir -p /opt
COPY versions.env /ctx/versions.env
COPY build_files /ctx/build_files
COPY system_files /
ARG PACKAGE_REFRESH=local
RUN --mount=type=cache,dst=/var/cache,sharing=locked \
    --mount=type=cache,dst=/var/log,sharing=locked \
    --mount=type=tmpfs,dst=/tmp \
    test -n "$PACKAGE_REFRESH" && bash /ctx/build_files/build.sh && \
    rm -rf /ctx && bootc container lint
