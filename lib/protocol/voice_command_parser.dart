import '../models/tv_models.dart';

sealed class VoiceCommand {
  const VoiceCommand();
}

class SwitchInputCommand extends VoiceCommand {
  const SwitchInputCommand(this.inputId, this.displayLabel);
  final String inputId;
  final String displayLabel;
}

class TuneChannelCommand extends VoiceCommand {
  const TuneChannelCommand(this.channelNumber);
  final String channelNumber;
}

class ChannelStepCommand extends VoiceCommand {
  const ChannelStepCommand(this.delta);
  final int delta;
}

class VolumeStepCommand extends VoiceCommand {
  const VolumeStepCommand(this.steps);
  final int steps;
}

class SetVolumeCommand extends VoiceCommand {
  const SetVolumeCommand(this.level);
  final int level;
}

class SetMuteCommand extends VoiceCommand {
  const SetMuteCommand(this.muted);
  final bool muted;
}

class PowerCommand extends VoiceCommand {
  const PowerCommand(this.turnOn);
  final bool turnOn;
}

class LaunchAppCommand extends VoiceCommand {
  const LaunchAppCommand(this.appId, this.title);
  final String appId;
  final String title;
}

class NavButtonCommand extends VoiceCommand {
  const NavButtonCommand(this.buttonName, this.label);
  final String buttonName;
  final String label;
}

class InsertTextCommand extends VoiceCommand {
  const InsertTextCommand(this.text, {this.submit = true});
  final String text;
  final bool submit;
}

class YouTubeSearchCommand extends VoiceCommand {
  const YouTubeSearchCommand(this.query);
  final String query;
}

class UnrecognizedCommand extends VoiceCommand {
  const UnrecognizedCommand(this.rawText);
  final String rawText;
}

class VoiceCommandParser {
  static const Map<String, int> _zhDigits = {
    '零': 0,
    '〇': 0,
    '一': 1,
    '二': 2,
    '兩': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
  };

  static const Map<String, List<String>> _appAliases = {
    'youtube.leanback.v4': ['youtube', 'yt', '油管', '優管'],
    'netflix': ['netflix', '網飛', '奈飛'],
    'com.disney.disneyplus-prod': ['disney+', 'disney plus', 'disney', '迪士尼'],
    'spotify-beehive': ['spotify', '聲破天'],
    'amazon': ['prime video', 'prime', 'amazon'],
    'com.webos.app.browser': ['瀏覽器', 'browser', '網頁'],
  };

  static VoiceCommand parse(
    String rawText, {
    TvProfile? profile,
    List<TvInputDevice> inputs = const [],
    List<TvAppInfo> installedApps = const [],
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const UnrecognizedCommand('');
    final lower = trimmed.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final compact = lower.replaceAll(' ', '');

    // 1. Explicit YouTube search commands take priority before generic search/typing
    final ytSearchMatch = RegExp(
      r'^(?:在\s*)?(?:youtube|yt|油管|優管)\s*(?:搜尋|搜索|找一下|幫我找|查找|找)\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (ytSearchMatch != null) {
      final content = ytSearchMatch.group(1)?.trim() ?? '';
      if (content.isNotEmpty) {
        return YouTubeSearchCommand(content);
      }
    }

    // 1b. Search / typing commands take priority before accidental keyword matches
    final textMatch = RegExp(
      r'^(?:搜尋|搜索|找一下|幫我找|查找|找|輸入|打字)\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (textMatch != null) {
      final content = textMatch.group(1)?.trim() ?? '';
      if (content.isNotEmpty) {
        return InsertTextCommand(content, submit: !trimmed.startsWith('輸入') && !trimmed.startsWith('打字'));
      }
    }

    // 2. Power commands
    if (_containsAny(compact, ['關電視', '關機', '關閉電視', '把電視關掉', '電視關掉', 'turnoff'])) {
      return const PowerCommand(false);
    }
    if (_containsAny(compact, ['開電視', '開機', '打開電視', '把電視打開', '電視打開', 'turnon'])) {
      return const PowerCommand(true);
    }

    // 3. Mute commands (check unmute before mute!)
    if (_containsAny(compact, ['取消靜音', '恢復聲音', '解除靜音', '打開聲音', '開聲音', 'unmute'])) {
      return const SetMuteCommand(false);
    }
    if (_containsAny(compact, ['靜音', '關聲音', '不要聲音', 'mute'])) {
      return const SetMuteCommand(true);
    }

    // 4. Absolute volume ("音量調到 20", "聲音 15", "volume 25")
    final volSetMatch = RegExp(r'(?:音量|聲音)(?:調到|設成|轉到|開到|到|為)?\s*([0-9]+|[零〇一二兩三四五六七八九十百]+)')
        .firstMatch(trimmed);
    if (volSetMatch != null) {
      final parsed = parseChineseOrArabicNumber(volSetMatch.group(1)!);
      if (parsed != null && parsed >= 0 && parsed <= 100) {
        return SetVolumeCommand(parsed);
      }
    }

    // 5. Relative volume
    if (_containsAny(compact, ['很大聲', '再大聲', '更大聲', '大聲一點很多', 'volumeupalot'])) {
      return const VolumeStepCommand(5);
    }
    if (_containsAny(compact, ['大聲一點', '大聲', '調大', '音量加', '聲音大', '轉大聲', 'volumeup'])) {
      return const VolumeStepCommand(3);
    }
    if (_containsAny(compact, ['太吵', '小聲很多', '再小聲', '更小聲'])) {
      return const VolumeStepCommand(-5);
    }
    if (_containsAny(compact, ['小聲一點', '小聲', '調小', '音量減', '聲音小', '轉小聲', 'volumedown'])) {
      return const VolumeStepCommand(-3);
    }

    // 6. Custom input names defined by the user (e.g. 音圓卡拉OK, 第四台, 遊戲機)
    if (profile != null) {
      // Check longer labels first so specific phrases win
      final entries = profile.customInputNames.entries.toList()
        ..sort((a, b) => b.value.length.compareTo(a.value.length));
      for (final entry in entries) {
        final label = entry.value.trim();
        if (label.isEmpty) continue;
        final labelCompact = label.toLowerCase().replaceAll(' ', '');
        if (compact.contains(labelCompact)) {
          return SwitchInputCommand(entry.key, label);
        }
        // Helpful partial match for karaoke / cable TV
        if (labelCompact.contains('卡拉') && _containsAny(compact, ['卡拉', 'ktv', '唱歌', '音圓'])) {
          return SwitchInputCommand(entry.key, label);
        }
      }
    }

    // Also match TV-reported external input labels
    for (final dev in inputs) {
      final lbl = dev.label.toLowerCase().replaceAll(' ', '');
      if (lbl.length >= 2 && !lbl.startsWith('hdmi') && compact.contains(lbl)) {
        return SwitchInputCommand(dev.id, dev.label);
      }
    }

    // 7. Generic HDMI & Live TV input commands
    final hdmiMatch = RegExp(r'hdmi\s*([1-4一二三四])', caseSensitive: false).firstMatch(lower);
    if (hdmiMatch != null) {
      final token = hdmiMatch.group(1)!;
      final num = parseChineseOrArabicNumber(token) ?? 1;
      final inputId = 'HDMI_$num';
      final label = profile?.displayNameForInput(inputId) ?? 'HDMI $num';
      return SwitchInputCommand(inputId, label);
    }
    if (_containsAny(compact, ['直播電視', '天線電視', '看直播'])) {
      return const SwitchInputCommand('LIVE_TV', '直播電視');
    }

    // 8. Channel step (check BEFORE numeric tune-channel so "下一台"/"上一台" don't match "一台" as channel 1)
    if (_containsAny(compact, ['下一台', '換台', '頻道加', '轉下一台', 'channelup'])) {
      return const ChannelStepCommand(1);
    }
    if (_containsAny(compact, ['上一台', '頻道減', '轉上一台', 'channeldown'])) {
      return const ChannelStepCommand(-1);
    }

    // 9. Tune to specific channel number ("轉到 55 台", "切到五十五台", "第 28 台", "看 50 台")
    final chMatch = RegExp(
      r'(?:轉到|切到|換到|跳到|看|第)?\s*([0-9]+|[零〇一二兩三四五六七八九十百]+)\s*(?:台|頻道|臺)',
    ).firstMatch(trimmed);
    if (chMatch != null) {
      final parsed = parseChineseOrArabicNumber(chMatch.group(1)!);
      if (parsed != null && parsed > 0 && parsed <= 999) {
        return TuneChannelCommand(parsed.toString());
      }
    }
    // Plain number like "55" or "208"
    if (RegExp(r'^\d{1,3}$').hasMatch(trimmed)) {
      return TuneChannelCommand(trimmed);
    }

    // 10. Launch TV apps (installed apps first, then common aliases)
    for (final app in installedApps) {
      final titleCompact = app.title.toLowerCase().replaceAll(' ', '');
      if (titleCompact.length >= 2 && compact.contains(titleCompact)) {
        return LaunchAppCommand(app.id, app.title);
      }
    }
    for (final entry in _appAliases.entries) {
      for (final alias in entry.value) {
        final aliasCompact = alias.toLowerCase().replaceAll(' ', '');
        if (compact.contains(aliasCompact)) {
          final matchedInstalled = installedApps.where(
            (a) => a.id.toLowerCase().contains(aliasCompact) ||
                a.title.toLowerCase().replaceAll(' ', '').contains(aliasCompact),
          );
          if (matchedInstalled.isNotEmpty) {
            final app = matchedInstalled.first;
            return LaunchAppCommand(app.id, app.title);
          }
          return LaunchAppCommand(entry.key, alias.toUpperCase() == 'YT' ? 'YouTube' : entry.value.first);
        }
      }
    }

    // 11. Navigation / playback buttons
    if (_containsAny(compact, ['回首頁', '首頁', '主畫面', 'home'])) {
      return const NavButtonCommand('HOME', '首頁');
    }
    if (_containsAny(compact, ['返回', '上一頁', 'back'])) {
      return const NavButtonCommand('BACK', '返回');
    }
    if (_containsAny(compact, ['確定', '確認', '點選', 'ok', 'enter'])) {
      return const NavButtonCommand('ENTER', '確定');
    }
    if (_containsAny(compact, ['暫停', 'pause'])) {
      return const NavButtonCommand('PAUSE', '暫停');
    }
    if (_containsAny(compact, ['播放', '繼續', 'play'])) {
      return const NavButtonCommand('PLAY', '播放');
    }
    if (_containsAny(compact, ['選單', '設定', 'menu'])) {
      return const NavButtonCommand('MENU', '選單');
    }
    if (_containsAny(compact, ['退出', '離開', 'exit'])) {
      return const NavButtonCommand('EXIT', '退出');
    }

    return UnrecognizedCommand(trimmed);
  }

  static bool _containsAny(String source, List<String> keywords) {
    for (final kw in keywords) {
      if (source.contains(kw)) return true;
    }
    return false;
  }

  /// Parses Arabic digits ("55") or Chinese numerals ("五十五", "八十二", "一百零五", "二十", "十").
  static int? parseChineseOrArabicNumber(String input) {
    final s = input.trim();
    if (s.isEmpty) return null;
    final arabic = int.tryParse(s);
    if (arabic != null) return arabic;

    var total = 0;
    var current = 0;
    var sawAny = false;

    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (_zhDigits.containsKey(ch)) {
        sawAny = true;
        current = _zhDigits[ch]!;
      } else if (ch == '百') {
        sawAny = true;
        total += (current == 0 ? 1 : current) * 100;
        current = 0;
      } else if (ch == '十') {
        sawAny = true;
        total += (current == 0 ? 1 : current) * 10;
        current = 0;
      } else {
        return null;
      }
    }
    if (!sawAny) return null;
    return total + current;
  }
}
