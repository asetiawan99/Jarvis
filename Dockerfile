# Lingkungan build Linux yang bisa diulang untuk Pengingat Pribadi.
#
#   docker build -t jarvis-tahap-a .
#   docker create --name jarvis-apk jarvis-tahap-a
#   docker cp jarvis-apk:/out/app-debug.apk ./build/app-debug.apk
#   docker rm jarvis-apk
#
# Build gagal bila format, analyze, test, atau build APK gagal.

# ---------- Tahap 1: toolchain (Flutter 3.47.4 + Android SDK 36) ----------
FROM ubuntu:24.04 AS toolchain

ARG FLUTTER_VERSION=3.47.4
ARG CMDLINE_TOOLS=13114758
ENV DEBIAN_FRONTEND=noninteractive \
    ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    FLUTTER_HOME=/opt/flutter \
    PUB_CACHE=/opt/pub-cache \
    LANG=C.UTF-8
ENV PATH=$FLUTTER_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils zip openjdk-21-jdk-headless \
 && rm -rf /var/lib/apt/lists/*

RUN mkdir -p $ANDROID_HOME/cmdline-tools \
 && curl -fsSL -o /tmp/cmdline.zip \
      https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS}_latest.zip \
 && unzip -q /tmp/cmdline.zip -d $ANDROID_HOME/cmdline-tools \
 && mv $ANDROID_HOME/cmdline-tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest \
 && rm /tmp/cmdline.zip \
 && yes | sdkmanager --licenses > /dev/null \
 && sdkmanager "platform-tools" "platforms;android-36" "platforms;android-37.0" "build-tools;36.0.0" > /dev/null

RUN git clone --depth 1 --branch ${FLUTTER_VERSION} \
      https://github.com/flutter/flutter.git $FLUTTER_HOME \
 && git config --global --add safe.directory $FLUTTER_HOME \
 && flutter config --no-analytics --no-cli-animations \
 && dart --disable-analytics \
 && flutter precache --android \
 && flutter --version

# ---------- Tahap 2: periksa dan build ----------
FROM toolchain AS build
WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN dart format --output=none --set-exit-if-changed lib test test_screenshots \
 && flutter analyze \
 && flutter test \
 && flutter build apk --debug \
 && mkdir -p /out \
 && cp build/app/outputs/flutter-apk/app-debug.apk /out/app-debug.apk
