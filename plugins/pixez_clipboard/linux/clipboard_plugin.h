#ifndef PLUGINS_CLIPBOARD_PLUGIN_H_
#define PLUGINS_CLIPBOARD_PLUGIN_H_

#include <flutter_linux/flutter_linux.h>

#include <string>

class Clipboard {
 private:
  static bool CopyImageFromByteArray(const uint8_t* data, size_t length);

 public:
  static void Initialize(FlPluginRegistrar* registrar);
};

#endif  // PLUGINS_CLIPBOARD_PLUGIN_H_
