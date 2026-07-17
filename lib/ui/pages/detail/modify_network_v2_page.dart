import '../../../models/gateway_device.dart';
import 'modify_wifi_settings_page.dart';

/// MK107 Pro uses a single WiFi-only modify page for all device versions.
class ModifyNetworkV2Page extends ModifyWifiSettingsPage {
  const ModifyNetworkV2Page({super.key, required GatewayDevice device})
      : super(device: device);
}
