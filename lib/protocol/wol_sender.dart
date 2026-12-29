import 'dart:io';
import 'dart:typed_data';

class WolSender {
  /// Parses a MAC address like "AA:BB:CC:DD:EE:FF" or "aa-bb-cc-dd-ee-ff" into 6 bytes.
  static Uint8List? parseMacBytes(String mac) {
    final cleaned = mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.length != 12) return null;
    final bytes = Uint8List(6);
    for (var i = 0; i < 6; i++) {
      final part = cleaned.substring(i * 2, i * 2 + 2);
      final val = int.tryParse(part, radix: 16);
      if (val == null) return null;
      bytes[i] = val;
    }
    return bytes;
  }

  /// Normalizes a MAC address string into uppercase colon-separated form.
  static String? normalizeMac(String mac) {
    final bytes = parseMacBytes(mac);
    if (bytes == null) return null;
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(':');
  }

  /// Builds a standard 102-byte Wake-on-LAN magic packet (6x 0xFF + 16x MAC).
  static Uint8List buildMagicPacket(String mac) {
    final macBytes = parseMacBytes(mac);
    if (macBytes == null) {
      throw FormatException('Invalid MAC address: $mac');
    }
    final packet = Uint8List(6 + 16 * 6);
    for (var i = 0; i < 6; i++) {
      packet[i] = 0xFF;
    }
    for (var repeat = 0; repeat < 16; repeat++) {
      final offset = 6 + repeat * 6;
      packet.setRange(offset, offset + 6, macBytes);
    }
    return packet;
  }

  /// Sends UDP Wake-on-LAN magic packets in 3 short bursts to broadcast and target IP.
  static Future<bool> sendWakeOnLan(
    List<String> macAddresses, {
    String? targetIp,
  }) async {
    final validMacs = macAddresses
        .map(normalizeMac)
        .whereType<String>()
        .toSet()
        .toList();
    if (validMacs.isEmpty) return false;

    final targets = <InternetAddress>{InternetAddress('255.255.255.255')};
    if (targetIp != null && targetIp.trim().isNotEmpty) {
      final clean = targetIp.trim();
      final parts = clean.split('.');
      if (parts.length == 4) {
        final subnetBroadcast = InternetAddress.tryParse('${parts[0]}.${parts[1]}.${parts[2]}.255');
        if (subnetBroadcast != null) targets.add(subnetBroadcast);
      }
      final direct = InternetAddress.tryParse(clean);
      if (direct != null) targets.add(direct);
    }

    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      var sentAny = false;
      for (var burst = 0; burst < 3; burst++) {
        for (final mac in validMacs) {
          final packet = buildMagicPacket(mac);
          for (final addr in targets) {
            try {
              socket.send(packet, addr, 9);
              sentAny = true;
            } catch (_) {
              // Continue sending to remaining targets
            }
          }
        }
        if (burst < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
      }
      return sentAny;
    } catch (_) {
      return false;
    } finally {
      socket?.close();
    }
  }
}
