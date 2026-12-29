# Flutter 3.50.2 na Debianie 12: build linuksowy notatnika
# (flutter build linux) i paczka .deb (tool/paczka_deb.sh).
FROM docker.io/library/debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl git unzip xz-utils \
       clang cmake ninja-build pkg-config \
       libgtk-3-dev liblzma-dev libstdc++-12-dev \
       dpkg-dev desktop-file-utils file \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 -b 3.50.2 https://github.com/flutter/flutter.git \
       /opt/flutter \
    && git config --global --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN flutter config --no-analytics \
    && flutter precache --linux
