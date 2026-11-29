#include "pixez_weiss/pixez_weiss_plugin.h"

#include "weiss_plugin.h"

void pixez_weiss_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  Weiss::Initialize(registrar);
}
