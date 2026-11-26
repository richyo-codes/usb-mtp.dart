//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

#include <file_selector_linux/file_selector_plugin.h>
#include <usb_mtp_client/usb_sync_plugin.h>

void fl_register_plugins(FlPluginRegistry* registry) {
  g_autoptr(FlPluginRegistrar) file_selector_linux_registrar =
      fl_plugin_registry_get_registrar_for_plugin(registry, "FileSelectorPlugin");
  file_selector_plugin_register_with_registrar(file_selector_linux_registrar);
  g_autoptr(FlPluginRegistrar) usb_mtp_client_registrar =
      fl_plugin_registry_get_registrar_for_plugin(registry, "UsbSyncPlugin");
  usb_sync_plugin_register_with_registrar(usb_mtp_client_registrar);
}
