/// MK107 Pro gateway firmware capability from BLE advertisement service data.
class Mk107DeviceType {
  Mk107DeviceType._();

  /// V1.X firmware (Android `0x60`).
  static const int v1 = 0x60;

  /// V2.X firmware (Android `0x61`).
  static const int v2 = 0x61;

  /// Manufacturer data company ID for first-config detection.
  static const int manufacturerCompanyId = 0xAA0B;

  static bool isV1(int deviceType) => deviceType == v1;

  static bool isV2(int deviceType) => deviceType == v2;

  static bool isSupported(int deviceType) => isV1(deviceType) || isV2(deviceType);
}
