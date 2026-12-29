import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../models/tv_models.dart';

class SsdpPacket {
  const SsdpPacket({
    this.location,
    this.server,
    this.usn,
    this.st,
  });

  final String? location;
  final String? server;
  final String? usn;
  final String? st;
}

class UpnpDeviceInfo {
  const UpnpDeviceInfo({
    this.friendlyName,
    this.modelName,
    this.manufacturer,
    this.udn,
  });

  final String? friendlyName;
  final String? modelName;
  final String? manufacturer;
  final String? udn;
}

class SsdpParser {
  static final RegExp _friendlyNameRe =
      RegExp(r'<friendlyName[^>]*>(.*?)</friendlyName>', caseSensitive: false, dotAll: true);
  static final RegExp _modelNameRe =
      RegExp(r'<modelName[^>]*>(.*?)</modelName>', caseSensitive: false, dotAll: true);
  static final RegExp _manufacturerRe =
      RegExp(r'<manufacturer[^>]*>(.*?)</manufacturer>', caseSensitive: false, dotAll: true);
  static final RegExp _udnRe =
      RegExp(r'<UDN[^>]*>(.*?)</UDN>', caseSensitive: false, dotAll: true);

  static SsdpPacket parseSsdpPacket(String raw) {
    final headers = <String, String>{};
    final lines = raw.split(RegExp(r'\r?\n'));
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      final colon = line.indexOf(':');
      if (colon > 0) {
        final key = line.substring(0, colon).trim().toLowerCase();
        final value = line.substring(colon + 1).trim();
        headers[key] = value;
      }
    }
    return SsdpPacket(
      location: headers['location'],
      server: headers['server'],
      usn: headers['usn'],
      st: headers['st'],
    );
  }

  static String? extractUdnFromUsn(String? usn) {
    if (usn == null) return null;
    final trimmed = usn.trim();
    if (trimmed.isEmpty) return null;
    final sep = trimmed.indexOf('::');
    final head = (sep >= 0 ? trimmed.substring(0, sep) : trimmed).trim().toLowerCase();
    return head.startsWith('uuid:') && head.length > 5 ? head : null;
  }

  static bool isLikelyLgSsdp(SsdpPacket pkt) {
    final combined = [pkt.st, pkt.usn, pkt.server, pkt.location]
        .whereType<String>()
        .join(' ')
        .toLowerCase();
    return combined.contains('webos') ||
        combined.contains('lge') ||
        combined.contains('lg electronics') ||
        combined.contains('netcast');
  }

  static UpnpDeviceInfo parseUpnpXml(String xml) {
    String? extract(RegExp re) {
      final match = re.firstMatch(xml);
      final val = match?.group(1)?.trim();
      return (val != null && val.isNotEmpty) ? val : null;
    }

    return UpnpDeviceInfo(
      friendlyName: extract(_friendlyNameRe),
      modelName: extract(_modelNameRe),
      manufacturer: extract(_manufacturerRe),
      udn: extract(_udnRe)?.toLowerCase(),
    );
  }
}

class TvDiscovery {
  static const MethodChannel _multicastChannel =
      MethodChannel('com.lgtv.remote.pro/multicast');

  static const String _ssdpHost = '239.255.255.250';
  static const int _ssdpPort = 1900;

  static Future<List<DiscoveredTv>> discoverViaSsdpOnly() async {
    try {
      await _multicastChannel.invokeMethod('acquire');
    } catch (_) {
      // Safe fallback on iOS / desktop / tests
    }
    try {
      return await _discoverViaSsdp();
    } finally {
      try {
        await _multicastChannel.invokeMethod('release');
      } catch (_) {}
    }
  }

  static Future<List<DiscoveredTv>> discoverTvs() async {
    try {
      await _multicastChannel.invokeMethod('acquire');
    } catch (_) {
      // Safe fallback on iOS / desktop / tests
    }

    try {
      final results = await Future.wait([
        _discoverViaSsdp(),
        _discoverViaSubnetProbe(),
      ]);

      final ssdpList = results[0];
      final tcpList = results[1];
      final merged = <String, DiscoveredTv>{};
      for (final tv in ssdpList) {
        merged[tv.ip] = tv;
      }
      for (final tv in tcpList) {
        merged.putIfAbsent(tv.ip, () => tv);
      }
      return merged.values.toList();
    } finally {
      try {
        await _multicastChannel.invokeMethod('release');
      } catch (_) {
        // Ignore release errors
      }
    }
  }

  static Future<List<DiscoveredTv>> _discoverViaSsdp() async {
    final found = <String, DiscoveredTv>{};
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      final group = InternetAddress(_ssdpHost);
      const targets = [
        'urn:lge-com:service:webos-second-screen:1',
        'upnp:rootdevice',
      ];
      for (final st in targets) {
        final msg = 'M-SEARCH * HTTP/1.1\r\n'
            'HOST: $_ssdpHost:$_ssdpPort\r\n'
            'MAN: "ssdp:discover"\r\n'
            'MX: 2\r\n'
            'ST: $st\r\n\r\n';
        try {
          socket.send(utf8.encode(msg), group, _ssdpPort);
        } catch (_) {}
      }

      final pendingXml = <Future<void>>[];
      final sub = socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = socket?.receive();
        if (dg == null) return;
        final ip = dg.address.address;
        final raw = utf8.decode(dg.data, allowMalformed: true);
        final pkt = SsdpParser.parseSsdpPacket(raw);
        if (!SsdpParser.isLikelyLgSsdp(pkt) && found.containsKey(ip)) return;

        pendingXml.add(() async {
          UpnpDeviceInfo? info;
          if (pkt.location != null && pkt.location!.startsWith('http')) {
            info = await _fetchUpnpInfo(pkt.location!);
          }
          final isLg = SsdpParser.isLikelyLgSsdp(pkt) ||
              (info?.manufacturer?.toLowerCase().contains('lg') ?? false) ||
              (info?.friendlyName?.toLowerCase().contains('lg') ?? false) ||
              (info?.friendlyName?.toLowerCase().contains('webos') ?? false);
          if (isLg) {
            final infoUdn = info?.udn?.trim();
            final udn = (infoUdn != null && infoUdn.isNotEmpty)
                ? infoUdn.toLowerCase()
                : (SsdpParser.extractUdnFromUsn(pkt.usn) ?? '');
            found[ip] = DiscoveredTv(
              ip: ip,
              name: info?.friendlyName ?? 'LG webOS 電視',
              model: info?.modelName ?? '',
              discoveryMethod: 'SSDP',
              udn: udn,
            );
          }
        }());
      });

      await Future<void>.delayed(const Duration(milliseconds: 2500));
      await sub.cancel();
      await Future.wait(pendingXml).timeout(
        const Duration(seconds: 1),
        onTimeout: () => <void>[],
      );
    } catch (_) {
      // Return partial results
    } finally {
      socket?.close();
    }
    return found.values.toList();
  }

  static Future<UpnpDeviceInfo?> _fetchUpnpInfo(String urlStr) async {
    HttpClient? client;
    try {
      final uri = Uri.parse(urlStr);
      client = HttpClient()..connectionTimeout = const Duration(milliseconds: 900);
      final req = await client.getUrl(uri).timeout(const Duration(milliseconds: 900));
      final res = await req.close().timeout(const Duration(milliseconds: 900));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = await res.transform(utf8.decoder).join();
        return SsdpParser.parseUpnpXml(body);
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  static Future<List<DiscoveredTv>> _discoverViaSubnetProbe() async {
    final localIp = await _findLocalIpv4();
    if (localIp == null) return const [];
    final lastDot = localIp.lastIndexOf('.');
    if (lastDot <= 0) return const [];
    final prefix = localIp.substring(0, lastDot + 1);

    final found = <DiscoveredTv>[];
    final hosts = [for (var i = 1; i <= 254; i++) '$prefix$i']
      ..remove(localIp);

    const chunkSize = 48;
    for (var start = 0; start < hosts.length; start += chunkSize) {
      final chunk = hosts.sublist(
        start,
        (start + chunkSize).clamp(0, hosts.length),
      );
      final hits = await Future.wait(
        chunk.map((ip) async {
          final open3001 = await _isPortOpen(ip, 3001);
          if (open3001) return ip;
          final open3000 = await _isPortOpen(ip, 3000);
          return open3000 ? ip : null;
        }),
      );
      for (final ip in hits) {
        if (ip != null) {
          found.add(
            DiscoveredTv(
              ip: ip,
              name: '疑似 LG 電視 ($ip)',
              discoveryMethod: '區網掃描',
            ),
          );
        }
      }
    }
    return found;
  }

  static Future<bool> _isPortOpen(String ip, int port) async {
    try {
      final socket = await Socket.connect(
        ip,
        port,
        timeout: const Duration(milliseconds: 350),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _findLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('192.168.') ||
              ip.startsWith('10.') ||
              RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip)) {
            return ip;
          }
        }
      }
    } catch (_) {}
    return null;
  }
}
