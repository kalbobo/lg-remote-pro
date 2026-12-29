import 'package:material_ui/material_ui.dart';
import '../models/tv_models.dart';
import '../state/remote_controller.dart';
import 'full_mode_view.dart';
import 'simple_mode_view.dart';
import 'theme.dart';
import 'tv_manager_sheet.dart';
import 'tv_settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final RemoteController controller;

  Color _dotColor(Ui3Palette p, TvConnectionStatus status, {bool isWaking = false}) {
    if (isWaking) return p.statusWarn;
    switch (status) {
      case TvConnectionStatus.connected:
        return p.statusGreen;
      case TvConnectionStatus.waitingForPairing:
      case TvConnectionStatus.connecting:
        return p.statusWarn;
      case TvConnectionStatus.error:
      case TvConnectionStatus.disconnected:
        return p.statusError;
      case TvConnectionStatus.unconfigured:
        return p.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final tv = controller.activeTv;
        final status = controller.status;
        final feedback = controller.feedback;

        return Scaffold(
          backgroundColor: p.l0,
          body: Stack(
            children: [
              Column(
                children: [
                  // UI 3.0 L1 Top Header Band + 1px Hairline Divider
                  Container(
                    decoration: BoxDecoration(
                      color: p.l1,
                      border: Border(bottom: BorderSide(color: p.hairline)),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => showTvManagerSheet(context, controller),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: p.l2,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: p.hairline),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: _dotColor(
                                            p,
                                            status,
                                            isWaking: controller.isWaking,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          tv?.name ?? '選擇 LG 電視',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: p.text,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 19,
                                        color: p.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            CapsuleThemeSwitch(
                              isDark: controller.isDarkTheme,
                              onToggle: () => controller.toggleDarkTheme(),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => TvSettingsScreen(
                                      controller: controller,
                                      initialProfile: tv,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: p.l2,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: p.hairline),
                                ),
                                child: Icon(
                                  Icons.settings_rounded,
                                  size: 20,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // UI 3.0 2px Copper-Amber Sliding Underline Mode Bar
                  Container(
                    color: p.l0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Ui3UnderlineTabBar(
                      labels: const ['簡易大字', '完整遙控'],
                      selectedIndex: controller.mode == RemoteMode.simple ? 0 : 1,
                      onSelected: (idx) => controller.setMode(
                        idx == 0 ? RemoteMode.simple : RemoteMode.full,
                      ),
                      height: 42,
                    ),
                  ),

                  // Onboarding Banner if no TV is configured yet
                  if (tv == null || tv.ip.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: p.primary,
                            foregroundColor: p.primaryFg,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TvSettingsScreen(
                                  controller: controller,
                                  initialProfile: null,
                                ),
                              ),
                            );
                          },
                          child: const Text(
                            '新增家裡的第一台 LG 電視',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),

                  // Pairing Prompt Banner
                  if (status == TvConnectionStatus.waitingForPairing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: p.statusWarnBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.statusWarn, width: 1.2),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: p.statusWarn,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '請拿起電視遙控器，在畫面上按一次「允許」',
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

                  // Wake-on-LAN Banner
                  if (controller.isWaking && status != TvConnectionStatus.waitingForPairing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: p.statusWarnBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.statusWarn, width: 1.2),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: p.statusWarn,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '正在喚醒電視中，請稍候...',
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

                  // Main Remote Body (no bottom WSS / IP footer bar)
                  Expanded(
                    child: SafeArea(
                      top: false,
                      child: controller.mode == RemoteMode.simple
                          ? SimpleModeView(controller: controller)
                          : FullModeView(controller: controller),
                    ),
                  ),
                ],
              ),

              // Transient Floating Feedback Toast
              if (feedback != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 18,
                  child: SafeArea(
                    child: GestureDetector(
                      onTap: () => controller.dismissFeedback(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        decoration: BoxDecoration(
                          color: feedback.isError ? p.stopBg : p.primary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: feedback.isError ? p.stopBorder : p.primary,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                feedback.text,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: feedback.isError ? p.stopText : p.primaryFg,
                                ),
                              ),
                            ),
                            if (feedback.showReconnect) ...[
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () {
                                  controller.dismissFeedback();
                                  controller.connectActiveTv();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: p.l0,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: feedback.isError ? p.stopBorder : p.hairlineStrong,
                                    ),
                                  ),
                                  child: Text(
                                    '重連',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: p.text,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
