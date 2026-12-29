import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/protocol/ssap_protocol.dart';

void main() {
  group('SsapProtocol', () {
    test('buildRegister omits signatures, signed, and blank client-key', () {
      final raw = SsapProtocol.buildRegister();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      expect(json['id'], SsapProtocol.registerIdInitial);
      expect(json['type'], 'register');

      final payload = json['payload'] as Map<String, dynamic>;
      expect(payload['pairingType'], 'PROMPT');
      expect(payload['forcePairing'], false);
      expect(payload.containsKey('client-key'), false);

      final manifest = payload['manifest'] as Map<String, dynamic>;
      expect(manifest.containsKey('signatures'), false);
      expect(manifest.containsKey('signed'), false);

      final perms = List<String>.from(manifest['permissions'] as List);
      expect(perms, containsAll([
        'CONTROL_INPUT_TV',
        'CONTROL_AUDIO',
        'CONTROL_MOUSE_AND_KEYBOARD',
        'CONTROL_POWER',
        'CONTROL_WOL',
        'READ_INPUT_DEVICE_LIST',
        'READ_INSTALLED_APPS',
        'READ_NETWORK_STATE',
      ]));
    });

    test('buildRegister includes client-key when provided', () {
      final json = jsonDecode(SsapProtocol.buildRegister(clientKey: 'abc-123')) as Map<String, dynamic>;
      expect((json['payload'] as Map<String, dynamic>)['client-key'], 'abc-123');
    });

    test('pointer frame builders produce LG plain-text protocol format', () {
      expect(SsapProtocol.buildPointerButton('CHANNELUP'), 'type:button\nname:CHANNELUP\n\n');
      expect(SsapProtocol.buildPointerMove(12, -8), 'type:move\ndx:12\ndy:-8\ndown:0\n\n');
      expect(SsapProtocol.buildPointerClick(), 'type:click\n\n');
      expect(SsapProtocol.buildPointerScroll(0, 6), 'type:scroll\ndx:0\ndy:6\n\n');
    });

    test('parseAudioStatus handles flat, nested volumeStatus priority, and partial updates', () {
      final flat = SsapProtocol.parseAudioStatus({'volume': 18, 'mute': false});
      expect(flat, isNotNull);
      expect(flat!.volume, 18);
      expect(flat.muted, false);
      expect(flat.known, true);

      final nested = SsapProtocol.parseAudioStatus({
        'volume': 8,
        'volumeStatus': {
          'volume': 10,
          'muteStatus': false,
          'maxVolume': 100,
          'soundOutput': 'external_arc',
        },
      });
      expect(nested, isNotNull);
      expect(nested!.volume, 10);
      expect(nested.muted, false);
      expect(nested.maxVolume, 100);
      expect(nested.soundOutput, 'external_arc');
      expect(nested.isExternalArc, true);

      final nestedMutePriority = SsapProtocol.parseAudioStatus({
        'volumeStatus': {'volume': 32, 'muteStatus': false, 'mute': true},
      });
      expect(nestedMutePriority!.volume, 32);
      expect(nestedMutePriority.muted, false);

      final nestedMuteFallback = SsapProtocol.parseAudioStatus({
        'volumeStatus': {'volume': 32, 'mute': true},
      });
      expect(nestedMuteFallback!.volume, 32);
      expect(nestedMuteFallback.muted, true);

      final partial = SsapProtocol.parseAudioStatus(
        {'mute': true},
        previous: nested,
      );
      expect(partial, isNotNull);
      expect(partial!.volume, 10);
      expect(partial.muted, true);
      expect(partial.soundOutput, 'external_arc');
      expect(partial.maxVolume, 100);
    });

    test('parseSoundOutput extracts output string and isPowerOffPayload detects standby/off', () {
      expect(SsapProtocol.parseSoundOutput({'soundOutput': 'external_arc'}), 'external_arc');
      expect(SsapProtocol.parseSoundOutput({}), isNull);

      expect(SsapProtocol.isPowerOffPayload({'state': 'Power Off'}), true);
      expect(SsapProtocol.isPowerOffPayload({'state': 'Active Standby'}), true);
      expect(SsapProtocol.isPowerOffPayload({'state': 'Suspend'}), true);
      expect(
        SsapProtocol.isPowerOffPayload({'state': 'Active', 'processing': 'Request Power Off'}),
        true,
      );
      expect(SsapProtocol.isPowerOffPayload({'state': 'Active'}), false);
    });

    test('parseMacAddresses extracts wifi and wired MACs uppercase', () {
      final macs = SsapProtocol.parseMacAddresses({
        'wifiInfo': {'macAddress': '20:3d:bd:de:49:12'},
        'wiredInfo': {'macAddress': '00:00:00:00:00:00'},
      });
      expect(macs, ['20:3D:BD:DE:49:12']);
    });

    test('parseLaunchPoints prioritizes popular streaming apps and filters HDMI/screensaver', () {
      final apps = SsapProtocol.parseLaunchPoints({
        'launchPoints': [
          {'id': 'com.webos.app.hdmi1', 'title': 'HDMI 1', 'systemApp': false},
          {'id': 'com.webos.app.screensaver', 'title': 'Screensaver', 'systemApp': false},
          {'id': 'com.example.random', 'title': 'Random Tool', 'systemApp': false},
          {'id': 'netflix', 'title': 'Netflix', 'systemApp': false},
          {'id': 'youtube.leanback.v4', 'title': 'YouTube', 'systemApp': false},
          {'id': 'com.hidden.sys', 'title': 'System Daemon', 'systemApp': true},
        ],
      });
      expect(apps.map((a) => a.title).toList(), ['YouTube', 'Netflix', 'Random Tool']);
    });

    test('parseExternalInputs extracts devices cleanly', () {
      final inputs = SsapProtocol.parseExternalInputs({
        'devices': [
          {'id': 'HDMI_1', 'label': 'HDMI 1', 'appId': 'com.webos.app.hdmi1', 'connected': true},
          {'id': 'HDMI_2', 'label': '凱擘 Kbro 機上盒', 'appId': 'com.webos.app.hdmi2', 'connected': true},
        ],
      });
      expect(inputs.length, 2);
      expect(inputs[1].label, '凱擘 Kbro 機上盒');
      expect(SsapProtocol.appIdToInputId('com.webos.app.hdmi2', inputs), 'HDMI_2');
      expect(SsapProtocol.inputIdToAppId('HDMI_2', inputs), 'com.webos.app.hdmi2');
    });

    test('parseIncoming parses prompt, registered, response, and error', () {
      expect(
        SsapProtocol.parseIncoming('{"type":"response","id":"register_0","payload":{"pairingType":"PROMPT"}}'),
        isA<SsapPairingPrompt>(),
      );
      final reg = SsapProtocol.parseIncoming(
        '{"type":"registered","id":"register_0","payload":{"client-key":"key99"}}',
      );
      expect(reg, isA<SsapRegistered>());
      expect((reg as SsapRegistered).clientKey, 'key99');

      final err = SsapProtocol.parseIncoming(
        '{"type":"error","id":"r1","error":"403 blacklisted certificate","payload":{}}',
      );
      expect(err, isA<SsapError>());
    });

    test('buildInsertText sends boolean replace and YouTube helpers build deep links', () {
      final insFalse = jsonDecode(SsapProtocol.buildInsertText('i1', 'hi', replace: false)) as Map<String, dynamic>;
      expect((insFalse['payload'] as Map<String, dynamic>)['replace'], false);
      final insTrue = jsonDecode(SsapProtocol.buildInsertText('i2', 'hi', replace: true)) as Map<String, dynamic>;
      expect((insTrue['payload'] as Map<String, dynamic>)['replace'], true);

      final del = jsonDecode(SsapProtocol.buildDeleteCharacters('d1', count: 3)) as Map<String, dynamic>;
      expect(del['uri'], 'ssap://com.webos.service.ime/deleteCharacters');
      expect((del['payload'] as Map<String, dynamic>)['count'], 3);

      final launch = jsonDecode(
        SsapProtocol.buildLaunchAppWithParams('l1', 'youtube.leanback.v4', {'contentTarget': 'x'}),
      ) as Map<String, dynamic>;
      expect(launch['uri'], 'ssap://com.webos.applicationManager/launch');
      expect((launch['payload'] as Map<String, dynamic>)['id'], 'youtube.leanback.v4');

      expect(
        SsapProtocol.buildYouTubeContentTarget('費玉清 一剪梅'),
        'https://www.youtube.com/tv?q=${Uri.encodeQueryComponent('費玉清 一剪梅')}',
      );
      expect(
        SsapProtocol.buildYouTubeContentTarget('https://youtu.be/dQw4w9WgXcQ'),
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
      expect(
        SsapProtocol.buildYouTubeContentTarget('https://www.youtube.com/shorts/dQw4w9WgXcQ'),
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
    });
  });
}
