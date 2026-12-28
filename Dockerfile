FROM debian:13-slim AS debian-base

FROM debian-base AS builder

# ビルド環境構築
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    make \
    gcc \
    lua5.2 \
    g++ \
    liblua5.2-dev \
    lua-zlib \
    curl \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# EDCBのビルド
ARG EDCB_RELEASE
WORKDIR /tmp
RUN git clone --branch ${EDCB_RELEASE} --depth=1 \
    https://github.com/xtne6f/EDCB.git
WORKDIR /tmp/EDCB/Document/Unix
RUN make -j "$(nproc)" && \
    make install && \
    make extra -j "$(nproc)" && \
    make install_extra && \
    mkdir -p /var/local/edcb && \
    make setup_ini && \
    sed -i -e 's/^ALLOW_SETTING=.*/ALLOW_SETTING=true/' \
        /var/local/edcb/HttpPublic/legacy/util.lua

# EDCB Material WebUIのインストール
ARG EMWUI_COMMIT
WORKDIR /tmp
RUN test -n "${EMWUI_COMMIT}" && \
    git init EDCB_Material_WebUI && \
    cd EDCB_Material_WebUI && \
    git remote add origin https://github.com/EMWUI/EDCB_Material_WebUI.git && \
    git fetch --depth=1 origin "${EMWUI_COMMIT}" && \
    git checkout --detach FETCH_HEAD
WORKDIR /tmp/EDCB_Material_WebUI
COPY scripts/*custom.lua /tmp/
RUN lua5.2 /tmp/install-custom.lua HttpPublic/E3/index.html && \
    lua5.2 /tmp/test-custom.lua HttpPublic/E3/index.html && \
    mkdir -p HttpPublic/E3/custom && \
    cp -r HttpPublic /var/local/edcb/ && \
    cp -r Setting /var/local/edcb/

# BonDriver_LinuxMirakcのビルド
ARG BONDRIVER_COMMIT=8d74b60db5112bf035e5f85f8a182d24f2480c75
WORKDIR /tmp
RUN git init BonDriver_LinuxMirakc && \
    cd BonDriver_LinuxMirakc && \
    git remote add origin https://github.com/msageha/BonDriver_LinuxMirakc.git && \
    git fetch --depth=1 origin "${BONDRIVER_COMMIT}" && \
    git checkout --detach FETCH_HEAD && \
    git submodule update --init --recursive --depth=1
WORKDIR /tmp/BonDriver_LinuxMirakc
RUN make -j "$(nproc)" && \
    cp BonDriver_LinuxMirakc.so /usr/local/lib/edcb/ && \
    cp BonDriver_LinuxMirakc.so.ini_sample \
        /usr/local/lib/edcb/BonDriver_LinuxMirakc.so.ini

FROM debian-base AS runtime

# ランタイム依存関係のみインストール
RUN set -e; \
    set --; \
    if [ "$(dpkg --print-architecture)" = amd64 ]; then \
        sed -i 's/^Components: main$/Components: main non-free/' /etc/apt/sources.list.d/debian.sources; \
        set -- intel-media-va-driver-non-free libmfx-gen1.2; \
    fi; \
    apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
    liblua5.2-dev \
    lua-zlib \
    procps \
    "$@" \
    ffmpeg \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# ビルドステージから必要なファイルをコピー
COPY --from=builder /usr/local/bin/ /usr/local/bin/
COPY --from=builder /usr/local/lib/edcb/ /usr/local/lib/edcb/
RUN mkdir -p /var/local/edcb && \
    chmod 777 /var/local/edcb
COPY --from=builder /var/local/edcb/ /var/local/edcb/

# 地上波のみの BonDriver_LinuxMirakc_T と BS/CSのみのBonDriver_LinuxMirakc_S という（仮想）BonDriverに分割する作業を行います
# https://www.megadriver.info/2025/06/bondriver_linuxmirakc-%E3%81%AE%E4%BD%BF%E7%94%A8%E6%96%B9%E6%B3%95/
RUN ln -s /usr/local/lib/edcb/BonDriver_LinuxMirakc.so /usr/local/lib/edcb/BonDriver_LinuxMirakc_T.so
RUN ln -s /usr/local/lib/edcb/BonDriver_LinuxMirakc.so /usr/local/lib/edcb/BonDriver_LinuxMirakc_S.so
RUN ln -s /usr/local/lib/edcb/BonDriver_LinuxMirakc.so.ini /usr/local/lib/edcb/BonDriver_LinuxMirakc_T.so.ini
RUN ln -s /usr/local/lib/edcb/BonDriver_LinuxMirakc.so.ini /usr/local/lib/edcb/BonDriver_LinuxMirakc_S.so.ini

# デバッグ用に移動しておく
WORKDIR /var/local/edcb

# entrypoint.shをコピーして実行権限付与
COPY ./entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

CMD [ "/usr/local/bin/entrypoint.sh" ]
