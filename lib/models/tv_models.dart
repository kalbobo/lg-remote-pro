enum RemoteMode {
  simple,
  full;

  static RemoteMode fromName(String? value) {
    return value == 'full' ? RemoteMode.full : RemoteMode.simple;
  }
}

enum TvConnectionStatus {
  unconfigured,
  disconnected,
  connecting,
  waitingForPairing,
  connected,
  error,
}

class TvProfile {
  const TvProfile({
    required this.id,
    required this.name,
    required this.ip,
    this.macAddresses = const [],
    this.clientKey = '',
    this.preferSecure = true,
    this.customInputNames = const {},
    this.hiddenInputIds = const {},
    this.modelName = '',
    this.udn = '',
  });

  final String id;
  final String name;
  final String ip;
  final List<String> macAddresses;
  final String clientKey;
  final bool preferSecure;
  final Map<String, String> customInputNames;
  final Set<String> hiddenInputIds;
  final String modelName;
  final String udn;

  String displayNameForInput(String inputId, {String? tvLabel}) {
    final custom = customInputNames[inputId]?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final tvLbl = tvLabel?.trim();
    if (tvLbl != null && tvLbl.isNotEmpty && tvLbl.toUpperCase() != inputId.toUpperCase()) {
      return tvLbl;
    }
    return defaultInputLabel(inputId);
  }

  static String defaultInputLabel(String inputId) {
    switch (inputId.toUpperCase()) {
      case 'HDMI_1':
        return 'HDMI 1';
      case 'HDMI_2':
        return 'HDMI 2';
      case 'HDMI_3':
        return 'HDMI 3';
      case 'HDMI_4':
        return 'HDMI 4';
      case 'LIVE_TV':
        return '直播電視';
      default:
        return inputId.replaceAll('_', ' ');
    }
  }

  TvProfile copyWith({
    String? id,
    String? name,
    String? ip,
    List<String>? macAddresses,
    String? clientKey,
    bool? preferSecure,
    Map<String, String>? customInputNames,
    Set<String>? hiddenInputIds,
    String? modelName,
    String? udn,
  }) {
    return TvProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      ip: ip ?? this.ip,
      macAddresses: macAddresses ?? this.macAddresses,
      clientKey: clientKey ?? this.clientKey,
      preferSecure: preferSecure ?? this.preferSecure,
      customInputNames: customInputNames ?? this.customInputNames,
      hiddenInputIds: hiddenInputIds ?? this.hiddenInputIds,
      modelName: modelName ?? this.modelName,
      udn: udn ?? this.udn,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ip': ip,
        'macAddresses': macAddresses,
        'clientKey': clientKey,
        'preferSecure': preferSecure,
        'customInputNames': customInputNames,
        'hiddenInputIds': hiddenInputIds.toList(),
        'modelName': modelName,
        'udn': udn,
      };

  factory TvProfile.fromJson(Map<String, dynamic> json) {
    final rawMacs = json['macAddresses'];
    final macs = rawMacs is List
        ? rawMacs.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    final rawNames = json['customInputNames'];
    final names = <String, String>{};
    if (rawNames is Map) {
      rawNames.forEach((k, v) {
        final key = k.toString().trim();
        final val = v.toString().trim();
        if (key.isNotEmpty && val.isNotEmpty) {
          names[key] = val;
        }
      });
    }

    final rawHidden = json['hiddenInputIds'];
    final hidden = rawHidden is List
        ? rawHidden.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toSet()
        : <String>{};

    return TvProfile(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'LG 電視').toString(),
      ip: (json['ip'] ?? '').toString().trim(),
      macAddresses: macs,
      clientKey: (json['clientKey'] ?? '').toString(),
      preferSecure: json['preferSecure'] is bool ? json['preferSecure'] as bool : true,
      customInputNames: names,
      hiddenInputIds: hidden,
      modelName: (json['modelName'] ?? '').toString(),
      udn: (json['udn'] ?? '').toString().trim(),
    );
  }
}

class TvInputDevice {
  const TvInputDevice({
    required this.id,
    required this.label,
    required this.appId,
    required this.connected,
  });

  final String id;
  final String label;
  final String appId;
  final bool connected;
}

class TvAppInfo {
  const TvAppInfo({
    required this.id,
    required this.title,
    this.iconUrl = '',
  });

  final String id;
  final String title;
  final String iconUrl;
}

class DiscoveredTv {
  const DiscoveredTv({
    required this.ip,
    required this.name,
    this.model = '',
    this.discoveryMethod = 'SSDP',
    this.udn = '',
  });

  final String ip;
  final String name;
  final String model;
  final String discoveryMethod;
  final String udn;
}

class TvAudioState {
  const TvAudioState({
    this.volume = 0,
    this.muted = false,
    this.known = false,
    this.maxVolume = 100,
    this.soundOutput = '',
  });

  final int volume;
  final bool muted;
  final bool known;
  final int maxVolume;
  final String soundOutput;

  bool get isExternalArc {
    final lower = soundOutput.toLowerCase();
    return lower.contains('arc') ||
        lower.contains('optical') ||
        lower.contains('soundbar') ||
        lower.contains('external');
  }

  TvAudioState copyWith({
    int? volume,
    bool? muted,
    bool? known,
    int? maxVolume,
    String? soundOutput,
  }) {
    return TvAudioState(
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      known: known ?? this.known,
      maxVolume: maxVolume ?? this.maxVolume,
      soundOutput: soundOutput ?? this.soundOutput,
    );
  }
}

class FeedbackMessage {
  const FeedbackMessage({
    required this.text,
    this.isError = false,
    this.showReconnect = false,
  });

  final String text;
  final bool isError;
  final bool showReconnect;
}
