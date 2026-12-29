import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/models/tv_models.dart';
import 'package:lg_remote_pro/protocol/lg_webos_client.dart';

void main() {
  group('LgWebOsClient dual-socket integration', () {
    late HttpServer server;
    late String mainWsUrl;
    late String pointerWsUrl;
    late List<String> pointerFrames;
    late List<String> mainMessages;
    late String? switchedInputId;
    late String? launchedAppId;
    late bool failSwitchInput;
    late bool rejectStaleKey;
    late bool useVolumeStatusMismatch;
    late bool ignoreForegroundApp;
    late String mockForegroundAppId;
    Map<String, dynamic>? lastLaunchPayload;
    late int registerCount;
    WebSocket? activeMainWs;
    WebSocket? activePointerWs;
    late int pointerConnectionCount;
    late int getPointerSocketReqCount;
    String? powerSubId;

    setUp(() async {
      pointerFrames = [];
      mainMessages = [];
      switchedInputId = null;
      launchedAppId = null;
      failSwitchInput = false;
      rejectStaleKey = false;
      useVolumeStatusMismatch = false;
      ignoreForegroundApp = false;
      mockForegroundAppId = 'com.webos.app.hdmi2';
      lastLaunchPayload = null;
      registerCount = 0;
      activeMainWs = null;
      activePointerWs = null;
      pointerConnectionCount = 0;
      getPointerSocketReqCount = 0;
      powerSubId = null;

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      mainWsUrl = 'ws://127.0.0.1:${server.port}/main';
      pointerWsUrl = 'ws://127.0.0.1:${server.port}/pointer';

      server.listen((HttpRequest req) async {
        if (req.uri.path == '/fail') {
          req.response.statusCode = HttpStatus.internalServerError;
          await req.response.close();
          return;
        }
        if (req.uri.path == '/pointer') {
          final ws = await WebSocketTransformer.upgrade(req);
          pointerConnectionCount++;
          activePointerWs = ws;
          ws.listen((data) {
            if (data is String) pointerFrames.add(data);
          });
          return;
        }
        if (req.uri.path == '/main') {
          final ws = await WebSocketTransformer.upgrade(req);
          activeMainWs = ws;
          ws.listen((data) {
            if (data is! String) return;
            mainMessages.add(data);
            final json = jsonDecode(data) as Map<String, dynamic>;
            final id = (json['id'] ?? '').toString();
            final type = (json['type'] ?? '').toString();
            final uri = (json['uri'] ?? '').toString();
            final payload = (json['payload'] as Map?)?.cast<String, dynamic>() ?? {};

            if (type == 'register') {
              registerCount++;
              final hasKey = payload.containsKey('client-key');
              if (rejectStaleKey && hasKey && payload['client-key'] == 'stale') {
                ws.add(jsonEncode({'type': 'error', 'id': id, 'error': '401 invalid key', 'payload': {}}));
              } else {
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {'pairingType': 'PROMPT', 'returnValue': true},
                }));
                ws.add(jsonEncode({
                  'type': 'registered',
                  'id': id,
                  'payload': {'client-key': 'issued-key-777'},
                }));
              }
              return;
            }

            switch (uri) {
              case 'ssap://tv/getExternalInputList':
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {
                    'returnValue': true,
                    'devices': [
                      {'id': 'HDMI_1', 'label': 'HDMI 1', 'appId': 'com.webos.app.hdmi1', 'connected': true},
                      {'id': 'HDMI_2', 'label': '凱擘 Kbro 機上盒', 'appId': 'com.webos.app.hdmi2', 'connected': true},
                    ],
                  },
                }));
              case 'ssap://com.webos.applicationManager/getForegroundAppInfo':
                if (!ignoreForegroundApp) {
                  ws.add(jsonEncode({
                    'type': 'response',
                    'id': id,
                    'payload': {'returnValue': true, 'appId': mockForegroundAppId},
                  }));
                }
              case 'ssap://audio/getVolume':
                if (useVolumeStatusMismatch) {
                  ws.add(jsonEncode({
                    'type': 'response',
                    'id': id,
                    'payload': {
                      'returnValue': true,
                      'volumeStatus': {
                        'volume': 10,
                        'muteStatus': false,
                        'soundOutput': 'external_arc',
                        'maxVolume': 100,
                      },
                    },
                  }));
                } else {
                  ws.add(jsonEncode({
                    'type': 'response',
                    'id': id,
                    'payload': {'returnValue': true, 'volume': 16, 'mute': false},
                  }));
                }
              case 'ssap://audio/getStatus':
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {
                    'returnValue': true,
                    'volume': useVolumeStatusMismatch ? 8 : 16,
                    'mute': false,
                  },
                }));
              case 'ssap://com.webos.service.tvpower/power/getPowerState':
                powerSubId = id;
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {'returnValue': true, 'state': 'Active'},
                }));
              case 'ssap://com.webos.service.connectionmanager/getinfo':
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {
                    'returnValue': true,
                    'wifiInfo': {'macAddress': 'aa:bb:cc:11:22:33'},
                  },
                }));
              case 'ssap://com.webos.applicationManager/listLaunchPoints':
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {
                    'returnValue': true,
                    'launchPoints': [
                      {'id': 'youtube.leanback.v4', 'title': 'YouTube', 'systemApp': false},
                      {'id': 'netflix', 'title': 'Netflix', 'systemApp': false},
                    ],
                  },
                }));
              case 'ssap://com.webos.service.networkinput/getPointerInputSocket':
                getPointerSocketReqCount++;
                ws.add(jsonEncode({
                  'type': 'response',
                  'id': id,
                  'payload': {'returnValue': true, 'socketPath': pointerWsUrl},
                }));
              case 'ssap://tv/switchInput':
                switchedInputId = payload['inputId']?.toString();
                if (failSwitchInput) {
                  ws.add(jsonEncode({'type': 'error', 'id': id, 'error': '500 fail', 'payload': {}}));
                } else {
                  ws.add(jsonEncode({'type': 'response', 'id': id, 'payload': {'returnValue': true}}));
                }
              case 'ssap://com.webos.applicationManager/launch':
                launchedAppId = payload['id']?.toString();
                lastLaunchPayload = payload;
                ws.add(jsonEncode({'type': 'response', 'id': id, 'payload': {'returnValue': true}}));
              case 'ssap://system.launcher/launch':
                launchedAppId = payload['id']?.toString();
                lastLaunchPayload = payload;
                ws.add(jsonEncode({'type': 'response', 'id': id, 'payload': {'returnValue': true}}));
              default:
                ws.add(jsonEncode({'type': 'response', 'id': id, 'payload': {'returnValue': true}}));
            }
          });
        }
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('pairs, auto-discovers MAC/volume/inputs/apps, and controls pointer socket', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      String? savedKey;
      List<String> savedMacs = [];
      client.onClientKeyReceived = (k) => savedKey = k;
      client.onMacsDiscovered = (m) => savedMacs = m;

      final ok = await client.connect(ip: '127.0.0.1');
      expect(ok, true);
      expect(client.status, TvConnectionStatus.connected);
      expect(savedKey, 'issued-key-777');

      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(savedMacs, ['AA:BB:CC:11:22:33']);
      expect(client.audioState.volume, 16);
      expect(client.currentInputId, 'HDMI_2');
      expect(client.externalInputs.length, 2);
      expect(client.launchPoints.map((e) => e.title), ['YouTube', 'Netflix']);
      expect(client.isPointerReady, true);

      // Verify unsigned manifest
      final regJson = jsonDecode(mainMessages.first) as Map<String, dynamic>;
      final manifest = (regJson['payload'] as Map<String, dynamic>)['manifest'] as Map<String, dynamic>;
      expect(manifest.containsKey('signatures'), false);
      expect(manifest.containsKey('signed'), false);

      // Pointer buttons & digits & touchpad move/click
      await client.channelUp();
      await client.sendDigits('55');
      client.movePointer(10, -5);
      await client.clickPointer();
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(pointerFrames, contains('type:button\nname:CHANNELUP\n\n'));
      expect(pointerFrames.where((f) => f == 'type:button\nname:5\n\n').length, 2);
      expect(pointerFrames, contains('type:move\ndx:10\ndy:-5\ndown:0\n\n'));
      expect(pointerFrames, contains('type:click\n\n'));

      client.disconnect();
    });

    test('getVolume volumeStatus wins over stale getStatus and reports external ARC', () async {
      useVolumeStatusMismatch = true;
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(client.audioState.volume, 10);
      expect(client.audioState.isExternalArc, true);
      expect(client.audioState.maxVolume, 100);
      client.disconnect();
    });

    test('getPowerState Active Standby push immediately marks client disconnected', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(powerSubId, isNotNull);
      expect(client.status, TvConnectionStatus.connected);

      activeMainWs!.add(jsonEncode({
        'type': 'response',
        'id': powerSubId,
        'payload': {'state': 'Active Standby', 'processing': 'Request Power Off'},
      }));
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(client.status, TvConnectionStatus.disconnected);
      client.disconnect();
    });

    test('switchInput falls back to launchApp when switchInput returns error', () async {
      failSwitchInput = true;
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      expect(await client.switchInput('HDMI_1'), true);
      expect(switchedInputId, 'HDMI_1');
      expect(launchedAppId, 'com.webos.app.hdmi1');
      client.disconnect();
    });

    test('stale key retries without key and falls back from failed first endpoint', () async {
      rejectStaleKey = true;
      bool? resolvedSecure;
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: 'ws://127.0.0.1:${server.port}/fail', isSecure: true, label: 'Fail'),
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Fallback'),
        ],
      );
      client.onEndpointResolved = (s) => resolvedSecure = s;

      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'stale'), true);
      expect(resolvedSecure, false);
      expect(client.endpointLabel, 'Fallback');
      client.disconnect();
    });

    test('tracks YouTube foreground app and sends YouTube search contentTarget', () async {
      mockForegroundAppId = 'youtube.leanback.v4';
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(client.currentForegroundAppId, 'youtube.leanback.v4');
      expect(client.isYouTubeForeground, true);

      expect(await client.searchYouTube('費玉清'), true);
      expect(launchedAppId, 'youtube.leanback.v4');
      final params = lastLaunchPayload?['params'] as Map<String, dynamic>?;
      expect(
        params?['contentTarget'],
        'https://www.youtube.com/tv?q=${Uri.encodeQueryComponent('費玉清')}',
      );
      client.disconnect();
    });

    test('allowPairingPrompt=false aborts on rejected key without keyless retry', () async {
      rejectStaleKey = true;
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      final ok = await client.connect(
        ip: '127.0.0.1',
        savedClientKey: 'stale',
        allowPairingPrompt: false,
      );
      expect(ok, false);
      expect(registerCount, 1);
      client.disconnect();
    });

    test('detectCustomKeyboardAppName identifies unsupported streaming apps', () {
      expect(LgWebOsClient.detectCustomKeyboardAppName('netflix'), 'Netflix');
      expect(LgWebOsClient.detectCustomKeyboardAppName('com.disney.disneyplus-prod'), 'Disney+');
      expect(LgWebOsClient.detectCustomKeyboardAppName('com.hbo.hbomax'), 'HBO Max');
      expect(LgWebOsClient.detectCustomKeyboardAppName('com.wbd.stream'), 'HBO Max');
      expect(LgWebOsClient.detectCustomKeyboardAppName('max'), 'HBO Max');
      expect(LgWebOsClient.detectCustomKeyboardAppName('amazon'), 'Prime Video');
      expect(LgWebOsClient.detectCustomKeyboardAppName('com.apple.appletv'), 'Apple TV');
      expect(LgWebOsClient.detectCustomKeyboardAppName('com.iqiyi.webos'), '愛奇藝');
      expect(LgWebOsClient.detectCustomKeyboardAppName('com.webos.app.browser'), isNull);
      expect(LgWebOsClient.detectCustomKeyboardAppName('youtube.leanback.v4'), isNull);
      expect(LgWebOsClient.detectCustomKeyboardAppName(null), isNull);
      expect(LgWebOsClient.detectCustomKeyboardAppName(''), isNull);
    });

    test('pointer socket auto-reconnects when server drops it mid-session', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(client.isPointerReady, true);
      expect(pointerConnectionCount, 1);

      await activePointerWs!.close();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(client.isPointerReady, false);

      expect(await client.channelUp(), true);
      expect(await client.clickPointer(), true);
      expect(await client.scrollPointer(0, 1), true);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(pointerConnectionCount, 2);
      expect(client.isPointerReady, true);
      expect(pointerFrames, contains('type:button\nname:CHANNELUP\n\n'));
      expect(pointerFrames, contains('type:click\n\n'));
      expect(pointerFrames, contains('type:scroll\ndx:0\ndy:1\n\n'));
      client.disconnect();
    });

    test('concurrent pointer button calls deduplicate pointer reconnect requests', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(client.isPointerReady, true);

      await activePointerWs!.close();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(client.isPointerReady, false);

      getPointerSocketReqCount = 0;
      final results = await Future.wait([
        client.sendButton('UP'),
        client.sendButton('DOWN'),
        client.sendButton('ENTER'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(results, [true, true, true]);
      expect(getPointerSocketReqCount, 1);
      expect(pointerFrames, contains('type:button\nname:UP\n\n'));
      expect(pointerFrames, contains('type:button\nname:DOWN\n\n'));
      expect(pointerFrames, contains('type:button\nname:ENTER\n\n'));
      client.disconnect();
    });

    test('movePointer triggers background pointer recovery after drop', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(client.isPointerReady, true);

      await activePointerWs!.close();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(client.isPointerReady, false);

      expect(client.movePointer(5, 5), false);
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(client.isPointerReady, true);
      expect(client.movePointer(8, -3), true);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(pointerFrames, contains('type:move\ndx:8\ndy:-3\ndown:0\n\n'));
      client.disconnect();
    });

    test('verifyAlive detects responsive socket and disconnects zombie timeout', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(await client.verifyAlive(timeout: const Duration(milliseconds: 200)), true);
      expect(client.status, TvConnectionStatus.connected);

      ignoreForegroundApp = true;
      expect(await client.verifyAlive(timeout: const Duration(milliseconds: 200)), false);
      expect(client.status, TvConnectionStatus.disconnected);
      client.disconnect();
    });

    test('refreshPointerSocket replaces socket cleanly for resume recovery', () async {
      final client = LgWebOsClient(
        endpointsProvider: (_, _) => [
          EndpointSpec(url: mainWsUrl, isSecure: false, label: 'Mock'),
        ],
      );
      expect(await client.connect(ip: '127.0.0.1', savedClientKey: 'k'), true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(client.isPointerReady, true);
      expect(pointerConnectionCount, 1);

      expect(await client.refreshPointerSocket(), true);
      expect(pointerConnectionCount, 2);
      expect(client.isPointerReady, true);

      expect(await client.sendButton('UP'), true);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(pointerFrames, contains('type:button\nname:UP\n\n'));
      client.disconnect();
    });
  });
}
