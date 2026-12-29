import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/protocol/wol_sender.dart';

void main() {
  group('WolSender', () {
    test('parseMacBytes handles colon, hyphen, and lowercase formats', () {
      expect(WolSender.normalizeMac('aa-bb-cc-dd-ee-ff'), 'AA:BB:CC:DD:EE:FF');
      expect(WolSender.parseMacBytes('20:3d:bd:de:49:12'), [0x20, 0x3D, 0xBD, 0xDE, 0x49, 0x12]);
      expect(WolSender.parseMacBytes('invalid'), isNull);
    });

    test('buildMagicPacket generates exact 102-byte WoL payload', () {
      final packet = WolSender.buildMagicPacket('11:22:33:44:55:66');
      expect(packet.length, 102);
      for (var i = 0; i < 6; i++) {
        expect(packet[i], 0xFF);
      }
      for (var r = 0; r < 16; r++) {
        final offset = 6 + r * 6;
        expect(packet.sublist(offset, offset + 6), [0x11, 0x22, 0x33, 0x44, 0x55, 0x66]);
      }
    });

    test('buildMagicPacket throws on invalid MAC', () {
      expect(() => WolSender.buildMagicPacket('12:34'), throwsFormatException);
    });
  });
}
