#!/usr/bin/env bash
# Cross-build static CMake + Ninja for Android (aarch64-linux-android).
# Run build-openssl.sh first (CMake's bundled curl links the OpenSSL it produces).
set -euo pipefail

ROOTDIR="${ROOTDIR:-$PWD}"
: "${TARGET:?set TARGET}" "${CMAKE_VERSION:?set CMAKE_VERSION}" "${NINJA_VERSION:?set NINJA_VERSION}" "${NDK_VERSION:?set NDK_VERSION}"
NDK_REVISION="${NDK_REVISION:-}"
ARCH="${TARGET%%-*}"
EXTRAS_DIR="$ROOTDIR/extras"
BUILD_DIR="$ROOTDIR/build"
INSTALL_DIR="$ROOTDIR/install"
cd "$ROOTDIR"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

unpack() {
  case "$1" in
    *.tar.gz|*.tgz) tar -xzf "$1" -C "$2" ;;
    *.tar.xz)       tar -xJf "$1" -C "$2" ;;
    *.tar.bz2)      tar -xjf "$1" -C "$2" ;;
    *.zip)          unzip -qq -o "$1" -d "$2" ;;
    *) echo "unpack: don't know how to unpack $1" >&2; return 1 ;;
  esac
}

fetch_unpack() {
  local url="$1" archive="$2" dest="${3:-.}" i=0
  mkdir -p "$dest"
  while :; do
    rm -f "$archive" "$archive.aria2"
    if fetch --dir="$(dirname "$archive")" -o "$(basename "$archive")" "$url" \
       && unpack "$archive" "$dest"; then
      rm -f "$archive"
      return 0
    fi
    i=$((i + 1))
    [ "$i" -ge 5 ] && { echo "fetch_unpack: $url still incomplete after $i attempts" >&2; return 1; }
    echo "fetch_unpack: $(basename "$archive") came down incomplete, retry $i/5 in $((5 * i))s..." >&2
    sleep $((5 * i))
  done
}

API="${ANDROID_PLATFORM:-24}"
NDK_NAME="android-ndk-r${NDK_VERSION}${NDK_REVISION}"
NDK_DIR="$ROOTDIR/$NDK_NAME"
if [ ! -d "$NDK_DIR" ]; then
  log "Downloading official NDK ($NDK_NAME)"
  fetch_unpack "https://dl.google.com/android/repository/${NDK_NAME}-linux.zip" "$ROOTDIR/ndk.zip" "$ROOTDIR"
fi

TC="$NDK_DIR/toolchains/llvm/prebuilt/linux-x86_64"
CROSS_CC="$TC/bin/${TARGET}${API}-clang"
CROSS_CXX="${CROSS_CC}++"
CROSS_LD="$TC/bin/ld"
CROSS_AR="$TC/bin/llvm-ar"
CROSS_RANLIB="$TC/bin/llvm-ranlib"
CROSS_STRIP="$TC/bin/llvm-strip"
CROSS_OBJCOPY="$TC/bin/llvm-objcopy"
TARGET_OS=Linux

CROSS_C_FLAGS="-I$ROOTDIR/patches/cmake -include $ROOTDIR/patches/cmake/android_compat.h -static"
CROSS_CXX_FLAGS="$CROSS_C_FLAGS"
CROSS_LINKER_FLAGS="-static -Wl,-z,max-page-size=16384"

log "Building bionic TLS alignment stub"
mkdir -p "$BUILD_DIR"
"$CROSS_CC" -c "$ROOTDIR/patches/cmake/bionic_tls_align.S" -o "$BUILD_DIR/bionic_tls_align.o"
CROSS_LINKER_FLAGS="$CROSS_LINKER_FLAGS $BUILD_DIR/bionic_tls_align.o"

log "Building bionic madvise wrap for older kernel compatibility"
"$CROSS_CC" -O2 -c "$ROOTDIR/patches/cmake/bionic_wipeonfork_compat.c" -o "$BUILD_DIR/bionic_wipeonfork_compat.o"
CROSS_LINKER_FLAGS="$CROSS_LINKER_FLAGS $BUILD_DIR/bionic_wipeonfork_compat.o -Wl,--wrap=madvise"

if [ -d "$INSTALL_DIR/$CMAKE_VERSION-$TARGET" ]; then
  log "CMake/Ninja already built for $TARGET"
  exit 0
fi

clone_repo() {
  local repo_url="$1" branch="$2" dir="$3"
  [ -d "$dir" ] || git clone --quiet --branch "$branch" --depth 1 "$repo_url" "$dir"
}

build_project() {
  local name="$1" src_dir="$2" build_dir="$3" install_dir="$4"
  log "Configuring $name ($TARGET)"
  local cmake_flags=(
    -DCMAKE_CROSSCOMPILING=True
    -DCMAKE_BUILD_TYPE=MinSizeRel
    -DCMAKE_PREFIX_PATH="$EXTRAS_DIR"
    -DCMAKE_SYSTEM_PROCESSOR="$ARCH"
    -DCMAKE_SYSTEM_NAME="$TARGET_OS"
    -DCMAKE_C_COMPILER="$CROSS_CC"
    -DCMAKE_CXX_COMPILER="$CROSS_CXX"
    -DCMAKE_ASM_COMPILER="$CROSS_CC"
    -DCMAKE_LINKER="$CROSS_LD"
    -DCMAKE_OBJCOPY="$CROSS_OBJCOPY"
    -DCMAKE_AR="$CROSS_AR"
    -DCMAKE_RANLIB="$CROSS_RANLIB"
    -DCMAKE_C_COMPILER_AR="$CROSS_AR"
    -DCMAKE_CXX_COMPILER_AR="$CROSS_AR"
    -DCMAKE_C_COMPILER_RANLIB="$CROSS_RANLIB"
    -DCMAKE_CXX_COMPILER_RANLIB="$CROSS_RANLIB"
    -DCMAKE_STRIP="$CROSS_STRIP"
    -DCMAKE_C_FLAGS="$CROSS_C_FLAGS -Wno-unused-command-line-argument"
    -DCMAKE_CXX_FLAGS="$CROSS_CXX_FLAGS -Wno-unused-command-line-argument"
    -DCMAKE_EXE_LINKER_FLAGS="$CROSS_LINKER_FLAGS"
    -DCMAKE_INSTALL_PREFIX="$install_dir"
    -DBUILD_TESTING=OFF
    -DHAVE_GLIBC_STRERROR_R=0
    -G Ninja
  )
  if [ "$name" = CMake ]; then
    cmake_flags+=(
      -DBUILD_SHARED_LIBS=OFF
      -DHAVE_POSIX_STRERROR_R=1 -DHAVE_POSIX_STRERROR_R__TRYRUN_OUTPUT=""
      -DHAVE_POLL_FINE_EXITCODE=1
      -DKWSYS_LFS_WORKS=1 -DKWSYS_LFS_WORKS__TRYRUN_OUTPUT=""
      -DHAVE_FSETXATTR_5=1 -DHAVE_FSETXATTR_5__TRYRUN_OUTPUT=""
      -DHAVE_FSETXATTR_6=1 -DHAVE_FSETXATTR_6__TRYRUN_OUTPUT=""
      -DCMAKE_USE_OPENSSL=ON
      -DCMAKE_USE_SYSTEM_CURL=OFF -DCMAKE_USE_SYSTEM_ZLIB=OFF
      -DCMAKE_USE_SYSTEM_KWIML=OFF -DCMAKE_USE_SYSTEM_LIBRHASH=OFF
      -DCMAKE_USE_SYSTEM_EXPAT=OFF -DCMAKE_USE_SYSTEM_BZIP2=OFF
      -DCMAKE_USE_SYSTEM_ZSTD=OFF -DCMAKE_USE_SYSTEM_LIBLZMA=OFF
      -DCMAKE_USE_SYSTEM_LIBARCHIVE=OFF -DCMAKE_USE_SYSTEM_JSONCPP=OFF
      -DCMAKE_USE_SYSTEM_LIBUV=OFF -DCMAKE_USE_SYSTEM_FORM=OFF
      -DCMAKE_USE_SYSTEM_CPPDAP=OFF
      -DHAVE_FCHDIR=ON -DHAVE_PIPE=ON -DHAVE_POSIX_SPAWNP=ON
      -DHAVE_FUTIMESAT=OFF -DHAVE_LUTIMES=OFF -DHAVE_NL_LANGINFO=OFF
      -DHAVE_LCHMOD=OFF -DHAVE_MEMMOVE=ON -DHAVE_MEMSET_EXPLICIT=OFF
    )
  fi
  if ! cmake -B "$build_dir" -S "$src_dir" "${cmake_flags[@]}"; then
    for l in "$build_dir/CMakeFiles/CMakeError.log" "$build_dir/CMakeFiles/CMakeConfigureLog.yaml"; do
      [ -f "$l" ] || continue
      log "--- $l ---"
      tail -n 200 "$l"
    done
    exit 1
  fi
  log "Building $name"
  ninja -C "$build_dir" -j"$(nproc)"
  ninja -C "$build_dir" install
}

clone_repo "https://github.com/Kitware/CMake.git" "v$CMAKE_VERSION" "$ROOTDIR/cmake-$CMAKE_VERSION"

# cmCurl.cxx: probe Termux & Android CA certificate locations
sed -i '0,/^  std::string e;$/s@^  std::string e;$@  std::string e;\n#if !defined(CMAKE_USE_SYSTEM_CURL) \&\& !defined(CURL_CA_BUNDLE) \&\& !defined(CURL_CA_PATH)\n  std::string extra_ca;\n  bool extra_ca_dir = false;\n  {\n    std::string termux_ca;\n    if (cmSystemTools::GetEnv("HOME", termux_ca)) {\n      termux_ca += "/../usr/etc/tls/cert.pem";\n    }\n    const char* const cands[] = { termux_ca.c_str(), "/etc/ssl/cert.pem",\n      "/system/etc/security/cacerts" };\n    for (size_t i = 0; i < sizeof(cands) / sizeof(cands[0]) \&\& extra_ca.empty(); ++i) {\n      if (*cands[i] \&\& cmSystemTools::FileExists(cands[i])) {\n        extra_ca = cands[i];\n        extra_ca_dir = cmSystemTools::FileIsDirectory(extra_ca);\n      }\n    }\n  }\n#endif@' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Source/cmCurl.cxx" || true
sed -i 's@^#\( *\)define CMAKE_CAFILE_FEDORA@  else if (!extra_ca.empty()) {\n    ::CURLcode res = ::curl_easy_setopt(\n      curl, extra_ca_dir ? CURLOPT_CAPATH : CURLOPT_CAINFO, extra_ca.c_str());\n    check_curl_result(res, "Unable to set TLS/SSL Verify CAINFO: ");\n  }\n#\1define CMAKE_CAFILE_FEDORA@' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Source/cmCurl.cxx" || true

# cmlibarchive: rename fallback arc4random_buf (bionic declares it since API 21).
# Also allow building without iconv on API 24 (Android 7+): bionic only added
# iconv_open in API 28, and cmlibarchive still guards iconv calls with
# #ifdef HAVE_ICONV (falling back to UTF-8/ASCII pass-through).
_la="$ROOTDIR/cmake-$CMAKE_VERSION/Utilities/cmlibarchive/libarchive"
sed -i 's@^static void arc4random_buf(void \*, size_t);@static void la_arc4random_buf(void *, size_t);\n#define arc4random_buf la_arc4random_buf@' \
    "$_la/archive_random.c" 2>/dev/null || true
sed -i 's/FATAL_ERROR "iconv is required, but was not found\."/STATUS "iconv not found; building without iconv"/' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Utilities/cmlibarchive/CMakeLists.txt" 2>/dev/null || true

# cmlibuv & cmAffinity: Android bionic carve-outs
sed -i 's/#if defined(__linux__) || defined(__FreeBSD__)/#if (defined(__linux__) || defined(__FreeBSD__)) \&\& !defined(__ANDROID__)/' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Utilities/cmlibuv/src/unix/process.c" || true
sed -i 's@^#  elif defined(__linux__) || defined(__FreeBSD__)$@#  elif (defined(__linux__) \&\& !defined(__ANDROID__)) || defined(__FreeBSD__)@' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Source/cmAffinity.cxx" 2>/dev/null || true

_uvcml="$ROOTDIR/cmake-$CMAKE_VERSION/Utilities/cmlibuv/CMakeLists.txt"
sed -i 's/list(APPEND uv_libraries dl rt)/list(APPEND uv_libraries dl)/' "$_uvcml" || true
_uvepoll=src/unix/epoll.c
grep -q "$_uvepoll" "$_uvcml" || _uvepoll=src/unix/linux-core.c
sed -i "s#$_uvepoll#src/unix/pthread-fixes.c\n    $_uvepoll#" "$_uvcml" || true

# CMakeDetermineSystem.cmake: guard $PREFIX/include/android/api-level.h read
sed -i 's#set(_ANDROID_API_LEVEL_H $ENV{PREFIX}/include/android/api-level.h)#set(_ANDROID_PREFIX "$ENV{PREFIX}")\n        if(NOT _ANDROID_PREFIX)\n          get_filename_component(_ANDROID_PREFIX "${CMAKE_ROOT}/../.." ABSOLUTE)\n        endif()\n        set(_ANDROID_API_LEVEL_H "${_ANDROID_PREFIX}/include/android/api-level.h")#' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Modules/CMakeDetermineSystem.cmake" || true
sed -i 's#file(READ ${_ANDROID_API_LEVEL_H} _ANDROID_API_LEVEL_H_CONTENT)#if(EXISTS "${_ANDROID_API_LEVEL_H}")\n          file(READ "${_ANDROID_API_LEVEL_H}" _ANDROID_API_LEVEL_H_CONTENT)\n        endif()#' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Modules/CMakeDetermineSystem.cmake" || true
sed -i 's#unset(_ANDROID_API_LEVEL_H)#unset(_ANDROID_PREFIX)\n        unset(_ANDROID_API_LEVEL_H)#' \
    "$ROOTDIR/cmake-$CMAKE_VERSION/Modules/CMakeDetermineSystem.cmake" || true

clone_repo "https://github.com/ninja-build/ninja.git" "v$NINJA_VERSION" "$ROOTDIR/ninja-$NINJA_VERSION"

build_project CMake "$ROOTDIR/cmake-$CMAKE_VERSION" \
    "$BUILD_DIR/cmake-$CMAKE_VERSION-$TARGET" "$BUILD_DIR/binary-cmake-$CMAKE_VERSION-$TARGET"

build_project Ninja "$ROOTDIR/ninja-$NINJA_VERSION" \
    "$BUILD_DIR/ninja-$CMAKE_VERSION-$TARGET" "$BUILD_DIR/binary-ninja-$CMAKE_VERSION-$TARGET"

log "Merging Ninja into the CMake install tree"
mkdir -p "$INSTALL_DIR/$CMAKE_VERSION-$TARGET"
for d in "$BUILD_DIR/binary-cmake-$CMAKE_VERSION-$TARGET" "$BUILD_DIR/binary-ninja-$CMAKE_VERSION-$TARGET"; do
  cp -R "$d"/. "$INSTALL_DIR/$CMAKE_VERSION-$TARGET"
done
log "Done -> $INSTALL_DIR/$CMAKE_VERSION-$TARGET"
