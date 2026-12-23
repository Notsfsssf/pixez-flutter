#pragma once

#include <windows.h>
#include <flutter_plugin_registrar.h>

#ifdef PIXEZ_SINGLE_INSTANCE_IMPL
#define PIXEZ_SINGLE_INSTANCE_EXPORT __declspec(dllexport)
#else
#define PIXEZ_SINGLE_INSTANCE_EXPORT __declspec(dllimport)
#endif

#ifdef __cplusplus
#include <string>
#include <vector>

extern "C" {
#endif

PIXEZ_SINGLE_INSTANCE_EXPORT void PixezSingleInstancePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar);
#ifdef __cplusplus
}

PIXEZ_SINGLE_INSTANCE_EXPORT HANDLE PixezAcquireInstance(
    const std::vector<std::string>& arguments);
#endif
