#pragma once

#include <flutter_plugin_registrar.h>

#ifdef PIXEZ_PATHS_IMPL
#define PIXEZ_PATHS_EXPORT __declspec(dllexport)
#else
#define PIXEZ_PATHS_EXPORT __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

PIXEZ_PATHS_EXPORT void PixezPathsPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);
PIXEZ_PATHS_EXPORT const char* pixez_application_support_directory();

#ifdef __cplusplus
}
#endif
