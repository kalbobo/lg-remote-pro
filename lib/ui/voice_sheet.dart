import 'package:material_ui/material_ui.dart';
import '../state/remote_controller.dart';
import 'theme.dart';

Future<void> showVoiceSheet(BuildContext context, RemoteController controller) {
  final p = context.ui3;
  controller.startVoiceListening();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.l1,
    builder: (ctx) => _VoiceSheetBody(controller: controller),
  ).whenComplete(() {
    if (controller.isListening) {
      controller.stopVoiceListening();
    }
  });
}

class _VoiceSheetBody extends StatefulWidget {
  const _VoiceSheetBody({required this.controller});
  final RemoteController controller;

  @override
  State<_VoiceSheetBody> createState() => _VoiceSheetBodyState();
}

class _VoiceSheetBodyState extends State<_VoiceSheetBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const examples = [
      '轉到 55 台',
      '大聲一點',
      '靜音',
      '下一台',
      '切到 HDMI 1',
      '打開 YouTube',
      '關電視',
    ];

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.ui3;
        final c = widget.controller;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                const SizedBox(height: 16),
                Text(
                  '中文語音遙控',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text),
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: () {
                    if (c.isListening) {
                      c.stopVoiceListening();
                    } else {
                      c.startVoiceListening();
                    }
                  },
                  child: AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (context, child) {
                      final scale = c.isListening ? (1.0 + _pulseCtrl.value * 0.14) : 1.0;
                      return Container(
                        width: 108,
                        height: 108,
                        alignment: Alignment.center,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (c.isListening)
                              Transform.scale(
                                scale: scale,
                                child: Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: p.primary.withValues(alpha: 0.22),
                                  ),
                                ),
                              ),
                            Container(
                              width: 78,
                              height: 78,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.isListening ? p.primary : p.l2,
                                border: Border.all(
                                  color: p.primary,
                                  width: c.isListening ? 2.2 : 1.5,
                                ),
                              ),
                              child: Icon(
                                Icons.mic_rounded,
                                size: 38,
                                color: c.isListening ? p.primaryFg : p.primary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  c.recognizedText.isNotEmpty
                      ? '「${c.recognizedText}」'
                      : (c.isListening ? '正在聆聽中...' : '點麥克風開始說話'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: c.recognizedText.isNotEmpty ? 21 : 17,
                    fontWeight: FontWeight.w800,
                    color: c.recognizedText.isNotEmpty ? p.primary : p.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  c.voiceStatusText,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, color: p.muted),
                ),
                if (c.lastUnrecognizedText != null && c.lastUnrecognizedText!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: p.primaryFg,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: () {
                        final text = c.lastUnrecognizedText!;
                        Navigator.of(context).pop();
                        if (c.isYouTubeForeground) {
                          c.searchYouTube(text);
                        } else {
                          c.insertText(text, pressEnter: true, autoRouteYouTube: false);
                        }
                      },
                      child: Text(
                        c.isYouTubeForeground
                            ? '在 YouTube 搜尋「${c.lastUnrecognizedText}」'
                            : '把「${c.lastUnrecognizedText}」輸入到電視搜尋框',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.primary,
                        side: BorderSide(color: p.primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: () {
                        final text = c.lastUnrecognizedText!;
                        Navigator.of(context).pop();
                        if (c.isYouTubeForeground) {
                          c.insertText(text, pressEnter: true, autoRouteYouTube: false);
                        } else {
                          c.searchYouTube(text);
                        }
                      },
                      child: Text(
                        c.isYouTubeForeground ? '輸入到電視一般輸入框' : '改用 YouTube 搜尋',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  if (!c.isYouTubeForeground) ...[
                    const SizedBox(height: 8),
                    Text(
                      c.unsupportedKeyboardAppName != null
                          ? '偵測到「${c.unsupportedKeyboardAppName}」使用自繪鍵盤，無法直接送字到輸入框'
                          : '說明：「輸入到電視搜尋框」僅支援 LG 瀏覽器、LG 首頁搜尋欄等系統輸入框；Netflix / Disney+ / HBO Max 不支援',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: c.unsupportedKeyboardAppName != null ? p.statusWarn : p.muted,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '常用說法（也可以直接點選測試）',
                    style: TextStyle(fontSize: 12.5, color: p.muted, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: examples
                      .map(
                        (phrase) => GestureDetector(
                          onTap: () => c.executeVoiceText(phrase),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: p.l0,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: p.hairlineStrong),
                            ),
                            child: Text(
                              phrase,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.text,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
