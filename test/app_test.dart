import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serpost_mobile/main.dart';
import 'package:serpost_mobile/models.dart';

void main() {
  group('BusinessRules', () {
    test('calculates base, weight and tax for personal service', () {
      const rules = BusinessRules();

      final quote = rules.calculate(weight: 2.5, service: 'Personal');

      expect(quote.subtotal, 18.75);
      expect(quote.tax, closeTo(3.375, 0.0001));
      expect(quote.total, closeTo(22.125, 0.0001));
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
    await tester.pumpWidget(const SerpostApp());

    expect(find.text('Hola, equipo Serpost'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.people_alt_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Administra remitentes y destinatarios.'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);
  });
}
