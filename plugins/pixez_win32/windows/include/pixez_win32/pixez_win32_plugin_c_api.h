#pragma once

#include <flutter_plugin_registrar.h>

#ifdef PIXEZ_WIN32_IMPL
#define PIXEZ_WIN32_EXPORT __declspec(dllexport)
#else
#define PIXEZ_WIN32_EXPORT __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

PIXEZ_WIN32_EXPORT void PixezWin32PluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);

#ifdef __cplusplus
}
#endif
