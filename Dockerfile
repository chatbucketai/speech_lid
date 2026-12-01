# Stage 1: install the Python packages (prebuilt wheels only) into /deps.
FROM cgr.dev/chainguard/wolfi-base AS build
RUN apk add --no-cache python-3.13 py3.13-pip
COPY requirements.txt .
RUN python3.13 -m venv /tmp/pip \
 && /tmp/pip/bin/pip install --no-cache-dir --only-binary=:all: --target /deps -r requirements.txt \
 && find /deps -depth -type d -name tests -exec rm -rf {} +

# Stage 2: a root filesystem holding only Wolfi's Python 3.13 and what it
# links against - no shell, no package manager.
FROM cgr.dev/chainguard/wolfi-base AS rootfs
RUN apk add --no-cache --initdb --root /rootfs \
        --keys-dir /etc/apk/keys --repositories-file /etc/apk/repositories \
        python-3.13 ca-certificates-bundle tzdata \
 && rm -rf /rootfs/var/cache/apk \
 && mkdir -p -m 1777 /rootfs/tmp

# Stage 3: distroless-style runtime, non-root user 65532. The model ships
# inside lid9/models.
FROM scratch
COPY --from=rootfs /rootfs /
ENV PATH=/usr/bin \
    PYTHONPATH=/deps \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    S2T_PORT=8000
COPY --from=build /deps /deps
WORKDIR /srv
COPY lid9/__init__.py ./lid9/
COPY lid9/models/lid.onnx ./lid9/models/
COPY auth.py server.py ./
USER 65532:65532
EXPOSE 8000
ENTRYPOINT ["python3.13", "server.py"]
