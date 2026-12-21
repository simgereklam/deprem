import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:deprem_uyari_sistemi/models/earthquake.dart';
import 'package:deprem_uyari_sistemi/models/turkish_cities.dart';
import 'package:deprem_uyari_sistemi/services/earthquake_service.dart';

void main() {
  group('Earthquake model parsing', () {
    test('Kandilli v2 yanıtını ve Türkçe UTF-8 karakterleri doğru ayrıştırır', () {
      final jsonMap = {
        'earthquake_id': 'ZbTLyT8yfUFlS',
        'provider': 'kandilli',
        'title': 'Sındırgı (Balıkesir) - Çayırköy',
        'mag': 4.6,
        'depth': 6.3,
        'geojson': {
          'type': 'Point',
          'coordinates': [28.1822, 39.2405],
        },
        'date_time': '2026-12-21 14:01:26',
        'created_at': 1797850886,
        'location_properties': {
          'epiCenter': {'name': 'Balıkesir'},
          'closestCities': [
            {'name': 'İzmir', 'distance': 102908},
            {'name': 'Kütahya', 'distance': 118669},
            {'name': 'Uşak', 'distance': 128222},
          ],
        },
      };

      final eq = Earthquake.tryFromJson(jsonMap);
      expect(eq, isNotNull);
      expect(eq!.id, 'ZbTLyT8yfUFlS');
      expect(eq.title, 'Sındırgı (Balıkesir) - Çayırköy');
      expect(eq.magnitude, 4.6);
      expect(eq.depthKm, 6.3);
      expect(eq.latitude, closeTo(39.2405, 0.0001));
      expect(eq.longitude, closeTo(28.1822, 0.0001));
      expect(eq.formattedTime, '14:01:26');
      expect(eq.epiCenterCity, 'Balıkesir');
      expect(eq.closestCities.length, 3);
      expect(eq.closestCities.first.name, 'İzmir');
      expect(eq.closestCities.first.distanceKm, closeTo(102.908, 0.01));
      expect(eq.severity, EarthquakeSeverity.high);
      expect(eq.severityLabel, 'YÜKSEK');
    });

    test('Eski _id ve date şemasını geriye dönük destekler', () {
      final legacy = {
        '_id': 'legacy-123',
        'title': 'EGE DENİZİ',
        'mag': '3.8',
        'depth': '11.2',
        'date': '2026.12.21 09:15:00',
        'geojson': {
          'coordinates': [26.8, 38.4],
        },
      };

      final eq = Earthquake.tryFromJson(legacy);
      expect(eq, isNotNull);
      expect(eq!.id, 'legacy-123');
      expect(eq.formattedTime, '09:15:00');
      expect(eq.magnitude, 3.8);
    });

    test('Haversine mesafe ve P/S dalgası sürelerini tutarlı hesaplar', () {
      final istanbul = TurkishCities.findByName('İstanbul');
      final ankara = TurkishCities.findByName('Ankara');
      final eq = Earthquake(
        id: 'dist-test',
        title: 'Ankara Merkez',
        magnitude: 5.0,
        depthKm: 10.0,
        latitude: ankara.latitude,
        longitude: ankara.longitude,
        dateTime: DateTime.utc(2026, 12, 21, 10, 0),
        provider: 'afad',
      );

      final dist = eq.distanceKmTo(istanbul.latitude, istanbul.longitude);
      // İstanbul - Ankara kuş uçuşu ~350 km
      expect(dist, inInclusiveRange(335, 365));
      expect(eq.estimatedPWaveSeconds(dist), lessThan(eq.estimatedSWaveSeconds(dist)));
    });
  });

  group('TurkishCities registry', () {
    test('81 ilin tamamı doğru Türkçe karakterlerle kayıtlıdır', () {
      expect(TurkishCities.all.length, 81);
      expect(TurkishCities.findByName('İstanbul').plateCode, 34);
      expect(TurkishCities.findByName('Şanlıurfa').plateCode, 63);
      expect(TurkishCities.findByName('Iğdır').plateCode, 76);
      expect(TurkishCities.findByName('Çanakkale').plateCode, 17);
      expect(TurkishCities.findByName('Düzce').plateCode, 81);
    });
  });

  group('EarthquakeService UTF-8 & failover', () {
    test('Birincil kaynak hata verdiğinde yedek kaynağa düşer ve UTF-8 korur', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path.contains('/kandilli/')) {
          return http.Response('Service Unavailable', 503);
        }
        final body = json.encode({
          'status': true,
          'result': [
            {
              'earthquake_id': 'afad-1',
              'provider': 'afad',
              'title': 'Göksun (Kahramanmaraş)',
              'mag': 4.2,
              'depth': 7.5,
              'geojson': {
                'coordinates': [36.49, 38.02],
              },
              'date_time': '2026-12-21 12:30:00',
            },
          ],
        });
        return http.Response.bytes(
          utf8.encode(body),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = EarthquakeService(client: mockClient);
      final result = await service.fetchLive(
        preferredProvider: EarthquakeProvider.kandilli,
      );

      expect(result.usedFallback, isTrue);
      expect(result.activeProvider, EarthquakeProvider.afad);
      expect(result.earthquakes.length, 1);
      expect(result.earthquakes.first.title, 'Göksun (Kahramanmaraş)');
    });
  });
}
