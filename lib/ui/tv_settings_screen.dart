import 'package:material_ui/material_ui.dart';
import '../models/tv_models.dart';
import '../state/remote_controller.dart';
import 'theme.dart';

class TvSettingsScreen extends StatefulWidget {
  const TvSettingsScreen({
    super.key,
    required this.controller,
    required this.initialProfile,
  });

  final RemoteController controller;
  final TvProfile? initialProfile;

  @override
  State<TvSettingsScreen> createState() => _TvSettingsScreenState();
}

class _TvSettingsScreenState extends State<TvSettingsScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ipCtrl;
  late final TextEditingController _macCtrl;
  late final Map<String, TextEditingController> _inputNameCtrls;
  late Set<String> _hiddenInputs;
  late String _profileId;
  late String _modelName;
  late String _clientKey;
  late String _udn;
  late bool _preferSecure;

  static const List<String> _standardInputIds = [
    'HDMI_1',
    'HDMI_2',
    'HDMI_3',
    'HDMI_4',
    'LIVE_TV',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.initialProfile;
    _profileId = p?.id ?? 'tv_${DateTime.now().millisecondsSinceEpoch}';
    _modelName = p?.modelName ?? '';
    _clientKey = p?.clientKey ?? '';
    _udn = p?.udn ?? '';
    _preferSecure = p?.preferSecure ?? true;
    _nameCtrl = TextEditingController(text: p?.name ?? '客廳 LG 電視');
    _ipCtrl = TextEditingController(text: p?.ip ?? '');
    _macCtrl = TextEditingController(text: (p?.macAddresses ?? const []).join(', '));
    _hiddenInputs = {...?p?.hiddenInputIds};

    _inputNameCtrls = {};
    final ids = _allInputIds();
    for (final id in ids) {
      _inputNameCtrls[id] = TextEditingController(text: p?.customInputNames[id] ?? '');
    }
  }

  List<String> _allInputIds() {
    final ids = <String>{..._standardInputIds};
    for (final dev in widget.controller.externalInputs) {
      ids.add(dev.id);
    }
    return ids.toList();
  }

  List<String> _parseMacList() {
    return _macCtrl.text
        .split(RegExp(r'[,;\s]+'))
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  TvProfile _buildProfileFromForm() {
    final customNames = <String, String>{};
    _inputNameCtrls.forEach((id, ctrl) {
      final text = ctrl.text.trim();
      if (text.isNotEmpty) {
        customNames[id] = text;
      }
    });

    final current = widget.controller.profiles.where((p) => p.id == _profileId);
    final preservedKey = current.isNotEmpty ? current.first.clientKey : _clientKey;
    final preservedUdn = _udn.isNotEmpty ? _udn : (current.isNotEmpty ? current.first.udn : '');
    final preservedMacs = <String>{
      ..._parseMacList(),
      if (current.isNotEmpty) ...current.first.macAddresses,
    }.toList();

    return TvProfile(
      id: _profileId,
      name: _nameCtrl.text.trim().isEmpty ? 'LG 電視' : _nameCtrl.text.trim(),
      ip: _ipCtrl.text.trim(),
      macAddresses: preservedMacs,
      clientKey: preservedKey,
      preferSecure: current.isNotEmpty ? current.first.preferSecure : _preferSecure,
      customInputNames: customNames,
      hiddenInputIds: _hiddenInputs,
      modelName: _modelName,
      udn: preservedUdn,
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ipCtrl.dispose();
    _macCtrl.dispose();
    for (final c in _inputNameCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration _fieldDecoration(Ui3Palette p, String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: p.muted, fontSize: 13),
      hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.6)),
      filled: true,
      fillColor: p.l0,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.hairlineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.hairlineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.primary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final isEditingExisting = widget.initialProfile != null;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final p = context.ui3;
        if (_macCtrl.text.trim().isEmpty && c.discoveredMacs.isNotEmpty) {
          _macCtrl.text = c.discoveredMacs.join(', ');
        }

        final isPairing = c.status == TvConnectionStatus.waitingForPairing;
        final isActiveTv = c.activeTv?.id == _profileId;

        return Scaffold(
          backgroundColor: p.l0,
          appBar: AppBar(
            backgroundColor: p.l1,
            foregroundColor: p.text,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: p.hairline),
            ),
            title: Text(
              isEditingExisting ? '設定電視' : '新增 LG 電視',
              style: TextStyle(fontWeight: FontWeight.w800, color: p.text, fontSize: 19),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(
                  child: CapsuleThemeSwitch(
                    isDark: c.isDarkTheme,
                    onToggle: () => c.toggleDarkTheme(),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Band 1: Discovery & Pairing
                        _SectionBand(
                          title: '1. 搜尋與配對 LG 電視',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: 48,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: p.primary,
                                    foregroundColor: p.primaryFg,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                  onPressed: c.isScanning ? null : () => c.scanForTvs(),
                                  child: c.isScanning
                                      ? Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 17,
                                              height: 17,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.3,
                                                color: p.primaryFg,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            const Text(
                                              '搜尋家裡 Wi-Fi 電視中...',
                                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                            ),
                                          ],
                                        )
                                      : const Text(
                                          '自動搜尋家裡 Wi-Fi 電視',
                                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                        ),
                                ),
                              ),
                              if (c.discoveredTvs.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(
                                  '找到以下電視（點選填入）',
                                  style: TextStyle(fontSize: 13, color: p.muted, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 8),
                                for (final tv in c.discoveredTvs) ...[
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _ipCtrl.text = tv.ip;
                                        if (tv.model.isNotEmpty) _modelName = tv.model;
                                        if (tv.udn.isNotEmpty) _udn = tv.udn;
                                        if (_nameCtrl.text.trim().isEmpty ||
                                            _nameCtrl.text.trim() == '客廳 LG 電視') {
                                          if (!tv.name.startsWith('疑似')) {
                                            _nameCtrl.text = tv.name;
                                          }
                                        }
                                      });
                                    },
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: _ipCtrl.text.trim() == tv.ip ? p.tintActive : p.l0,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: _ipCtrl.text.trim() == tv.ip
                                              ? p.primary
                                              : p.hairlineStrong,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  tv.name,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: p.text,
                                                  ),
                                                ),
                                                Text(
                                                  '${tv.ip}${tv.model.isNotEmpty ? ' · ${tv.model}' : ''} (${tv.discoveryMethod})',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: p.muted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (_ipCtrl.text.trim() == tv.ip)
                                            Icon(Icons.check_rounded, color: p.primary),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              const SizedBox(height: 12),
                              TextField(
                                controller: _nameCtrl,
                                style: TextStyle(color: p.text),
                                cursorColor: p.primary,
                                decoration: _fieldDecoration(p, '房間 / 電視名稱', hint: '例如：一樓客廳'),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _ipCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: TextStyle(color: p.text),
                                cursorColor: p.primary,
                                decoration: _fieldDecoration(p, '電視 IP 位址', hint: '例如：192.168.1.100'),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _macCtrl,
                                style: TextStyle(color: p.text, fontSize: 13),
                                cursorColor: p.primary,
                                decoration: _fieldDecoration(
                                  p,
                                  'MAC 位址（配對後自動抓取，用於網路開機）',
                                  hint: 'AA:BB:CC:DD:EE:FF',
                                ),
                              ),
                              if (isPairing) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: p.statusWarnBg,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: p.statusWarn, width: 1.2),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 17,
                                        height: 17,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.3,
                                          color: p.statusWarn,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '電視畫面已跳出配對詢問，請拿原本遙控器按一次「允許」！',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: p.text,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 45,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: p.primary,
                                          foregroundColor: p.primaryFg,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        onPressed: () async {
                                          final profile = _buildProfileFromForm();
                                          if (profile.ip.isEmpty) {
                                            c.showFeedback('請先輸入或搜尋電視 IP', isError: true);
                                            return;
                                          }
                                          await c.saveOrCreateTvProfile(profile, connectAfter: true);
                                        },
                                        child: const Text(
                                          '連線並配對',
                                          style: TextStyle(fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    height: 45,
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: p.primary,
                                        side: BorderSide(color: p.primary),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: () => c.powerOnWol(
                                        overrideMacs: _parseMacList(),
                                        overrideIp: _ipCtrl.text.trim(),
                                      ),
                                      child: const Text(
                                        '測試開機',
                                        style: TextStyle(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  TextButton(
                                    onPressed: () => c.clearPairingKey(_profileId),
                                    child: Text(
                                      '清除配對金鑰',
                                      style: TextStyle(color: p.muted, fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (isEditingExisting)
                                    TextButton(
                                      onPressed: () async {
                                        await c.deleteTvProfile(_profileId);
                                        if (context.mounted) Navigator.of(context).pop();
                                      },
                                      child: Text(
                                        '刪除此電視',
                                        style: TextStyle(color: p.statusError, fontSize: 13, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                ],
                              ),
                              Divider(color: p.hairline, height: 18),
                              Text(
                                '連線狀態：${isActiveTv ? c.statusDetail : '尚未切換到此電視'}'
                                '${isActiveTv && c.endpointLabel != null ? ' (${c.endpointLabel})' : ''}'
                                '${isActiveTv ? ' · 按鍵通道：${c.isPointerReady ? "已就緒" : "待連線"}' : ''}',
                                style: TextStyle(fontSize: 12, color: p.muted),
                              ),
                              if (isActiveTv) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'DHCP 自動追蹤：${(c.activeTv?.udn.isNotEmpty ?? false) ? '已綁定電視識別碼' : ((c.activeTv?.clientKey.isNotEmpty ?? false) ? '已綁定配對金鑰' : '配對後自動啟用')}',
                                  style: TextStyle(fontSize: 12, color: p.muted),
                                ),
                                if (c.currentForegroundAppId != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '前景 App：${c.currentForegroundAppId}',
                                    style: TextStyle(fontSize: 12, color: p.muted),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  '音效輸出：${c.audioState.soundOutput.isNotEmpty ? c.audioState.soundOutput : '未回報'} · 音量：${c.audioState.volume}/${c.audioState.maxVolume}',
                                  style: TextStyle(fontSize: 12, color: p.muted),
                                ),
                                if (c.lastAudioRawPayload != null && c.lastAudioRawPayload!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  SelectableText(
                                    '音訊原始回報：${c.lastAudioRawPayload}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: p.muted,
                                    ),
                                  ),
                                ],
                              ],
                              if (isActiveTv && c.lastRawError != null && c.lastRawError!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '診斷訊息：${c.lastRawError}',
                                  style: TextStyle(fontSize: 11, color: p.statusError),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                '提示：若要使用手機遠端「開機」，請先在 LG 電視設定開啟「透過 Wi-Fi 開啟電視／行動裝置開啟電視」。',
                                style: TextStyle(fontSize: 12, color: p.muted, height: 1.4),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Band 2: Custom Input Labels & Visibility
                        _SectionBand(
                          title: '2. 自訂輸入來源名稱（簡易模式顯示）',
                          child: Column(
                            children: [
                              for (final id in _allInputIds()) ...[
                                _buildInputEditorRow(p, id, c),
                                const SizedBox(height: 12),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: p.l1,
                    border: Border(top: BorderSide(color: p.hairline)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: p.primaryFg,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        final profile = _buildProfileFromForm();
                        await c.saveOrCreateTvProfile(profile, connectAfter: profile.ip.isNotEmpty);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text(
                        '儲存並返回',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInputEditorRow(Ui3Palette p, String inputId, RemoteController c) {
    final ctrl = _inputNameCtrls.putIfAbsent(inputId, () => TextEditingController());
    final isHidden = _hiddenInputs.contains(inputId);
    final tvDevice = c.externalInputs.where((d) => d.id.toUpperCase() == inputId.toUpperCase());
    final hint = tvDevice.isNotEmpty ? tvDevice.first.label : TvProfile.defaultInputLabel(inputId);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.l0,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairlineStrong),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                TvProfile.defaultInputLabel(inputId),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: p.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                onPressed: () => c.switchInput(
                  inputId,
                  label: ctrl.text.trim().isNotEmpty ? ctrl.text.trim() : hint,
                ),
                child: const Text('測試', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () {
                  setState(() {
                    if (isHidden) {
                      _hiddenInputs.remove(inputId);
                    } else {
                      _hiddenInputs.add(inputId);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isHidden ? p.l2 : p.tintActive,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isHidden ? p.hairlineStrong : p.primary,
                    ),
                  ),
                  child: Text(
                    isHidden ? '已隱藏' : '顯示中',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isHidden ? p.muted : p.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            style: TextStyle(color: p.text, fontSize: 15),
            cursorColor: p.primary,
            decoration: _fieldDecoration(p, '自訂顯示名稱（留空則用電視預設）', hint: hint),
          ),
        ],
      ),
    );
  }
}

class _SectionBand extends StatelessWidget {
  const _SectionBand({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.l1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: p.text),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
