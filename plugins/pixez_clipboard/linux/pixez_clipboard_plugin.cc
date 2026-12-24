#include "pixez_clipboard/pixez_clipboard_plugin.h"

#include "clipboard_plugin.h"

void pixez_clipboard_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  Clipboard::Initialize(registrar);
}
