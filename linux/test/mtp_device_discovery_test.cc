#include "../mtp_device_discovery.h"

#include <iostream>
#include <stdexcept>
#include <unistd.h>

void Check(bool value) {
  if (!value) throw std::runtime_error("Discovery check failed");
}

int main(int argc, char** argv) {
  if (argc == 2) {
    const std::filesystem::path path(argv[1]);
    usb_mtp::UdevMtpProbe probe;
    const bool udev = probe.IsMtp(path);
    std::cout << "udev_mtp=" << udev << " detected="
              << usb_mtp::IsMtpDevice(path, path.filename().string(), udev) << "\n";
    return 0;
  }
  char pattern[] = "/tmp/mtp-discovery-XXXXXX";
  const char* directory = mkdtemp(pattern);
  Check(directory != nullptr);
  const std::filesystem::path root(directory);
  const auto device = root / "7-1";
  const auto interface = device / "7-1:1.0";
  std::filesystem::create_directories(interface);
  auto write = [](const auto& path, const char* value) { std::ofstream(path) << value; };
  auto detect = [&](bool flag = false) { return usb_mtp::IsMtpDevice(device, "7-1", flag); };
  write(device / "bDeviceClass", "00\n");
  write(interface / "bInterfaceClass", "ff\n");
  Check(!detect());
  Check(detect(true));
  write(interface / "bInterfaceClass", "06\n");
  Check(detect());
  write(interface / "bInterfaceClass", "ff\n");
  write(device / "bDeviceClass", "06\n");
  Check(detect());
  write(device / "bDeviceClass", "invalid\n");
  Check(!detect());
  std::filesystem::create_directories(device / "unrelated:1.0");
  write(device / "unrelated:1.0" / "bInterfaceClass", "06\n");
  Check(!detect());
  usb_mtp::UdevMtpProbe absent("/nonexistent/libudev.so");
  Check(!absent.IsMtp(device));
  usb_mtp::UdevMtpProbe real;
  Check(!real.IsMtp(device));
  std::filesystem::remove_all(root);
  Check(!detect());
  Check(!real.IsMtp(device));
  std::cout << "All MTP discovery checks passed\n";
}
