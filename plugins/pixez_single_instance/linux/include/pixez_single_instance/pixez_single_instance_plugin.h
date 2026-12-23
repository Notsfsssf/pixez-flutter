#pragma once

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

G_MODULE_EXPORT void pixez_single_instance_plugin_register_with_registrar(
    FlPluginRegistrar* registrar);
G_MODULE_EXPORT void pixez_single_instance_forward_arguments(
    int argc, const char* const* argv);

G_END_DECLS
