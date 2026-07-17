import 'package:flutter/material.dart';
import 'package:mk107pro_flutter/ble/mk107.dart';
import 'package:mk107pro_flutter/ble/mk107_params_key.dart';

import '../../widgets/device_detail/bottom_picker_dialog.dart';
import '../../widgets/device_detail/settings_widgets.dart';
import 'ble_param_utils.dart';
import 'provision_common.dart';

class NtpSettingsPage extends StatefulWidget {
  const NtpSettingsPage({super.key, required this.session});

  final Mk107DeviceSession session;

  @override
  State<NtpSettingsPage> createState() => _NtpSettingsPageState();
}

class _NtpSettingsPageState extends State<NtpSettingsPage>
    with ProvisionDisconnectMixin<NtpSettingsPage> {
  final _urlCtrl = TextEditingController();
  late final List<String> _timezones;
  int _timezoneIndex = 24;
  bool _ntpEnable = false;
  bool _loading = true;

  @override
  Mk107DeviceSession get provisionSession => widget.session;

  @override
  void initState() {
    super.initState();
    _timezones = buildTimezoneLabels();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await runProvisionTask(context, () async {
        _ntpEnable = readU8(
          await readParam(widget.session, Mk107ParamsKey.ntpEnable),
        ) == 1;
        _urlCtrl.text = readString(
          await readParam(widget.session, Mk107ParamsKey.ntpUrl),
        );
        final tz = readU8(
          await readParam(widget.session, Mk107ParamsKey.ntpTimeZone),
        );
        _timezoneIndex = (tz + 24).clamp(0, _timezones.length - 1);
        if (mounted) setState(() => _loading = false);
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    try {
      await runProvisionTask(context, () async {
        final tzValue = _timezoneIndex - 24;
        final results = await Future.wait([
          widget.session.setNtpEnable(_ntpEnable ? 1 : 0),
          widget.session.setNtpUrl(_urlCtrl.text.trim()),
          widget.session.setNtpTimeZone(tzValue),
        ]);
        if (results.any((ok) => !ok)) {
          throw Mk107BleException('NTP setup failed');
        }
        if (!mounted) return;
        showProvisionSnack(context, 'Setup succeed!');
        Navigator.of(context).pop(true);
      });
    } on Mk107BleException catch (e) {
      showProvisionSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'NTP Settings',
      showSave: !_loading,
      onSave: _save,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(10),
              children: [
                SettingsCard(
                  child: Column(
                    children: [
                      SettingsSwitchRow(
                        label: 'NTP Enable',
                        value: _ntpEnable,
                        onChanged: (v) => setState(() => _ntpEnable = v),
                      ),
                      if (_ntpEnable) ...[
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _urlCtrl,
                          label: 'NTP URL',
                        ),
                        const SettingsDivider(),
                        SettingsNavRow(
                          title: 'Timezone',
                          trailing: _timezones[_timezoneIndex],
                          onTap: () async {
                            final picked = await showBottomPicker(
                              context: context,
                              options: _timezones,
                              selectedIndex: _timezoneIndex,
                            );
                            if (picked != null) {
                              setState(() => _timezoneIndex = picked);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
