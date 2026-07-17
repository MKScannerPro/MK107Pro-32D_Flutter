# MK107 Pro 32D Flutter

Flutter configuration and management app for the **MKGW-107 Pro-32D** Bluetooth gateway. Provision the gateway over BLE, then manage it remotely via MQTT. After the gateway is online, you can connect to scanned Beacons through the gateway and configure them downlink.

Native Android reference (same protocol): [MK107_Pro_32D_Android](https://github.com/MKScannerPro/MK107Pro-32D_Android).

App display name: **MK107ProFlutter**.

---

## 1. Overview

```
┌────────────────┐  MQTT (APP)  ┌──────────────┐  MQTT (device) ┌──────────────────┐
│ MK107ProFlutter│◄────────────►│  MQTT Broker │◄──────────────►│ MKGW-107 Pro-32D │
│     APP        │              └──────────────┘                └────────┬─────────┘
└───────┬────────┘                                                       │ BLE scan
        │ BLE provisioning                                               │
        └──────────────────────► MKGW-107 Pro-32D ◄──────────────────────┘
                                                                         │
                                                                  Nearby Beacons
                                                                  (downlink config
                                                                   after connect)
```

Main flow:

1. **Connect APP MQTT** — Connect to the broker using locally saved MQTT settings.
2. **Scan and add a gateway** — Long-press the device button to enter config mode, then scan for Service Data `0xAA0B` (device type `0x60` / `0x61`).
3. **Provision over BLE** — Write MQTT, Wi‑Fi, NTP, and related params; after leaving config mode the gateway joins the network.
4. **Subscribe to device topics** — Subscribe to the gateway Publish / LWT topics; inbound data means the device is online.
5. **Device detail (remote)** — Configure filters, upload options, output control, and system features (LED, time, OTA, device info, etc.).
6. **Beacon downlink** — From scanned Beacon data, instruct the gateway to BLE-connect and configure the peripheral; pages differ by product type and firmware (V1 / V2).

---

## 2. Project Structure

| Path | Description |
|------|-------------|
| `lib/main.dart` | App entry, theme, splash routing |
| `lib/ble/` | BLE client, protocol codec (`0xED`/`0xEE`), params keys, device type (`0x60`/`0x61`) |
| `lib/mqtt/` | MQTT client, config, message envelope, `msg_id` map, device API |
| `lib/services/app_controller.dart` | Device list, MQTT lifecycle, message fan-out |
| `lib/storage/` | Local prefs for APP MQTT config and saved gateways |
| `lib/models/` | `GatewayDevice`, scan / beacon models |
| `lib/ui/pages/add/` | BLE provisioning wizard (Wi‑Fi, MQTT, NTP, scan & upload, …) |
| `lib/ui/pages/detail/` | Remote device detail, filters, settings, OTA |
| `lib/ui/pages/detail/beacon/` | Beacon downlink pages |
| `android/` / `ios/` | Platform projects (`com.moko.ft.107pro`) |

Package name: `mk107pro_flutter`.

---

## 3. Business Flow

### 3.1 APP MQTT Settings

Entry: `AppMqttSettingsPage`

Fields are similar to the gateway MQTT params: Host, Port, ClientId, username/password, QoS, Clean Session, Keepalive, subscribe/publish topics, LWT, and encryption mode (`0` none / `1`–`3` SSL certificate modes).

After a successful connection, the home screen subscribes to:

- The APP subscribe topic (if configured)
- Each stored device’s **Publish topic** (device uplink)
- Each device’s **LWT topic** (last will / offline)

### 3.2 BLE Scan & Provisioning

Entry: `DeviceScannerPage` → `DeviceConfigPage`

Long-press the device button so the gateway enters config advertising. Identification:

- Service Data UUID: `0xAA0B` + device type (`0x60` = V1.X, `0x61` = V2.X)
- Manufacturer Specific Data company ID `0xAA0B` (or no MS data) → first-config flag
- Password: entered by user on connect (last value remembered locally)

Custom BLE service `0xAA00`:

| Characteristic | Purpose |
|----------------|---------|
| `0xAA00` | Password verification (required first) |
| `0xAA01` | Disconnect reason notify |
| `0xAA03` | Current device parameter R/W |

Key BLE capabilities on `0xAA03`:

- **System** — Reboot, device name, LED, NTP/timezone, version info, etc.
- **MQTT** — Host/Port/ClientId/credentials, QoS, topics, LWT, certificates (long fields use packetized `0xEE`)
- **Network** — Wi‑Fi security/SSID/password (EAP/certs supported); static IP via network settings (`1023`)
- **Scan filter & upload** — RSSI / MAC / Adv Name / Raw type filters, upload interval, Beacon parse switches, PHY, scan mode, etc.

After writing parameters, call exit-config-mode: BLE disconnects and the gateway connects to MQTT. The APP stores the device locally and subscribes to its topics.

Related screens: `MqttSettingsPage`, `NetworkSettingsV1Page` / `NetworkSettingsV2Page` (Wi‑Fi), `NearbyWifiPage` (V2 first-config), `NtpSettingsPage`, `ScannerFilterPage` (V1), `ScanAndUploadPage` (V2), `IBeaconAdvPage` (V1), `AdvSettingsPage` (V2), etc.

**V1 / V2 Wi‑Fi difference:** V2 + first config shows nearby Wi‑Fi search (`0x50` / `0x51`). Both versions use Wi‑Fi only (no Ethernet).

### 3.3 Online Status

The gateway publishes JSON notifications (`msg_id` starting at 3000), including:

- **Network status** (e.g. `3004`) — mark the device online
- **Scan data** (`3070`) — nearby Beacon list
- **LWT / offline / button reset** — mark offline or remove

Default topic format:

| Direction | Default topic |
|-----------|---------------|
| Device subscribe (APP → device) | `/MK107Pro/{mac}/receive` |
| Device publish (device → APP) | `/MK107Pro/{mac}/send` |
| LWT | Usually same as Publish |

### 3.4 Device Detail & Remote Config

Entry: `DeviceDetailPage`

| Capability | Screen / notes |
|------------|----------------|
| Scan filter & upload | `ScannerUploadOptionPage` → filter / upload |
| Gateway system settings | `DeviceSettingPage` |
| Output switch / control | `DeviceSettingPage` (`1015` / `1016`) |
| BLE manager | `BleManagerPage` (V1/V2 branching) |
| Modify MQTT / Wi‑Fi | `modify_*` pages |

**System settings highlights:**

| Feature | Typical config `msg_id` |
|---------|-------------------------|
| LED indicator | `1011` |
| System time / NTP | `1009` / `1008` |
| Gateway OTA | `1006` |
| BLE module OTA | `1017` |
| Device info | Read `2002` |
| Network status report interval | `1003` |
| MQTT/Wi‑Fi reconnect timeout | `1005` (V1) |
| Communication / BLE connect timeout | `1010` (V1) / `1209` (V2) |
| Output switch | `1015` |
| Output control by button | `1016` |
| Reboot / factory reset | `1000` / `1013` |

### 3.5 Beacon Downlink

After scan reports (`msg_id = 3070`), the detail screen can connect and configure Beacons via MQTT. V2 uses a type picker.

| Type | Connect `msg_id` |
|------|------------------|
| BXP-B-D | `1100` |
| BXP-B-CR | `1150` |
| BXP-C | `1350` |
| BXP-D | `1400` |
| BXP-T | `1450` |
| BXP-S | `1500` |
| MK PIR | `1550` |
| MK TOF | `1600` |
| Generic Other | `1300` |

Common ops: disconnect `1200`, Beacon DFU `1202` / batch `1205`.

---

## 4. MQTT Protocol Summary

```json
{
  "msg_id": 1000,
  "device_info": { "mac": "xxxxxxxxxxxx" },
  "data": { }
}
```

| Category | `msg_id` range | Direction |
|----------|----------------|-----------|
| Config / control | `1000+` | APP → device |
| Read | `2000+` | APP → device; response includes `data` |
| Device notify / report | `3000+` | Device → APP |

Constants: `lib/mqtt/mqtt_msg_id.dart`.

Firmware capability: advertising device type `0x60` (V1.X) vs `0x61` (V2.X); V2-only features include Nano filter, data parsing/interval, scan mode, nearby Wi‑Fi, BLE connect timeout.

---

## 5. BLE Frame Format Summary

**Single packet** `HEAD=0xED`: `HEAD + FLAG + CMD + LEN + DATA`  
**Multi packet** `HEAD=0xEE`: adds `PACKET_NUM` / `PACKET_SEQ` (username, password, certificates, etc.)

| FLAG | Meaning |
|------|---------|
| `0x00` | Read |
| `0x01` | Write |
| `0x02` | Device notify |

---

## 6. Requirements & Run

- Flutter SDK compatible with `environment.sdk: ^3.12.0` in `pubspec.yaml`
- Physical device recommended (BLE + MQTT broker access)

```bash
flutter pub get
cd ios && pod install && cd ..
flutter run
```

### Platform permissions

**Android** — Bluetooth scan/connect, Location, Internet  
**iOS** — Bluetooth, Location when in use, Local network (`NSLocalNetworkUsageDescription` + Bonjour for MQTT)

On launch, `SplashPage` (`assets/images/ic_guide.png`) requests Bluetooth/location before entering the home screen. About page matches native contact info and feedback logs under `MK107Pro32D/`.

---

## 7. Main Screen Index

```
SplashPage                    Splash & permissions
AppMqttSettingsPage           APP MQTT settings
HomePage                      Device list / online status
add/
  DeviceScannerPage           BLE scan & add
  DeviceConfigPage            Provisioning flow hub
  MqttSettingsPage            Device MQTT
  NetworkSettingsV1/V2Page    Wi‑Fi (V2 + first-config → NearbyWifiPage)
  NtpSettingsPage             NTP
  ScannerFilterPage           Filters (V1)
  ScanAndUploadPage           Upload (V2)
DeviceDetailPage              Detail + scan list
ScannerUploadOptionPage       Remote filter & upload
DeviceSettingPage             Remote system settings (+ output switch)
detail/beacon/                Beacon downlink + DFU
modify_*                      Remote MQTT / Wi‑Fi modify
```

---

## 8. References

- Native `msg_id`: `MK107_Pro_32D_Android/mokosupport/.../MQTTConstants.java`
- Flutter `msg_id`: `lib/mqtt/mqtt_msg_id.dart`
- BLE params: `lib/ble/mk107_params_key.dart`
