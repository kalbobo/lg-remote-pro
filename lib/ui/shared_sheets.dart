import 'package:material_ui/material_ui.dart';
import '../models/tv_models.dart';
import '../state/remote_controller.dart';
import 'theme.dart';

Future<void> showNumpadSheet(BuildContext context, RemoteController controller) {
  final p = context.ui3;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.l1,
    builder: (ctx) => _NumpadSheetContent(controller: controller),
  );
}

class _NumpadSheetContent extends StatefulWidget {
  const _NumpadSheetContent({required this.controller});
  final RemoteController controller;

  @override
  State<_NumpadSheetContent> createState() => _NumpadSheetContentState();
}

class _NumpadSheetContentState extends State<_NumpadSheetContent> {
  String _buffer = '';
  bool _instantMode = false;

  void _tapDigit(String d) {
    if (_instantMode) {
      widget.controller.sendButton(d);
      setState(() => _buffer = d);
      return;
    }
    if (_buffer.length < 4) {
      setState(() => _buffer += d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: p.hairlineStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '數字轉台',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text),
                ),
                GestureDetector(
                  onTap: () => setState(() => _instantMode = !_instantMode),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: _instantMode ? p.tintActive : p.l2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _instantMode ? p.primary : p.hairlineStrong,
                      ),
                    ),
                    child: Text(
                      _instantMode ? '模式：按即送出' : '模式：先輸台號',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _instantMode ? p.primary : p.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.l0,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.hairlineStrong),
              ),
              child: Text(
                _buffer.isEmpty ? '輸入頻道號碼' : '第 $_buffer 台',
                style: TextStyle(
                  fontSize: _buffer.isEmpty ? 17 : 27,
                  fontWeight: FontWeight.w800,
                  color: _buffer.isEmpty ? p.muted : p.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ]) ...[
              Row(
                children: row
                    .map(
                      (d) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _NumpadKey(label: d, onTap: () => _tapDigit(d)),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 9),
            ],
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _NumpadKey(
                      label: '清除',
                      fontSize: 16,
                      color: p.l2,
                      textColor: p.textSecondary,
                      onTap: () => setState(() => _buffer = ''),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _NumpadKey(label: '0', onTap: () => _tapDigit('0')),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _NumpadKey(
                      label: '轉台',
                      fontSize: 17,
                      color: p.primary,
                      borderColor: p.primary,
                      textColor: p.primaryFg,
                      onTap: () {
                        if (_buffer.isNotEmpty) {
                          widget.controller.sendDigits(_buffer);
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NumpadKey extends StatelessWidget {
  const _NumpadKey({
    required this.label,
    required this.onTap,
    this.color,
    this.borderColor,
    this.textColor,
    this.fontSize = 25,
  });

  final String label;
  final VoidCallback onTap;
  final Color? color;
  final Color? borderColor;
  final Color? textColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Material(
      color: color ?? p.l0,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor ?? p.hairlineStrong),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: textColor ?? p.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showInputsSheet(BuildContext context, RemoteController controller) {
  final p = context.ui3;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.l1,
    builder: (ctx) {
      return ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final p = context.ui3;
          final inputs = controller.visibleInputs;
          final tv = controller.activeTv;
          final activeId = controller.currentInputId;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.hairlineStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '切換輸入來源',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text),
                      ),
                      TextButton(
                        onPressed: () => controller.refreshInputsAndApps(),
                        child: Text(
                          '重新讀取',
                          style: TextStyle(color: p.primary, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: inputs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 9),
                      itemBuilder: (context, index) {
                        final dev = inputs[index];
                        final label = tv?.displayNameForInput(dev.id, tvLabel: dev.label) ??
                            TvProfile.defaultInputLabel(dev.id);
                        final isActive = activeId != null &&
                            activeId.toUpperCase() == dev.id.toUpperCase();

                        return Material(
                          color: isActive ? p.tintActive : p.l0,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              controller.switchInput(dev.id, label: label);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isActive ? p.primary : p.hairlineStrong,
                                  width: isActive ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(11),
                                      color: isActive ? p.primary : p.l2,
                                      border: Border.all(
                                        color: isActive ? p.primary : p.hairline,
                                      ),
                                    ),
                                    child: Icon(
                                      dev.id.toUpperCase() == 'LIVE_TV'
                                          ? Icons.live_tv_rounded
                                          : Icons.settings_input_hdmi_rounded,
                                      color: isActive ? p.primaryFg : p.primary,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: p.text,
                                          ),
                                        ),
                                        Text(
                                          TvProfile.defaultInputLabel(dev.id),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: p.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isActive)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: p.primary,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '目前畫面',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: p.primaryFg,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> showAppsSheet(BuildContext context, RemoteController controller) {
  final p = context.ui3;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.l1,
    builder: (ctx) {
      return ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final p = context.ui3;
          final apps = controller.launchPoints.isNotEmpty
              ? controller.launchPoints
              : const [
                  TvAppInfo(id: 'youtube.leanback.v4', title: 'YouTube'),
                  TvAppInfo(id: 'netflix', title: 'Netflix'),
                  TvAppInfo(id: 'com.disney.disneyplus-prod', title: 'Disney+'),
                  TvAppInfo(id: 'amazon', title: 'Prime Video'),
                  TvAppInfo(id: 'spotify-beehive', title: 'Spotify'),
                  TvAppInfo(id: 'com.webos.app.browser', title: '網頁瀏覽器'),
                ];

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.72,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.hairlineStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '快速開啟電視 App',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text),
                        ),
                        TextButton(
                          onPressed: () => controller.refreshInputsAndApps(),
                          child: Text(
                            '更新清單',
                            style: TextStyle(color: p.primary, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: GridView.builder(
                        shrinkWrap: true,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 2.35,
                        ),
                        itemCount: apps.length,
                        itemBuilder: (context, index) {
                          final app = apps[index];
                          return Material(
                            color: p.l0,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                controller.launchApp(app.id, app.title);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: p.hairlineStrong),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(9),
                                        color: p.tintActive,
                                        border: Border.all(color: p.activeBorder),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        app.title.isNotEmpty
                                            ? app.title.characters.first.toUpperCase()
                                            : 'A',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: p.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        app.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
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
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> showTextInputDialog(BuildContext context, RemoteController controller) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _TextInputDialogContent(controller: controller),
  );
}

class _TextInputDialogContent extends StatefulWidget {
  const _TextInputDialogContent({required this.controller});
  final RemoteController controller;

  @override
  State<_TextInputDialogContent> createState() => _TextInputDialogContentState();
}

class _TextInputDialogContentState extends State<_TextInputDialogContent> {
  final TextEditingController _textCtrl = TextEditingController();
  late bool _youtubeMode;

  @override
  void initState() {
    super.initState();
    _youtubeMode = widget.controller.isYouTubeForeground;
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _textCtrl.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop();
    if (_youtubeMode) {
      widget.controller.searchYouTube(value);
    } else {
      widget.controller.insertText(value, pressEnter: true, autoRouteYouTube: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return AlertDialog(
      backgroundColor: p.l1,
      title: Text(
        '輸入文字到電視',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.text),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Ui3UnderlineTabBar(
              labels: const ['YouTube 搜尋', '電視輸入框'],
              selectedIndex: _youtubeMode ? 0 : 1,
              onSelected: (idx) => setState(() => _youtubeMode = idx == 0),
              height: 38,
            ),
            const SizedBox(height: 10),
            if (_youtubeMode)
              Text(
                '直接帶出電視 YouTube 搜尋結果（支援繁體中文、英文，也可貼上 YouTube 影片網址直接播放）。',
                style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4),
              )
            else ...[
              if (widget.controller.unsupportedKeyboardAppName != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.statusWarnBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.statusWarn),
                  ),
                  child: Text(
                    '目前電視開啟的是「${widget.controller.unsupportedKeyboardAppName}」，該 App 使用自繪鍵盤（含注音鍵盤），不支援手機直接送字；建議改用體感滑鼠點字，或在手機端 App 搜尋加入片單。',
                    style: TextStyle(fontSize: 12.5, color: p.text, height: 1.4),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.l0,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.hairlineStrong),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '支援情景：LG 內建瀏覽器、LG 首頁搜尋欄、LG Content Store、電視設定／Wi-Fi 密碼框等「使用 LG 原生系統鍵盤」的畫面（請先點開輸入框，支援中英文）。',
                      style: TextStyle(fontSize: 12, color: p.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '不支援 App：Netflix、Disney+、HBO Max、Prime Video 等使用自繪注音／英文鍵盤的串流 App（受 LG 電視系統限制，無法直接送字）。',
                      style: TextStyle(fontSize: 12, color: p.statusWarn, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _textCtrl,
              autofocus: true,
              style: TextStyle(color: p.text),
              cursorColor: p.primary,
              decoration: InputDecoration(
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
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (!_youtubeMode) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.text,
                    side: BorderSide(color: p.hairlineStrong),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => widget.controller.deleteTextCharacters(count: 1),
                  child: const Text('刪除一字', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('取消', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            foregroundColor: p.primaryFg,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _submit,
          child: Text(
            _youtubeMode ? 'YouTube 搜尋' : '輸入並送出',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
