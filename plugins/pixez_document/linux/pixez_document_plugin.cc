#include "pixez_document/pixez_document_plugin.h"

#include "document_plugin.h"

void pixez_document_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  FlView* view = fl_plugin_registrar_get_view(registrar);
  GtkWidget* toplevel = view ? gtk_widget_get_toplevel(GTK_WIDGET(view)) : nullptr;
  GtkWindow* window = GTK_IS_WINDOW(toplevel) ? GTK_WINDOW(toplevel) : nullptr;
  Document::Initialize(registrar, window);
}
