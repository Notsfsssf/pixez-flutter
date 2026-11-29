#include "pixez_document/pixez_document_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "document_plugin.h"

void PixezDocumentPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* plugin_registrar = flutter::PluginRegistrarManager::GetInstance()
                              ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  auto* messenger = plugin_registrar->messenger();
  auto* view = plugin_registrar->GetView();
  HWND window = view ? GetAncestor(view->GetNativeWindow(), GA_ROOT) : nullptr;
  Document::Initialize(messenger, window);
}
