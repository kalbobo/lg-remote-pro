import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/tv_models.dart';
import 'ssap_protocol.dart';

class EndpointSpec {
  const EndpointSpec({
    required this.url,
    required this.isSecure,
    required this.label,
  });

  final String url;
  final bool isSecure;
  final String label;
}

typedef EndpointsProvider = List<EndpointSpec> Function(String ip, bool preferSecure);

class _PairingAbortException implements Exception {
  _PairingAbortException(this.message);
  final String message;
  @override
  String toString() => message;
}

class LgWebOsClient {
  LgWebOsClient({
    this._endpointsProvider,
  });

  final EndpointsProvider? _endpointsProvider;

  WebSocket? _mainWs;
  WebSocket? _pointerWs;
  HttpClient? _mainHttpClient;
  HttpClient? _pointerHttpClient;
  StreamSubscription<dynamic>? _mainSub;
  StreamSubscription<dynamic>? _pointerSub;
  StreamController<SsapIncoming>? _regController;

  final Map<String, Completer<SsapIncoming>> _pending = {};
  int _sessionGen = 0;
  int _pointerGen = 0;
  int _connectAttemptId = 0;
  int _seq = 1;
  bool _connecting = false;
  Future<bool>? _pointerConnectFuture;

  String? _fgSubId;
  String? _audioSubId;
  String? _volumeSubId;
  String? _soundOutputSubId;
  String? _powerSubId;
  String? _inputsReqId;
  String? _appsReqId;
  String? _connInfoReqId;
  final Set<String> _volumeRefreshReqIds = {};
  bool _hasVolumeSubData = false;
  Timer? _volumePollTimer;

  TvConnectionStatus status = TvConnectionStatus.unconfigured;
  String statusDetail = '尚未設定電視';
  String? endpointLabel;
  String? lastRawError;
  String? lastAudioRawPayload;
  String? currentInputId;
  String? currentForegroundAppId;
  bool lastFailureWasPairingAbort = false;
  TvAudioState audioState = const TvAudioState();
  List<TvInputDevice> externalInputs = const [];
  List<TvAppInfo> launchPoints = const [];
  List<String> discoveredMacs = const [];

  bool get isConnected =>
      _mainWs != null &&
      _mainWs!.readyState == WebSocket.open &&
      status == TvConnectionStatus.connected;
  bool get isPointerReady =>
      _pointerWs != null && _pointerWs!.readyState == WebSocket.open;
  bool get isYouTubeForeground => (currentForegroundAppId ?? '').toLowerCase().contains('youtube');
  String? get unsupportedKeyboardAppName => detectCustomKeyboardAppName(currentForegroundAppId);

  static String? detectCustomKeyboardAppName(String? appId) {
    final id = (appId ?? '').toLowerCase().trim();
    if (id.isEmpty) return null;
    if (id.contains('netflix')) return 'Netflix';
    if (id.contains('disney')) return 'Disney+';
    if (id.contains('hbo') ||
        id.contains('wbd.stream') ||
        id == 'max' ||
        id.contains('.max') ||
        id.contains('max.')) {
      return 'HBO Max';
    }
    if (id.contains('amazon') || id.contains('prime')) return 'Prime Video';
    if (id.contains('appletv')) return 'Apple TV';
    if (id.contains('iqiyi')) return '愛奇藝';
    return null;
  }

  void Function()? onStateChanged;
  void Function(String key)? onClientKeyReceived;
  void Function(bool preferSecure)? onEndpointResolved;
  void Function(List<String> macs)? onMacsDiscovered;

  static List<EndpointSpec> defaultEndpoints(String ip, bool preferSecure) {
    final secure = EndpointSpec(
      url: 'wss://$ip:3001',
      isSecure: true,
      label: 'WSS :3001',
    );
    final plain = EndpointSpec(
      url: 'ws://$ip:3000',
      isSecure: false,
      label: 'WS :3000',
    );
    return preferSecure ? [secure, plain] : [plain, secure];
  }

  static HttpClient _createLanHttpClient() {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 4);
    client.badCertificateCallback = (X509Certificate cert, String host, int port) => true;
    return client;
  }

  static Future<bool> isTvReachable(String ip, {bool preferSecure = true}) async {
    final cleanIp = ip.trim();
    if (cleanIp.isEmpty) return false;
    final ports = preferSecure ? [3001, 3000] : [3000, 3001];
    for (final port in ports) {
      try {
        final socket = await Socket.connect(
          cleanIp,
          port,
          timeout: const Duration(milliseconds: 600),
        );
        socket.destroy();
        return true;
      } catch (_) {
        // Try next port
      }
    }
    return false;
  }

  void _emit() => onStateChanged?.call();

  void resetToUnconfigured() {
    _disconnectInternal(notify: false);
    status = TvConnectionStatus.unconfigured;
    statusDetail = '尚未設定電視';
    endpointLabel = null;
    lastRawError = null;
    lastAudioRawPayload = null;
    currentInputId = null;
    currentForegroundAppId = null;
    lastFailureWasPairingAbort = false;
    audioState = const TvAudioState();
    externalInputs = const [];
    launchPoints = const [];
    discoveredMacs = const [];
    _emit();
  }

  Future<bool> connect({
    required String ip,
    String? savedClientKey,
    bool preferSecure = true,
    bool allowPairingPrompt = true,
    bool forceRestart = false,
  }) async {
    if (_connecting && !forceRestart) return false;
    final cleanIp = ip.trim();
    if (cleanIp.isEmpty) {
      resetToUnconfigured();
      return false;
    }

    final attemptId = ++_connectAttemptId;
    _connecting = true;
    lastFailureWasPairingAbort = false;
    try {
      _disconnectInternal(notify: false);
      currentInputId = null;
      currentForegroundAppId = null;
      lastAudioRawPayload = null;
      audioState = const TvAudioState();
      externalInputs = const [];
      launchPoints = const [];
      discoveredMacs = const [];

      final endpoints = (_endpointsProvider ?? defaultEndpoints)(cleanIp, preferSecure);
      String? lastErr;

      for (var i = 0; i < endpoints.length; i++) {
        if (_connectAttemptId != attemptId) return false;
        final ep = endpoints[i];
        status = TvConnectionStatus.connecting;
        statusDetail = i == 0 ? '連線電視中 (${ep.label})...' : '嘗試備援連線 (${ep.label})...';
        endpointLabel = ep.label;
        _emit();

        try {
          await _attemptEndpoint(
            ep,
            savedClientKey,
            allowPairingPrompt: allowPairingPrompt,
          );
          if (_connectAttemptId != attemptId) return false;
          onEndpointResolved?.call(ep.isSecure);
          status = TvConnectionStatus.connected;
          statusDetail = '已連線';
          lastRawError = null;
          _emit();
          _requestInitialState();
          return true;
        } on _PairingAbortException catch (e) {
          if (_connectAttemptId != attemptId) return false;
          lastFailureWasPairingAbort = true;
          lastErr = '${ep.label}: ${e.message}';
          _disconnectInternal(notify: false);
          break;
        } catch (e) {
          if (_connectAttemptId != attemptId) return false;
          lastErr = '${ep.label}: $e';
          _disconnectInternal(notify: false);
        }
      }

      if (_connectAttemptId != attemptId) return false;
      status = TvConnectionStatus.error;
      lastRawError = lastErr;
      if (lastErr != null && lastErr.contains('配對逾時')) {
        statusDetail = '電視配對逾時，請重新連線並在電視按「允許」';
      } else {
        statusDetail = '無法連線電視，請確認已開機且在同一個 Wi-Fi';
      }
      _emit();
      return false;
    } finally {
      if (_connectAttemptId == attemptId) {
        _connecting = false;
      }
    }
  }

  Future<void> _attemptEndpoint(
    EndpointSpec ep,
    String? savedClientKey, {
    bool allowPairingPrompt = true,
  }) async {
    final gen = ++_sessionGen;
    final httpClient = _createLanHttpClient();
    WebSocket ws;
    try {
      ws = await WebSocket.connect(ep.url, customClient: httpClient)
          .timeout(const Duration(seconds: 4));
    } catch (e) {
      httpClient.close(force: true);
      rethrow;
    }
    ws.pingInterval = const Duration(seconds: 10);

    if (gen != _sessionGen) {
      await ws.close();
      httpClient.close(force: true);
      throw StateError('連線工作已取消');
    }

    _mainWs = ws;
    _mainHttpClient = httpClient;
    final regCtrl = StreamController<SsapIncoming>.broadcast();
    _regController = regCtrl;

    _mainSub = ws.listen(
      (data) {
        if (gen != _sessionGen) return;
        if (data is String) {
          _handleIncoming(SsapProtocol.parseIncoming(data));
        }
      },
      onError: (Object err) {
        if (gen != _sessionGen || !identical(_mainWs, ws)) return;
        final msg = err.toString();
        regCtrl.add(SsapError('socket', msg, const {}));
        _failAllPending(msg);
        if (status == TvConnectionStatus.connected) {
          _mainWs = null;
          final oldClient = _mainHttpClient;
          _mainHttpClient = null;
          oldClient?.close(force: true);
          _closePointer();
          status = TvConnectionStatus.disconnected;
          statusDetail = '已中斷連線';
          lastRawError = msg;
          _emit();
        }
      },
      onDone: () {
        if (gen != _sessionGen || !identical(_mainWs, ws)) return;
        final msg = ws.closeReason?.isNotEmpty == true ? ws.closeReason! : '電視關閉連線';
        regCtrl.add(SsapError('socket', msg, const {}));
        _failAllPending(msg);
        if (status == TvConnectionStatus.connected) {
          _mainWs = null;
          final oldClient = _mainHttpClient;
          _mainHttpClient = null;
          oldClient?.close(force: true);
          _closePointer();
          status = TvConnectionStatus.disconnected;
          statusDetail = '已中斷連線';
          lastRawError = msg;
          _emit();
        }
      },
      cancelOnError: false,
    );

    final hasSavedKey = savedClientKey != null && savedClientKey.trim().isNotEmpty;
    ws.add(SsapProtocol.buildRegister(
      clientKey: hasSavedKey ? savedClientKey : null,
      id: SsapProtocol.registerIdInitial,
    ));

    var retriedWithoutKey = false;
    var waitingPrompt = false;
    final iterator = StreamIterator<SsapIncoming>(regCtrl.stream);

    try {
      while (true) {
        final timeout = waitingPrompt
            ? const Duration(seconds: 60)
            : const Duration(seconds: 6);

        bool hasNext;
        try {
          hasNext = await iterator.moveNext().timeout(timeout);
        } on TimeoutException {
          if (waitingPrompt) {
            throw _PairingAbortException('等待電視配對逾時 (60 秒)');
          }
          throw TimeoutException('電視註冊回應逾時');
        }

        if (!hasNext) {
          throw StateError('連線在註冊完成前中斷');
        }

        final msg = iterator.current;
        if (msg is SsapPairingPrompt) {
          if (!allowPairingPrompt) {
            throw _PairingAbortException('略過配對提示');
          }
          waitingPrompt = true;
          status = TvConnectionStatus.waitingForPairing;
          statusDetail = '請在電視畫面上按「允許」';
          _emit();
        } else if (msg is SsapRegistered) {
          if (msg.clientKey.isNotEmpty) {
            onClientKeyReceived?.call(msg.clientKey);
          }
          return;
        } else if (msg is SsapError) {
          if (msg.id == 'socket') {
            throw StateError(msg.error);
          }
          if (!allowPairingPrompt) {
            throw StateError(msg.error);
          }
          if (hasSavedKey && !retriedWithoutKey) {
            retriedWithoutKey = true;
            waitingPrompt = false;
            ws.add(SsapProtocol.buildRegister(
              clientKey: null,
              id: SsapProtocol.registerIdRetry,
            ));
          } else if (waitingPrompt) {
            throw _PairingAbortException('電視拒絕配對：${msg.error}');
          } else {
            throw StateError(msg.error);
          }
        }
      }
    } finally {
      await iterator.cancel();
      if (_regController == regCtrl) {
        _regController = null;
      }
      await regCtrl.close();
    }
  }

  void _handleIncoming(SsapIncoming msg) {
    if (msg is SsapPairingPrompt || msg is SsapRegistered) {
      _regController?.add(msg);
      return;
    }

    if (msg is SsapError) {
      final pending = _pending.remove(msg.id);
      if (pending != null && !pending.isCompleted) {
        pending.complete(msg);
      } else if (msg.id.startsWith('register_')) {
        _regController?.add(msg);
      }
      return;
    }

    if (msg is SsapResponse) {
      if (msg.id == _fgSubId) {
        final appId = (msg.payload['appId'] ?? '').toString().trim();
        final newFg = appId.isNotEmpty ? appId : null;
        final mapped = SsapProtocol.appIdToInputId(appId, externalInputs);
        final fgChanged = currentForegroundAppId != newFg;
        final inputChanged = mapped != null && currentInputId != mapped;
        if (fgChanged) {
          currentForegroundAppId = newFg;
        }
        if (mapped != null) {
          currentInputId = mapped;
        }
        if (fgChanged || inputChanged) {
          _emit();
        }
      } else if (msg.id == _volumeSubId || _volumeRefreshReqIds.remove(msg.id)) {
        _hasVolumeSubData = true;
        lastAudioRawPayload = jsonEncode(msg.payload);
        final audio = SsapProtocol.parseAudioStatus(msg.payload, previous: audioState);
        if (audio != null) {
          audioState = audio;
          _emit();
        }
      } else if (msg.id == _audioSubId) {
        lastAudioRawPayload ??= jsonEncode(msg.payload);
        final audio = SsapProtocol.parseAudioStatus(msg.payload, previous: audioState);
        if (audio != null) {
          if (_hasVolumeSubData) {
            // Keep authoritative volume from audio/getVolume; only sync mute/output from getStatus
            audioState = audioState.copyWith(
              muted: audio.muted,
              soundOutput: audio.soundOutput.isNotEmpty ? audio.soundOutput : audioState.soundOutput,
            );
          } else {
            audioState = audio;
          }
          _emit();
        }
      } else if (msg.id == _soundOutputSubId) {
        final output = SsapProtocol.parseSoundOutput(msg.payload);
        if (output != null) {
          audioState = audioState.copyWith(soundOutput: output);
          _emit();
        }
      } else if (msg.id == _powerSubId) {
        if (SsapProtocol.isPowerOffPayload(msg.payload)) {
          markPoweredOff();
          return;
        }
      } else if (msg.id == _inputsReqId) {
        final parsed = SsapProtocol.parseExternalInputs(msg.payload);
        if (parsed.isNotEmpty) {
          externalInputs = parsed;
          _emit();
        }
      } else if (msg.id == _appsReqId) {
        final parsed = SsapProtocol.parseLaunchPoints(msg.payload);
        if (parsed.isNotEmpty) {
          launchPoints = parsed;
          _emit();
        }
      } else if (msg.id == _connInfoReqId) {
        final macs = SsapProtocol.parseMacAddresses(msg.payload);
        if (macs.isNotEmpty) {
          discoveredMacs = macs;
          onMacsDiscovered?.call(macs);
          _emit();
        }
      }

      final pending = _pending.remove(msg.id);
      if (pending != null && !pending.isCompleted) {
        pending.complete(msg);
      }
    }
  }

  void _requestInitialState() {
    final ws = _mainWs;
    if (ws == null) return;

    _inputsReqId = _nextId('inputs');
    ws.add(SsapProtocol.buildGetExternalInputList(_inputsReqId!));

    _fgSubId = _nextId('sub_fg');
    ws.add(SsapProtocol.buildSubscribeForegroundApp(_fgSubId!));

    _volumeSubId = _nextId('sub_vol');
    ws.add(SsapProtocol.buildSubscribeVolume(_volumeSubId!));

    _audioSubId = _nextId('sub_audio');
    ws.add(SsapProtocol.buildSubscribeAudioStatus(_audioSubId!));

    _soundOutputSubId = _nextId('sub_out');
    ws.add(SsapProtocol.buildSubscribeSoundOutput(_soundOutputSubId!));

    _powerSubId = _nextId('sub_pwr');
    ws.add(SsapProtocol.buildSubscribePowerState(_powerSubId!));

    _connInfoReqId = _nextId('conn_info');
    ws.add(SsapProtocol.buildGetConnectionInfo(_connInfoReqId!));

    _appsReqId = _nextId('apps');
    ws.add(SsapProtocol.buildListLaunchPoints(_appsReqId!));

    unawaited(_ensurePointerSocket());
  }

  Future<bool> ensurePointerReady() => _ensurePointerSocket();
  Future<bool> refreshPointerSocket() => _ensurePointerSocket(forceReconnect: true);

  Future<void> _openPointerSocket(String socketPath, int sessionGen) async {
    _closePointer();
    final ptrGen = ++_pointerGen;
    final httpClient = _createLanHttpClient();
    try {
      final pws = await WebSocket.connect(socketPath, customClient: httpClient)
          .timeout(const Duration(seconds: 4));
      if (sessionGen != _sessionGen || ptrGen != _pointerGen) {
        try {
          await pws.close();
        } catch (_) {}
        httpClient.close(force: true);
        return;
      }
      // Do NOT set pingInterval on the pointer socket: LG webOS pointer daemons
      // do not reliably answer RFC 6455 Ping frames across firmware versions,
      // causing Dart WebSocket to forcibly drop the socket after 20–40s.
      _pointerHttpClient = httpClient;
      _pointerWs = pws;
      _pointerSub = pws.listen(
        (_) {},
        onError: (_) {
          if (sessionGen == _sessionGen && identical(_pointerWs, pws)) {
            _closePointer();
            _emit();
          }
        },
        onDone: () {
          if (sessionGen == _sessionGen && identical(_pointerWs, pws)) {
            _closePointer();
            _emit();
          }
        },
      );
      _emit();
    } catch (e) {
      lastRawError = e.toString();
      httpClient.close(force: true);
    }
  }

  Future<bool> _ensurePointerSocket({bool forceReconnect = false}) async {
    if (!forceReconnect && isPointerReady) return true;
    if (!forceReconnect && _pointerConnectFuture != null) {
      return _pointerConnectFuture!;
    }
    final ws = _mainWs;
    if (ws == null || ws.readyState != WebSocket.open) return false;
    if (forceReconnect) {
      _closePointer();
    }
    final future = _connectPointerSocket(_sessionGen);
    _pointerConnectFuture = future;
    try {
      return await future;
    } finally {
      if (identical(_pointerConnectFuture, future)) {
        _pointerConnectFuture = null;
      }
    }
  }

  Future<bool> _connectPointerSocket(int sessionGen) async {
    final id = _nextId('ptr_req');
    final res = await _sendAndAwait(id, SsapProtocol.buildGetPointerInputSocket(id));
    if (sessionGen != _sessionGen) return false;
    if (res is SsapResponse) {
      final path = (res.payload['socketPath'] ?? '').toString().trim();
      if (path.isNotEmpty) {
        await _openPointerSocket(path, sessionGen);
        return isPointerReady;
      }
    }
    return false;
  }

  Future<bool> switchInput(String inputId) async {
    final ws = _mainWs;
    if (ws == null) return false;
    final clean = inputId.trim();

    if (clean.toUpperCase() == 'LIVE_TV') {
      final ok = await launchApp(SsapProtocol.inputIdToAppId(clean, externalInputs));
      if (ok) {
        currentInputId = clean;
        _refreshForegroundApp();
        _emit();
      }
      return ok;
    }

    final reqId = _nextId('switch');
    final res = await _sendAndAwait(reqId, SsapProtocol.buildSwitchInput(reqId, clean));
    if (_isSuccessResponse(res)) {
      currentInputId = clean;
      _refreshForegroundApp();
      _emit();
      return true;
    }

    // Fallback: launch app directly (e.g. com.webos.app.hdmi1)
    final fallbackAppId = SsapProtocol.inputIdToAppId(clean, externalInputs);
    final launched = await launchApp(fallbackAppId);
    if (launched) {
      currentInputId = clean;
      _refreshForegroundApp();
      _emit();
      return true;
    }
    return false;
  }

  Future<bool> launchApp(String appId) async {
    final id = _nextId('launch');
    final res = await _sendAndAwait(id, SsapProtocol.buildLaunchApp(id, appId));
    return _isSuccessResponse(res);
  }

  Future<bool> volumeUp() async {
    final id = _nextId('vol_up');
    final ok = _isSuccessResponse(await _sendAndAwait(id, SsapProtocol.buildVolumeUp(id)));
    if (ok) _scheduleVolumeRefresh();
    return ok;
  }

  Future<bool> volumeDown() async {
    final id = _nextId('vol_down');
    final ok = _isSuccessResponse(await _sendAndAwait(id, SsapProtocol.buildVolumeDown(id)));
    if (ok) _scheduleVolumeRefresh();
    return ok;
  }

  Future<void> refreshVolume() async {
    final ws = _mainWs;
    if (ws == null) return;
    final id = _nextId('vol_poll');
    _volumeRefreshReqIds.add(id);
    try {
      ws.add(SsapProtocol.buildGetVolume(id));
    } catch (_) {
      _volumeRefreshReqIds.remove(id);
    }
  }

  void _scheduleVolumeRefresh() {
    _volumePollTimer?.cancel();
    _volumePollTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(refreshVolume());
    });
  }

  Future<bool> setVolume(int level) async {
    final id = _nextId('vol_set');
    final res = await _sendAndAwait(id, SsapProtocol.buildSetVolume(id, level));
    if (_isSuccessResponse(res)) {
      audioState = audioState.copyWith(volume: level.clamp(0, audioState.maxVolume), known: true);
      _scheduleVolumeRefresh();
      _emit();
      return true;
    }
    return false;
  }

  Future<bool> setMute(bool muted) async {
    final id = _nextId('mute');
    final res = await _sendAndAwait(id, SsapProtocol.buildSetMute(id, muted));
    if (_isSuccessResponse(res)) {
      audioState = audioState.copyWith(muted: muted, known: true);
      _emit();
      return true;
    }
    return false;
  }

  /// Sends CHANNELUP via Pointer Socket first so LG Universal Control forwards
  /// channel changes to integrated cable set-top boxes (e.g. Kbro).
  Future<bool> channelUp() async {
    final ptrOk = await sendButton('CHANNELUP');
    if (ptrOk) return true;
    final id = _nextId('ch_up');
    return _isSuccessResponse(await _sendAndAwait(id, SsapProtocol.buildChannelUp(id)));
  }

  Future<bool> channelDown() async {
    final ptrOk = await sendButton('CHANNELDOWN');
    if (ptrOk) return true;
    final id = _nextId('ch_down');
    return _isSuccessResponse(await _sendAndAwait(id, SsapProtocol.buildChannelDown(id)));
  }

  Future<bool> powerOff() async {
    final id = _nextId('power_off');
    return _isSuccessResponse(await _sendAndAwait(id, SsapProtocol.buildPowerOff(id)));
  }

  Future<bool> _sendPointerFrame(String frame) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final ready = await _ensurePointerSocket(forceReconnect: attempt > 0);
      final pws = _pointerWs;
      if (!ready || pws == null || pws.readyState != WebSocket.open) {
        if (attempt == 0) {
          _closePointer();
          continue;
        }
        return false;
      }
      try {
        pws.add(frame);
        return true;
      } catch (e) {
        lastRawError = e.toString();
        _closePointer();
      }
    }
    return false;
  }

  Future<bool> sendButton(String name) =>
      _sendPointerFrame(SsapProtocol.buildPointerButton(name));

  Future<bool> sendDigits(String digits, {bool sendEnter = false}) async {
    final clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.isEmpty) return false;
    final ready = await _ensurePointerSocket();
    if (!ready) return false;

    for (var i = 0; i < clean.length; i++) {
      final ok = await sendButton(clean[i]);
      if (!ok) return false;
      if (i < clean.length - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
      }
    }
    if (sendEnter) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      await sendButton('ENTER');
    }
    return true;
  }

  bool movePointer(int dx, int dy) {
    final pws = _pointerWs;
    if (pws == null || pws.readyState != WebSocket.open) {
      if (isConnected) {
        unawaited(_ensurePointerSocket());
      }
      return false;
    }
    try {
      pws.add(SsapProtocol.buildPointerMove(dx, dy));
      return true;
    } catch (_) {
      _closePointer();
      if (isConnected) {
        unawaited(_ensurePointerSocket(forceReconnect: true));
      }
      return false;
    }
  }

  Future<bool> clickPointer() =>
      _sendPointerFrame(SsapProtocol.buildPointerClick());

  Future<bool> scrollPointer(int dx, int dy) =>
      _sendPointerFrame(SsapProtocol.buildPointerScroll(dx, dy));

  Future<bool> insertText(String text, {bool pressEnter = true}) async {
    if (text.isEmpty) return false;
    final id = _nextId('ime_text');
    final res = await _sendAndAwait(id, SsapProtocol.buildInsertText(id, text));
    final ok = _isSuccessResponse(res);
    if (ok && pressEnter) {
      final enterId = _nextId('ime_enter');
      await _sendAndAwait(enterId, SsapProtocol.buildSendEnterKey(enterId));
    }
    return ok;
  }

  Future<bool> deleteCharacters({int count = 1}) async {
    final id = _nextId('ime_del');
    final res = await _sendAndAwait(
      id,
      SsapProtocol.buildDeleteCharacters(id, count: count),
    );
    return _isSuccessResponse(res);
  }

  Future<bool> searchYouTube(String queryOrUrl) async {
    final clean = queryOrUrl.trim();
    if (clean.isEmpty) return false;
    final target = SsapProtocol.buildYouTubeContentTarget(clean);
    final params = <String, dynamic>{'contentTarget': target};

    final id = _nextId('yt_search');
    final res = await _sendAndAwait(
      id,
      SsapProtocol.buildLaunchAppWithParams(id, 'youtube.leanback.v4', params),
    );
    if (_isSuccessResponse(res)) return true;

    final fallbackId = _nextId('yt_search_fb');
    final fallbackRes = await _sendAndAwait(
      fallbackId,
      SsapProtocol.buildSystemLauncherWithParams(fallbackId, 'youtube.leanback.v4', params),
    );
    return _isSuccessResponse(fallbackRes);
  }

  Future<void> refreshInputsAndApps() async {
    final ws = _mainWs;
    if (ws == null) return;
    _inputsReqId = _nextId('inputs');
    ws.add(SsapProtocol.buildGetExternalInputList(_inputsReqId!));
    _appsReqId = _nextId('apps');
    ws.add(SsapProtocol.buildListLaunchPoints(_appsReqId!));
  }

  void _refreshForegroundApp() {
    final ws = _mainWs;
    if (ws == null) return;
    final id = _fgSubId ?? _nextId('fg');
    ws.add(SsapProtocol.buildGetForegroundApp(id));
  }

  Future<bool> verifyAlive({
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    if (!isConnected) return false;
    final id = _nextId('alive');
    final res = await _sendAndAwait(
      id,
      SsapProtocol.buildGetForegroundApp(id),
      timeout: timeout,
    );
    return res is SsapResponse;
  }

  void _markMainSocketDropped(WebSocket ws, String reason) {
    if (status == TvConnectionStatus.connected && identical(_mainWs, ws)) {
      _mainWs = null;
      final oldClient = _mainHttpClient;
      _mainHttpClient = null;
      oldClient?.close(force: true);
      _closePointer();
      status = TvConnectionStatus.disconnected;
      statusDetail = '已中斷連線';
      lastRawError = reason;
      _emit();
    }
  }

  Future<SsapIncoming?> _sendAndAwait(
    String id,
    String json, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final ws = _mainWs;
    if (ws == null || ws.readyState != WebSocket.open) return null;
    final completer = Completer<SsapIncoming>();
    _pending[id] = completer;

    try {
      ws.add(json);
    } catch (e) {
      _pending.remove(id);
      lastRawError = e.toString();
      _markMainSocketDropped(ws, e.toString());
      return null;
    }

    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      _pending.remove(id);
      _markMainSocketDropped(ws, '連線逾時 ($id)');
      lastRawError = '指令回應逾時 ($id)';
      return null;
    }
  }

  bool _isSuccessResponse(SsapIncoming? res) {
    if (res is SsapResponse) {
      final rv = res.payload['returnValue'];
      if (rv is bool && !rv) {
        lastRawError = (res.payload['errorText'] ?? '指令回傳 false').toString();
        return false;
      }
      return true;
    }
    if (res is SsapError) {
      lastRawError = res.error;
    }
    return false;
  }

  void markPoweredOff() {
    _disconnectInternal(notify: false);
    currentInputId = null;
    currentForegroundAppId = null;
    status = TvConnectionStatus.disconnected;
    statusDetail = '電視已關機（待機）';
    _emit();
  }

  void disconnect() {
    _disconnectInternal(notify: true);
  }

  void _disconnectInternal({required bool notify}) {
    _sessionGen++;
    _pointerConnectFuture = null;
    _volumePollTimer?.cancel();
    _volumePollTimer = null;
    _regController?.close();
    _regController = null;
    _fgSubId = null;
    _audioSubId = null;
    _volumeSubId = null;
    _soundOutputSubId = null;
    _powerSubId = null;
    _inputsReqId = null;
    _appsReqId = null;
    _connInfoReqId = null;
    _volumeRefreshReqIds.clear();
    _hasVolumeSubData = false;

    _mainSub?.cancel();
    _mainSub = null;
    final oldMain = _mainWs;
    _mainWs = null;
    if (oldMain != null) {
      unawaited(
        oldMain.close(WebSocketStatus.normalClosure, 'client disconnect').catchError((_) {}),
      );
    }
    final oldMainClient = _mainHttpClient;
    _mainHttpClient = null;
    oldMainClient?.close(force: true);

    _closePointer();
    _failAllPending('連線已關閉');

    if (notify) {
      status = TvConnectionStatus.disconnected;
      statusDetail = '已中斷連線';
      _emit();
    }
  }

  void _closePointer() {
    _pointerGen++;
    _pointerSub?.cancel();
    _pointerSub = null;
    final oldPtr = _pointerWs;
    _pointerWs = null;
    if (oldPtr != null) {
      unawaited(
        oldPtr.close(WebSocketStatus.normalClosure, 'pointer close').catchError((_) {}),
      );
    }
    final oldPtrClient = _pointerHttpClient;
    _pointerHttpClient = null;
    oldPtrClient?.close(force: true);
  }

  void _failAllPending(String reason) {
    final keys = _pending.keys.toList();
    for (final k in keys) {
      final c = _pending.remove(k);
      if (c != null && !c.isCompleted) {
        c.complete(SsapError(k, reason, const {}));
      }
    }
  }

  String _nextId(String prefix) => '${prefix}_${_seq++}';
}
