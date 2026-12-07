import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serpost_mobile/main.dart';
import 'package:serpost_mobile/models.dart';
import 'package:serpost_mobile/services/serpost_api.dart';

void main() {
  group('BusinessRules', () {
    test('calculates base, weight and tax for personal service', () {
      const rules = BusinessRules();

      final quote = rules.calculate(weight: 2.5, service: 'Personal');

      expect(quote.subtotal, 18.75);
      expect(quote.tax, closeTo(3.375, 0.0001));
      expect(quote.total, closeTo(22.125, 0.0001));
    });

    test('maps backend client fields to the mobile model and request', () {
      final client = PostalClient.fromApiJson({
        'id_cliente': 'd864df5f-3e54-45a2-a66c-a411b2248f11',
        'tipo_documento': 'DNI',
        'numero_documento': '12345678',
        'nombres': 'Ana Pérez',
        'direccion': 'Av. Lima 123',
        'telefono': null,
        'correo': null,
        'rol': 'remitente',
      });

      expect(client.id, 'd864df5f-3e54-45a2-a66c-a411b2248f11');
      expect(client.role, 'Remitente');
      expect(client.phone, isEmpty);
      expect(client.toApiRequest(), {
        'tipo_documento': 'DNI',
        'numero_documento': '12345678',
        'nombres': 'Ana Pérez',
        'direccion': 'Av. Lima 123',
        'telefono': null,
        'correo': null,
        'rol': 'remitente',
      });
    });

    test('rejects invalid weights and restricted content', () {
      const rules = BusinessRules();

      expect(
        () => rules.calculate(weight: 0, service: 'Personal'),
        throwsArgumentError,
      );
      expect(rules.contentWarning('Material inflamable'), isNotNull);
      expect(rules.contentWarning('Documentos y libros'), isNull);
    });
  });

  test('payment, guide and tracking follow the postal flow', () {
    final store = SerpostStore();
    final shipment = store.shipments.firstWhere((item) => !item.isPaid);

    store.registerPayment(shipment.id, 'Efectivo');
    expect(
      store.shipments.firstWhere((item) => item.id == shipment.id).isPaid,
      isTrue,
    );

    store.issueGuide(shipment.id);
    var updated = store.shipments.firstWhere((item) => item.id == shipment.id);
    expect(updated.guideCode, startsWith('SP'));
    expect(updated.trackingStatus, 'Recibido');

    store.advanceTracking(shipment.id);
    updated = store.shipments.firstWhere((item) => item.id == shipment.id);
    expect(updated.trackingStatus, 'En tránsito');
    store.dispose();
  });

  testWidgets('renders dashboard and opens clients module', (tester) async {
    final api = SerpostApi(
      baseUrl: 'http://localhost:8081',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        if (request.url.path == '/envios') {
          return http.Response(
            jsonEncode([
              {
                'id_envio': 'envio-1',
                'contenido': 'Documentos',
                'origen': 'Lima',
                'destino': 'Cusco',
                'estado': 'REGISTRADO',
                'tarifa_total': 15.0,
                'moneda': 'PEN',
              },
              {
                'id_envio': 'envio-2',
                'contenido': 'Ropa',
                'origen': 'Lima',
                'destino': 'Arequipa',
                'estado': 'REGISTRADO',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        expect(request.url.path, '/clientes');
        return http.Response(
          jsonEncode([
            {
              'id_cliente': 'd864df5f-3e54-45a2-a66c-a411b2248f11',
              'tipo_documento': 'DNI',
              'numero_documento': '12345678',
              'nombres': 'Ana Pérez',
              'direccion': 'Av. Lima 123',
              'telefono': '912345678',
              'correo': 'ana@example.com',
              'rol': 'remitente',
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    await tester.pumpWidget(SerpostApp(serpostApi: api));
    await tester.pumpAndSettle();

    expect(find.text('Hola, equipo Serpost'), findsOneWidget);
    expect(find.textContaining('Modo demo local'), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('dashboard-clients-count')))
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('dashboard-shipments-count')))
          .data,
      '2',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('dashboard-tariffed-count')))
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('dashboard-pending-tariff-count')))
          .data,
      '1',
    );
    await tester.tap(find.byIcon(Icons.people_alt_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Administra remitentes y destinatarios.'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.account_tree_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Tarifa y boleta'), findsWidgets);

    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arquitectura'));
    await tester.pumpAndSettle();
    expect(
      find.text('Vista general del sistema de gestión logística.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
