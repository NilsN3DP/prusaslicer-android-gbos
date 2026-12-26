#!/bin/bash
# Android-specific source adjustments, applied to the build copy (idempotent).
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC=${1:-/work/PrusaSlicer-android}
cd "$SRC"
trap 'echo "apply-patches.sh: line $LINENO failed: upstream changed, adapt this patch" >&2' ERR

# ---------------------------------------------------------------------------------------------
# Main build: Android = SDL platform + OpenGL ES instead of wxWidgets + desktop GL
# ---------------------------------------------------------------------------------------------

if ! grep -q 'SLIC3R_ANDROID_PORT_DIR' CMakeLists.txt; then
  perl -0pi -e 's/\nset\(SLIC3R_YAML /\nif (ANDROID)\n    # Android port: SDL + OpenGL ES, see SLIC3R_ANDROID_PORT_DIR\n    set(SLIC3R_OPENGL_ES ON)\n    set(SLIC3R_ENABLE_WEBKIT OFF)\n    set(SLIC3R_BUILD_TESTS OFF)\n    set(SLIC3R_ANDROID_PORT_DIR "" CACHE PATH "Directory with the Android platform sources")\n    add_compile_definitions(SLIC3R_OPENGL_ES=1 IMGUI_IMPL_OPENGL_ES3)\nendif ()\n\nset(SLIC3R_YAML /' CMakeLists.txt
fi
grep -q 'SLIC3R_ANDROID_PORT_DIR' CMakeLists.txt

# bionic has no separate libpthread
if ! grep -q 'android: no libpthread' CMakeLists.txt; then
  perl -0pi -e 's/(\n(\s*)set\(_sys_libs dl pthread\))/$1\n$2if (ANDROID) # android: no libpthread\n$2    set(_sys_libs dl)\n$2endif ()/' CMakeLists.txt
fi
grep -q 'android: no libpthread' CMakeLists.txt

if ! grep -q 'GLESv3' cmake/modules/GlobalDependencies.cmake; then
  perl -0pi -e 's/\nif\(SLIC3R_GUI\)\n(\s*)set\(OpenGL_GL_PREFERENCE "LEGACY"\)/\nif (SLIC3R_GUI AND ANDROID)\n    add_library(PlatformGL INTERFACE)\n    target_include_directories(PlatformGL INTERFACE \${SLIC3R_ANDROID_PORT_DIR}\/slic3r-platform-sdl\/gles-compat)\n    target_link_libraries(PlatformGL INTERFACE GLESv3 EGL)\n    target_compile_definitions(PlatformGL INTERFACE SLIC3R_OPENGL_ES=1)\nelseif(SLIC3R_GUI)\n$1set(OpenGL_GL_PREFERENCE "LEGACY")/' cmake/modules/GlobalDependencies.cmake
fi
grep -q 'GLESv3' cmake/modules/GlobalDependencies.cmake

if ! grep -q 'SLIC3R_ANDROID_PORT_DIR' src/CMakeLists.txt; then
  perl -0pi -e 's/(\n\s*)add_subdirectory\(slic3r-app-cli\)\s*\n\s*add_subdirectory\(slic3r-app-launcher\)\s*\n/$1if (NOT ANDROID)$1    add_subdirectory(slic3r-app-cli)$1    add_subdirectory(slic3r-app-launcher)$1endif ()\n/; s/\n(\s*)if \(NOT EMSCRIPTEN\)\n(\s*)add_subdirectory\(slic3r-platform-wx\)/\n$1if (ANDROID)\n$2add_subdirectory(\${SLIC3R_ANDROID_PORT_DIR}\/slic3r-platform-sdl \${CMAKE_BINARY_DIR}\/slic3r-platform-sdl)\n$2add_subdirectory(\${SLIC3R_ANDROID_PORT_DIR}\/slic3r-app-android \${CMAKE_BINARY_DIR}\/slic3r-app-android)\n$1elseif (NOT EMSCRIPTEN)\n$2add_subdirectory(slic3r-platform-wx)/' src/CMakeLists.txt
fi
grep -q 'slic3r-app-android' src/CMakeLists.txt

if ! grep -q 'slic3r-shared-android' src/slic3r-shared/CMakeLists.txt; then
  perl -0pi -e 's/\nelseif \(CMAKE_SYSTEM_NAME STREQUAL "Linux"\)\n(\s*)list\(APPEND SLIC3R_SHARED_FILES\n(\s*)src\/Slic3r\/Biz\/SHA256Linux.cpp/\nelseif (ANDROID)\n$1list(APPEND SLIC3R_SHARED_FILES\n$2src\/Slic3r\/Biz\/SHA256Linux.cpp\n$2\${SLIC3R_ANDROID_PORT_DIR}\/slic3r-shared-android\/AppInstanceMessageHandlerFactoryAndroid.cpp\n$2include\/Slic3r\/Biz\/AppInstance\/SingleInstanceCheckerLock.hpp\n$2src\/Slic3r\/Biz\/AppInstance\/SingleInstanceCheckerLock.cpp\n$2src\/Slic3r\/Biz\/RemovableDrive\/RemovableDriveServiceLinux.cpp\n$2src\/Slic3r\/Biz\/RemovableDrive\/RemovableDriveMonitorLinux.hpp\n$2src\/Slic3r\/Biz\/RemovableDrive\/RemovableDriveMonitorLinux.cpp\n$1)\nelseif (CMAKE_SYSTEM_NAME STREQUAL "Linux")\n$1list(APPEND SLIC3R_SHARED_FILES\n$2src\/Slic3r\/Biz\/SHA256Linux.cpp/' src/slic3r-shared/CMakeLists.txt
fi
grep -q 'slic3r-shared-android' src/slic3r-shared/CMakeLists.txt

# ---------------------------------------------------------------------------------------------
# Sources: Prusa's OpenGL ES branches (never compiled upstream) and clang-vs-gcc strictness
# ---------------------------------------------------------------------------------------------
# clang (NDK r27, clang 18) has no CTAD for alias templates and is stricter about constexpr
sed -i 's/return unexpected{s.error()};/return ResultError{s.error()};/' src/slic3r-shared/src/Slic3r/Biz/Yaml/Yaml.hpp
grep -q 'return ResultError{s.error()};' src/slic3r-shared/src/Slic3r/Biz/Yaml/Yaml.hpp
sed -i 's/const constexpr Settings ARRANGE_SETTINGS{/const Settings ARRANGE_SETTINGS{/' src/slic3r-shared/src/Slic3r/Biz/ArrangeInteractor.cpp
grep -q '^ *const Settings ARRANGE_SETTINGS{' src/slic3r-shared/src/Slic3r/Biz/ArrangeInteractor.cpp
sed -i 's/std::initializer_list{_u8L("Fast geometry"),/std::initializer_list<std::string>{_u8L("Fast geometry"),/' src/slic3r-shared/src/Slic3r/App/Plater/ArrangeDialog.cpp
grep -q 'std::initializer_list<std::string>{_u8L("Fast geometry")' src/slic3r-shared/src/Slic3r/App/Plater/ArrangeDialog.cpp
# Report incomplete framebuffers in release builds too (only a DEBUG_ASSERT upstream)
FBGL=src/slic3r-render/src/Slic3r/App/Render/Framebuffer_gl.cpp
if ! grep -q 'android: framebuffer status' "$FBGL"; then
  perl -0pi -e 's/DEBUG_ASSERT\(glCheckFramebufferStatus\(self.m_target\) == GL_FRAMEBUFFER_COMPLETE\);/if (const GLenum status = glCheckFramebufferStatus(self.m_target); status != GL_FRAMEBUFFER_COMPLETE) \/\/ android: framebuffer status\n        SPDLOG_ERROR("Framebuffer {}x{} incomplete: 0x{:04x} (color attachments: {}, depth: {}, samples: {})", data.width, data.height, status, data.color_attachments.size(), data.depth, self.num_samples);/' "$FBGL"
  grep -q 'Slic3r/Log.hpp' "$FBGL" || sed -i '0,/^#include/s//#include "Slic3r\/Log.hpp"\n#include/' "$FBGL"
fi
grep -q 'android: framebuffer status' "$FBGL"

# HTTPS on Android: use the CA bundle the app builds from the system store (SSL_CERT_FILE)
HC=src/slic3r-shared/src/Slic3r/Biz/Network/HttpCurl.cpp
if ! grep -q 'android: CA bundle' "$HC"; then
  perl -0pi -e 's/(\n(\s*)::curl_easy_setopt\(m_curl.get\(\), CURLOPT_HTTP_VERSION, CURL_HTTP_VERSION_1_1\);)/$1\n#ifdef __ANDROID__ \/\/ android: CA bundle\n$2if (const char* ca_bundle = ::getenv("SSL_CERT_FILE"))\n$2    ::curl_easy_setopt(m_curl.get(), CURLOPT_CAINFO, ca_bundle);\n#endif/' "$HC"
fi
grep -q 'android: CA bundle' "$HC"

# The bed texture is compressed to S3TC (DXT), which OpenGL ES lacks: keep it uncompressed
sed -i 's|^\(\s*\)opts.compressed = true;$|\1opts.compressed = false; // android: no S3TC in OpenGL ES|' src/slic3r-shared/src/Slic3r/App/Scene/BedRenderHelper.cpp
grep -q 'android: no S3TC' src/slic3r-shared/src/Slic3r/App/Scene/BedRenderHelper.cpp

# Prusa Account / Connect: slic3r-shared gates them on SLIC3R_HAS_WEBKIT; Android has its WebView
if ! grep -q 'android: WebView counts as webkit' src/slic3r-shared/CMakeLists.txt; then
  perl -0pi -e 's/\nif \(SLIC3R_ENABLE_WEBKIT\)\n(\s*)target_compile_definitions\(slic3r-shared PRIVATE SLIC3R_HAS_WEBKIT\)\nendif\(\)/\nif (SLIC3R_ENABLE_WEBKIT OR ANDROID) # android: WebView counts as webkit\n$1target_compile_definitions(slic3r-shared PRIVATE SLIC3R_HAS_WEBKIT)\nendif()/' src/slic3r-shared/CMakeLists.txt
fi
grep -q 'android: WebView counts as webkit' src/slic3r-shared/CMakeLists.txt

# Touchpad pinch: the camera zooms one full notch per wheel event whatever its size, which makes
# the many small gesture events jerky. Pass fractional wheel steps on to the camera instead.
ACG=src/slic3r-shared/src/Slic3r/App/Scene/AbstractCameraGizmo.cpp
if ! grep -q 'android: fractional zoom' "$ACG"; then
  perl -0pi -e 's/(\n(\s*))update_zoom\(wheel_delta_y\);/$1\/\/ android: fractional zoom (wheel_delta_y is 120 per notch)\n$2if (wheel_delta_y != 0)\n$2    m_scene_provider.scene().camera_trackball().update_zoom(wheel_delta_y \/ 120.f);/' "$ACG"
fi
grep -q 'android: fractional zoom' "$ACG"

# Prusa Account / Connect: the desktop switches it on in its configuration wizard; on Android on by default
APC=src/slic3r-shared/src/Slic3r/App/AppConfig.cpp
if ! grep -q 'android: account on by default' "$APC"; then
  perl -0pi -e 's/(def\s*= defs.add\("enable_prusa_account", typeid\(bool\)\);(?:(?!defs\.add).|\n)*?def->init_fn\s*= \[\]\(\) \{ return Domain::ConfigValue\()false(\); \};)/$1true$2 \/\/ android: account on by default/' "$APC"
fi
grep -q 'android: account on by default' "$APC"

# OpenGL ES: 32-bit float textures are not filterable. Sampled with LINEAR they are incomplete and
# read as 0 - on ANGLE the SSAO noise breaks into diagonal patterns. Sample them NEAREST.
SCN=src/slic3r-shared/src/Slic3r/App/Scene/Scene.cpp
if ! grep -q 'android: noise nearest' "$SCN"; then
  perl -0pi -e 's/(\n(\s*)ao.noise_tex->set_data\(Domain::PixelFormat::RGB32F[^\n]*\n)/$1$2ao.noise_tex->set_filtering(Render::TextureMinFilter::Nearest, Render::TextureMagFilter::Nearest); \/\/ android: noise nearest\n/' "$SCN"
fi
grep -q 'android: noise nearest' "$SCN"

# Preferences -> Application: switch for the log copy in Downloads (PrusaSlicerActivity.exportLog)
APC=src/slic3r-shared/src/Slic3r/App/AppConfig.cpp
if ! grep -q 'android_log_export' "$APC"; then
  perl -0pi -e 's/(\n(\s*)def = defs.add\("restore_win_position", typeid\(bool\)\);)/\n#ifdef __ANDROID__\n$2def = defs.add("android_log_export", typeid(bool));\n$2def->location = Domain::AppConfigLocation{};\n$2def->gui_type = GUIType::checkbox;\n$2def->label = L("Log in Downloads speichern");\n$2def->tooltip = L("Kopiert das Protokoll alle paar Sekunden nach Downloads\/PrusaSlicer-log.txt (zur Fehlersuche).");\n$2def->category = Domain::ConfigItemDef::Category::AppConfig_General;\n$2def->option_group = Domain::ConfigItemDef::OptionGroup::AppConfig_General_Application;\n$2def->init_fn = []() { return Domain::ConfigValue(true); };\n#endif$1/' "$APC"
fi
grep -q 'android_log_export' "$APC"
