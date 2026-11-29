#pragma once

#include <flutter_plugin_registrar.h>

#ifdef PIXEZ_CLIPBOARD_IMPL
#define PIXEZ_CLIPBOARD_EXPORT __declspec(dllexport)
#else
#define PIXEZ_CLIPBOARD_EXPORT __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

PIXEZ_CLIPBOARD_EXPORT void PixezClipboardPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);

#ifdef __cplusplus
}
#endif
