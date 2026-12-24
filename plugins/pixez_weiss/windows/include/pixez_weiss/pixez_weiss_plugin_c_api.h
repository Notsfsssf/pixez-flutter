#pragma once

#include <flutter_plugin_registrar.h>

#ifdef PIXEZ_WEISS_IMPL
#define PIXEZ_WEISS_EXPORT __declspec(dllexport)
#else
#define PIXEZ_WEISS_EXPORT __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

PIXEZ_WEISS_EXPORT void PixezWeissPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);

#ifdef __cplusplus
}
#endif
