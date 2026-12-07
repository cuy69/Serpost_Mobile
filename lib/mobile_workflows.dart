import 'dart:convert';

import 'package:flutter/material.dart';

import 'models.dart';
import 'services/serpost_api.dart';

const _ink = Color(0xFF123456);
const _surface = Color(0xFFF3F6FA);

class BackendShipmentsPage extends StatefulWidget {
  const BackendShipmentsPage({required this.api, super.key});

  final SerpostApi api;

  @override
  State<BackendShipmentsPage> createState() => _BackendShipmentsPageState();
}

class _BackendShipmentsPageState extends State<BackendShipmentsPage> {
  List<Map<String, dynamic>> _shipments = [];
  List<PostalClient> _clients = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final shipments = await widget.api.listarEnvios();
      final clients = (await widget.api.listarClientes())
          .map(PostalClient.fromApiJson)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _shipments = shipments;
        _clients = clients;
        _loading = false;
      });
    } on ApiException catch (error) {
      _setError(error.toString());
    } on ApiConnectionException catch (error) {
      _setError(error.toString());
    } on FormatException catch (error) {
      _setError(error.message);
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const _ScreenTitle(
            title: 'Envíos',
            subtitle: 'Registra paquetes y consulta el estado del servicio.',
          ),
          if (_clients.isNotEmpty)
            _ShipmentRegistrationCard(
              clients: _clients,
              onSubmit: widget.api.registrarEnvio,
              onSuccess: _refresh,
            )
          else if (_loading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  _error == null
                      ? 'Registra clientes en la sección Clientes antes de crear un envío.'
                      : 'No se pudieron cargar los datos necesarios para el envío: $_error',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  _loading
                      ? 'Consultando envíos…'
                      : '${_shipments.length} envíos en el backend',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Actualizar lista',
                onPressed: _loading ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_error != null) _ErrorCard(message: _error!),
          if (_loading && _shipments.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (!_loading && _shipments.isEmpty && _error == null)
            const _InfoCard(
              title: 'Sin envíos',
              message: 'Cuando registres un envío, aparecerá aquí.',
            )
          else
            ..._shipments.map(
              (shipment) => Card(
                child: ListTile(
                  title: Text(
                    _value(shipment, 'id_envio'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${_value(shipment, 'origen')} → '
                    '${_value(shipment, 'destino')} · '
                    '${_value(shipment, 'peso_kg')} kg · '
                    '${_value(shipment, 'estado')}',
                  ),
                  isThreeLine: true,
                  trailing: Text(
                    _value(shipment, 'tarifa_total', fallback: 'Pendiente'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          _EndpointCard(
            title: 'Consultar envío',
            description: 'GET /envios/{id_envio}',
            inputs: const [
              ApiInput(keyName: 'id_envio', label: 'UUID del envío'),
            ],
            onSubmit: (data) =>
                widget.api.consultarEnvio(data['id_envio'] as String),
          ),
        ],
      ),
    );
  }
}

class BackendOperationsPage extends StatelessWidget {
  const BackendOperationsPage({required this.api, super.key});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const Material(
            color: Colors.white,
            child: TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'Tarifa y boleta'),
                Tab(text: 'Cobro'),
                Tab(text: 'Guía'),
                Tab(text: 'Logística'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _TariffTab(api: api),
                _PaymentTab(api: api),
                _GuideTab(api: api),
                _LogisticsTab(api: api),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TariffTab extends StatefulWidget {
  const _TariffTab({required this.api});

  final SerpostApi api;

  @override
  State<_TariffTab> createState() => _TariffTabState();
}

class _TariffTabState extends State<_TariffTab> {
  static const _serviceTypes = ['Estándar', 'Exprés', 'Carga'];

  List<Map<String, dynamic>> _shipments = [];
  String? _selectedShipmentId;
  String? _origin;
  String? _destination;
  String _serviceType = _serviceTypes.first;
  Map<String, dynamic>? _quote;
  bool _loading = true;
  bool _calculating = false;
  String? _error;
  String? _success;

  Map<String, dynamic>? get _selectedShipment {
    for (final shipment in _shipments) {
      if (_value(shipment, 'id_envio') == _selectedShipmentId) {
        return shipment;
      }
    }
    return null;
  }

  List<String> get _origins => _addressOptions('origen');
  List<String> get _destinations => _addressOptions('destino');

  @override
  void initState() {
    super.initState();
    _loadShipments();
  }

  Future<void> _loadShipments() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final shipments = await widget.api.listarEnvios();
      if (!mounted) return;
      final selectedId =
          shipments.any(
            (shipment) => _value(shipment, 'id_envio') == _selectedShipmentId,
          )
          ? _selectedShipmentId
          : shipments.isEmpty
          ? null
          : _value(shipments.first, 'id_envio');
      setState(() {
        _shipments = shipments;
        _selectedShipmentId = selectedId;
        _origin = _selectedShipment == null
            ? null
            : _value(_selectedShipment!, 'origen', fallback: '');
        _destination = _selectedShipment == null
            ? null
            : _value(_selectedShipment!, 'destino', fallback: '');
        _loading = false;
      });
    } on ApiException catch (error) {
      _setError(error.toString());
    } on ApiConnectionException catch (error) {
      _setError(error.toString());
    } on FormatException catch (error) {
      _setError(error.message);
    }
  }

  List<String> _addressOptions(String key) {
    final values = <String>{};
    for (final shipment in _shipments) {
      final value = _value(shipment, key, fallback: '').trim();
      if (value.isNotEmpty) values.add(value);
    }
    return values.toList(growable: false);
  }

  void _selectShipment(String? id) {
    if (id == null) return;
    final shipment = _shipments.firstWhere(
      (item) => _value(item, 'id_envio') == id,
    );
    setState(() {
      _selectedShipmentId = id;
      _origin = _value(shipment, 'origen', fallback: '');
      _destination = _value(shipment, 'destino', fallback: '');
      _quote = null;
      _success = null;
      _error = null;
    });
  }

  Future<void> _calculate() async {
    final shipment = _selectedShipment;
    if (shipment == null) {
      setState(() => _error = 'Selecciona un envío para cotizar.');
      return;
    }
    final weight = _shipmentWeight(shipment);
    if (weight == null || weight <= 0) {
      setState(() => _error = 'El envío seleccionado no tiene un peso válido.');
      return;
    }
    if ((_origin ?? '').trim().isEmpty || (_destination ?? '').trim().isEmpty) {
      setState(() => _error = 'Selecciona un origen y un destino.');
      return;
    }

    setState(() {
      _calculating = true;
      _error = null;
      _success = null;
      _quote = null;
    });
    try {
      final calculated = await widget.api.calcularTarifa({
        'linea_negocio': _value(
          shipment,
          'linea_negocio',
          fallback: 'Personal',
        ),
        'peso_kg': weight,
        'origen': _origin,
        'destino': _destination,
        'tipo_servicio': _serviceType,
      });
      final quote = _readQuote(calculated);
      await widget.api.aplicarTarifa(_selectedShipmentId!, {
        'servicio': _serviceType,
        'tarifa_base': quote['tarifa_base'],
        'recargos': quote['recargos'],
        'igv': quote['igv'],
        'tarifa_total': quote['tarifa_total'],
        'moneda': quote['moneda'],
        'fecha_cotizacion': quote['fecha_cotizacion'],
      });
      if (!mounted) return;
      setState(() {
        _quote = quote;
        _success = 'Tarifa calculada, aplicada y guardada en el envío.';
      });
      await _loadShipments();
    } on ApiException catch (error) {
      _setError(error.toString());
    } on ApiConnectionException catch (error) {
      _setError(error.toString());
    } on FormatException catch (error) {
      _setError(error.message);
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Map<String, dynamic> _readQuote(Map<String, dynamic> response) {
    final requiredNumbers = <String, String>{
      'tarifa_base': 'Tarifa base',
      'recargos': 'Recargos',
      'igv': 'IGV',
      'tarifa_total': 'Tarifa total',
    };
    final quote = <String, dynamic>{};
    for (final entry in requiredNumbers.entries) {
      final value = response[entry.key];
      if (value is! num || !value.isFinite) {
        throw FormatException(
          'La respuesta de tarifa no contiene ${entry.value} válido.',
        );
      }
      quote[entry.key] = value;
    }
    quote['moneda'] = response['moneda'] is String ? response['moneda'] : 'PEN';
    quote['fecha_cotizacion'] = response['fecha_cotizacion'] is String
        ? response['fecha_cotizacion']
        : DateTime.now().toUtc().toIso8601String();
    return quote;
  }

  double? _shipmentWeight(Map<String, dynamic> shipment) {
    final value = shipment['peso_kg'];
    if (value is num && value.isFinite) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _calculating = false;
      _error = message;
    });
  }

  String _shipmentLabel(String id) {
    final shipment = _shipments.firstWhere(
      (item) => _value(item, 'id_envio') == id,
    );
    return '$id · ${_value(shipment, 'peso_kg')} kg · '
        '${_value(shipment, 'destino')} [${_value(shipment, 'estado')}]';
  }

  @override
  Widget build(BuildContext context) {
    final shipmentIds = _shipments
        .map((shipment) => _value(shipment, 'id_envio'))
        .where((id) => id != '—')
        .toList(growable: false);
    final shipment = _selectedShipment;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Tarifa y boleta',
          subtitle: 'Cotiza un envío, aplica la tarifa y consulta su desglose.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calculadora de tarifa',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Selecciona un envío y el tipo de servicio.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (shipmentIds.isEmpty)
                  const Text(
                    'No hay envíos disponibles para cotizar.',
                    style: TextStyle(color: Colors.black54),
                  )
                else ...[
                  _TariffOptionPicker(
                    key: const Key('tariff-shipment-picker'),
                    label: 'Envío pendiente o cotizado',
                    selectedValue: _selectedShipmentId,
                    values: shipmentIds,
                    valueLabel: _shipmentLabel,
                    onSelected: _selectShipment,
                  ),
                  const SizedBox(height: 9),
                  _TariffValueLine(
                    label: 'Línea de negocio',
                    value: shipment == null
                        ? '—'
                        : _value(
                            shipment,
                            'linea_negocio',
                            fallback: 'Personal',
                          ),
                  ),
                  _TariffValueLine(
                    label: 'Peso del paquete',
                    value: '${_value(shipment ?? {}, 'peso_kg')} kg',
                  ),
                  const SizedBox(height: 5),
                  _TariffOptionPicker(
                    key: const Key('tariff-origin-picker'),
                    label: 'Origen',
                    selectedValue: _origin,
                    values: _origins,
                    valueLabel: (value) => value,
                    onSelected: (value) => setState(() => _origin = value),
                  ),
                  const SizedBox(height: 9),
                  _TariffOptionPicker(
                    key: const Key('tariff-destination-picker'),
                    label: 'Destino',
                    selectedValue: _destination,
                    values: _destinations,
                    valueLabel: (value) => value,
                    onSelected: (value) => setState(() => _destination = value),
                  ),
                  const SizedBox(height: 9),
                  DropdownButtonFormField<String>(
                    key: const Key('tariff-service-type'),
                    initialValue: _serviceType,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de servicio',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Estándar',
                        child: Text('Estándar'),
                      ),
                      DropdownMenuItem(value: 'Exprés', child: Text('Exprés')),
                      DropdownMenuItem(value: 'Carga', child: Text('Carga')),
                    ],
                    onChanged: _calculating
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _serviceType = value);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('calculate-tariff'),
                      onPressed: _calculating ? null : _calculate,
                      child: _calculating
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Calcular y aplicar tarifa'),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Desglose devuelto por el servicio',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (_success != null)
                  Text(_success!, style: const TextStyle(color: Colors.green)),
                if (_quote == null)
                  const Text(
                    'Selecciona un envío y calcula la tarifa.',
                    style: TextStyle(color: Colors.black54),
                  )
                else
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      _QuoteAmount(
                        label: 'Tarifa base',
                        value: _quote!['tarifa_base'],
                        currency: _quote!['moneda'] as String,
                      ),
                      _QuoteAmount(
                        label: 'Recargos',
                        value: _quote!['recargos'],
                        currency: _quote!['moneda'] as String,
                      ),
                      _QuoteAmount(
                        label: 'IGV',
                        value: _quote!['igv'],
                        currency: _quote!['moneda'] as String,
                      ),
                      _QuoteAmount(
                        label: 'Tarifa total',
                        value: _quote!['tarifa_total'],
                        currency: _quote!['moneda'] as String,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                _loading
                    ? 'Consultando envíos…'
                    : '${_shipments.length} envíos cargados',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Actualizar lista',
              onPressed: _loading || _calculating ? null : _loadShipments,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        _EndpointCard(
          title: 'Ver boleta del envío',
          description: 'Consulta el detalle del envío y su tarifa aplicada.',
          inputs: const [
            ApiInput(keyName: 'id_envio', label: 'UUID del envío'),
          ],
          onSubmit: (data) =>
              widget.api.consultarEnvio(data['id_envio'] as String),
        ),
      ],
    );
  }
}

class _TariffValueLine extends StatelessWidget {
  const _TariffValueLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuoteAmount extends StatelessWidget {
  const _QuoteAmount({
    required this.label,
    required this.value,
    required this.currency,
  });

  final String label;
  final num value;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: $currency ${value.toStringAsFixed(2)}',
      style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
    );
  }
}

class _TariffOptionPicker extends StatelessWidget {
  const _TariffOptionPicker({
    required this.label,
    required this.selectedValue,
    required this.values,
    required this.valueLabel,
    required this.onSelected,
    super.key,
  });

  final String label;
  final String? selectedValue;
  final List<String> values;
  final String Function(String value) valueLabel;
  final ValueChanged<String?> onSelected;

  Future<void> _openPicker(BuildContext context) async {
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.58,
          child: _TariffOptionSheet(
            title: label,
            values: values,
            selectedValue: selectedValue,
            valueLabel: valueLabel,
          ),
        ),
      ),
    );
    if (value != null) onSelected(value);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: values.isEmpty ? null : () => _openPicker(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
          enabled: values.isNotEmpty,
        ),
        child: Text(
          selectedValue == null || selectedValue!.isEmpty
              ? 'Selecciona una opción'
              : valueLabel(selectedValue!),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _TariffOptionSheet extends StatefulWidget {
  const _TariffOptionSheet({
    required this.title,
    required this.values,
    required this.selectedValue,
    required this.valueLabel,
  });

  final String title;
  final List<String> values;
  final String? selectedValue;
  final String Function(String value) valueLabel;

  @override
  State<_TariffOptionSheet> createState() => _TariffOptionSheetState();
}

class _TariffOptionSheetState extends State<_TariffOptionSheet> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final values = widget.values
        .where(
          (value) => widget.valueLabel(value).toLowerCase().contains(query),
        )
        .toList(growable: false);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Seleccionar ${widget.title.toLowerCase()}',
            style: const TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('tariff-option-search'),
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Buscar',
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView.builder(
                controller: _scrollController,
                itemCount: values.length,
                itemBuilder: (context, index) {
                  final value = values[index];
                  return ListTile(
                    title: Text(
                      widget.valueLabel(value),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: value == widget.selectedValue
                        ? const Icon(Icons.check_rounded, color: _ink)
                        : null,
                    onTap: () => Navigator.pop(context, value),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentTab extends StatelessWidget {
  const _PaymentTab({required this.api});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Cobro',
          subtitle: 'Registra el pago asociado a un envío.',
        ),
        _EndpointCard(
          title: 'Registrar cobro',
          description: 'POST /cobros',
          inputs: const [
            ApiInput(keyName: 'id_envio', label: 'UUID del envío'),
            ApiInput(
              keyName: 'monto',
              label: 'Monto',
              kind: ApiInputKind.number,
            ),
            ApiInput(keyName: 'moneda', label: 'Moneda', initialValue: 'PEN'),
            ApiInput(
              keyName: 'medio_pago',
              label: 'Medio (efectivo, tarjeta o transferencia)',
              initialValue: 'efectivo',
            ),
            ApiInput(
              keyName: 'referencia_operacion',
              label: 'Referencia (obligatoria para pago digital)',
              required: false,
            ),
          ],
          onSubmit: api.registrarCobro,
        ),
        _EndpointCard(
          title: 'Consultar cobro',
          description: 'GET /cobros/{id_cobro}',
          inputs: const [
            ApiInput(keyName: 'id_cobro', label: 'UUID del cobro'),
          ],
          onSubmit: (data) => api.consultarCobro(data['id_cobro'] as String),
        ),
      ],
    );
  }
}

class _GuideTab extends StatelessWidget {
  const _GuideTab({required this.api});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Guía de seguimiento',
          subtitle: 'Solo se emite si el cobro del envío fue aprobado.',
        ),
        _EndpointCard(
          title: 'Generar guía',
          description: 'POST /guias',
          inputs: const [
            ApiInput(keyName: 'id_envio', label: 'UUID del envío'),
            ApiInput(keyName: 'id_cobro', label: 'UUID del cobro aprobado'),
          ],
          onSubmit: api.generarGuia,
        ),
        _EndpointCard(
          title: 'Consultar guía',
          description: 'GET /guias/{codigo_guia}',
          inputs: const [
            ApiInput(keyName: 'codigo_guia', label: 'Código de guía'),
          ],
          onSubmit: (data) => api.consultarGuia(data['codigo_guia'] as String),
        ),
      ],
    );
  }
}

class _LogisticsTab extends StatelessWidget {
  const _LogisticsTab({required this.api});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc().toIso8601String();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Logística',
          subtitle: 'Clasificación, rutas, entregas y trazabilidad.',
        ),
        _EndpointCard(
          title: 'Clasificación CCPL',
          description: 'POST /clasificaciones · respuesta asíncrona 202',
          inputs: const [
            ApiInput(keyName: 'codigo_guia', label: 'Código de guía'),
            ApiInput(
              keyName: 'id_ccpl',
              label: 'Centro de clasificación',
              initialValue: 'CCPL-LIM',
            ),
            ApiInput(
              keyName: 'peso_kg',
              label: 'Peso (kg)',
              kind: ApiInputKind.number,
            ),
            ApiInput(
              keyName: 'ubigeo_destino',
              label: 'Ubigeo destino (6 dígitos)',
            ),
            ApiInput(
              keyName: 'tipo_envio',
              label: 'Tipo de envío',
              initialValue: 'Encomienda',
            ),
          ],
          onSubmit: api.clasificarEnvio,
        ),
        _EndpointCard(
          title: 'Asignar ruta',
          description: 'POST /rutas · respuesta asíncrona 202',
          inputs: [
            const ApiInput(keyName: 'id_lote', label: 'UUID del lote'),
            const ApiInput(keyName: 'zona_destino', label: 'Zona destino'),
            ApiInput(
              keyName: 'fecha_reparto',
              label: 'Fecha de reparto (AAAA-MM-DD)',
              kind: ApiInputKind.date,
              initialValue: today,
            ),
          ],
          onSubmit: api.asignarRuta,
        ),
        _EndpointCard(
          title: 'Registrar intento de entrega',
          description: 'POST /entregas · respuesta asíncrona 202',
          inputs: [
            const ApiInput(keyName: 'id_ruta', label: 'UUID de la ruta'),
            const ApiInput(keyName: 'codigo_guia', label: 'Código de guía'),
            const ApiInput(
              keyName: 'resultado_intento',
              label: 'Resultado: entregado, no entregado o reprogramado',
              initialValue: 'entregado',
            ),
            const ApiInput(
              keyName: 'evidencia',
              label: 'Evidencia (URL; obligatoria para entrega confirmada)',
              required: false,
            ),
            ApiInput(
              keyName: 'fecha_hora',
              label: 'Fecha y hora (ISO-8601)',
              kind: ApiInputKind.instant,
              initialValue: now,
            ),
          ],
          onSubmit: api.registrarEntrega,
        ),
        _EndpointCard(
          title: 'Consultar ruta',
          description: 'GET /rutas/{id_ruta}',
          inputs: const [
            ApiInput(keyName: 'id_ruta', label: 'UUID de la ruta'),
          ],
          onSubmit: (data) => api.consultarRuta(data['id_ruta'] as String),
        ),
        _EndpointCard(
          title: 'Consultar intento de entrega',
          description: 'GET /entregas/{id_intento}',
          inputs: const [
            ApiInput(keyName: 'id_intento', label: 'UUID del intento'),
          ],
          onSubmit: (data) =>
              api.consultarEntrega(data['id_intento'] as String),
        ),
        _EndpointCard(
          title: 'Consultar solicitud logística',
          description: 'GET /solicitudes/{id_solicitud}',
          inputs: const [
            ApiInput(keyName: 'id_solicitud', label: 'UUID de la solicitud'),
          ],
          onSubmit: (data) =>
              api.consultarSolicitud(data['id_solicitud'] as String),
        ),
        _EndpointCard(
          title: 'Consultar historial de trazabilidad',
          description: 'GET /envios/{codigo_guia}/estados',
          inputs: const [
            ApiInput(keyName: 'codigo_guia', label: 'Código de guía'),
          ],
          onSubmit: (data) async => {
            'historial': await api.consultarHistorialEnvio(
              data['codigo_guia'] as String,
            ),
          },
        ),
        _EndpointCard(
          title: 'Actualizar estado',
          description: 'POST /envios/{codigo_guia}/estados',
          inputs: [
            const ApiInput(keyName: 'codigo_guia', label: 'Código de guía'),
            const ApiInput(
              keyName: 'nuevo_estado',
              label: 'Estado',
              initialValue: 'clasificado',
            ),
            ApiInput(
              keyName: 'fecha_hora',
              label: 'Fecha y hora (ISO-8601)',
              kind: ApiInputKind.instant,
              initialValue: now,
            ),
            const ApiInput(
              keyName: 'ubicacion',
              label: 'Ubicación',
              required: false,
            ),
            const ApiInput(
              keyName: 'id_responsable',
              label: 'ID del responsable',
              initialValue: 'operador-movil',
            ),
          ],
          onSubmit: (data) {
            final code = data.remove('codigo_guia') as String;
            return api.actualizarEstadoEnvio(code, data);
          },
        ),
      ],
    );
  }
}

class BackendToolsPage extends StatelessWidget {
  const BackendToolsPage({required this.api, super.key});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const Material(
            color: Colors.white,
            child: TabBar(
              tabs: [
                Tab(text: 'Herramientas'),
                Tab(text: 'Pruebas'),
                Tab(text: 'Arquitectura'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ToolsTab(api: api),
                _TestsTab(api: api),
                const _ArchitectureTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolsTab extends StatelessWidget {
  const _ToolsTab({required this.api});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Herramientas',
          subtitle: 'Utilidades del servicio postal.',
        ),
        _EndpointCard(
          title: 'Enviar notificación',
          description: 'POST /notificaciones',
          inputs: const [
            ApiInput(keyName: 'cliente_id', label: 'UUID del cliente'),
            ApiInput(
              keyName: 'envio_id',
              label: 'UUID del envío (si aplica)',
              required: false,
            ),
            ApiInput(
              keyName: 'tipo',
              label: 'correccion_datos, restriccion_contenido o problema_pago',
            ),
            ApiInput(
              keyName: 'canal',
              label: 'correo, sms o mensajeria',
              initialValue: 'correo',
            ),
            ApiInput(
              keyName: 'campos_invalidos',
              label: 'Campos inválidos (separados por coma)',
              required: false,
              kind: ApiInputKind.list,
            ),
            ApiInput(keyName: 'motivo', label: 'Motivo', required: false),
            ApiInput(
              keyName: 'mensaje',
              label: 'Mensaje (opcional)',
              required: false,
            ),
          ],
          onSubmit: api.enviarNotificacion,
        ),
        _EndpointCard(
          title: 'Consultar notificación',
          description: 'GET /notificaciones/{notificacion_id}',
          inputs: const [
            ApiInput(
              keyName: 'notificacion_id',
              label: 'UUID de la notificación',
            ),
          ],
          onSubmit: (data) =>
              api.consultarNotificacion(data['notificacion_id'] as String),
        ),
      ],
    );
  }
}

class _TestsTab extends StatelessWidget {
  const _TestsTab({required this.api});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Pruebas de conexión',
          subtitle:
              'Estas pruebas solo consultan datos; no modifican registros.',
        ),
        _EndpointCard(
          title: 'Probar clientes y envíos',
          description: 'GET /clientes y GET /envios',
          inputs: const [],
          buttonLabel: 'Ejecutar prueba',
          onSubmit: (_) async {
            final clients = await api.listarClientes();
            final shipments = await api.listarEnvios();
            return {
              'conexion': 'correcta',
              'clientes': clients.length,
              'envios': shipments.length,
            };
          },
        ),
      ],
    );
  }
}

class _ArchitectureTab extends StatelessWidget {
  const _ArchitectureTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _ScreenTitle(
          title: 'Arquitectura',
          subtitle: 'Vista general del sistema de gestión logística.',
        ),
        _InfoCard(
          title: 'Aplicación móvil',
          message: 'Flutter · Android APK · interfaz adaptada a teléfonos.',
        ),
        _InfoCard(
          title: 'Conectividad',
          message:
              'El teléfono accede a la API mediante el tailnet de Tailscale.',
        ),
        _InfoCard(
          title: 'Backend',
          message: 'Java 25 · Spring Boot · API REST por módulos.',
        ),
        _InfoCard(
          title: 'Persistencia',
          message:
              'PostgreSQL; los módulos operativos guardan sus datos en el backend.',
        ),
        _InfoCard(
          title: 'Flujo operativo',
          message:
              'Clientes → Envío → Tarifa/boleta → Cobro → Guía → Logística.',
        ),
      ],
    );
  }
}

class _ClientPickerField extends StatelessWidget {
  const _ClientPickerField({
    required this.label,
    required this.clients,
    required this.selectedClient,
    required this.enabled,
    required this.onSelected,
    this.displayAddress = false,
    super.key,
  });

  final String label;
  final List<PostalClient> clients;
  final PostalClient? selectedClient;
  final bool enabled;
  final ValueChanged<PostalClient> onSelected;
  final bool displayAddress;

  Future<void> _openPicker(BuildContext context) async {
    final selectedClient = await showModalBottomSheet<PostalClient>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.58,
          child: _ClientPickerSheet(
            title: label,
            clients: clients,
            selectedId: this.selectedClient?.id,
            displayAddress: displayAddress,
          ),
        ),
      ),
    );
    if (selectedClient != null) onSelected(selectedClient);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: enabled ? () => _openPicker(context) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
          enabled: enabled,
        ),
        child: Text(
          selectedClient == null
              ? 'Selecciona una dirección'
              : displayAddress
              ? selectedClient!.address
              : '${selectedClient!.name} (${selectedClient!.documentNumber})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _ClientPickerSheet extends StatefulWidget {
  const _ClientPickerSheet({
    required this.title,
    required this.clients,
    required this.selectedId,
    this.displayAddress = false,
  });

  final String title;
  final List<PostalClient> clients;
  final String? selectedId;
  final bool displayAddress;

  @override
  State<_ClientPickerSheet> createState() => _ClientPickerSheetState();
}

class _ClientPickerSheetState extends State<_ClientPickerSheet> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final clients = widget.clients
        .where((client) {
          return client.name.toLowerCase().contains(query) ||
              client.documentNumber.toLowerCase().contains(query) ||
              client.address.toLowerCase().contains(query);
        })
        .toList(growable: false);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Seleccionar ${widget.title.toLowerCase()}',
            style: const TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('client-picker-search'),
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: widget.displayAddress
                  ? 'Buscar por dirección o cliente'
                  : 'Buscar por nombre o documento',
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView.builder(
                controller: _scrollController,
                itemCount: clients.length,
                itemBuilder: (context, index) {
                  final client = clients[index];
                  return ListTile(
                    key: Key('client-picker-${client.id}'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: Text(
                      widget.displayAddress ? client.address : client.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      widget.displayAddress
                          ? '${client.name} · ${client.documentType} '
                                '${client.documentNumber}'
                          : '${client.documentType} ${client.documentNumber}',
                    ),
                    trailing: client.id == widget.selectedId
                        ? const Icon(Icons.check_rounded, color: _ink)
                        : null,
                    onTap: () => Navigator.pop(context, client),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShipmentRegistrationCard extends StatefulWidget {
  const _ShipmentRegistrationCard({
    required this.clients,
    required this.onSubmit,
    required this.onSuccess,
  });

  final List<PostalClient> clients;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) onSubmit;
  final Future<void> Function() onSuccess;

  @override
  State<_ShipmentRegistrationCard> createState() =>
      _ShipmentRegistrationCardState();
}

class _ShipmentRegistrationCardState extends State<_ShipmentRegistrationCard> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _contentController = TextEditingController();
  final _originController = TextEditingController();
  final _destinationController = TextEditingController();
  String? _senderId;
  String? _recipientId;
  String? _originAddressClientId;
  String? _destinationAddressClientId;
  String _originMode = 'registered';
  String _destinationMode = 'registered';
  String _businessLine = 'Personal';
  String? _error;
  String? _result;
  bool _busy = false;

  List<PostalClient> get _senders =>
      widget.clients.where((client) => client.role == 'Remitente').toList();

  List<PostalClient> get _recipients =>
      widget.clients.where((client) => client.role == 'Destinatario').toList();

  @override
  void initState() {
    super.initState();
    _senderId = _senders.isEmpty ? null : _senders.first.id;
    _recipientId = _recipients.isEmpty ? null : _recipients.first.id;
    _originAddressClientId = _senderId;
    _destinationAddressClientId = _recipientId;
    if (_selectedSender?.address.trim().isEmpty ?? true) {
      _originMode = 'new';
    }
    if (_selectedRecipient?.address.trim().isEmpty ?? true) {
      _destinationMode = 'new';
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _contentController.dispose();
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  PostalClient? get _selectedSender => _clientForId(_senderId);
  PostalClient? get _selectedRecipient => _clientForId(_recipientId);
  PostalClient? get _originAddressClient =>
      _clientForId(_originAddressClientId);
  PostalClient? get _destinationAddressClient =>
      _clientForId(_destinationAddressClientId);

  PostalClient? _clientForId(String? id) {
    for (final client in widget.clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  PostalClient? _firstWithAddress(List<PostalClient> clients) {
    for (final client in clients) {
      if (client.address.trim().isNotEmpty) return client;
    }
    return null;
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Campo obligatorio.' : null;

  String? _validateWeight(String? value) {
    final weight = double.tryParse((value ?? '').replaceAll(',', '.'));
    if (weight == null || !weight.isFinite || weight <= 0) {
      return 'Ingresa un peso válido.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSender == null || _selectedRecipient == null) {
      setState(
        () => _error = 'Selecciona un remitente y un destinatario de la lista.',
      );
      return;
    }
    if (_senderId == _recipientId) {
      setState(
        () => _error = 'El remitente y destinatario deben ser distintos.',
      );
      return;
    }
    if (_originMode == 'registered' &&
        (_originAddressClient?.address.trim().isEmpty ?? true)) {
      setState(() => _error = 'Selecciona una dirección de origen registrada.');
      return;
    }
    if (_destinationMode == 'registered' &&
        (_destinationAddressClient?.address.trim().isEmpty ?? true)) {
      setState(
        () => _error = 'Selecciona una dirección de destino registrada.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final response = await widget.onSubmit({
        'id_remitente': _senderId,
        'id_destinatario': _recipientId,
        'peso_kg': double.parse(_weightController.text.replaceAll(',', '.')),
        'contenido': _contentController.text.trim(),
        'linea_negocio': _businessLine,
        'origen': _originMode == 'registered'
            ? _originAddressClient!.address.trim()
            : _originController.text.trim(),
        'destino': _destinationMode == 'registered'
            ? _destinationAddressClient!.address.trim()
            : _destinationController.text.trim(),
      });
      if (!mounted) return;
      setState(() => _result = JsonEncoder.withIndent('  ').convert(response));
      await widget.onSuccess();
    } on ApiException catch (error) {
      _setError(error.toString());
    } on ApiConnectionException catch (error) {
      _setError(error.toString());
    } on FormatException catch (error) {
      _setError(error.message);
    } on ArgumentError catch (error) {
      _setError(error.message?.toString() ?? error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setError(String message) {
    if (mounted) setState(() => _error = message);
  }

  String? _validateAddress(String? value, String mode, PostalClient? client) {
    if (mode == 'registered') {
      if (client == null || client.address.trim().isEmpty) {
        return 'No hay una dirección registrada. Ingresa una nueva.';
      }
      return null;
    }
    return _required(value);
  }

  Widget _addressChoice({
    required String label,
    required String mode,
    required bool hasRegisteredAddresses,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      key: Key('shipment-${label.toLowerCase()}-mode'),
      initialValue: mode,
      decoration: InputDecoration(labelText: label),
      items: [
        if (hasRegisteredAddresses)
          const DropdownMenuItem(
            value: 'registered',
            child: Text('Usar dirección registrada'),
          ),
        const DropdownMenuItem(
          value: 'new',
          child: Text('Ingresar nueva dirección'),
        ),
      ],
      onChanged: _busy ? null : onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Registrar envío',
                style: TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'POST /envios',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
              const SizedBox(height: 9),
              _ClientPickerField(
                key: const Key('shipment-sender-picker'),
                label: 'Remitente',
                clients: _senders,
                selectedClient: _selectedSender,
                enabled: _senders.isNotEmpty && !_busy,
                onSelected: (client) => setState(() {
                  final previousSenderId = _senderId;
                  _senderId = client.id;
                  if (_originAddressClientId == previousSenderId) {
                    _originAddressClientId = client.id;
                  }
                  if (client.address.trim().isEmpty &&
                      _originMode == 'registered') {
                    _originMode = 'new';
                  }
                }),
              ),
              const SizedBox(height: 9),
              _ClientPickerField(
                key: const Key('shipment-recipient-picker'),
                label: 'Destinatario',
                clients: _recipients,
                selectedClient: _selectedRecipient,
                enabled: _recipients.isNotEmpty && !_busy,
                onSelected: (client) => setState(() {
                  final previousRecipientId = _recipientId;
                  _recipientId = client.id;
                  if (_destinationAddressClientId == previousRecipientId) {
                    _destinationAddressClientId = client.id;
                  }
                  if (client.address.trim().isEmpty &&
                      _destinationMode == 'registered') {
                    _destinationMode = 'new';
                  }
                }),
              ),
              const SizedBox(height: 9),
              TextFormField(
                key: const Key('shipment-weight'),
                controller: _weightController,
                enabled: !_busy,
                validator: _validateWeight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Peso (kg)'),
              ),
              const SizedBox(height: 9),
              TextFormField(
                key: const Key('shipment-content'),
                controller: _contentController,
                enabled: !_busy,
                validator: _required,
                decoration: const InputDecoration(labelText: 'Contenido'),
              ),
              const SizedBox(height: 9),
              DropdownButtonFormField<String>(
                initialValue: _businessLine,
                decoration: const InputDecoration(
                  labelText: 'Línea de negocio',
                ),
                items: const [
                  DropdownMenuItem(value: 'Personal', child: Text('Personal')),
                  DropdownMenuItem(
                    value: 'Empresarial',
                    child: Text('Empresarial'),
                  ),
                  DropdownMenuItem(
                    value: 'Encomienda',
                    child: Text('Encomienda'),
                  ),
                  DropdownMenuItem(
                    value: 'Filatelia',
                    child: Text('Filatelia'),
                  ),
                ],
                onChanged: _busy
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _businessLine = value);
                        }
                      },
              ),
              const SizedBox(height: 9),
              _addressChoice(
                label: 'Origen',
                mode: _originMode,
                hasRegisteredAddresses: _senders.any(
                  (client) => client.address.trim().isNotEmpty,
                ),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      if (value == 'registered' &&
                          (_originAddressClient?.address.trim().isEmpty ??
                              true)) {
                        _originAddressClientId = _firstWithAddress(
                          _senders,
                        )?.id;
                      }
                      _originMode = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 7),
              if (_originMode == 'registered')
                _ClientPickerField(
                  key: const Key('shipment-origin-address-picker'),
                  label: 'Elegir dirección registrada del remitente',
                  clients: _senders
                      .where((client) => client.address.trim().isNotEmpty)
                      .toList(growable: false),
                  selectedClient: _originAddressClient,
                  enabled: !_busy,
                  displayAddress: true,
                  onSelected: (client) => setState(() {
                    _originAddressClientId = client.id;
                  }),
                )
              else
                TextFormField(
                  key: const Key('shipment-origin'),
                  controller: _originController,
                  enabled: !_busy,
                  validator: (value) =>
                      _validateAddress(value, _originMode, _selectedSender),
                  decoration: const InputDecoration(
                    labelText: 'Nueva dirección de origen',
                  ),
                ),
              const SizedBox(height: 9),
              _addressChoice(
                label: 'Destino',
                mode: _destinationMode,
                hasRegisteredAddresses: _recipients.any(
                  (client) => client.address.trim().isNotEmpty,
                ),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      if (value == 'registered' &&
                          (_destinationAddressClient?.address.trim().isEmpty ??
                              true)) {
                        _destinationAddressClientId = _firstWithAddress(
                          _recipients,
                        )?.id;
                      }
                      _destinationMode = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 7),
              if (_destinationMode == 'registered')
                _ClientPickerField(
                  key: const Key('shipment-destination-address-picker'),
                  label: 'Elegir dirección registrada del destinatario',
                  clients: _recipients
                      .where((client) => client.address.trim().isNotEmpty)
                      .toList(growable: false),
                  selectedClient: _destinationAddressClient,
                  enabled: !_busy,
                  displayAddress: true,
                  onSelected: (client) => setState(() {
                    _destinationAddressClientId = client.id;
                  }),
                )
              else
                TextFormField(
                  key: const Key('shipment-destination'),
                  controller: _destinationController,
                  enabled: !_busy,
                  validator: (value) => _validateAddress(
                    value,
                    _destinationMode,
                    _selectedRecipient,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Nueva dirección de destino',
                  ),
                ),
              const SizedBox(height: 11),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('shipment-submit'),
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Enviar'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              if (_result != null) ...[
                const SizedBox(height: 8),
                SelectableText(
                  _result!,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EndpointCard extends StatefulWidget {
  const _EndpointCard({
    required this.title,
    required this.description,
    required this.inputs,
    required this.onSubmit,
    this.buttonLabel = 'Enviar',
  });

  final String title;
  final String description;
  final List<ApiInput> inputs;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) onSubmit;
  final String buttonLabel;

  @override
  State<_EndpointCard> createState() => _EndpointCardState();
}

class _EndpointCardState extends State<_EndpointCard> {
  late final List<TextEditingController> _controllers;
  String? _result;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controllers = widget.inputs
        .map((input) => TextEditingController(text: input.initialValue))
        .toList(growable: false);
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final request = <String, dynamic>{};
    try {
      for (var index = 0; index < widget.inputs.length; index++) {
        final input = widget.inputs[index];
        final value = _controllers[index].text.trim();
        if (value.isEmpty) {
          if (input.required) {
            throw FormatException('${input.label}: campo obligatorio.');
          }
          continue;
        }
        request[input.keyName] = input.parse(value);
      }

      setState(() {
        _busy = true;
        _error = null;
        _result = null;
      });
      final result = await widget.onSubmit(request);
      if (!mounted) return;
      setState(() => _result = JsonEncoder.withIndent('  ').convert(result));
    } on ApiException catch (error) {
      _setError(error.toString());
    } on ApiConnectionException catch (error) {
      _setError(error.toString());
    } on FormatException catch (error) {
      _setError(error.message);
    } on ArgumentError catch (error) {
      _setError(error.message?.toString() ?? error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              widget.description,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            for (var index = 0; index < widget.inputs.length; index++) ...[
              const SizedBox(height: 9),
              TextField(
                controller: _controllers[index],
                keyboardType: widget.inputs[index].kind == ApiInputKind.number
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.text,
                decoration: InputDecoration(
                  labelText: widget.inputs[index].label,
                  isDense: true,
                ),
              ),
            ],
            const SizedBox(height: 11),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(widget.buttonLabel),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            if (_result != null) ...[
              const SizedBox(height: 8),
              SelectableText(
                _result!,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum ApiInputKind { text, number, date, instant, list }

class ApiInput {
  const ApiInput({
    required this.keyName,
    required this.label,
    this.initialValue = '',
    this.required = true,
    this.kind = ApiInputKind.text,
  });

  final String keyName;
  final String label;
  final String initialValue;
  final bool required;
  final ApiInputKind kind;

  dynamic parse(String value) {
    switch (kind) {
      case ApiInputKind.text:
        return value;
      case ApiInputKind.number:
        final number = double.tryParse(value.replaceAll(',', '.'));
        if (number == null || !number.isFinite) {
          throw FormatException('$label: ingresa un número válido.');
        }
        return number;
      case ApiInputKind.date:
        final date = DateTime.tryParse(value);
        if (date == null) throw FormatException('$label: usa AAAA-MM-DD.');
        return date.toIso8601String().substring(0, 10);
      case ApiInputKind.instant:
        final dateTime = DateTime.tryParse(value);
        if (dateTime == null) {
          throw FormatException('$label: fecha/hora ISO-8601 inválida.');
        }
        return dateTime.toUtc().toIso8601String();
      case ApiInputKind.list:
        return value
            .split(',')
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList(growable: false);
    }
  }
}

class _ScreenTitle extends StatelessWidget {
  const _ScreenTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFFFF1F0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, style: const TextStyle(color: Colors.red)),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _surface,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const Icon(Icons.info_outline, color: _ink),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(message),
      ),
    );
  }
}

String _value(Map<String, dynamic> json, String key, {String fallback = '—'}) {
  final value = json[key];
  return value == null ? fallback : value.toString();
}
