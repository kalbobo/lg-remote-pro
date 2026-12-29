import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../protocol/air_mouse_math.dart';
import '../state/remote_controller.dart';
import 'shared_sheets.dart';
import 'theme.dart';
import 'voice_sheet.dart';

enum _DeckMode { dpad, touchpad, airMouse }

class FullModeView extends StatefulWidget {
  const FullModeView({super.key, required this.controller});

  final RemoteController controller;

  @override
  State<FullModeView> createState() => _FullModeViewState();
}

class _FullModeViewState extends State<FullModeView> {
  _DeckMode _deckMode = _DeckMode.dpad;

  // Touchpad state
  DateTime _lastMoveSent = DateTime.fromMillisecondsSinceEpoch(0);
  double _accumDx = 0;
  double _accumDy = 0;

  // Air-mouse state
  final AirMouseFilter _airFilter = AirMouseFilter();
  bool _airMouseActive = true;
  bool _holdToMove = false;
  bool _holdingPad = false;
  DateTime? _holdDownTime;
  bool _usingTiltFallback = false;
  bool _hasMoveActivity = false;
  Timer? _moveDotTimer;
  DateTime? _lastGyroTime;
  DateTime _lastAirSend = DateTime.fromMillisecondsSinceEpoch(0);
  int _airAccumDx = 0;
  int _airAccumDy = 0;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;

  @override
  void dispose() {
    _cancelAirMouseSubscriptions();
    _moveDotTimer?.cancel();
    super.dispose();
  }

  void _setDeckMode(_DeckMode mode) {
    if (_deckMode == mode) return;
    setState(() {
      _deckMode = mode;
      if (mode == _DeckMode.airMouse) {
        _airMouseActive = true;
      }
    });
    _syncAirMouseSubscriptions();
  }

  void _toggleAirMouseActive() {
    setState(() {
      _airMouseActive = !_airMouseActive;
      if (!_airMouseActive) {
        _holdingPad = false;
        _hasMoveActivity = false;
      }
    });
    _syncAirMouseSubscriptions();
  }

  void _setHoldToMove(bool value) {
    if (_holdToMove == value) return;
    setState(() {
      _holdToMove = value;
      _holdingPad = false;
    });
    _lastGyroTime = null;
    _airAccumDx = 0;
    _airAccumDy = 0;
    _airFilter.reset();
  }

  void _setHoldingPad(bool holding) {
    if (_holdingPad == holding) return;
    setState(() => _holdingPad = holding);
    if (!holding) {
      _lastGyroTime = null;
      _airAccumDx = 0;
      _airAccumDy = 0;
      _airFilter.reset();
    }
  }

  void _syncAirMouseSubscriptions() {
    final shouldRun = _deckMode == _DeckMode.airMouse && _airMouseActive;
    if (!shouldRun) {
      _cancelAirMouseSubscriptions();
      return;
    }
    _accelSub ??= accelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(
      _onAccelerometerEvent,
      onError: (_) {},
      cancelOnError: false,
    );
    if (_gyroSub == null && !_usingTiltFallback) {
      _gyroSub = gyroscopeEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(
        _onGyroscopeEvent,
        onError: (_) {
          if (!mounted) return;
          setState(() => _usingTiltFallback = true);
          _gyroSub?.cancel();
          _gyroSub = null;
        },
        cancelOnError: true,
      );
    }
  }

  void _cancelAirMouseSubscriptions() {
    _gyroSub?.cancel();
    _gyroSub = null;
    _accelSub?.cancel();
    _accelSub = null;
    _lastGyroTime = null;
    _airAccumDx = 0;
    _airAccumDy = 0;
    _airFilter.reset();
  }

  void _pulseMoveActivity() {
    if (!_hasMoveActivity && mounted) {
      setState(() => _hasMoveActivity = true);
    }
    _moveDotTimer?.cancel();
    _moveDotTimer = Timer(const Duration(milliseconds: 220), () {
      if (mounted && _hasMoveActivity) {
        setState(() => _hasMoveActivity = false);
      }
    });
  }

  void _onAccelerometerEvent(AccelerometerEvent event) {
    _airFilter.updateGravity(event.x, event.y, event.z);
    if (!_usingTiltFallback) return;
    if (!_airMouseActive || (_holdToMove && !_holdingPad)) return;

    final now = DateTime.now();
    if (now.difference(_lastAirSend).inMilliseconds < 32) return;
    final delta = _airFilter.processTiltFallback(
      ax: event.x,
      ay: event.y,
      sensitivity: widget.controller.airMouseSensitivity,
    );
    if (delta != null) {
      _lastAirSend = now;
      widget.controller.movePointer(delta.dx, delta.dy);
      _pulseMoveActivity();
    }
  }

  void _onGyroscopeEvent(GyroscopeEvent event) {
    if (!_airMouseActive || (_holdToMove && !_holdingPad)) {
      _lastGyroTime = null;
      _airAccumDx = 0;
      _airAccumDy = 0;
      return;
    }

    final now = DateTime.now();
    final prev = _lastGyroTime;
    _lastGyroTime = now;
    if (prev == null) return;

    final dtSeconds = now.difference(prev).inMicroseconds / 1000000.0;
    final delta = _airFilter.processGyro(
      gx: event.x,
      gy: event.y,
      gz: event.z,
      dtSeconds: dtSeconds,
      sensitivity: widget.controller.airMouseSensitivity,
    );
    if (delta != null) {
      _airAccumDx += delta.dx;
      _airAccumDy += delta.dy;
    }

    if (now.difference(_lastAirSend).inMilliseconds >= 16 &&
        (_airAccumDx != 0 || _airAccumDy != 0)) {
      final dx = _airAccumDx.clamp(-120, 120);
      final dy = _airAccumDy.clamp(-120, 120);
      _airAccumDx = 0;
      _airAccumDy = 0;
      _lastAirSend = now;
      widget.controller.movePointer(dx, dy);
      _pulseMoveActivity();
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    _accumDx += details.delta.dx * 2.2;
    _accumDy += details.delta.dy * 2.2;
    final now = DateTime.now();
    if (now.difference(_lastMoveSent).inMilliseconds >= 28) {
      final dx = _accumDx.round();
      final dy = _accumDy.round();
      _accumDx = 0;
      _accumDy = 0;
      _lastMoveSent = now;
      if (dx != 0 || dy != 0) {
        widget.controller.movePointer(dx, dy);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    final c = widget.controller;
    final isConnected = c.isConnected;
    final isWaking = c.isWaking;
    final audio = c.audioState;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
      child: Column(
        children: [
          // Top action bar: Power (Style B when on), Input, Apps, Keyboard, Mic
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ActionKeyButton(
                icon: Icons.power_settings_new_rounded,
                label: isWaking ? '喚醒中' : (isConnected ? '關機' : '開機'),
                bgColor: isWaking
                    ? p.statusWarnBg
                    : (isConnected ? p.stopBg : p.primary),
                borderColor: isWaking
                    ? p.statusWarn
                    : (isConnected ? p.stopBorder : p.primary),
                iconColor: isWaking
                    ? p.statusWarn
                    : (isConnected ? p.stopText : p.primaryFg),
                isLoading: isWaking,
                onTap: isWaking ? null : () => isConnected ? c.powerOff() : c.powerOnWol(),
              ),
              _ActionKeyButton(
                icon: Icons.settings_input_hdmi_rounded,
                label: '輸入',
                onTap: () => showInputsSheet(context, c),
              ),
              _ActionKeyButton(
                icon: Icons.apps_rounded,
                label: '應用',
                onTap: () => showAppsSheet(context, c),
              ),
              _ActionKeyButton(
                icon: Icons.keyboard_rounded,
                label: '打字',
                onTap: () => showTextInputDialog(context, c),
              ),
              _ActionKeyButton(
                icon: Icons.mic_rounded,
                label: '聲控',
                bgColor: p.primary,
                borderColor: p.primary,
                iconColor: p.primaryFg,
                onTap: () => showVoiceSheet(context, c),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // UI 3.0 2px Sliding Underline Deck Switcher: D-Pad | Touchpad | Air-Mouse
          Ui3UnderlineTabBar(
            labels: const ['方向鍵', '觸控板', '體感滑鼠'],
            selectedIndex: _deckMode.index,
            onSelected: (idx) => _setDeckMode(_DeckMode.values[idx]),
            height: 40,
          ),

          const SizedBox(height: 14),

          // Center Deck Content
          if (_deckMode == _DeckMode.dpad)
            _buildDPad(c, p)
          else if (_deckMode == _DeckMode.touchpad)
            _buildTouchpad(c, p)
          else
            _buildAirMouse(c, p),

          const SizedBox(height: 14),

          // Navigation row: Back, Home, Menu, Exit
          Row(
            children: [
              Expanded(
                child: _NavKeyButton(
                  icon: Icons.arrow_back_rounded,
                  label: '返回',
                  onTap: () => c.sendButton('BACK'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NavKeyButton(
                  icon: Icons.home_rounded,
                  label: '首頁',
                  accent: true,
                  onTap: () => c.sendButton('HOME'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NavKeyButton(
                  icon: Icons.menu_rounded,
                  label: '選單',
                  onTap: () => c.sendButton('MENU'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NavKeyButton(
                  icon: Icons.exit_to_app_rounded,
                  label: '退出',
                  onTap: () => c.sendButton('EXIT'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Twin Volume & Channel Rockers
          Row(
            children: [
              Expanded(
                child: _CompactRocker(
                  topIcon: Icons.add_rounded,
                  onTop: () => c.volumeUp(),
                  centerTitle: audio.muted ? '靜音' : (audio.known ? '${audio.volume}' : 'VOL'),
                  centerSubtitle: audio.muted ? '點此恢復' : '靜音',
                  centerHighlight: audio.muted,
                  onCenter: () => c.toggleMute(),
                  bottomIcon: Icons.remove_rounded,
                  onBottom: () => c.volumeDown(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CompactRocker(
                  topIcon: Icons.keyboard_arrow_up_rounded,
                  onTop: () => c.channelUp(),
                  centerTitle: 'CH',
                  centerSubtitle: '0-9 數字',
                  onCenter: () => showNumpadSheet(context, c),
                  bottomIcon: Icons.keyboard_arrow_down_rounded,
                  onBottom: () => c.channelDown(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Media Playback Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            decoration: BoxDecoration(
              color: p.l1,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.hairlineStrong),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _MediaIcon(icon: Icons.fast_rewind_rounded, label: '倒轉', onTap: () => c.sendButton('REWIND')),
                _MediaIcon(icon: Icons.play_arrow_rounded, label: '播放', onTap: () => c.sendButton('PLAY')),
                _MediaIcon(icon: Icons.pause_rounded, label: '暫停', onTap: () => c.sendButton('PAUSE')),
                _MediaIcon(icon: Icons.fast_forward_rounded, label: '快轉', onTap: () => c.sendButton('FASTFORWARD')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDPad(RemoteController c, Ui3Palette p) {
    return Container(
      height: 232,
      alignment: Alignment.center,
      child: SizedBox(
        width: 224,
        height: 224,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Precision matte dial ring (zero blurry drop shadow)
            Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.l1,
                border: Border.all(color: p.hairlineStrong, width: 1.5),
              ),
            ),
            Positioned(
              top: 10,
              child: IconButton(
                iconSize: 38,
                icon: Icon(Icons.keyboard_arrow_up_rounded, color: p.text),
                onPressed: () => c.sendButton('UP'),
              ),
            ),
            Positioned(
              bottom: 10,
              child: IconButton(
                iconSize: 38,
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: p.text),
                onPressed: () => c.sendButton('DOWN'),
              ),
            ),
            Positioned(
              left: 10,
              child: IconButton(
                iconSize: 38,
                icon: Icon(Icons.keyboard_arrow_left_rounded, color: p.text),
                onPressed: () => c.sendButton('LEFT'),
              ),
            ),
            Positioned(
              right: 10,
              child: IconButton(
                iconSize: 38,
                icon: Icon(Icons.keyboard_arrow_right_rounded, color: p.text),
                onPressed: () => c.sendButton('RIGHT'),
              ),
            ),
            // Copper-Amber central OK sphere
            Material(
              color: p.primary,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => c.sendButton('ENTER'),
                child: Container(
                  width: 82,
                  height: 82,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.primaryHover, width: 1.5),
                  ),
                  child: Text(
                    'OK',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      color: p.primaryFg,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTouchpad(RemoteController c, Ui3Palette p) {
    return Container(
      height: 232,
      decoration: BoxDecoration(
        color: p.l1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.primary.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: _onPanUpdate,
              onTap: () => c.clickPointer(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.mouse_rounded,
                    size: 38,
                    color: p.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '在這裡滑動控制電視游標',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '輕點一下 = 確定 / 點擊',
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 52,
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: p.hairline)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: '向上捲動',
                  icon: Icon(Icons.arrow_drop_up_rounded, size: 32, color: p.text),
                  onPressed: () => c.scrollPointer(0, 6),
                ),
                Text('捲動', style: TextStyle(fontSize: 11, color: p.muted)),
                IconButton(
                  tooltip: '向下捲動',
                  icon: Icon(Icons.arrow_drop_down_rounded, size: 32, color: p.text),
                  onPressed: () => c.scrollPointer(0, -6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAirMouse(RemoteController c, Ui3Palette p) {
    final activeDotColor = _airMouseActive ? p.statusGreen : p.muted;
    final statusLabel = !_airMouseActive
        ? '已暫停'
        : (_usingTiltFallback ? '傾斜備援開啟' : '體感開啟');

    return Container(
      height: 244,
      decoration: BoxDecoration(
        color: p.l1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _airMouseActive ? p.primary.withValues(alpha: 0.6) : p.hairlineStrong,
          width: 1.4,
        ),
      ),
      child: Column(
        children: [
          // Top control strip: active toggle + continuous/hold mode switch
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _toggleAirMouseActive,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _airMouseActive ? p.statusGreenBg : p.l2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _airMouseActive
                            ? p.statusGreen.withValues(alpha: 0.5)
                            : p.hairlineStrong,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: activeDotColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _airMouseActive ? p.statusGreen : p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: p.l0,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.hairlineStrong),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MiniModeChip(
                        label: '持續模式',
                        selected: !_holdToMove,
                        onTap: () => _setHoldToMove(false),
                      ),
                      _MiniModeChip(
                        label: '按住移動',
                        selected: _holdToMove,
                        onTap: () => _setHoldToMove(true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Center OK click pad + vertical scroll buttons
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 8, 4),
                    child: Listener(
                      onPointerDown: (_) {
                        _holdDownTime = DateTime.now();
                        _setHoldingPad(true);
                      },
                      onPointerUp: (_) => _setHoldingPad(false),
                      onPointerCancel: (_) => _setHoldingPad(false),
                      child: Material(
                        color: p.primary,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            final downAt = _holdDownTime;
                            if (_holdToMove &&
                                downAt != null &&
                                DateTime.now().difference(downAt).inMilliseconds >= 320) {
                              return;
                            }
                            c.clickPointer();
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _holdingPad ? p.text : p.primaryHover,
                                width: _holdingPad ? 2 : 1.2,
                              ),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned(
                                  top: 10,
                                  right: 12,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 120),
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _hasMoveActivity
                                          ? p.primaryFg
                                          : p.primaryFg.withValues(alpha: 0.28),
                                    ),
                                  ),
                                ),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.ads_click_rounded,
                                      size: 30,
                                      color: p.primaryFg,
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      '點擊 / OK',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        color: p.primaryFg,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      !_airMouseActive
                                          ? '點擊上方開啟體感游標'
                                          : (_holdToMove
                                              ? '按住此區晃動手機移動游標'
                                              : '轉動手腕即可移動游標'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: p.primaryFg.withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 52,
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: p.hairline)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        tooltip: '向上捲動',
                        icon: Icon(Icons.arrow_drop_up_rounded, size: 32, color: p.text),
                        onPressed: () => c.scrollPointer(0, 6),
                      ),
                      Text('捲動', style: TextStyle(fontSize: 11, color: p.muted)),
                      IconButton(
                        tooltip: '向下捲動',
                        icon: Icon(Icons.arrow_drop_down_rounded, size: 32, color: p.text),
                        onPressed: () => c.scrollPointer(0, -6),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom compact sensitivity slider
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 12, 6),
            child: Row(
              children: [
                Text(
                  '靈敏度',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.muted,
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      activeTrackColor: p.primary,
                      inactiveTrackColor: p.hairlineStrong,
                      thumbColor: p.primary,
                    ),
                    child: Slider(
                      min: 0.5,
                      max: 3.0,
                      divisions: 25,
                      value: c.airMouseSensitivity.clamp(0.5, 3.0),
                      onChanged: (v) => c.setAirMouseSensitivity(v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '${c.airMouseSensitivity.toStringAsFixed(1)}x',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniModeChip extends StatelessWidget {
  const _MiniModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? p.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: selected ? p.primaryFg : p.muted,
          ),
        ),
      ),
    );
  }
}

class _ActionKeyButton extends StatelessWidget {
  const _ActionKeyButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.bgColor,
    this.borderColor,
    this.iconColor,
    this.isLoading = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? bgColor;
  final Color? borderColor;
  final Color? iconColor;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    final resolvedBg = bgColor ?? p.l1;
    final resolvedBorder = borderColor ?? p.hairlineStrong;
    final resolvedIcon = iconColor ?? p.text;

    return Column(
      children: [
        Material(
          color: resolvedBg,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: resolvedBorder, width: 1.3),
              ),
              child: isLoading
                  ? Center(
                      child: SizedBox(
                        width: 21,
                        height: 21,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: resolvedIcon,
                        ),
                      ),
                    )
                  : Icon(icon, color: resolvedIcon, size: 24),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: p.muted,
          ),
        ),
      ],
    );
  }
}

class _NavKeyButton extends StatelessWidget {
  const _NavKeyButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Material(
      color: accent ? p.tintActive : p.l1,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: accent ? p.primary : p.hairlineStrong),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: accent ? p.primary : p.text),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent ? p.primary : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactRocker extends StatelessWidget {
  const _CompactRocker({
    required this.topIcon,
    required this.onTop,
    required this.centerTitle,
    required this.centerSubtitle,
    required this.onCenter,
    required this.bottomIcon,
    required this.onBottom,
    this.centerHighlight = false,
  });

  final IconData topIcon;
  final VoidCallback onTop;
  final String centerTitle;
  final String centerSubtitle;
  final VoidCallback onCenter;
  final IconData bottomIcon;
  final VoidCallback onBottom;
  final bool centerHighlight;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Container(
      decoration: BoxDecoration(
        color: p.l1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.hairlineStrong),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onTop,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: SizedBox(
              height: 52,
              width: double.infinity,
              child: Icon(topIcon, size: 30, color: p.text),
            ),
          ),
          InkWell(
            onTap: onCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: centerHighlight ? p.stopBg : p.l0,
                border: Border.symmetric(
                  horizontal: BorderSide(
                    color: centerHighlight ? p.stopBorder : p.hairline,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    centerTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: centerHighlight ? p.stopText : p.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    centerSubtitle,
                    style: TextStyle(fontSize: 11, color: p.muted),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: onBottom,
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
            child: SizedBox(
              height: 52,
              width: double.infinity,
              child: Icon(bottomIcon, size: 30, color: p.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaIcon extends StatelessWidget {
  const _MediaIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          children: [
            Icon(icon, size: 26, color: p.text),
            Text(label, style: TextStyle(fontSize: 11, color: p.muted)),
          ],
        ),
      ),
    );
  }
}
