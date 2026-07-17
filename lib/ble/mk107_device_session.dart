import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:mk107pro_flutter/ble/mk107_device_type.dart';
import 'package:mk107pro_flutter/ble/mk107_ble_client.dart';
import 'package:mk107pro_flutter/ble/mk107_params_key.dart';
import 'package:mk107pro_flutter/ble/mk107_uuids.dart';

/// Scan / session metadata for a connected MK107 gateway.
class Mk107DeviceInfo {
  Mk107DeviceInfo({
    required this.name,
    required this.mac,
    required this.deviceType,
    required this.isFirstConfig,
    required this.rssi,
    required this.bluetoothDevice,
  });

  final String name;
  final String mac;
  final int deviceType;
  final bool isFirstConfig;
  final int rssi;
  final BluetoothDevice bluetoothDevice;

  /// Parses advertisement fields aligned with Android `DeviceScannerActivity`.
  static Mk107DeviceInfo? fromScanResult({
    required ScanResult scanResult,
    required String mac,
  }) {
    final record = scanResult.advertisementData;
    final serviceData = record.serviceData;
    final advUuid = Guid(Mk107Uuids.advServiceData);
    final advBytes = serviceData[advUuid];
    if (advBytes == null || advBytes.length != 1) {
      return null;
    }

    final deviceType = advBytes[0] & 0xFF;
    if (!Mk107DeviceType.isSupported(deviceType)) {
      return null;
    }

    final manufacturerData = record.manufacturerData;
    final isFirstConfig = manufacturerData.isEmpty ||
        manufacturerData.containsKey(Mk107DeviceType.manufacturerCompanyId);

    return Mk107DeviceInfo(
      name: record.advName.isNotEmpty
          ? record.advName
          : scanResult.device.platformName,
      mac: mac,
      deviceType: deviceType,
      isFirstConfig: isFirstConfig,
      rssi: scanResult.rssi,
      bluetoothDevice: scanResult.device,
    );
  }
}

/// High-level session wrapper around [Mk107BleClient].
class Mk107DeviceSession {
  Mk107DeviceSession._({
    required this.deviceInfo,
    required this.client,
  });

  final Mk107DeviceInfo deviceInfo;
  final Mk107BleClient client;

  static Mk107DeviceSession? _active;
  static Mk107DeviceSession? get active => _active;

  static Future<Mk107DeviceSession> connect({
    required Mk107DeviceInfo deviceInfo,
    required String password,
  }) async {
    final client = Mk107BleClient();
    await client.connectWithRetry(deviceInfo.bluetoothDevice);

    final verified = await client.verifyPassword(password);
    if (!verified) {
      await client.disconnect();
      throw Mk107BleException('Password verification failed');
    }

    final session = Mk107DeviceSession._(
      deviceInfo: deviceInfo,
      client: client,
    );
    _active = session;
    return session;
  }

  Future<void> disconnect() async {
    await client.disconnect();
    if (_active == this) {
      _active = null;
    }
  }

  Future<bool> verifyPassword(String password) => client.verifyPassword(password);

  // ---------------------------------------------------------------------------
  // Device actions
  // ---------------------------------------------------------------------------

  Future<bool> exitConfigMode() =>
      client.writeParam(Mk107ParamsKey.exitConfigMode.code, const []);

  Future<bool> reboot() =>
      client.writeParam(Mk107ParamsKey.reboot.code, const []);

  // ---------------------------------------------------------------------------
  // MQTT
  // ---------------------------------------------------------------------------

  Future<bool> setMqttHost(String host) =>
      client.writeStringParam(Mk107ParamsKey.mqttHost.code, host);

  Future<bool> setMqttPort(int port) =>
      client.writeU16(Mk107ParamsKey.mqttPort.code, port);

  Future<bool> setMqttClientId(String clientId) =>
      client.writeStringParam(Mk107ParamsKey.mqttClientId.code, clientId);

  Future<bool> setMqttUsername(String username) =>
      client.writeLongString(Mk107ParamsKey.mqttUsername.code, username);

  Future<bool> setMqttPassword(String password) =>
      client.writeLongString(Mk107ParamsKey.mqttPassword.code, password);

  Future<bool> setMqttCleanSession(int enable) =>
      client.writeU8(Mk107ParamsKey.mqttCleanSession.code, enable);

  Future<bool> setMqttKeepAlive(int seconds) =>
      client.writeU8(Mk107ParamsKey.mqttKeepAlive.code, seconds);

  Future<bool> setMqttQos(int qos) =>
      client.writeU8(Mk107ParamsKey.mqttQos.code, qos);

  Future<bool> setMqttSubscribeTopic(String topic) =>
      client.writeStringParam(Mk107ParamsKey.mqttSubscribeTopic.code, topic);

  Future<bool> setMqttPublishTopic(String topic) =>
      client.writeStringParam(Mk107ParamsKey.mqttPublishTopic.code, topic);

  Future<bool> setMqttLwtEnable(int enable) =>
      client.writeU8(Mk107ParamsKey.mqttLwtEnable.code, enable);

  Future<bool> setMqttLwtQos(int qos) =>
      client.writeU8(Mk107ParamsKey.mqttLwtQos.code, qos);

  Future<bool> setMqttLwtRetain(int retain) =>
      client.writeU8(Mk107ParamsKey.mqttLwtRetain.code, retain);

  Future<bool> setMqttLwtTopic(String topic) =>
      client.writeStringParam(Mk107ParamsKey.mqttLwtTopic.code, topic);

  Future<bool> setMqttLwtPayload(String payload) =>
      client.writeStringParam(Mk107ParamsKey.mqttLwtPayload.code, payload);

  Future<bool> setMqttConnectMode(int mode) =>
      client.writeU8(Mk107ParamsKey.mqttConnectMode.code, mode);

  Future<bool> setMqttCa(String ca) =>
      client.writeLongString(Mk107ParamsKey.mqttCa.code, ca);

  Future<bool> setMqttCaBytes(List<int> data) =>
      client.writeLongParam(Mk107ParamsKey.mqttCa.code, data);

  Future<bool> setMqttClientCert(String cert) =>
      client.writeLongString(Mk107ParamsKey.mqttClientCert.code, cert);

  Future<bool> setMqttClientCertBytes(List<int> data) =>
      client.writeLongParam(Mk107ParamsKey.mqttClientCert.code, data);

  Future<bool> setMqttClientKey(String key) =>
      client.writeLongString(Mk107ParamsKey.mqttClientKey.code, key);

  Future<bool> setMqttClientKeyBytes(List<int> data) =>
      client.writeLongParam(Mk107ParamsKey.mqttClientKey.code, data);

  // ---------------------------------------------------------------------------
  // Network / Wi-Fi
  // ---------------------------------------------------------------------------

  Future<bool> setWifiSsid(String ssid) =>
      client.writeStringParam(Mk107ParamsKey.wifiSsid.code, ssid);

  Future<bool> setWifiPassword(String password) =>
      client.writeStringParam(Mk107ParamsKey.wifiPassword.code, password);

  Future<bool> setWifiEapType(int type) =>
      client.writeU8(Mk107ParamsKey.wifiEapType.code, type);

  Future<bool> setWifiEapUsername(String username) =>
      client.writeStringParam(Mk107ParamsKey.wifiEapUsername.code, username);

  Future<bool> setWifiEapPassword(String password) =>
      client.writeStringParam(Mk107ParamsKey.wifiEapPassword.code, password);

  Future<bool> setWifiEapDomainId(String domainId) =>
      client.writeStringParam(Mk107ParamsKey.wifiEapDomainId.code, domainId);

  Future<bool> setWifiEapVerifyService(int enable) =>
      client.writeU8(Mk107ParamsKey.wifiEapVerifyService.code, enable);

  Future<bool> setWifiCaBytes(List<int> data) =>
      client.writeLongParam(Mk107ParamsKey.wifiCa.code, data);

  Future<bool> setWifiClientCertBytes(List<int> data) =>
      client.writeLongParam(Mk107ParamsKey.wifiClientCert.code, data);

  Future<bool> setWifiClientKeyBytes(List<int> data) =>
      client.writeLongParam(Mk107ParamsKey.wifiClientKey.code, data);

  Future<bool> setWifiDhcp(int enable) =>
      client.writeU8(Mk107ParamsKey.wifiDhcp.code, enable);

  Future<bool> startWifiSearch() =>
      client.writeParam(Mk107ParamsKey.wifiSearch.code, const []);

  // ---------------------------------------------------------------------------
  // NTP
  // ---------------------------------------------------------------------------

  Future<bool> setNtpEnable(int enable) =>
      client.writeU8(Mk107ParamsKey.ntpEnable.code, enable);

  Future<bool> setNtpUrl(String url) =>
      client.writeStringParam(Mk107ParamsKey.ntpUrl.code, url);

  Future<bool> setNtpTimeZone(int timezone) =>
      client.writeU8(Mk107ParamsKey.ntpTimeZone.code, timezone);

  // ---------------------------------------------------------------------------
  // GATT Device Information (180A)
  // ---------------------------------------------------------------------------

  Future<String> readModelNumber() => client.readModelNumber();

  Future<String> readFirmwareRevision() => client.readFirmwareRevision();

  Future<String> readHardwareRevision() => client.readHardwareRevision();

  Future<String> readSoftwareRevision() => client.readSoftwareRevision();

  Future<String> readManufacturerName() => client.readManufacturerName();

  // ---------------------------------------------------------------------------
  // Params read helpers
  // ---------------------------------------------------------------------------

  Future<Mk107ParamResult> readDeviceName() =>
      client.readParam(Mk107ParamsKey.deviceName.code);

  Future<Mk107ParamResult> readBleMac() =>
      client.readParam(Mk107ParamsKey.bleMac.code);

  Future<Mk107ParamResult> readWifiMac() =>
      client.readParam(Mk107ParamsKey.wifiMac.code);

  Future<Mk107ParamResult> readWifiFirmwareVersion() =>
      client.readParam(Mk107ParamsKey.wifiFirmwareVersion.code);

  Future<Mk107ParamResult> readWifiSoftwareVersion() =>
      client.readParam(Mk107ParamsKey.wifiSoftwareVersion.code);

  Future<Mk107ParamResult> readBleFirmwareVersion() =>
      client.readParam(Mk107ParamsKey.bleFirmwareVersion.code);

  Future<Mk107ParamResult> readDeviceMode() =>
      client.readParam(Mk107ParamsKey.deviceMode.code);
}
