#include "pixez_single_instance/pixez_single_instance_plugin.h"

#include "single_instance_plugin.h"

void pixez_single_instance_forward_arguments(int argc,
                                             const char* const* argv) {
  if (argc <= 1) {
    return;
  }

  std::string arguments;
  for (int index = 1; index < argc; ++index) {
    if (!arguments.empty()) {
      arguments += '\n';
    }
    arguments += argv[index];
  }
  SingleInstance::SendArgs(arguments.c_str());
}

void pixez_single_instance_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  SingleInstance::Initialize(registrar);
}
