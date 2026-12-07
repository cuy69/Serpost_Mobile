import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serpost_mobile/main.dart';
import 'package:serpost_mobile/mobile_workflows.dart';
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

  testWidgets('shipment form selects clients and submits their UUIDs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    Map<String, dynamic>? submitted;
    final api = SerpostApi(
      baseUrl: 'http://localhost:8081',
      client: MockClient((request) async {
        if (request.url.path == '/envios' && request.method == 'GET') {
          return http.Response('[]', 200);
        }
        if (request.url.path == '/clientes') {
          return http.Response(
            jsonEncode([
              {
                'id_cliente': 'sender-uuid-1',
                'tipo_documento': 'DNI',
                'numero_documento': '12345678',
                'nombres': 'Ana Remitente',
                'direccion': 'Av. Lima 123',
                'rol': 'remitente',
              },
              {
                'id_cliente': 'sender-uuid-2',
                'tipo_documento': 'DNI',
                'numero_documento': '87654321',
                'nombres': 'Rosa Remitente',
                'direccion': 'Av. Cusco 456',
                'rol': 'remitente',
              },
              {
                'id_cliente': 'recipient-uuid',
                'tipo_documento': 'DNI',
                'numero_documento': '11223344',
                'nombres': 'Luis Destinatario',
                'direccion': 'Jr. Sol 7',
                'rol': 'destinatario',
              },
              ...List.generate(
                14,
                (index) => {
                  'id_cliente': 'extra-sender-$index',
                  'tipo_documento': 'DNI',
                  'numero_documento': '2000000$index',
                  'nombres': 'Remitente adicional $index',
                  'direccion': 'Av. Adicional $index',
                  'rol': 'remitente',
                },
              ),
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/envios' && request.method == 'POST') {
          submitted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response('{"id_envio":"shipment-1"}', 201);
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: BackendShipmentsPage(api: api)));
    await tester.pumpAndSettle();

    expect(find.textContaining('Ana Remitente'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shipment-sender-picker')).last);
    await tester.pumpAndSettle();
    expect(find.byType(Scrollbar), findsOneWidget);
    await tester.tap(find.byKey(const Key('client-picker-sender-uuid-2')));
    await tester.pumpAndSettle();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('shipment-origin-address-picker')).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('client-picker-sender-uuid-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shipment-destino-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ingresar nueva dirección').last);
    await tester.pumpAndSettle();

    for (final entry in <(String, String)>[
      ('shipment-weight', '1.5'),
      ('shipment-content', 'Documentos'),
      ('shipment-destination', 'Cusco'),
    ]) {
      final field = find.byKey(Key(entry.$1));
      await tester.ensureVisible(field);
      await tester.enterText(field, entry.$2);
    }

    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('shipment-weight')))
          .controller!
          .text,
      '1.5',
    );
    final submitButton = find.byKey(const Key('shipment-submit'));
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.textContaining('Campo obligatorio.'), findsNothing);
    expect(find.textContaining('Selecciona un remitente'), findsNothing);
    expect(submitted, {
      'id_remitente': 'sender-uuid-2',
      'id_destinatario': 'recipient-uuid',
      'peso_kg': 1.5,
      'contenido': 'Documentos',
      'linea_negocio': 'Personal',
      'origen': 'Av. Lima 123',
      'destino': 'Cusco',
    });
    await tester.pumpWidget(const SizedBox.shrink());
    api.close();
  });

  testWidgets(
    'tariff calculator selects options and applies the returned quote',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      var calculationRequest = <String, dynamic>{};
      var applicationRequest = <String, dynamic>{};
      var shipmentLoads = 0;
      final api = SerpostApi(
        baseUrl: 'http://localhost:8081',
        client: MockClient((request) async {
          if (request.method == 'GET' && request.url.path == '/envios') {
            shipmentLoads++;
            return http.Response(
              jsonEncode([
                {
                  'id_envio': 'shipment-1',
                  'origen': 'Av. Lima',
                  'destino': 'Cusco',
                  'peso_kg': 1.5,
                  'linea_negocio': 'Personal',
                  'estado': 'REGISTRADO',
                },
                {
                  'id_envio': 'shipment-2',
                  'origen': 'Av. Pardo',
                  'destino': 'Arequipa',
                  'peso_kg': 2.0,
                  'linea_negocio': 'Empresarial',
                  'estado': 'REGISTRADO',
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/tarifas/calculos') {
            calculationRequest =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'tarifa_base': 18.0,
                'recargos': 9.0,
                'igv': 4.86,
                'tarifa_total': 31.86,
                'moneda': 'PEN',
                'fecha_cotizacion': '2026-12-07T17:13:39Z',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'PUT' &&
              request.url.path == '/envios/shipment-1/tarifa') {
            applicationRequest =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 200);
          }
          throw StateError(
            'Unexpected request: ${request.method} ${request.url}',
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(home: BackendOperationsPage(api: api)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tarifa y boleta').first);
      await tester.pumpAndSettle();

      expect(find.text('Aplicar tarifa al envío'), findsNothing);
      expect(find.text('Estándar'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tariff-origin-picker')).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Av. Pardo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tariff-destination-picker')).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arequipa'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tariff-service-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exprés').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('calculate-tariff')));
      await tester.pumpAndSettle();

      expect(calculationRequest, {
        'linea_negocio': 'Personal',
        'peso_kg': 1.5,
        'origen': 'Av. Pardo',
        'destino': 'Arequipa',
        'tipo_servicio': 'Exprés',
      });
      expect(applicationRequest, {
        'servicio': 'Exprés',
        'tarifa_base': 18.0,
        'recargos': 9.0,
        'igv': 4.86,
        'tarifa_total': 31.86,
        'moneda': 'PEN',
        'fecha_cotizacion': '2026-12-07T17:13:39Z',
      });
      expect(shipmentLoads, 2);
      expect(
        find.text('Tarifa calculada, aplicada y guardada en el envío.'),
        findsOneWidget,
      );
      expect(find.text('Tarifa total: PEN 31.86'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      api.close();
    },
  );
}
