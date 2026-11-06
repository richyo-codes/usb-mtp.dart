#pragma once

#include <dlfcn.h>
#include <filesystem>
#include <fstream>
#include <string>

namespace usb_mtp {

class UdevMtpProbe {
 public:
  explicit UdevMtpProbe(const char* library = "libudev.so.1") {
    library_ = dlopen(library, RTLD_LOCAL | RTLD_LAZY);
    if (!library_) return;
    auto create = reinterpret_cast<void* (*)()>(dlsym(library_, "udev_new"));
    unref_ = reinterpret_cast<void* (*)(void*)>(dlsym(library_, "udev_unref"));
    device_ = reinterpret_cast<void* (*)(void*, const char*)>(
        dlsym(library_, "udev_device_new_from_syspath"));
    device_unref_ = reinterpret_cast<void* (*)(void*)>(
        dlsym(library_, "udev_device_unref"));
    property_ = reinterpret_cast<const char* (*)(void*, const char*)>(
        dlsym(library_, "udev_device_get_property_value"));
    if (create && unref_ && device_ && device_unref_ && property_) context_ = create();
  }

  ~UdevMtpProbe() {
    if (context_) unref_(context_);
    if (library_) dlclose(library_);
  }
  UdevMtpProbe(const UdevMtpProbe&) = delete;
  UdevMtpProbe& operator=(const UdevMtpProbe&) = delete;

  bool IsMtp(const std::filesystem::path& path) const {
    if (!context_) return false;
    std::error_code error;
    const auto canonical = std::filesystem::canonical(path, error);
    if (error) return false;
    auto device = device_(context_, canonical.c_str());
    if (!device) return false;
    const char* value = property_(device, "ID_MTP_DEVICE");
    const bool result = value && std::string(value) == "1";
    device_unref_(device);
    return result;
  }

 private:
  void* library_ = nullptr;
  void* context_ = nullptr;
  void* (*unref_)(void*) = nullptr;
  void* (*device_)(void*, const char*) = nullptr;
  void* (*device_unref_)(void*) = nullptr;
  const char* (*property_)(void*, const char*) = nullptr;
};

inline bool IsStillImageClass(const std::filesystem::path& path) {
  std::ifstream input(path);
  std::string value;
  input >> value;
  return value == "06" || value == "6";
}

inline bool IsMtpDevice(const std::filesystem::path& path,
                        const std::string& name, bool udev_mtp) {
  if (udev_mtp || IsStillImageClass(path / "bDeviceClass")) return true;
  std::error_code error;
  auto entries = std::filesystem::directory_iterator(path, error);
  const auto end = std::filesystem::directory_iterator();
  while (!error && entries != end) {
    const auto child = entries->path();
    if (child.filename().string().rfind(name + ":", 0) == 0 &&
        IsStillImageClass(child / "bInterfaceClass")) return true;
    entries.increment(error);
  }
  return false;
}

}  // namespace usb_mtp
