import 'package:flutter_test/flutter_test.dart';
import 'package:lg_remote_pro/protocol/tv_discovery.dart';

void main() {
  group('SsdpParser', () {
    test('detects LG webOS SSDP headers and parses UPnP XML', () {
      const raw = 'HTTP/1.1 200 OK\r\n'
          'LOCATION: http://192.168.1.50:1998/\r\n'
          'SERVER: WebOS/6.6.0 UPnP/1.0\r\n'
          'ST: urn:lge-com:service:webos-second-screen:1\r\n'
          'USN: uuid:abc::urn:lge-com:service:webos-second-screen:1\r\n\r\n';
      final pkt = SsdpParser.parseSsdpPacket(raw);
      expect(pkt.location, 'http://192.168.1.50:1998/');
      expect(SsdpParser.isLikelyLgSsdp(pkt), true);
      expect(
        SsdpParser.extractUdnFromUsn('uuid:abc-123::urn:lge-com:service:webos-second-screen:1'),
        'uuid:abc-123',
      );

      const xml = '<root><device>'
          '<friendlyName>[LG] webOS TV 55UP8100</friendlyName>'
          '<manufacturer>LG Electronics</manufacturer>'
          '<modelName>55UP8100PCB</modelName>'
          '<UDN>uuid:xyz-789</UDN>'
          '</device></root>';
      final info = SsdpParser.parseUpnpXml(xml);
      expect(info.friendlyName, '[LG] webOS TV 55UP8100');
      expect(info.modelName, '55UP8100PCB');
      expect(info.manufacturer, 'LG Electronics');
      expect(info.udn, 'uuid:xyz-789');
    });

    test('ignores unrelated UPnP devices', () {
      const raw = 'HTTP/1.1 200 OK\r\n'
          'LOCATION: http://192.168.1.1:5000/desc.xml\r\n'
          'SERVER: Linux/5.4 UPnP/1.0 MiniUPnPd\r\n'
          'ST: urn:schemas-upnp-org:device:InternetGatewayDevice:1\r\n\r\n';
      final pkt = SsdpParser.parseSsdpPacket(raw);
      expect(SsdpParser.isLikelyLgSsdp(pkt), false);
    });
  });
}
