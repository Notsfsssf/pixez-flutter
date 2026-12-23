#pragma once

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

G_MODULE_EXPORT void pixez_paths_plugin_register_with_registrar(
    FlPluginRegistrar* registrar);
G_MODULE_EXPORT const char* pixez_application_support_directory();

G_END_DECLS
