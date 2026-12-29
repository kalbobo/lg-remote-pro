import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../models/tv_models.dart';
import '../state/remote_controller.dart';
import 'shared_sheets.dart';
import 'theme.dart';
import 'voice_sheet.dart';

class SimpleModeView extends StatelessWidget {
  const SimpleModeView({super.key, required this.controller});

  final RemoteController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    final isConnected = controller.isConnected;
    final isWaking = controller.isWaking;
    final audio = controller.audioState;
    final inputs = controller.visibleInputs;
    final tv = controller.activeTv;
    final activeInput = controller.currentInputId;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 84),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Action Row: Power (Style B when on, Primary when off) + Voice
          Row(
            children: [
              Expanded(
                child: _BigActionBandButton(
                  height: 64,
                  color: isWaking
                      ? p.statusWarnBg
                      : (isConnected ? p.stopBg : p.primary),
                  borderColor: isWaking
                      ? p.statusWarn
                      : (isConnected ? p.stopBorder : p.primary),
                  icon: Icons.power_settings_new_rounded,
                  iconColor: isWaking
                      ? p.statusWarn
                      : (isConnected ? p.stopText : p.primaryFg),
                  label: isWaking ? '喚醒中...' : (isConnected ? '關電視' : '開電視'),
                  textColor: isWaking
                      ? p.text
                      : (isConnected ? p.stopText : p.primaryFg),
                  fontSize: isWaking ? 17 : 21,
                  isLoading: isWaking,
                  onTap: isWaking
                      ? null
                      : () {
                          if (isConnected) {
                            controller.powerOff();
                          } else {
                            controller.powerOnWol();
                          }
                        },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BigActionBandButton(
                  height: 64,
                  color: p.primary,
                  borderColor: p.primary,
                  icon: Icons.mic_rounded,
                  iconColor: p.primaryFg,
                  label: '按住說話',
                  textColor: p.primaryFg,
                  fontSize: 21,
                  onTap: () => showVoiceSheet(context, controller),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Giant Dual-Column Volume & Channel Rockers
          Row(
            children: [
              Expanded(
                child: _GiantRockerBand(
                  title: '音量',
                  topLabel: '大聲',
                  topIcon: Icons.add_rounded,
                  onTop: () => controller.volumeUp(steps: 1),
                  enableHoldRepeat: true,
                  centerWidget: GestureDetector(
                    onTap: () => controller.toggleMute(),
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: audio.muted ? p.stopBg : p.l0,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: audio.muted ? p.stopBorder : p.hairlineStrong,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            audio.muted ? '已靜音' : (audio.known ? '${audio.volume}' : '--'),
                            style: TextStyle(
                              fontSize: audio.muted ? 19 : 27,
                              fontWeight: FontWeight.w900,
                              color: audio.muted ? p.stopText : p.primary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            audio.muted ? '點此恢復' : '點此靜音',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  bottomLabel: '小聲',
                  bottomIcon: Icons.remove_rounded,
                  onBottom: () => controller.volumeDown(steps: 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GiantRockerBand(
                  title: '選台',
                  topLabel: '下一台',
                  topIcon: Icons.keyboard_arrow_up_rounded,
                  onTop: () => controller.channelUp(),
                  centerWidget: GestureDetector(
                    onTap: () => showNumpadSheet(context, controller),
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: p.l0,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.hairlineStrong),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.dialpad_rounded, size: 26, color: p.text),
                          const SizedBox(height: 4),
                          Text(
                            '數字轉台',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: p.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  bottomLabel: '上一台',
                  bottomIcon: Icons.keyboard_arrow_down_rounded,
                  onBottom: () => controller.channelDown(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Dynamic Large-Text Input Source Bands
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '切換電視來源',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.text,
                ),
              ),
              TextButton(
                onPressed: () => controller.refreshInputsAndApps(),
                child: Text(
                  '重新整理',
                  style: TextStyle(
                    color: p.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          for (var i = 0; i < inputs.length; i++) ...[
            _SimpleInputBand(
              label: tv?.displayNameForInput(inputs[i].id, tvLabel: inputs[i].label) ??
                  TvProfile.defaultInputLabel(inputs[i].id),
              subtitle: TvProfile.defaultInputLabel(inputs[i].id),
              isActive: activeInput != null &&
                  activeInput.toUpperCase() == inputs[i].id.toUpperCase(),
              isLiveTv: inputs[i].id.toUpperCase() == 'LIVE_TV',
              onTap: () => controller.switchInput(
                inputs[i].id,
                label: tv?.displayNameForInput(inputs[i].id, tvLabel: inputs[i].label),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _BigActionBandButton extends StatelessWidget {
  const _BigActionBandButton({
    required this.height,
    required this.color,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.textColor,
    required this.fontSize,
    required this.onTap,
    this.isLoading = false,
  });

  final double height;
  final Color color;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final String label;
  final Color textColor;
  final double fontSize;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: 1.4),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                SizedBox(
                  width: 21,
                  height: 21,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: iconColor,
                  ),
                )
              else
                Icon(icon, color: iconColor, size: 26),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GiantRockerBand extends StatelessWidget {
  const _GiantRockerBand({
    required this.title,
    required this.topLabel,
    required this.topIcon,
    required this.onTop,
    required this.centerWidget,
    required this.bottomLabel,
    required this.bottomIcon,
    required this.onBottom,
    this.enableHoldRepeat = false,
  });

  final String title;
  final String topLabel;
  final IconData topIcon;
  final VoidCallback onTop;
  final Widget centerWidget;
  final String bottomLabel;
  final IconData bottomIcon;
  final VoidCallback onBottom;
  final bool enableHoldRepeat;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Container(
      decoration: BoxDecoration(
        color: p.l1,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairlineStrong),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 6),
          _HoldRepeatableArea(
            enableHoldRepeat: enableHoldRepeat,
            onTrigger: onTop,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              child: Column(
                children: [
                  Icon(topIcon, size: 42, color: p.text),
                  Text(
                    topLabel,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          centerWidget,
          const SizedBox(height: 6),
          _HoldRepeatableArea(
            enableHoldRepeat: enableHoldRepeat,
            onTrigger: onBottom,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              child: Column(
                children: [
                  Icon(bottomIcon, size: 42, color: p.text),
                  Text(
                    bottomLabel,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HoldRepeatableArea extends StatefulWidget {
  const _HoldRepeatableArea({
    required this.onTrigger,
    required this.enableHoldRepeat,
    required this.child,
  });

  final VoidCallback onTrigger;
  final bool enableHoldRepeat;
  final Widget child;

  @override
  State<_HoldRepeatableArea> createState() => _HoldRepeatableAreaState();
}

class _HoldRepeatableAreaState extends State<_HoldRepeatableArea> {
  Timer? _repeatTimer;

  @override
  void dispose() {
    _stopRepeat();
    super.dispose();
  }

  void _startRepeat() {
    if (!widget.enableHoldRepeat) return;
    _stopRepeat();
    widget.onTrigger();
    _repeatTimer = Timer.periodic(const Duration(milliseconds: 280), (_) {
      widget.onTrigger();
    });
  }

  void _stopRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final inkWell = InkWell(
      onTap: widget.onTrigger,
      borderRadius: BorderRadius.circular(14),
      child: widget.child,
    );
    if (!widget.enableHoldRepeat) return inkWell;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: (_) => _startRepeat(),
      onLongPressEnd: (_) => _stopRepeat(),
      onLongPressCancel: _stopRepeat,
      child: inkWell,
    );
  }
}

class _SimpleInputBand extends StatelessWidget {
  const _SimpleInputBand({
    required this.label,
    required this.subtitle,
    required this.isActive,
    required this.isLiveTv,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool isActive;
  final bool isLiveTv;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Material(
      color: isActive ? p.tintActive : p.l1,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActive ? p.primary : p.hairlineStrong,
              width: isActive ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: isActive ? p.primary : p.l2,
                  border: Border.all(
                    color: isActive ? p.primary : p.hairline,
                  ),
                ),
                child: Icon(
                  isLiveTv ? Icons.live_tv_rounded : Icons.settings_input_hdmi_rounded,
                  color: isActive ? p.primaryFg : p.primary,
                  size: 27,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isActive ? '正在這個畫面' : subtitle,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                        color: isActive ? p.primary : p.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '目前',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: p.primaryFg,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
