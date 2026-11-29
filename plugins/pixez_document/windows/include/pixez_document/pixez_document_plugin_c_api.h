#pragma once

#include <flutter_plugin_registrar.h>

#ifdef PIXEZ_DOCUMENT_IMPL
#define PIXEZ_DOCUMENT_EXPORT __declspec(dllexport)
#else
#define PIXEZ_DOCUMENT_EXPORT __declspec(dllimport)
#endif

#ifdef __cplusplus
extern "C" {
#endif

PIXEZ_DOCUMENT_EXPORT void PixezDocumentPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);

#ifdef __cplusplus
}
#endif
