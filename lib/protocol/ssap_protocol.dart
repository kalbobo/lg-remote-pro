import 'dart:convert';
import '../models/tv_models.dart';

sealed class SsapIncoming {
  const SsapIncoming();
}

class SsapPairingPrompt extends SsapIncoming {
  const SsapPairingPrompt(this.id);
  final String id;
}

class SsapRegistered extends SsapIncoming {
  const SsapRegistered(this.id, this.clientKey);
  final String id;
  final String clientKey;
}

class SsapResponse extends SsapIncoming {
  const SsapResponse(this.id, this.payload);
  final String id;
  final Map<String, dynamic> payload;
}

class SsapError extends SsapIncoming {
  const SsapError(this.id, this.error, this.payload);
  final String id;
  final String error;
  final Map<String, dynamic> payload;
}

class SsapUnknown extends SsapIncoming {
  const SsapUnknown(this.type, this.id);
  final String type;
  final String id;
}

class SsapProtocol {
  static const String registerIdInitial = 'register_0';
  static const String registerIdRetry = 'register_1';

  static const List<String> requiredPermissions = [
    'LAUNCH',
    'LAUNCH_WEBAPP',
    'APP_TO_APP',
    'CLOSE',
    'CONTROL_AUDIO',
    'CONTROL_DISPLAY',
    'CONTROL_INPUT_TV',
    'CONTROL_INPUT_MEDIA_PLAYBACK',
    'CONTROL_INPUT_TEXT',
    'CONTROL_MOUSE_AND_KEYBOARD',
    'CONTROL_POWER',
    'CONTROL_TV_POWER',
    'CONTROL_WOL',
    'READ_APP_STATUS',
    'READ_CURRENT_CHANNEL',
    'READ_INPUT_DEVICE_LIST',
    'READ_INSTALLED_APPS',
    'READ_NETWORK_STATE',
    'READ_POWER_STATE',
    'READ_RUNNING_APPS',
    'WRITE_NOTIFICATION_TOAST',
  ];

  static const List<String> _preferredAppOrder = [
    'youtube',
    'netflix',
    'disney',
    'prime',
    'amazon',
    'spotify',
    'apple',
    'hbo',
    'max',
    'iqiyi',
    'litv',
    'hami',
    'friday',
    'twitch',
    'plex',
    'webbrowser',
  ];

  /// Builds an unsigned SSAP register payload.
  /// Deliberately omits "signatures" and "signed" blocks to avoid LG's 2026
  /// "403 Pairing rejected: blacklisted certificate detected" rejection while
  /// remaining compatible with older webOS versions (including webOS 6.0 / 03.60.96).
  static String buildRegister({
    String? clientKey,
    String id = registerIdInitial,
  }) {
    final payload = <String, dynamic>{
      'forcePairing': false,
      'pairingType': 'PROMPT',
      'manifest': {
        'manifestVersion': 1,
        'appVersion': '1.0',
        'permissions': requiredPermissions,
      },
    };
    if (clientKey != null && clientKey.trim().isNotEmpty) {
      payload['client-key'] = clientKey.trim();
    }
    return jsonEncode({
      'id': id,
      'type': 'register',
      'payload': payload,
    });
  }

  static String _request(String id, String uri, [Map<String, dynamic>? payload]) {
    return jsonEncode({
      'id': id,
      'type': 'request',
      'uri': uri,
      'payload': payload ?? <String, dynamic>{},
    });
  }

  static String _subscribe(String id, String uri, [Map<String, dynamic>? payload]) {
    return jsonEncode({
      'id': id,
      'type': 'subscribe',
      'uri': uri,
      'payload': payload ?? <String, dynamic>{},
    });
  }

  static String buildGetExternalInputList(String id) =>
      _request(id, 'ssap://tv/getExternalInputList');

  static String buildSwitchInput(String id, String inputId) =>
      _request(id, 'ssap://tv/switchInput', {'inputId': inputId});

  static String buildLaunchApp(String id, String appId) =>
      _request(id, 'ssap://system.launcher/launch', {'id': appId});

  static String buildListLaunchPoints(String id) =>
      _request(id, 'ssap://com.webos.applicationManager/listLaunchPoints');

  static String buildSubscribeForegroundApp(String id) =>
      _subscribe(id, 'ssap://com.webos.applicationManager/getForegroundAppInfo');

  static String buildGetForegroundApp(String id) =>
      _request(id, 'ssap://com.webos.applicationManager/getForegroundAppInfo');

  static String buildSubscribeAudioStatus(String id) =>
      _subscribe(id, 'ssap://audio/getStatus');

  static String buildSubscribeVolume(String id) =>
      _subscribe(id, 'ssap://audio/getVolume');

  static String buildSubscribeSoundOutput(String id) =>
      _subscribe(id, 'ssap://com.webos.service.apiadapter/audio/getSoundOutput');

  static String buildSubscribePowerState(String id) =>
      _subscribe(id, 'ssap://com.webos.service.tvpower/power/getPowerState');

  static String buildGetVolume(String id) =>
      _request(id, 'ssap://audio/getVolume');

  static String buildVolumeUp(String id) => _request(id, 'ssap://audio/volumeUp');

  static String buildVolumeDown(String id) => _request(id, 'ssap://audio/volumeDown');

  static String buildSetVolume(String id, int volume) =>
      _request(id, 'ssap://audio/setVolume', {'volume': volume.clamp(0, 100)});

  static String buildSetMute(String id, bool muted) =>
      _request(id, 'ssap://audio/setMute', {'mute': muted});

  static String buildChannelUp(String id) => _request(id, 'ssap://tv/channelUp');

  static String buildChannelDown(String id) => _request(id, 'ssap://tv/channelDown');

  static String buildPowerOff(String id) => _request(id, 'ssap://system/turnOff');

  static String buildGetPointerInputSocket(String id) =>
      _request(id, 'ssap://com.webos.service.networkinput/getPointerInputSocket');

  static String buildGetConnectionInfo(String id) =>
      _request(id, 'ssap://com.webos.service.connectionmanager/getinfo');

  static String buildLaunchAppWithParams(
    String id,
    String appId,
    Map<String, dynamic> params,
  ) =>
      _request(id, 'ssap://com.webos.applicationManager/launch', {
        'id': appId,
        'params': params,
      });

  static String buildSystemLauncherWithParams(
    String id,
    String appId,
    Map<String, dynamic> params,
  ) =>
      _request(id, 'ssap://system.launcher/launch', {
        'id': appId,
        'params': params,
      });

  static String? extractYouTubeVideoId(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final patterns = [
      RegExp(r'youtu\.be/([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'youtube\.com/watch\?[^#\s]*[&?]v=([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'youtube\.com/watch\?v=([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'youtube\.com/shorts/([a-zA-Z0-9_-]{11})', caseSensitive: false),
      RegExp(r'youtube\.com/live/([a-zA-Z0-9_-]{11})', caseSensitive: false),
    ];
    for (final re in patterns) {
      final m = re.firstMatch(text);
      if (m != null) return m.group(1);
    }
    return null;
  }

  static String buildYouTubeContentTarget(String rawInput) {
    final trimmed = rawInput.trim();
    final vid = extractYouTubeVideoId(trimmed);
    if (vid != null) {
      return 'https://www.youtube.com/watch?v=$vid';
    }
    return 'https://www.youtube.com/tv?q=${Uri.encodeQueryComponent(trimmed)}';
  }

  static String buildInsertText(String id, String text, {bool replace = false}) =>
      _request(id, 'ssap://com.webos.service.ime/insertText', {
        'text': text,
        'replace': replace,
      });

  static String buildDeleteCharacters(String id, {int count = 1}) =>
      _request(id, 'ssap://com.webos.service.ime/deleteCharacters', {
        'count': count.clamp(1, 50),
      });

  static String buildSendEnterKey(String id) =>
      _request(id, 'ssap://com.webos.service.ime/sendEnterKey');

  static String buildCreateToast(String id, String message) =>
      _request(id, 'ssap://system.notifications/createToast', {'message': message});

  // Pointer Input Socket line-based plain-text frames
  static String buildPointerButton(String name) => 'type:button\nname:$name\n\n';

  static String buildPointerMove(int dx, int dy, {bool down = false}) =>
      'type:move\ndx:$dx\ndy:$dy\ndown:${down ? 1 : 0}\n\n';

  static String buildPointerClick() => 'type:click\n\n';

  static String buildPointerScroll(int dx, int dy) =>
      'type:scroll\ndx:$dx\ndy:$dy\n\n';

  static SsapIncoming parseIncoming(String rawJson) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      return const SsapUnknown('invalid_json', '');
    }
    if (decoded is! Map<String, dynamic>) {
      return const SsapUnknown('non_object', '');
    }

    final type = (decoded['type'] ?? '').toString();
    final id = (decoded['id'] ?? '').toString();
    final rawPayload = decoded['payload'];
    final payload = rawPayload is Map<String, dynamic>
        ? rawPayload
        : (rawPayload is Map ? Map<String, dynamic>.from(rawPayload) : <String, dynamic>{});

    switch (type) {
      case 'registered':
        return SsapRegistered(id, (payload['client-key'] ?? '').toString());
      case 'error':
        return SsapError(id, (decoded['error'] ?? 'Unknown error').toString(), payload);
      case 'response':
        final pairingType = (payload['pairingType'] ?? '').toString().toUpperCase();
        if (pairingType == 'PROMPT' || pairingType == 'PIN') {
          return SsapPairingPrompt(id);
        }
        return SsapResponse(id, payload);
      default:
        return SsapUnknown(type, id);
    }
  }

  static List<TvInputDevice> parseExternalInputs(Map<String, dynamic> payload) {
    final rawDevices = payload['devices'];
    if (rawDevices is! List) return const [];
    final results = <TvInputDevice>[];
    for (final item in rawDevices) {
      if (item is! Map) continue;
      final id = (item['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final rawLabel = (item['label'] ?? '').toString().trim();
      final appId = (item['appId'] ?? '').toString().trim();
      results.add(
        TvInputDevice(
          id: id,
          label: rawLabel.isNotEmpty ? rawLabel : TvProfile.defaultInputLabel(id),
          appId: appId.isNotEmpty ? appId : inputIdToAppId(id, const []),
          connected: item['connected'] == true,
        ),
      );
    }
    return results;
  }

  static List<TvAppInfo> parseLaunchPoints(Map<String, dynamic> payload) {
    final rawPoints = payload['launchPoints'];
    if (rawPoints is! List) return const [];
    final seenIds = <String>{};
    final apps = <TvAppInfo>[];
    for (final item in rawPoints) {
      if (item is! Map) continue;
      final id = (item['id'] ?? '').toString().trim();
      final title = (item['title'] ?? '').toString().trim();
      if (id.isEmpty || title.isEmpty) continue;
      if (item['systemApp'] == true && !_isNotableSystemApp(id)) continue;
      if (id.startsWith('com.webos.app.hdmi') ||
          id.startsWith('com.webos.app.externalinput') ||
          id == 'com.webos.app.screensaver') {
        continue;
      }
      if (seenIds.add(id)) {
        apps.add(
          TvAppInfo(
            id: id,
            title: title,
            iconUrl: (item['icon'] ?? '').toString(),
          ),
        );
      }
    }

    int score(TvAppInfo app) {
      final hay = '${app.id} ${app.title}'.toLowerCase();
      for (var i = 0; i < _preferredAppOrder.length; i++) {
        if (hay.contains(_preferredAppOrder[i])) return i;
      }
      return _preferredAppOrder.length + 1;
    }

    apps.sort((a, b) {
      final cmp = score(a).compareTo(score(b));
      if (cmp != 0) return cmp;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return apps;
  }

  static bool _isNotableSystemApp(String id) {
    final lower = id.toLowerCase();
    return lower.contains('browser') ||
        lower.contains('livetv') ||
        lower.contains('youtube') ||
        lower.contains('netflix') ||
        lower.contains('disney');
  }

  static TvAudioState? parseAudioStatus(
    Map<String, dynamic> payload, {
    TvAudioState? previous,
  }) {
    // webOS 6.0+ audio/getVolume often nests the authoritative state under volumeStatus
    final volumeStatus = payload['volumeStatus'];
    final Map<String, dynamic> source = volumeStatus is Map
        ? {
            ...payload,
            ...Map<String, dynamic>.from(volumeStatus),
          }
        : payload;

    final hasVolume = source['volume'] is num;
    final hasMaxVolume = source['maxVolume'] is num;
    final hasMute = source['muteStatus'] is bool || source['mute'] is bool;
    final rawOutput = (source['soundOutput'] ?? '').toString().trim();

    if (!hasVolume && !hasMute && rawOutput.isEmpty && !hasMaxVolume) {
      return null;
    }

    final maxVol = hasMaxVolume
        ? (source['maxVolume'] as num).round().clamp(1, 200)
        : (previous?.maxVolume ?? 100);
    final vol = hasVolume
        ? (source['volume'] as num).round().clamp(0, maxVol)
        : (previous?.volume ?? 0);
    final muted = source['muteStatus'] is bool
        ? source['muteStatus'] as bool
        : (source['mute'] is bool
            ? source['mute'] as bool
            : (previous?.muted ?? false));
    final output = rawOutput.isNotEmpty ? rawOutput : (previous?.soundOutput ?? '');

    return TvAudioState(
      volume: vol,
      muted: muted,
      known: hasVolume || (previous?.known ?? false),
      maxVolume: maxVol,
      soundOutput: output,
    );
  }

  static String? parseSoundOutput(Map<String, dynamic> payload) {
    final val = (payload['soundOutput'] ?? '').toString().trim();
    return val.isNotEmpty ? val : null;
  }

  static bool isPowerOffPayload(Map<String, dynamic> payload) {
    final state = (payload['state'] ?? '').toString().trim().toLowerCase();
    if (state == 'power off' || state == 'suspend' || state == 'active standby') {
      return true;
    }
    final processing = (payload['processing'] ?? '').toString().trim().toLowerCase();
    if (processing.contains('power off') ||
        processing.contains('suspend') ||
        processing.contains('active standby')) {
      return true;
    }
    return false;
  }

  static List<String> parseMacAddresses(Map<String, dynamic> payload) {
    final macs = <String>{};
    void extract(dynamic info) {
      if (info is Map) {
        final mac = (info['macAddress'] ?? '').toString().trim().toUpperCase();
        if (mac.isNotEmpty && mac != '00:00:00:00:00:00') {
          macs.add(mac);
        }
      }
    }

    extract(payload['wifiInfo']);
    extract(payload['wiredInfo']);
    return macs.toList();
  }

  static String? appIdToInputId(String? appId, List<TvInputDevice> knownInputs) {
    if (appId == null || appId.trim().isEmpty) return null;
    final normalized = appId.trim();
    for (final dev in knownInputs) {
      if (dev.appId.toLowerCase() == normalized.toLowerCase()) {
        return dev.id;
      }
    }
    switch (normalized.toLowerCase()) {
      case 'com.webos.app.hdmi1':
        return 'HDMI_1';
      case 'com.webos.app.hdmi2':
        return 'HDMI_2';
      case 'com.webos.app.hdmi3':
        return 'HDMI_3';
      case 'com.webos.app.hdmi4':
        return 'HDMI_4';
      case 'com.webos.app.livetv':
        return 'LIVE_TV';
      default:
        return null;
    }
  }

  static String inputIdToAppId(String inputId, List<TvInputDevice> knownInputs) {
    final normalized = inputId.trim();
    for (final dev in knownInputs) {
      if (dev.id.toLowerCase() == normalized.toLowerCase() && dev.appId.isNotEmpty) {
        return dev.appId;
      }
    }
    switch (normalized.toUpperCase()) {
      case 'HDMI_1':
        return 'com.webos.app.hdmi1';
      case 'HDMI_2':
        return 'com.webos.app.hdmi2';
      case 'HDMI_3':
        return 'com.webos.app.hdmi3';
      case 'HDMI_4':
        return 'com.webos.app.hdmi4';
      case 'LIVE_TV':
        return 'com.webos.app.livetv';
      default:
        return 'com.webos.app.${normalized.toLowerCase().replaceAll('_', '')}';
    }
  }
}
