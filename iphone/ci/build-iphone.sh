#!/bin/bash
# Generals Mobile iPhone - unsigned compile proof (macOS CI or a real Mac).
#
# What this proves: the existing ios-vulkan CMake preset compiles for a real
# iPhone (arm64, iOS 16.0 deployment target, so iPhone X and newer) or for
# the simulator. What it does NOT do: sign anything, make an installable
# IPA, use any secret/Apple ID, or include any game files. Signing and
# packaging stay a later, separate step (scripts/build/ios/package-ios-zh.sh
# upstream, which needs a team id).
#
# Usage: bash build-iphone.sh <preflight|deps|configure|build|all>
# Env:   TARGET=device|simulator   (default device)
#        VCPKG_COMMIT=<sha>        (pinned vcpkg, same as Android build)
set -euo pipefail

TARGET="${TARGET:-device}"
VCPKG_COMMIT="${VCPKG_COMMIT:-42e4e33e1505c9f47b58c21e0f557c1571b751ee}"
ROOT="$(pwd)"
LOG_DIR="${ROOT}/iphone-ci-logs"
mkdir -p "${LOG_DIR}"

log() { echo "==> $*" | tee -a "${LOG_DIR}/iphone-ci.log"; }
die() { echo "ERROR: $*" | tee -a "${LOG_DIR}/iphone-ci.log" >&2; exit 1; }

case "${TARGET}" in
  device)    SYSROOT="iphoneos";        TRIPLET="arm64-ios";           MVK_SLICE="ios-arm64" ;;
  simulator) SYSROOT="iphonesimulator"; TRIPLET="arm64-ios-simulator"; MVK_SLICE="ios-arm64_x86_64-simulator" ;;
  *) die "TARGET must be device or simulator, got: ${TARGET}" ;;
esac

preflight() {
  log "Preflight: target=${TARGET} sysroot=${SYSROOT} triplet=${TRIPLET}"
  [ "$(uname -s)" = "Darwin" ] || die "This needs macOS (Xcode). This machine is $(uname -s); run it on a GitHub macOS runner or a real Mac."
  command -v xcodebuild >/dev/null || die "xcodebuild not found. Install full Xcode first."
  xcodebuild -version | tee -a "${LOG_DIR}/iphone-ci.log"
  xcrun --sdk "${SYSROOT}" --show-sdk-path >/dev/null \
    || die "SDK ${SYSROOT} not found in this Xcode. Pick a runner/Xcode that ships it."
  [ -f "${ROOT}/CMakePresets.json" ] || die "CMakePresets.json not found in ${ROOT}. Run from the game source repo root."
  grep -q '"ios-vulkan"' "${ROOT}/CMakePresets.json" \
    || die "ios-vulkan preset missing from CMakePresets.json. Wrong source tree?"
  log "Preflight OK. No secrets, no signing, no game files are used."
}

deps() {
  log "Installing build tools with Homebrew (only what is missing)"
  command -v brew >/dev/null || die "Homebrew not found. GitHub macOS runners have it; on a real Mac install it first."
  for tool in cmake ninja meson ccache pkgconf; do
    if ! command -v "${tool}" >/dev/null; then
      brew install "${tool}" 2>&1 | tee -a "${LOG_DIR}/deps.log"
    fi
  done

  # vcpkg: pinned commit, full clone (a shallow clone breaks manifest
  # baselines - same warning as docs/port/APPLE_PLATFORMS.md upstream).
  if [ ! -x "${ROOT}/vcpkg/vcpkg" ]; then
    log "Cloning vcpkg at pinned commit ${VCPKG_COMMIT}"
    git clone https://github.com/microsoft/vcpkg "${ROOT}/vcpkg" 2>&1 | tee -a "${LOG_DIR}/deps.log"
    git -C "${ROOT}/vcpkg" checkout "${VCPKG_COMMIT}" 2>&1 | tee -a "${LOG_DIR}/deps.log"
    "${ROOT}/vcpkg/bootstrap-vcpkg.sh" -disableMetrics 2>&1 | tee -a "${LOG_DIR}/deps.log"
  fi
  export VCPKG_ROOT="${ROOT}/vcpkg"

  # MoltenVK: the ios-vulkan preset expects the LunarG Vulkan SDK layout
  # ($VULKAN_SDK/lib/MoltenVK.xcframework/<slice>/libMoltenVK.a).
  # Upstream docs say use the LunarG SDK, not the Homebrew cask, on a real
  # Mac. On CI we try, in order: an already-set VULKAN_SDK, an existing
  # ~/VulkanSDK install, then the Homebrew cask as a last resort. If none
  # gives the exact file the preset needs, stop with a clear message
  # instead of failing later inside CMake with a confusing error.
  if [ -z "${VULKAN_SDK:-}" ]; then
    for cand in "${HOME}"/VulkanSDK/*/macOS /opt/homebrew/Caskroom/vulkan-sdk/latest/VulkanSDK/macOS; do
      if [ -f "${cand}/lib/MoltenVK.xcframework/${MVK_SLICE}/libMoltenVK.a" ]; then
        VULKAN_SDK="${cand}"; break
      fi
    done
  fi
  if [ -z "${VULKAN_SDK:-}" ]; then
    log "No Vulkan SDK found; trying Homebrew cask (CI fallback, verify on first run)"
    brew install --cask vulkan-sdk 2>&1 | tee -a "${LOG_DIR}/deps.log" || true
    for cand in "${HOME}"/VulkanSDK/*/macOS /opt/homebrew/Caskroom/vulkan-sdk/latest/VulkanSDK/macOS; do
      if [ -f "${cand}/lib/MoltenVK.xcframework/${MVK_SLICE}/libMoltenVK.a" ]; then
        VULKAN_SDK="${cand}"; break
      fi
    done
  fi
  [ -n "${VULKAN_SDK:-}" ] && [ -f "${VULKAN_SDK}/lib/MoltenVK.xcframework/${MVK_SLICE}/libMoltenVK.a" ] \
    || die "MoltenVK static lib not found for slice ${MVK_SLICE}. Install the LunarG Vulkan SDK from https://vulkan.lunarg.com/sdk/home and set VULKAN_SDK=\$HOME/VulkanSDK/<version>/macOS, then re-run. This is the one dependency CI cannot guess."
  export VULKAN_SDK
  log "VULKAN_SDK=${VULKAN_SDK}"
  # Persist for the next CI steps (no-op on a real Mac).
  if [ -n "${GITHUB_ENV:-}" ]; then
    echo "VCPKG_ROOT=${VCPKG_ROOT}" >> "${GITHUB_ENV}"
    echo "VULKAN_SDK=${VULKAN_SDK}" >> "${GITHUB_ENV}"
  fi

  # iOS DXVK is built from the fbraz3-dxvk submodule + Patches/dxvk-ios.patch.
  if [ -f "${ROOT}/.gitmodules" ]; then
    git submodule update --init --recursive 2>&1 | tee -a "${LOG_DIR}/deps.log"
  fi
  log "Deps OK"
}

configure() {
  export VCPKG_ROOT="${VCPKG_ROOT:-${ROOT}/vcpkg}"
  [ -n "${VULKAN_SDK:-}" ] || die "VULKAN_SDK is not set. Run the deps step first."
  log "Configuring ios-vulkan preset for ${TARGET} (signing off)"
  # The preset is written for device. For simulator, override sysroot,
  # triplet and the MoltenVK slice; everything else stays identical.
  cmake --preset ios-vulkan \
    -DCMAKE_OSX_SYSROOT="${SYSROOT}" \
    -DVCPKG_TARGET_TRIPLET="${TRIPLET}" \
    -DVulkan_LIBRARY="${VULKAN_SDK}/lib/MoltenVK.xcframework/${MVK_SLICE}/libMoltenVK.a" \
    -DVulkan_MoltenVK_LIBRARY="${VULKAN_SDK}/lib/MoltenVK.xcframework/${MVK_SLICE}/libMoltenVK.a" \
    -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO \
    -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED=NO \
    2>&1 | tee "${LOG_DIR}/configure.log"
  log "Configure OK"
}

build() {
  local jobs
  jobs="$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"
  log "Building z_generals with ${jobs} jobs (unsigned)"
  cmake --build "${ROOT}/build/ios-vulkan" --target z_generals -j "${jobs}" \
    2>&1 | tee "${LOG_DIR}/build.log"
  local bin
  bin="$(find "${ROOT}/build/ios-vulkan" -name z_generals -type f | head -n 1)"
  [ -n "${bin}" ] || die "Build finished but z_generals binary not found under build/ios-vulkan."
  log "Built unsigned binary: ${bin}"
  file "${bin}" | tee -a "${LOG_DIR}/iphone-ci.log" || true
  log "Compile proof done. This binary is NOT signed and cannot install on an iPhone yet."
}

case "${1:-all}" in
  preflight) preflight ;;
  deps)      deps ;;
  configure) configure ;;
  build)     build ;;
  all)       preflight; deps; configure; build ;;
  *) die "Unknown step: $1 (use preflight|deps|configure|build|all)" ;;
esac
