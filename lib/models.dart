import 'package:flutter/foundation.dart';

class PostalClient {
  const PostalClient({
    required this.id,
    required this.documentType,
    required this.documentNumber,
    required this.name,
    required this.phone,
    required this.address,
    required this.email,
    required this.role,
  });

  final String id;
  final String documentType;
  final String documentNumber;
  final String name;
  final String phone;
  final String address;
  final String email;
  final String role;

  factory PostalClient.fromApiJson(Map<String, dynamic> json) {
    return PostalClient(
      id: _requiredApiString(json, 'id_cliente'),
      documentType: _requiredApiString(json, 'tipo_documento'),
      documentNumber: _requiredApiString(json, 'numero_documento'),
      name: _requiredApiString(json, 'nombres'),
      phone: _optionalApiString(json, 'telefono'),
      address: _requiredApiString(json, 'direccion'),
      email: _optionalApiString(json, 'correo'),
      role: switch (_requiredApiString(json, 'rol').toLowerCase()) {
        'remitente' => 'Remitente',
        'destinatario' => 'Destinatario',
        final value => throw FormatException(
          'Rol de cliente no reconocido: $value.',
        ),
      },
    );
  }

  Map<String, dynamic> toApiRequest() => apiRequest(
    documentType: documentType,
    documentNumber: documentNumber,
    name: name,
    phone: phone,
    address: address,
    email: email,
    role: role,
  );

  static Map<String, dynamic> apiRequest({
    required String documentType,
    required String documentNumber,
    required String name,
    required String phone,
    required String address,
    required String email,
    required String role,
  }) {
    final apiRole = switch (role.toLowerCase()) {
      'remitente' => 'remitente',
      'destinatario' => 'destinatario',
      _ => throw ArgumentError.value(role, 'role', 'Rol de cliente inválido.'),
    };

    return {
      'tipo_documento': documentType.toUpperCase(),
      'numero_documento': documentNumber.trim(),
      'nombres': name.trim(),
      'direccion': address.trim(),
      'telefono': phone.trim().isEmpty ? null : phone.trim(),
      'correo': email.trim().isEmpty ? null : email.trim(),
      'rol': apiRole,
    };
  }

  static String _requiredApiString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException(
        'La respuesta de clientes no contiene $key válido.',
      );
    }
    return value;
  }

  static String _optionalApiString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return '';
    if (value is! String) {
      throw FormatException('La respuesta de clientes contiene $key inválido.');
    }
    return value;
  }
}

class ShippingQuote {
  const ShippingQuote({
    required this.subtotal,
    required this.tax,
    required this.total,
  });

  final double subtotal;
  final double tax;
  final double total;
}

class BusinessRules {
  const BusinessRules({
    this.baseRate = 10,
    this.ratePerKg = 3.5,
    this.taxRate = 0.18,
    this.maxWeight = 10,
    this.prohibitedWords = const [
      'explosivo',
      'inflamable',
      'arma',
      'narcótico',
    ],
  });

  final double baseRate;
  final double ratePerKg;
  final double taxRate;
  final double maxWeight;
  final List<String> prohibitedWords;

  ShippingQuote calculate({required double weight, required String service}) {
    if (!weight.isFinite || weight <= 0) {
      throw ArgumentError.value(weight, 'weight', 'Debe ser mayor que cero.');
    }

    final multiplier = switch (service) {
      'Empresarial' => 1.25,
      'Expreso' => 1.5,
      _ => 1.0,
    };
    final subtotal = (baseRate + ratePerKg * weight) * multiplier;
    final tax = subtotal * taxRate;
    return ShippingQuote(subtotal: subtotal, tax: tax, total: subtotal + tax);
  }

  String? contentWarning(String content) {
    final normalized = content.toLowerCase();
    for (final word in prohibitedWords) {
      if (word.trim().isNotEmpty && normalized.contains(word.toLowerCase())) {
        return 'Contenido restringido: $word';
      }
    }
    return null;
  }
}

class PostalShipment {
  const PostalShipment({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.senderName,
    required this.recipientName,
    required this.origin,
    required this.destination,
    required this.content,
    required this.service,
    required this.weight,
    required this.quote,
    required this.createdAt,
    this.paymentMethod,
    this.guideCode,
    this.trackingStatus,
  });

  final String id;
  final String senderId;
  final String recipientId;
  final String senderName;
  final String recipientName;
  final String origin;
  final String destination;
  final String content;
  final String service;
  final double weight;
  final ShippingQuote quote;
  final DateTime createdAt;
  final String? paymentMethod;
  final String? guideCode;
  final String? trackingStatus;

  bool get isPaid => paymentMethod != null;

  PostalShipment copyWith({
    String? paymentMethod,
    String? guideCode,
    String? trackingStatus,
  }) {
    return PostalShipment(
      id: id,
      senderId: senderId,
      recipientId: recipientId,
      senderName: senderName,
      recipientName: recipientName,
      origin: origin,
      destination: destination,
      content: content,
      service: service,
      weight: weight,
      quote: quote,
      createdAt: createdAt,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      guideCode: guideCode ?? this.guideCode,
      trackingStatus: trackingStatus ?? this.trackingStatus,
    );
  }
}

class SerpostStore extends ChangeNotifier {
  SerpostStore() {
    _shipments.addAll([
      _seedShipment(
        id: 'ENV-0001',
        senderId: 'CLI-0001',
        recipientId: 'CLI-0004',
        origin: 'Av. Bolívar 5',
        destination: 'Av. Cáceres Mz. L9',
        content: 'Documentos y libros',
        service: 'Empresarial',
        weight: 1.5,
        paymentMethod: 'Efectivo',
        guideCode: 'SP975ED42C96F74152',
        trackingStatus: 'En tránsito',
      ),
      _seedShipment(
        id: 'ENV-0002',
        senderId: 'CLI-0002',
        recipientId: 'CLI-0003',
        origin: 'Av. Pardo 123',
        destination: 'Jr. Los Olivos 245',
        content: 'Ropa',
        service: 'Personal',
        weight: 2,
      ),
      _seedShipment(
        id: 'ENV-0003',
        senderId: 'CLI-0003',
        recipientId: 'CLI-0001',
        origin: 'Av. Brasil 123',
        destination: 'Av. San Luis 123',
        content: 'Accesorios',
        service: 'Expreso',
        weight: 0.8,
        paymentMethod: 'Tarjeta',
      ),
    ]);
  }

  BusinessRules _updatedRules = const BusinessRules();
  final List<PostalClient> _clients = [
    const PostalClient(
      id: 'CLI-0001',
      documentType: 'DNI',
      documentNumber: '46821357',
      name: 'Ana Pérez',
      phone: '912345678',
      address: 'Av. Pardo 123',
      email: 'ana.perez@example.com',
      role: 'Remitente',
    ),
    const PostalClient(
      id: 'CLI-0002',
      documentType: 'DNI',
      documentNumber: '76855123',
      name: 'Loren Castro',
      phone: '980234567',
      address: 'Av. San Luis 123',
      email: 'castro123@gmail.com',
      role: 'Remitente',
    ),
    const PostalClient(
      id: 'CLI-0003',
      documentType: 'DNI',
      documentNumber: '59731428',
      name: 'Luis García',
      phone: '923456781',
      address: 'Jr. Los Olivos 245',
      email: 'luis.garcia@example.com',
      role: 'Destinatario',
    ),
    const PostalClient(
      id: 'CLI-0004',
      documentType: 'DNI',
      documentNumber: '76855236',
      name: 'Luis Rojas',
      phone: '987123456',
      address: 'Av. Brasil 123',
      email: 'luis.rojas@example.com',
      role: 'Destinatario',
    ),
  ];
  final List<PostalShipment> _shipments = [];
  int _nextClientNumber = 5;
  int _nextShipmentNumber = 4;
  int _nextGuideNumber = 1;

  BusinessRules get rules => _updatedRules;
  List<PostalClient> get clients => List.unmodifiable(_clients);
  List<PostalShipment> get shipments => List.unmodifiable(_shipments);

  PostalShipment _seedShipment({
    required String id,
    required String senderId,
    required String recipientId,
    required String origin,
    required String destination,
    required String content,
    required String service,
    required double weight,
    String? paymentMethod,
    String? guideCode,
    String? trackingStatus,
  }) {
    final sender = _clients.firstWhere((client) => client.id == senderId);
    final recipient = _clients.firstWhere((client) => client.id == recipientId);
    return PostalShipment(
      id: id,
      senderId: senderId,
      recipientId: recipientId,
      senderName: sender.name,
      recipientName: recipient.name,
      origin: origin,
      destination: destination,
      content: content,
      service: service,
      weight: weight,
      quote: rules.calculate(weight: weight, service: service),
      createdAt: DateTime.now(),
      paymentMethod: paymentMethod,
      guideCode: guideCode,
      trackingStatus: trackingStatus,
    );
  }

  void saveClient({
    String? id,
    required String documentType,
    required String documentNumber,
    required String name,
    required String phone,
    required String address,
    required String email,
    required String role,
  }) {
    final normalizedDocument = documentNumber.trim();
    final duplicate = _clients.any(
      (client) =>
          client.documentNumber == normalizedDocument && client.id != id,
    );
    if (duplicate) {
      throw ArgumentError('Ya existe un cliente con ese documento.');
    }

    final client = PostalClient(
      id: id ?? 'CLI-${(_nextClientNumber++).toString().padLeft(4, '0')}',
      documentType: documentType,
      documentNumber: normalizedDocument,
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
      email: email.trim(),
      role: role,
    );
    final index = _clients.indexWhere((existing) => existing.id == client.id);
    if (index == -1) {
      _clients.add(client);
    } else {
      _clients[index] = client;
    }
    notifyListeners();
  }

  void deleteClient(String id) {
    if (_shipments.any(
      (shipment) => shipment.senderId == id || shipment.recipientId == id,
    )) {
      throw StateError('No puedes eliminar un cliente con envíos registrados.');
    }
    _clients.removeWhere((client) => client.id == id);
    notifyListeners();
  }

  void addShipment({
    required String senderId,
    required String recipientId,
    required String origin,
    required String destination,
    required String content,
    required String service,
    required double weight,
  }) {
    if (senderId == recipientId) {
      throw ArgumentError('El remitente y destinatario deben ser distintos.');
    }
    if (weight > rules.maxWeight) {
      throw ArgumentError(
        'El peso supera el límite de ${rules.maxWeight.toStringAsFixed(1)} kg.',
      );
    }
    final warning = rules.contentWarning(content);
    if (warning != null) {
      throw ArgumentError(warning);
    }
    final shipment = _seedShipment(
      id: 'ENV-${(_nextShipmentNumber++).toString().padLeft(4, '0')}',
      senderId: senderId,
      recipientId: recipientId,
      origin: origin.trim(),
      destination: destination.trim(),
      content: content.trim(),
      service: service,
      weight: weight,
    );
    _shipments.insert(0, shipment);
    notifyListeners();
  }

  void registerPayment(String shipmentId, String method) {
    final index = _shipments.indexWhere(
      (shipment) => shipment.id == shipmentId,
    );
    if (index == -1) {
      throw StateError('No se encontró el envío.');
    }
    if (_shipments[index].isPaid) {
      throw StateError('Este envío ya tiene el pago registrado.');
    }
    _shipments[index] = _shipments[index].copyWith(paymentMethod: method);
    notifyListeners();
  }

  void issueGuide(String shipmentId) {
    final index = _shipments.indexWhere(
      (shipment) => shipment.id == shipmentId,
    );
    if (index == -1) {
      throw StateError('No se encontró el envío.');
    }
    final shipment = _shipments[index];
    if (!shipment.isPaid) {
      throw StateError('Registra el pago antes de emitir la guía.');
    }
    if (shipment.guideCode != null) {
      throw StateError('Este envío ya tiene una guía emitida.');
    }
    final code =
        'SP${DateTime.now().millisecondsSinceEpoch.toString().substring(3)}${(_nextGuideNumber++).toString().padLeft(2, '0')}';
    _shipments[index] = shipment.copyWith(
      guideCode: code,
      trackingStatus: 'Recibido',
    );
    notifyListeners();
  }

  void advanceTracking(String shipmentId) {
    const statuses = ['Recibido', 'En tránsito', 'En reparto', 'Entregado'];
    final index = _shipments.indexWhere(
      (shipment) => shipment.id == shipmentId,
    );
    if (index == -1 || _shipments[index].guideCode == null) {
      throw StateError('No se encontró una guía emitida para este envío.');
    }
    final shipment = _shipments[index];
    final currentIndex = statuses.indexOf(
      shipment.trackingStatus ?? statuses[0],
    );
    final nextIndex = (currentIndex + 1).clamp(0, statuses.length - 1).toInt();
    _shipments[index] = shipment.copyWith(trackingStatus: statuses[nextIndex]);
    notifyListeners();
  }

  void updateRules({
    required double baseRate,
    required double ratePerKg,
    required double taxRate,
    required double maxWeight,
    required List<String> prohibitedWords,
  }) {
    if (baseRate < 0 || ratePerKg < 0 || taxRate < 0 || maxWeight <= 0) {
      throw ArgumentError('Revisa los valores de las reglas.');
    }
    _updatedRules = BusinessRules(
      baseRate: baseRate,
      ratePerKg: ratePerKg,
      taxRate: taxRate,
      maxWeight: maxWeight,
      prohibitedWords: prohibitedWords,
    );
    notifyListeners();
  }
}
