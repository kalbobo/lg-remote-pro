import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/models/tv_models.dart';
import 'package:lg_remote_pro/protocol/voice_command_parser.dart';

void main() {
  const sampleProfile = TvProfile(
    id: 'p1',
    name: '一樓客廳',
    ip: '192.168.1.10',
    customInputNames: {
      'HDMI_1': '音圓卡拉OK',
      'HDMI_2': '第四台',
      'HDMI_3': 'PS5 遊戲機',
    },
  );

  const sampleApps = [
    TvAppInfo(id: 'youtube.leanback.v4', title: 'YouTube'),
    TvAppInfo(id: 'netflix', title: 'Netflix'),
  ];

  group('VoiceCommandParser', () {
    test('parses custom input labels and karaoke aliases', () {
      final c1 = VoiceCommandParser.parse('幫我切到音圓卡拉OK', profile: sampleProfile);
      expect(c1, isA<SwitchInputCommand>());
      expect((c1 as SwitchInputCommand).inputId, 'HDMI_1');

      final c2 = VoiceCommandParser.parse('我想唱歌', profile: sampleProfile);
      expect(c2, isA<SwitchInputCommand>());
      expect((c2 as SwitchInputCommand).inputId, 'HDMI_1');

      final c3 = VoiceCommandParser.parse('看第四台', profile: sampleProfile);
      expect(c3, isA<SwitchInputCommand>());
      expect((c3 as SwitchInputCommand).inputId, 'HDMI_2');
    });

    test('parses generic HDMI Arabic and Chinese numbers', () {
      final h1 = VoiceCommandParser.parse('切換到 HDMI 2');
      expect(h1, isA<SwitchInputCommand>());
      expect((h1 as SwitchInputCommand).inputId, 'HDMI_2');

      final h2 = VoiceCommandParser.parse('hdmi三');
      expect(h2, isA<SwitchInputCommand>());
      expect((h2 as SwitchInputCommand).inputId, 'HDMI_3');
    });

    test('parses channel numbers in Arabic and Chinese numerals', () {
      final ch1 = VoiceCommandParser.parse('轉到 55 台');
      expect(ch1, isA<TuneChannelCommand>());
      expect((ch1 as TuneChannelCommand).channelNumber, '55');

      final ch2 = VoiceCommandParser.parse('切到八十二台');
      expect(ch2, isA<TuneChannelCommand>());
      expect((ch2 as TuneChannelCommand).channelNumber, '82');

      final ch3 = VoiceCommandParser.parse('轉到一百零五台');
      expect(ch3, isA<TuneChannelCommand>());
      expect((ch3 as TuneChannelCommand).channelNumber, '105');

      expect(VoiceCommandParser.parse('下一台'), isA<ChannelStepCommand>());
      expect((VoiceCommandParser.parse('上一台') as ChannelStepCommand).delta, -1);
    });

    test('parses volume, mute, unmute, and power', () {
      expect((VoiceCommandParser.parse('大聲一點') as VolumeStepCommand).steps, 3);
      expect((VoiceCommandParser.parse('小聲一點') as VolumeStepCommand).steps, -3);
      expect((VoiceCommandParser.parse('音量調到 22') as SetVolumeCommand).level, 22);
      expect((VoiceCommandParser.parse('取消靜音') as SetMuteCommand).muted, false);
      expect((VoiceCommandParser.parse('靜音') as SetMuteCommand).muted, true);
      expect((VoiceCommandParser.parse('關電視') as PowerCommand).turnOn, false);
      expect((VoiceCommandParser.parse('開電視') as PowerCommand).turnOn, true);
    });

    test('parses app launches, nav keys, and search text insertion', () {
      final yt = VoiceCommandParser.parse('打開 YouTube', installedApps: sampleApps);
      expect(yt, isA<LaunchAppCommand>());
      expect((yt as LaunchAppCommand).appId, 'youtube.leanback.v4');

      final home = VoiceCommandParser.parse('回首頁');
      expect(home, isA<NavButtonCommand>());
      expect((home as NavButtonCommand).buttonName, 'HOME');

      final search = VoiceCommandParser.parse('搜尋 費玉清');
      expect(search, isA<InsertTextCommand>());
      expect((search as InsertTextCommand).text, '費玉清');
      expect(search.submit, true);

      final ytSearch1 = VoiceCommandParser.parse('YouTube 搜尋 費玉清');
      expect(ytSearch1, isA<YouTubeSearchCommand>());
      expect((ytSearch1 as YouTubeSearchCommand).query, '費玉清');

      final ytSearch2 = VoiceCommandParser.parse('在 YT 找 新聞直播');
      expect(ytSearch2, isA<YouTubeSearchCommand>());
      expect((ytSearch2 as YouTubeSearchCommand).query, '新聞直播');

      final raw = VoiceCommandParser.parse('今天天氣怎麼樣');
      expect(raw, isA<UnrecognizedCommand>());
    });
  });
}
