#include "clipboard_plugin.h"

#include <gdk-pixbuf/gdk-pixbuf.h>
#include <gtk/gtk.h>
#include "messages.g.h"

void Clipboard::Initialize(FlPluginRegistrar* registrar) {
  static const PixezClipboardClipboardApiVTable handlers = {
      [](const uint8_t* data, size_t length,
         PixezClipboardClipboardApiResponseHandle* response, gpointer) {
        if (CopyImageFromByteArray(data, length)) {
          pixez_clipboard_clipboard_api_respond_copy_image_from_byte_array(response);
        } else {
          pixez_clipboard_clipboard_api_respond_error_copy_image_from_byte_array(
              response, "COPY_FAILED", "Failed to write image to clipboard", nullptr);
        }
      },
  };
  pixez_clipboard_clipboard_api_set_method_handlers(
      fl_plugin_registrar_get_messenger(registrar), nullptr, &handlers, nullptr,
      nullptr);
}

bool Clipboard::CopyImageFromByteArray(const uint8_t* data, size_t length) {
  if (data == nullptr || length == 0) {
    return false;
  }

  g_autoptr(GdkPixbufLoader) loader = gdk_pixbuf_loader_new();
  g_autoptr(GError) write_error = nullptr;

  gboolean write_ok =
      gdk_pixbuf_loader_write(loader, data, length, &write_error);
  if (!write_ok) {
    g_warning("Failed to write to pixbuf loader: %s",
              write_error ? write_error->message : "unknown");
    return false;
  }

  g_autoptr(GError) close_error = nullptr;
  gboolean close_ok = gdk_pixbuf_loader_close(loader, &close_error);
  if (!close_ok) {
    g_warning("Failed to close pixbuf loader: %s",
              close_error ? close_error->message : "unknown");
    return false;
  }

  GdkPixbuf* pixbuf = gdk_pixbuf_loader_get_pixbuf(loader);
  if (pixbuf == nullptr) {
    return false;
  }

  GtkClipboard* clipboard = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
  gtk_clipboard_set_image(clipboard, pixbuf);
  gtk_clipboard_store(clipboard);
  return true;
}
