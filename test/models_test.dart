import "package:flutter_test/flutter_test.dart";
import "package:usb_mtp_client/usb_mtp_client.dart";

void main() {
  test("decodes an MTP device transport", () {
    final UsbDeviceInfo device = UsbDeviceInfo.fromMap(<String, Object?>{
      "id": "device-1",
      "transports": <String>["mtp"],
    });

    expect(device.transports, <UsbTransport>[UsbTransport.mtp]);
  });

  test("treats unsupported transport values as unknown", () {
    final UsbDeviceInfo device = UsbDeviceInfo.fromMap(<String, Object?>{
      "id": "device-1",
      "transports": <String>["massStorage"],
    });

    expect(device.transports, <UsbTransport>[UsbTransport.unknown]);
  });
}
