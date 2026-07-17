import 'package:flutter/material.dart';
import 'package:mk107pro_flutter/ble/mk107.dart';
import 'package:mk107pro_flutter/ble/mk107_params_key.dart';

import '../../widgets/device_detail/bottom_picker_dialog.dart';
import '../../widgets/device_detail/settings_widgets.dart';
import 'ble_param_utils.dart';
import 'provision_common.dart';

class IBeaconAdvPage extends StatefulWidget {
  const IBeaconAdvPage({super.key, required this.session});

  final Mk107DeviceSession session;

  @override
  State<IBeaconAdvPage> createState() => _IBeaconAdvPageState();
}

class _IBeaconAdvPageState extends State<IBeaconAdvPage>
    with ProvisionDisconnectMixin<IBeaconAdvPage> {
  bool _enabled = false;
  int _txPowerIndex = 8;
  final _majorCtrl = TextEditingController();
  final _minorCtrl = TextEditingController();
  final _uuidCtrl = TextEditingController();
  final _intervalCtrl = TextEditingController(text: '100');
  bool _loading = true;

  String _formatUuid(Mk107ParamResult result) {
    final bytes = result.data;
    if (bytes.length < 16) {
      return '';
    }
    return bytes
        .take(16)
        .map((b) => (b & 0xFF).toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  @override
  Mk107DeviceSession get provisionSession => widget.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _majorCtrl.dispose();
    _minorCtrl.dispose();
    _uuidCtrl.dispose();
    _intervalCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await runProvisionTask(context, () async {
        _enabled = readU8(
          await readParam(widget.session, Mk107ParamsKey.iBeaconSwitch),
        ) == 1;
        _majorCtrl.text = '${readU16(await readParam(widget.session, Mk107ParamsKey.iBeaconMajor))}';
        _minorCtrl.text = '${readU16(await readParam(widget.session, Mk107ParamsKey.iBeaconMinor))}';
        _uuidCtrl.text = _formatUuid(
          await readParam(widget.session, Mk107ParamsKey.iBeaconUuid),
        );
        _intervalCtrl.text = '${readU16(await readParam(widget.session, Mk107ParamsKey.iBeaconAdInterval))}';
        _txPowerIndex = readU8(
          await readParam(widget.session, Mk107ParamsKey.iBeaconTxPower),
        ).clamp(0, kMk107TxPowerLabels.length - 1);
        if (mounted) setState(() => _loading = false);
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<int> _uuidBytes(String uuid) {
    final normalized = uuid.replaceAll('-', '').replaceAll(':', '');
    final bytes = <int>[];
    for (var i = 0; i < normalized.length; i += 2) {
      if (i + 2 > normalized.length) break;
      bytes.add(int.parse(normalized.substring(i, i + 2), radix: 16));
    }
    while (bytes.length < 16) {
      bytes.add(0);
    }
    return bytes.take(16).toList();
  }

  Future<void> _save() async {
    final major = int.tryParse(_majorCtrl.text.trim()) ?? 0;
    final minor = int.tryParse(_minorCtrl.text.trim()) ?? 0;
    final interval = int.tryParse(_intervalCtrl.text.trim()) ?? 100;

    try {
      await runProvisionTask(context, () async {
        final results = await Future.wait([
          writeParam(
            widget.session,
            Mk107ParamsKey.iBeaconSwitch,
            [_enabled ? 1 : 0],
          ),
          writeParam(
            widget.session,
            Mk107ParamsKey.iBeaconMajor,
            [(major >> 8) & 0xFF, major & 0xFF],
          ),
          writeParam(
            widget.session,
            Mk107ParamsKey.iBeaconMinor,
            [(minor >> 8) & 0xFF, minor & 0xFF],
          ),
          writeParam(
            widget.session,
            Mk107ParamsKey.iBeaconUuid,
            _uuidBytes(_uuidCtrl.text.trim()),
          ),
          writeParam(
            widget.session,
            Mk107ParamsKey.iBeaconAdInterval,
            [(interval >> 8) & 0xFF, interval & 0xFF],
          ),
          writeParam(
            widget.session,
            Mk107ParamsKey.iBeaconTxPower,
            [_txPowerIndex],
          ),
        ]);
        if (results.any((ok) => !ok)) {
          throw Mk107BleException('iBeacon setup failed');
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
      title: 'Advertise iBeacon',
      showSave: !_loading,
      onSave: _save,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(10),
              children: [
                SettingsCard(
                  child: SettingsSwitchRow(
                    label: 'iBeacon Enable',
                    value: _enabled,
                    onChanged: (v) => setState(() => _enabled = v),
                  ),
                ),
                if (_enabled) ...[
                  SettingsCard(
                    child: Column(
                      children: [
                        SettingsWideTextField(
                          controller: _majorCtrl,
                          label: 'Major',
                          keyboardType: TextInputType.number,
                        ),
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _minorCtrl,
                          label: 'Minor',
                          keyboardType: TextInputType.number,
                        ),
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _uuidCtrl,
                          label: 'UUID',
                        ),
                        const SettingsDivider(),
                        SettingsWideTextField(
                          controller: _intervalCtrl,
                          label: 'Adv Interval (ms)',
                          keyboardType: TextInputType.number,
                        ),
                        const SettingsDivider(),
                        SettingsNavRow(
                          title: 'Tx Power',
                          trailing: kMk107TxPowerLabels[_txPowerIndex],
                          onTap: () async {
                            final picked = await showBottomPicker(
                              context: context,
                              options: kMk107TxPowerLabels,
                              selectedIndex: _txPowerIndex,
                            );
                            if (picked != null) {
                              setState(() => _txPowerIndex = picked);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
