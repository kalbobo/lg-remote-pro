import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/storage_service.dart';
import '../models/tv_models.dart';
import '../protocol/lg_webos_client.dart';
import '../protocol/ssap_protocol.dart';
import '../protocol/tv_discovery.dart';
import '../protocol/voice_command_parser.dart';
import '../protocol/wol_sender.dart';

class RemoteController extends ChangeNotifier {
  RemoteController({
    StorageService? storage,
    LgWebOsClient? client,
    Future<List<DiscoveredTv>> Function()? discoverTvs,
    Future<List<DiscoveredTv>> Function()? discoverSsdpOnly,
  })  : _storage = storage ?? StorageService(),
        _client = client ?? LgWebOsClient(),
        _discoverTvs = discoverTvs ?? TvDiscovery.discoverTvs,
        _discoverSsdpOnly = discoverSsdpOnly ?? TvDiscovery.discoverViaSsdpOnly {
    _client.onStateChanged = notifyListeners;
    _client.onClientKeyReceived = _handleClientKeyReceived;
    _client.onEndpointResolved = _handleEndpointResolved;
    _client.onMacsDiscovered = _handleMacsDiscovered;
  }

  final StorageService _storage;
  final LgWebOsClient _client;
  final Future<List<DiscoveredTv>> Function() _discoverTvs;
  final Future<List<DiscoveredTv>> Function() _discoverSsdpOnly;
  final SpeechToText _speech = SpeechToText();

  List<TvProfile> _profiles = [];
  String? _activeTvId;
  RemoteMode _mode = RemoteMode.simple;
  bool _initialized = false;

  bool _isScanning = false;
  List<DiscoveredTv> _discoveredTvs = const [];

  FeedbackMessage? _feedback;
  Timer? _feedbackTimer;

  double _airMouseSensitivity = 1.0;
  bool _isDarkTheme = false;
  bool _appInForeground = true;
  bool _wasBackgrounded = false;
  bool _isWaking = false;
  bool _recoveringIp = false;
  DateTime? _lastDhcpScanAt;
  bool _probing = false;
  int _wakeLoopGen = 0;
  DateTime? _powerOffCooldownUntil;
  Timer? _monitorTimer;

  bool _speechReady = false;
  bool _isListening = false;
  String _recognizedText = '';
  String _voiceStatusText = '';
  String? _lastUnrecognizedText;

  // Getters
  bool get initialized => _initialized;
  bool get isDarkTheme => _isDarkTheme;
  List<TvProfile> get profiles => List.unmodifiable(_profiles);
  RemoteMode get mode => _mode;
  TvProfile? get activeTv {
    if (_profiles.isEmpty) return null;
    for (final p in _profiles) {
      if (p.id == _activeTvId) return p;
    }
    return _profiles.first;
  }

  TvConnectionStatus get status => _client.status;
  String get statusDetail {
    if (_recoveringIp) return '正在找回電視新 IP...';
    if (_isWaking) return '喚醒電視中...';
    return _client.statusDetail;
  }

  String? get endpointLabel => _client.endpointLabel;
  String? get lastRawError => _client.lastRawError;
  String? get lastAudioRawPayload => _client.lastAudioRawPayload;
  bool get isConnected => _client.isConnected;
  bool get isPointerReady => _client.isPointerReady;
  bool get isWaking => _isWaking;
  bool get isRecoveringIp => _recoveringIp;
  double get airMouseSensitivity => _airMouseSensitivity;
  String? get currentInputId => _client.currentInputId;
  String? get currentForegroundAppId => _client.currentForegroundAppId;
  bool get isYouTubeForeground => _client.isYouTubeForeground;
  String? get unsupportedKeyboardAppName => _client.unsupportedKeyboardAppName;
  TvAudioState get audioState => _client.audioState;
  List<TvInputDevice> get externalInputs => _client.externalInputs;
  List<TvAppInfo> get launchPoints => _client.launchPoints;
  List<String> get discoveredMacs => _client.discoveredMacs;

  bool get isScanning => _isScanning;
  List<DiscoveredTv> get discoveredTvs => _discoveredTvs;
  FeedbackMessage? get feedback => _feedback;

  bool get isListening => _isListening;
  String get recognizedText => _recognizedText;
  String get voiceStatusText => _voiceStatusText;
  String? get lastUnrecognizedText => _lastUnrecognizedText;

  List<TvInputDevice> get visibleInputs {
    final tv = activeTv;
    final base = _client.externalInputs.isNotEmpty
        ? _client.externalInputs
        : const [
            TvInputDevice(id: 'HDMI_1', label: 'HDMI 1', appId: 'com.webos.app.hdmi1', connected: true),
            TvInputDevice(id: 'HDMI_2', label: 'HDMI 2', appId: 'com.webos.app.hdmi2', connected: true),
            TvInputDevice(id: 'HDMI_3', label: 'HDMI 3', appId: 'com.webos.app.hdmi3', connected: false),
            TvInputDevice(id: 'LIVE_TV', label: '直播電視', appId: 'com.webos.app.livetv', connected: true),
          ];
    if (tv == null) return base;
    return base.where((d) => !tv.hiddenInputIds.contains(d.id)).toList();
  }

  Future<void> init() async {
    _profiles = await _storage.loadProfiles();
    _activeTvId = await _storage.loadActiveTvId();
    _mode = await _storage.loadRemoteMode();
    _airMouseSensitivity = await _storage.loadAirMouseSensitivity();
    _isDarkTheme = await _storage.loadDarkTheme();

    if (_profiles.isNotEmpty && (_activeTvId == null || !_profiles.any((p) => p.id == _activeTvId))) {
      _activeTvId = _profiles.first.id;
    }

    _initialized = true;
    notifyListeners();

    final tv = activeTv;
    if (tv != null && tv.ip.isNotEmpty) {
      unawaited(connectActiveTv());
    } else {
      _client.resetToUnconfigured();
    }

    _startMonitorTimer();
  }

  Future<void> toggleDarkTheme() async {
    _isDarkTheme = !_isDarkTheme;
    notifyListeners();
    await _storage.saveDarkTheme(_isDarkTheme);
  }

  void _startMonitorTimer() {
    _monitorTimer?.cancel();
    _monitorTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      unawaited(_probeTvInForeground());
    });
  }

  Future<void> _probeTvInForeground() async {
    if (!_appInForeground || _isWaking || _probing) return;
    final tv = activeTv;
    if (tv == null || tv.ip.isEmpty) return;
    if (status == TvConnectionStatus.connected ||
        status == TvConnectionStatus.connecting ||
        status == TvConnectionStatus.waitingForPairing) {
      return;
    }
    final cooldown = _powerOffCooldownUntil;
    if (cooldown != null && DateTime.now().isBefore(cooldown)) {
      return;
    }

    _probing = true;
    try {
      final reachable = await LgWebOsClient.isTvReachable(
        tv.ip,
        preferSecure: tv.preferSecure,
      );
      if (reachable && _appInForeground && !_isWaking && !isConnected) {
        final cd = _powerOffCooldownUntil;
        if (cd == null || !DateTime.now().isBefore(cd)) {
          await connectActiveTv();
        }
      } else if (!reachable && _appInForeground && !_isWaking && !isConnected) {
        unawaited(_tryRecoverDhcpIp(tv, force: false));
      }
    } finally {
      _probing = false;
    }
  }

  void onAppPaused({bool backgrounded = true}) {
    _appInForeground = false;
    if (backgrounded) {
      _wasBackgrounded = true;
    }
  }

  void onAppResumed() {
    final wasBg = _wasBackgrounded;
    _wasBackgrounded = false;
    _appInForeground = true;
    final tv = activeTv;
    if (tv == null || tv.ip.isEmpty) return;
    final cooldown = _powerOffCooldownUntil;
    final inCooldown = cooldown != null && DateTime.now().isBefore(cooldown);

    if (status == TvConnectionStatus.disconnected || status == TvConnectionStatus.error) {
      if (!inCooldown) {
        unawaited(connectActiveTv());
      }
    } else if (wasBg && status == TvConnectionStatus.connecting) {
      if (!inCooldown) {
        unawaited(connectActiveTv(forceRestart: true));
      }
    } else if (wasBg && isConnected) {
      unawaited(_verifyAndRefreshAfterResume());
    } else if (isConnected && !isPointerReady) {
      unawaited(_client.ensurePointerReady());
    }
  }

  Future<void> _verifyAndRefreshAfterResume() async {
    final alive = await _client.verifyAlive();
    if (!_appInForeground) return;
    if (alive) {
      await _client.refreshPointerSocket();
    } else {
      final cooldown = _powerOffCooldownUntil;
      if (cooldown == null || !DateTime.now().isBefore(cooldown)) {
        await connectActiveTv(forceRestart: true);
      }
    }
  }

  Future<void> setAirMouseSensitivity(double value) async {
    final clamped = value.clamp(0.5, 3.0);
    if ((_airMouseSensitivity - clamped).abs() < 0.01) return;
    _airMouseSensitivity = clamped;
    notifyListeners();
    await _storage.saveAirMouseSensitivity(clamped);
  }

  Future<void> setMode(RemoteMode newMode) async {
    if (_mode == newMode) return;
    HapticFeedback.selectionClick();
    _mode = newMode;
    notifyListeners();
    await _storage.saveRemoteMode(newMode);
  }

  Future<void> selectTv(String id) async {
    if (_activeTvId == id) return;
    if (!_profiles.any((p) => p.id == id)) return;
    HapticFeedback.selectionClick();
    _activeTvId = id;
    await _storage.saveActiveTvId(id);
    notifyListeners();
    await connectActiveTv();
  }

  Future<bool> connectActiveTv({
    bool allowDhcpRecovery = true,
    bool forceRestart = false,
  }) async {
    final tv = activeTv;
    if (tv == null || tv.ip.isEmpty) {
      _client.resetToUnconfigured();
      return false;
    }
    final ok = await _client.connect(
      ip: tv.ip,
      savedClientKey: tv.clientKey.isEmpty ? null : tv.clientKey,
      preferSecure: tv.preferSecure,
      forceRestart: forceRestart,
    );
    if (ok) {
      if (tv.udn.isEmpty) {
        unawaited(_learnUdnForActiveTv(tv));
      }
      return true;
    }
    if (allowDhcpRecovery &&
        !_client.lastFailureWasPairingAbort &&
        (tv.clientKey.isNotEmpty || tv.udn.isNotEmpty || tv.macAddresses.isNotEmpty)) {
      return await _tryRecoverDhcpIp(tv, force: true);
    }
    return false;
  }

  Future<void> _learnUdnForActiveTv(TvProfile tv) async {
    try {
      final found = await _discoverSsdpOnly();
      for (final d in found) {
        if (d.ip == tv.ip && d.udn.isNotEmpty) {
          final current = activeTv;
          if (current != null && current.id == tv.id && current.udn.isEmpty) {
            await _updateProfile(
              current.copyWith(
                udn: d.udn,
                modelName: current.modelName.isEmpty && d.model.isNotEmpty
                    ? d.model
                    : current.modelName,
              ),
            );
          }
          break;
        }
      }
    } catch (_) {
      // Best-effort UDN learning
    }
  }

  Future<bool> _tryRecoverDhcpIp(TvProfile tv, {bool force = false}) async {
    if (_recoveringIp) return false;
    final last = _lastDhcpScanAt;
    if (!force && last != null && DateTime.now().difference(last) < const Duration(seconds: 30)) {
      return false;
    }
    _recoveringIp = true;
    _lastDhcpScanAt = DateTime.now();
    notifyListeners();
    var probedAnyCandidate = false;
    try {
      final discovered = await _discoverTvs();
      if (activeTv?.id != tv.id || isConnected) return isConnected;

      final otherProfileIps = _profiles
          .where((p) => p.id != tv.id && p.ip.isNotEmpty)
          .map((p) => p.ip)
          .toSet();

      // Pass 1: exact UPnP/SSDP UDN match
      if (tv.udn.isNotEmpty) {
        final targetUdn = tv.udn.toLowerCase();
        for (final cand in discovered) {
          if (cand.udn.toLowerCase() == targetUdn) {
            probedAnyCandidate = true;
            if (cand.ip == tv.ip) {
              return false;
            }
            final ok = await _client.connect(
              ip: cand.ip,
              savedClientKey: tv.clientKey.isEmpty ? null : tv.clientKey,
              preferSecure: tv.preferSecure,
            );
            if (ok) {
              final latest = activeTv;
              if (latest != null && latest.id == tv.id) {
                await _updateProfile(
                  latest.copyWith(
                    ip: cand.ip,
                    modelName: latest.modelName.isEmpty && cand.model.isNotEmpty
                        ? cand.model
                        : latest.modelName,
                  ),
                );
              }
              showFeedback('已自動偵測到電視新 IP (${cand.ip}) 並重新連線');
              return true;
            }
          }
        }
      }

      // Pass 2: silent clientKey probe (upgrades v1.1 profiles without UDN, zero popups on other TVs)
      if (tv.clientKey.isNotEmpty) {
        final candidates = discovered
            .where((d) => d.ip != tv.ip && !otherProfileIps.contains(d.ip))
            .toList()
          ..sort((a, b) {
            final aSsdp = a.discoveryMethod == 'SSDP' ? 0 : 1;
            final bSsdp = b.discoveryMethod == 'SSDP' ? 0 : 1;
            return aSsdp.compareTo(bSsdp);
          });

        for (final cand in candidates) {
          if (activeTv?.id != tv.id) return false;
          probedAnyCandidate = true;
          final ok = await _client.connect(
            ip: cand.ip,
            savedClientKey: tv.clientKey,
            preferSecure: tv.preferSecure,
            allowPairingPrompt: false,
          );
          if (ok) {
            final latest = activeTv;
            if (latest != null && latest.id == tv.id) {
              await _updateProfile(
                latest.copyWith(
                  ip: cand.ip,
                  udn: cand.udn.isNotEmpty ? cand.udn : latest.udn,
                  modelName: latest.modelName.isEmpty && cand.model.isNotEmpty
                      ? cand.model
                      : latest.modelName,
                ),
              );
            }
            showFeedback('已自動偵測到電視新 IP (${cand.ip}) 並重新連線');
            return true;
          }
        }
      }

      // Pass 3: single unpaired TV fallback
      if (tv.clientKey.isEmpty &&
          _profiles.length == 1 &&
          discovered.length == 1 &&
          discovered.first.ip != tv.ip) {
        final cand = discovered.first;
        probedAnyCandidate = true;
        final ok = await _client.connect(
          ip: cand.ip,
          savedClientKey: null,
          preferSecure: tv.preferSecure,
        );
        if (ok) {
          final latest = activeTv;
          if (latest != null && latest.id == tv.id) {
            await _updateProfile(
              latest.copyWith(
                ip: cand.ip,
                udn: cand.udn.isNotEmpty ? cand.udn : latest.udn,
                modelName: latest.modelName.isEmpty && cand.model.isNotEmpty
                    ? cand.model
                    : latest.modelName,
              ),
            );
          }
          showFeedback('已自動偵測到電視新 IP (${cand.ip}) 並重新連線');
          return true;
        }
      }

      if (!force && probedAnyCandidate && !isConnected) {
        _client.markPoweredOff();
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _recoveringIp = false;
      notifyListeners();
    }
  }

  void _handleClientKeyReceived(String key) {
    final tv = activeTv;
    if (tv == null || key.isEmpty || tv.clientKey == key) return;
    _updateProfile(tv.copyWith(clientKey: key));
  }

  void _handleEndpointResolved(bool preferSecure) {
    final tv = activeTv;
    if (tv == null || tv.preferSecure == preferSecure) return;
    _updateProfile(tv.copyWith(preferSecure: preferSecure));
  }

  void _handleMacsDiscovered(List<String> macs) {
    final tv = activeTv;
    if (tv == null || macs.isEmpty) return;
    final merged = {...tv.macAddresses, ...macs}.toList();
    if (merged.length != tv.macAddresses.length) {
      _updateProfile(tv.copyWith(macAddresses: merged));
    }
  }

  Future<void> _updateProfile(TvProfile updated) async {
    final idx = _profiles.indexWhere((p) => p.id == updated.id);
    if (idx < 0) return;
    final copy = [..._profiles];
    copy[idx] = updated;
    _profiles = copy;
    notifyListeners();
    await _storage.saveProfiles(_profiles);
  }

  Future<TvProfile> saveOrCreateTvProfile(TvProfile profile, {bool connectAfter = true}) async {
    final cleanIp = profile.ip.trim();
    final idx = _profiles.indexWhere((p) => p.id == profile.id);
    TvProfile finalProfile;

    if (idx >= 0) {
      // Preserve clientKey even when IP changes: LG client-key is not IP-bound,
      // and LgWebOsClient retries without key if a different TV rejects it.
      finalProfile = profile.copyWith(
        ip: cleanIp,
        name: profile.name.trim().isEmpty ? 'LG 電視' : profile.name.trim(),
        clientKey: profile.clientKey,
      );
      final copy = [..._profiles];
      copy[idx] = finalProfile;
      _profiles = copy;
    } else {
      finalProfile = profile.copyWith(
        id: profile.id.isEmpty ? 'tv_${DateTime.now().millisecondsSinceEpoch}' : profile.id,
        ip: cleanIp,
        name: profile.name.trim().isEmpty ? 'LG 電視' : profile.name.trim(),
      );
      _profiles = [..._profiles, finalProfile];
    }

    _activeTvId = finalProfile.id;
    await _storage.saveProfiles(_profiles);
    await _storage.saveActiveTvId(_activeTvId);
    notifyListeners();

    if (connectAfter && finalProfile.ip.isNotEmpty) {
      unawaited(connectActiveTv());
    }
    return finalProfile;
  }

  Future<void> deleteTvProfile(String id) async {
    _profiles = _profiles.where((p) => p.id != id).toList();
    if (_activeTvId == id) {
      _activeTvId = _profiles.isNotEmpty ? _profiles.first.id : null;
      await _storage.saveActiveTvId(_activeTvId);
      if (_activeTvId != null) {
        unawaited(connectActiveTv());
      } else {
        _client.resetToUnconfigured();
      }
    }
    await _storage.saveProfiles(_profiles);
    notifyListeners();
  }

  Future<void> clearPairingKey(String tvId) async {
    final idx = _profiles.indexWhere((p) => p.id == tvId);
    if (idx < 0) return;
    final updated = _profiles[idx].copyWith(clientKey: '');
    await _updateProfile(updated);
    if (_activeTvId == tvId) {
      _client.disconnect();
    }
    showFeedback('已清除配對金鑰，下次連線會重新在電視顯示「允許」視窗');
  }

  Future<void> scanForTvs() async {
    if (_isScanning) return;
    _isScanning = true;
    notifyListeners();
    try {
      final results = await TvDiscovery.discoverTvs();
      _discoveredTvs = results;
      if (results.isEmpty) {
        showFeedback('沒有自動找到電視，請確認電視已開機且在同一個 Wi-Fi', isError: true);
      } else {
        showFeedback('找到 ${results.length} 台可能的 LG 電視，點選即可填入');
      }
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  // --- Remote Control Actions ---

  Future<bool> _ensureConnected() async {
    if (_client.isConnected) return true;
    final tv = activeTv;
    if (tv == null || tv.ip.isEmpty) {
      showFeedback('請先新增並連線一台 LG 電視', isError: true);
      return false;
    }
    final ok = await connectActiveTv();
    if (!ok) {
      showFeedback('無法連線電視，請確認已開機且手機連著家裡 Wi-Fi', isError: true, showReconnect: true);
    }
    return ok;
  }

  Future<void> powerOnWol({List<String>? overrideMacs, String? overrideIp}) async {
    HapticFeedback.mediumImpact();
    final tv = activeTv;
    final macs = overrideMacs ?? tv?.macAddresses ?? const [];
    final ip = overrideIp ?? tv?.ip;
    if (macs.isEmpty) {
      showFeedback('尚未取得電視 MAC 位址，請先在開機狀態連線一次或手動填入', isError: true);
      return;
    }

    _powerOffCooldownUntil = null;
    final gen = ++_wakeLoopGen;
    _isWaking = true;
    notifyListeners();

    final sent = await WolSender.sendWakeOnLan(macs, targetIp: ip);
    if (!sent) {
      if (_wakeLoopGen == gen) {
        _isWaking = false;
        notifyListeners();
      }
      showFeedback('無法送出開機訊號，請確認手機連著家裡 Wi-Fi', isError: true);
      return;
    }

    showFeedback('正在喚醒電視，請稍候...');
    unawaited(_pollUntilTvAwake(gen, macs, ip));
  }

  Future<void> _pollUntilTvAwake(int gen, List<String> macs, String? ip) async {
    try {
      for (var attempt = 1; attempt <= 10; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 2500));
        if (_wakeLoopGen != gen) return;
        if (isConnected) {
          showFeedback('電視已開機並連線');
          return;
        }
        // Send one extra WoL burst on attempt 2 in case the first UDP packet was dropped
        if (attempt == 2) {
          unawaited(WolSender.sendWakeOnLan(macs, targetIp: ip));
        }
        final ok = await connectActiveTv(
          allowDhcpRecovery: attempt == 4 || attempt == 8,
        );
        if (_wakeLoopGen != gen) return;
        if (ok) {
          showFeedback('電視已開機並連線');
          return;
        }
      }
      if (_wakeLoopGen == gen) {
        showFeedback('已送出開機訊號，但尚未偵測到電視連線，請確認電視已啟用「透過 Wi-Fi 開啟電視」', isError: true);
      }
    } finally {
      if (_wakeLoopGen == gen) {
        _isWaking = false;
        notifyListeners();
      }
    }
  }

  Future<bool> _runWithZombieRetry(Future<bool> Function() action) async {
    if (!await _ensureConnected()) return false;
    var ok = await action();
    if (!ok && !_client.isConnected) {
      if (await connectActiveTv(forceRestart: true)) {
        ok = await action();
      }
    }
    return ok;
  }

  Future<void> powerOff() async {
    HapticFeedback.mediumImpact();
    _wakeLoopGen++;
    _isWaking = false;
    _powerOffCooldownUntil = DateTime.now().add(const Duration(seconds: 12));
    final ok = await _runWithZombieRetry(() => _client.powerOff());
    if (ok) {
      _client.markPoweredOff();
      showFeedback('已關閉電視');
    } else {
      _powerOffCooldownUntil = null;
      showFeedback('關機指令送出失敗', isError: true);
    }
  }

  Future<void> volumeUp({int steps = 1}) async {
    HapticFeedback.lightImpact();
    if (!await _ensureConnected()) return;
    final delayMs = audioState.isExternalArc ? 260 : 110;
    for (var i = 0; i < steps; i++) {
      final ok = await _client.volumeUp();
      if (!ok && !_client.isConnected && i == 0) {
        if (await connectActiveTv(forceRestart: true)) {
          await _client.volumeUp();
        }
      }
      if (i < steps - 1) {
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
  }

  Future<void> volumeDown({int steps = 1}) async {
    HapticFeedback.lightImpact();
    if (!await _ensureConnected()) return;
    final delayMs = audioState.isExternalArc ? 260 : 110;
    for (var i = 0; i < steps; i++) {
      final ok = await _client.volumeDown();
      if (!ok && !_client.isConnected && i == 0) {
        if (await connectActiveTv(forceRestart: true)) {
          await _client.volumeDown();
        }
      }
      if (i < steps - 1) {
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
  }

  Future<void> setVolume(int level) async {
    if (!await _ensureConnected()) return;
    final ok = await _client.setVolume(level);
    if (ok) {
      showFeedback('音量已調到 ${level.clamp(0, 100)}');
    }
  }

  Future<void> toggleMute() async {
    HapticFeedback.lightImpact();
    if (!await _ensureConnected()) return;
    final target = !_client.audioState.muted;
    final ok = await _client.setMute(target);
    if (ok) {
      showFeedback(target ? '已靜音' : '已取消靜音');
    }
  }

  Future<void> setMute(bool muted) async {
    if (!await _ensureConnected()) return;
    final ok = await _client.setMute(muted);
    if (ok) {
      showFeedback(muted ? '已靜音' : '已取消靜音');
    }
  }

  Future<void> channelUp() async {
    HapticFeedback.lightImpact();
    final ok = await _runWithZombieRetry(() => _client.channelUp());
    if (!ok) {
      showFeedback('切台指令送出失敗，請確認連線或再試一次', isError: true, showReconnect: true);
    }
  }

  Future<void> channelDown() async {
    HapticFeedback.lightImpact();
    final ok = await _runWithZombieRetry(() => _client.channelDown());
    if (!ok) {
      showFeedback('切台指令送出失敗，請確認連線或再試一次', isError: true, showReconnect: true);
    }
  }

  Future<void> sendDigits(String digits, {bool sendEnter = false}) async {
    HapticFeedback.mediumImpact();
    final ok = await _runWithZombieRetry(
      () => _client.sendDigits(digits, sendEnter: sendEnter),
    );
    if (ok) {
      showFeedback('已切到 $digits 台');
    } else {
      showFeedback('送出頻道數字失敗，請確認電視連線', isError: true);
    }
  }

  Future<void> sendButton(String name, {String? feedbackLabel}) async {
    HapticFeedback.lightImpact();
    final ok = await _runWithZombieRetry(() => _client.sendButton(name));
    if (!ok) {
      showFeedback('按鍵控制通道尚未就緒，請稍候再試', isError: true);
    } else if (feedbackLabel != null) {
      showFeedback('已按下「$feedbackLabel」');
    }
  }

  void movePointer(int dx, int dy) {
    if (!_client.isConnected) return;
    _client.movePointer(dx, dy);
  }

  Future<void> clickPointer() async {
    HapticFeedback.lightImpact();
    final ok = await _runWithZombieRetry(() => _client.clickPointer());
    if (!ok) {
      showFeedback('按鍵控制通道尚未就緒，請稍候再試', isError: true);
    }
  }

  Future<void> scrollPointer(int dx, int dy) async {
    if (!await _ensureConnected()) return;
    await _client.scrollPointer(dx, dy);
  }

  Future<void> switchInput(String inputId, {String? label}) async {
    HapticFeedback.mediumImpact();
    final display = label ?? activeTv?.displayNameForInput(inputId) ?? TvProfile.defaultInputLabel(inputId);
    final ok = await _runWithZombieRetry(() => _client.switchInput(inputId));
    showFeedback(
      ok ? '已切換到「$display」' : '切換失敗，請再按一次或確認連線',
      isError: !ok,
      showReconnect: !ok,
    );
  }

  Future<void> launchApp(String appId, String title) async {
    HapticFeedback.mediumImpact();
    if (!await _ensureConnected()) return;
    final ok = await _client.launchApp(appId);
    showFeedback(ok ? '正在開啟「$title」' : '無法開啟「$title」', isError: !ok);
  }

  Future<void> searchYouTube(String queryOrUrl) async {
    final clean = queryOrUrl.trim();
    if (clean.isEmpty) return;
    HapticFeedback.mediumImpact();
    if (!await _ensureConnected()) return;
    final isVideoUrl = SsapProtocol.extractYouTubeVideoId(clean) != null;
    final ok = await _client.searchYouTube(clean);
    showFeedback(
      ok
          ? (isVideoUrl ? '已在電視 YouTube 開啟影片' : '已在 YouTube 搜尋「$clean」')
          : '無法開啟 YouTube 搜尋，請確認電視已安裝 YouTube',
      isError: !ok,
    );
  }

  Future<void> deleteTextCharacters({int count = 1}) async {
    if (!await _ensureConnected()) return;
    await _client.deleteCharacters(count: count);
  }

  Future<void> insertText(
    String text, {
    bool pressEnter = true,
    bool autoRouteYouTube = true,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    if (autoRouteYouTube && isYouTubeForeground) {
      await searchYouTube(clean);
      return;
    }
    HapticFeedback.mediumImpact();
    if (!await _ensureConnected()) return;
    final ok = await _client.insertText(clean, pressEnter: pressEnter);
    final unsupportedApp = unsupportedKeyboardAppName;
    if (ok && unsupportedApp != null) {
      showFeedback(
        '已送出，但「$unsupportedApp」使用自繪鍵盤不支援系統打字（請改用體感滑鼠或手機端 App 搜尋）',
        isError: true,
      );
      return;
    }
    showFeedback(
      ok ? '已輸入「$clean」到電視' : '電視目前沒有文字輸入框（請先點開電視搜尋欄）',
      isError: !ok,
    );
  }

  Future<void> refreshInputsAndApps() async {
    if (!_client.isConnected) return;
    await _client.refreshInputsAndApps();
  }

  // --- Voice Recognition (Traditional Chinese zh_TW) ---

  Future<void> startVoiceListening() async {
    _lastUnrecognizedText = null;
    _recognizedText = '';
    _voiceStatusText = '準備麥克風...';
    notifyListeners();

    if (!_speechReady) {
      try {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              _isListening = false;
              notifyListeners();
            }
          },
          onError: (err) {
            _isListening = false;
            _voiceStatusText = '語音辨識未成功：${err.errorMsg}';
            notifyListeners();
          },
        );
      } catch (e) {
        _speechReady = false;
        _voiceStatusText = '無法啟動麥克風，請確認已允許麥克風權限';
        notifyListeners();
        return;
      }
    }

    if (!_speechReady) {
      _voiceStatusText = '手機未提供語音辨識服務或未允許權限';
      notifyListeners();
      return;
    }

    _isListening = true;
    _voiceStatusText = '請說話，例如：「轉到55台」、「大聲一點」、「打開 YouTube」';
    notifyListeners();

    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: 'zh_TW',
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
      ),
      onResult: (result) {
        _recognizedText = result.recognizedWords;
        notifyListeners();
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          _isListening = false;
          unawaited(executeVoiceText(result.recognizedWords));
        }
      },
    );
  }

  Future<void> stopVoiceListening() async {
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
      notifyListeners();
      if (_recognizedText.trim().isNotEmpty && _lastUnrecognizedText == null) {
        await executeVoiceText(_recognizedText);
      }
    }
  }

  Future<void> executeVoiceText(String rawText) async {
    final cmd = VoiceCommandParser.parse(
      rawText,
      profile: activeTv,
      inputs: _client.externalInputs,
      installedApps: _client.launchPoints,
    );

    switch (cmd) {
      case SwitchInputCommand():
        _voiceStatusText = '切換輸入：${cmd.displayLabel}';
        notifyListeners();
        await switchInput(cmd.inputId, label: cmd.displayLabel);
      case TuneChannelCommand():
        _voiceStatusText = '轉台到第 ${cmd.channelNumber} 台';
        notifyListeners();
        await sendDigits(cmd.channelNumber);
      case ChannelStepCommand():
        _voiceStatusText = cmd.delta > 0 ? '切換下一台' : '切換上一台';
        notifyListeners();
        if (cmd.delta > 0) {
          await channelUp();
        } else {
          await channelDown();
        }
      case VolumeStepCommand():
        _voiceStatusText = cmd.steps > 0 ? '調大音量' : '調小音量';
        notifyListeners();
        if (cmd.steps > 0) {
          await volumeUp(steps: cmd.steps);
        } else {
          await volumeDown(steps: cmd.steps.abs());
        }
      case SetVolumeCommand():
        _voiceStatusText = '音量調到 ${cmd.level}';
        notifyListeners();
        await setVolume(cmd.level);
      case SetMuteCommand():
        _voiceStatusText = cmd.muted ? '靜音' : '取消靜音';
        notifyListeners();
        await setMute(cmd.muted);
      case PowerCommand():
        _voiceStatusText = cmd.turnOn ? '開啟電視' : '關閉電視';
        notifyListeners();
        if (cmd.turnOn) {
          await powerOnWol();
        } else {
          await powerOff();
        }
      case LaunchAppCommand():
        _voiceStatusText = '開啟 ${cmd.title}';
        notifyListeners();
        await launchApp(cmd.appId, cmd.title);
      case NavButtonCommand():
        _voiceStatusText = '執行：${cmd.label}';
        notifyListeners();
        await sendButton(cmd.buttonName, feedbackLabel: cmd.label);
      case YouTubeSearchCommand():
        _voiceStatusText = 'YouTube 搜尋：${cmd.query}';
        notifyListeners();
        await searchYouTube(cmd.query);
      case InsertTextCommand():
        _voiceStatusText = '輸入文字：${cmd.text}';
        notifyListeners();
        await insertText(cmd.text, pressEnter: cmd.submit);
      case UnrecognizedCommand():
        _lastUnrecognizedText = cmd.rawText;
        _voiceStatusText = '沒聽出特定指令，可以直接搜尋或打進電視輸入框';
        notifyListeners();
    }
  }

  void showFeedback(
    String text, {
    bool isError = false,
    bool showReconnect = false,
  }) {
    _feedbackTimer?.cancel();
    _feedback = FeedbackMessage(
      text: text,
      isError: isError,
      showReconnect: showReconnect,
    );
    notifyListeners();
    _feedbackTimer = Timer(Duration(milliseconds: isError ? 4800 : 2800), () {
      _feedback = null;
      notifyListeners();
    });
  }

  void dismissFeedback() {
    _feedbackTimer?.cancel();
    _feedback = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _wakeLoopGen++;
    _monitorTimer?.cancel();
    _feedbackTimer?.cancel();
    _client.disconnect();
    super.dispose();
  }
}
