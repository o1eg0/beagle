FROM ubuntu:24.04

RUN apt-get update && apt-get install -y \
    gcc-14 \
    cmake \
    make \
    pkg-config \
    libsodium-dev \
    librocksdb-dev \
    liblz4-dev \
    libcurl4-gnutls-dev \
    libjavascriptcoregtk-4.1-dev \
    libgtest-dev \
    libbenchmark-dev \
    curl \
    nodejs \
    git \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
EXPOSE 8800 8801
