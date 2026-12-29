import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/models/tv_models.dart';
import 'package:lg_remote_pro/protocol/lg_webos_client.dart';
import 'package:lg_remote_pro/state/remote_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DHCP recovery finds moved TV via silent clientKey probe without prompting wrong TV', () async {
    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    var wrongTvRegisterCount = 0;
    var movedTvRegisterCount = 0;

    final wrongServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final movedServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

    wrongServer.listen((HttpRequest req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      ws.listen((data) {
        if (data is! String) return;
        final json = jsonDecode(data) as Map<String, dynamic>;
        final id = (json['id'] ?? '').toString();
        final type = (json['type'] ?? '').toString();
        if (type == 'register') {
          wrongTvRegisterCount++;
          ws.add(jsonEncode({
            'type': 'error',
            'id': id,
            'error': '401 invalid key',
            'payload': {},
          }));
        }
      });
    });

    movedServer.listen((HttpRequest req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      ws.listen((data) {
        if (data is! String) return;
        final json = jsonDecode(data) as Map<String, dynamic>;
        final id = (json['id'] ?? '').toString();
        final type = (json['type'] ?? '').toString();
        final payload = (json['payload'] as Map?)?.cast<String, dynamic>() ?? {};
        if (type == 'register') {
          movedTvRegisterCount++;
          if (payload['client-key'] == 'my-saved-key') {
            ws.add(jsonEncode({
              'type': 'registered',
              'id': id,
              'payload': {'client-key': 'my-saved-key'},
            }));
          } else {
            ws.add(jsonEncode({
              'type': 'error',
              'id': id,
              'error': '401 invalid key',
              'payload': {},
            }));
          }
          return;
        }
        ws.add(jsonEncode({
          'type': 'response',
          'id': id,
          'payload': {'returnValue': true},
        }));
      });
    });

    try {
      // Seed saved TV pointing at unreachable old TEST-NET IP
      SharedPreferences.setMockInitialValues({
        'tv_profiles_v1': jsonEncode([
          const TvProfile(
            id: 'tv_living',
            name: '一樓客廳',
            ip: '192.0.2.99',
            clientKey: 'my-saved-key',
          ).toJson(),
        ]),
        'active_tv_id_v1': 'tv_living',
      });

      final endpointMap = {
        '192.168.1.201': 'ws://127.0.0.1:${wrongServer.port}/main',
        '192.168.1.202': 'ws://127.0.0.1:${movedServer.port}/main',
      };

      final client = LgWebOsClient(
        endpointsProvider: (ip, _) {
          final mapped = endpointMap[ip];
          if (mapped != null) {
            return [EndpointSpec(url: mapped, isSecure: false, label: 'Mock-$ip')];
          }
          // Unreachable old IP fails fast
          return [EndpointSpec(url: 'ws://127.0.0.1:1/unreachable', isSecure: false, label: 'Dead')];
        },
      );

      final controller = RemoteController(
        client: client,
        discoverTvs: () async => const [
          DiscoveredTv(
            ip: '192.168.1.201',
            name: '二樓電視',
            discoveryMethod: 'SSDP',
            udn: 'uuid:wrong-tv',
          ),
          DiscoveredTv(
            ip: '192.168.1.202',
            name: '一樓客廳電視',
            discoveryMethod: 'SSDP',
            udn: 'uuid:moved-tv',
          ),
        ],
        discoverSsdpOnly: () async => const [],
      );

      await controller.init();
      // Give async init connect/recovery enough time to complete
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!controller.isConnected) {
        final ok = await controller.connectActiveTv();
        expect(ok, true);
      }

      expect(controller.isConnected, true);
      expect(controller.activeTv!.ip, '192.168.1.202');
      expect(controller.activeTv!.udn, 'uuid:moved-tv');
      expect(controller.activeTv!.clientKey, 'my-saved-key');
      // Wrong TV received only 1 keyed register frame and 0 keyless prompt retries
      expect(wrongTvRegisterCount, 1);
      expect(movedTvRegisterCount, greaterThanOrEqualTo(1));

      controller.dispose();
    } finally {
      await wrongServer.close(force: true);
      await movedServer.close(force: true);
      HttpOverrides.global = prevOverrides;
    }
  });
}
