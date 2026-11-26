#ifndef FLUTTER_PLUGIN_USB_SYNC_PLUGIN_H_
#define FLUTTER_PLUGIN_USB_SYNC_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <atomic>
#include <memory>

namespace usb_sync {

class UsbSyncPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit UsbSyncPlugin(flutter::BinaryMessenger *messenger);
  ~UsbSyncPlugin() override;

  UsbSyncPlugin(const UsbSyncPlugin&) = delete;
  UsbSyncPlugin& operator=(const UsbSyncPlugin&) = delete;

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

 private:
   struct Worker;
   std::unique_ptr<Worker> worker_;

   void RunMethod(
       const flutter::MethodCall<flutter::EncodableValue> &call,
       std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result,
       const std::shared_ptr<std::atomic_bool> &cancelled);
};

}  // namespace usb_sync

#endif  // FLUTTER_PLUGIN_USB_SYNC_PLUGIN_H_
