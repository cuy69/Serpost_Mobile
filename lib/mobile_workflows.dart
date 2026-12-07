import 'dart:convert';

import 'package:flutter/material.dart';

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
      if (!mounted) return;
      setState(() {
        _shipments = shipments;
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
          _EndpointCard(
            title: 'Registrar envío',
            description: 'POST /envios',
            inputs: [
              const ApiInput(
                keyName: 'id_remitente',
                label: 'UUID del remitente',
              ),
              const ApiInput(
                keyName: 'id_destinatario',
                label: 'UUID del destinatario',
              ),
              const ApiInput(
                keyName: 'peso_kg',
                label: 'Peso (kg)',
                kind: ApiInputKind.number,
              ),
              const ApiInput(keyName: 'contenido', label: 'Contenido'),
              const ApiInput(
                keyName: 'linea_negocio',
                label: 'Línea (Personal, Empresarial, Encomienda o Filatelia)',
                initialValue: 'Personal',
              ),
              const ApiInput(keyName: 'origen', label: 'Origen'),
              const ApiInput(keyName: 'destino', label: 'Destino'),
            ],
            onSubmit: widget.api.registrarEnvio,
            onSuccess: _refresh,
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

class _TariffTab extends StatelessWidget {
  const _TariffTab({required this.api});

  final SerpostApi api;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc().toIso8601String();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _ScreenTitle(
          title: 'Tarifa y boleta',
          subtitle: 'Calcula la tarifa y aplícala al envío.',
        ),
        _EndpointCard(
          title: 'Calcular tarifa',
          description: 'POST /tarifas/calculos',
          inputs: const [
            ApiInput(
              keyName: 'linea_negocio',
              label: 'Línea de negocio',
              initialValue: 'Empresarial',
            ),
            ApiInput(
              keyName: 'peso_kg',
              label: 'Peso (kg)',
              kind: ApiInputKind.number,
              initialValue: '1.5',
            ),
            ApiInput(keyName: 'origen', label: 'Origen'),
            ApiInput(keyName: 'destino', label: 'Destino'),
            ApiInput(
              keyName: 'tipo_servicio',
              label: 'Tipo de servicio',
              initialValue: 'Estándar',
            ),
          ],
          onSubmit: api.calcularTarifa,
        ),
        _EndpointCard(
          title: 'Aplicar tarifa al envío',
          description: 'PUT /envios/{id_envio}/tarifa',
          inputs: [
            const ApiInput(keyName: 'id_envio', label: 'UUID del envío'),
            const ApiInput(keyName: 'servicio', label: 'Servicio'),
            const ApiInput(
              keyName: 'tarifa_base',
              label: 'Tarifa base',
              kind: ApiInputKind.number,
            ),
            const ApiInput(
              keyName: 'recargos',
              label: 'Recargos',
              kind: ApiInputKind.number,
            ),
            const ApiInput(
              keyName: 'igv',
              label: 'IGV',
              kind: ApiInputKind.number,
            ),
            const ApiInput(
              keyName: 'tarifa_total',
              label: 'Tarifa total',
              kind: ApiInputKind.number,
            ),
            const ApiInput(
              keyName: 'moneda',
              label: 'Moneda',
              initialValue: 'PEN',
            ),
            ApiInput(
              keyName: 'fecha_cotizacion',
              label: 'Fecha de cotización (ISO-8601)',
              kind: ApiInputKind.instant,
              initialValue: now,
            ),
          ],
          onSubmit: (data) {
            final id = data.remove('id_envio') as String;
            return api.aplicarTarifa(id, data);
          },
        ),
        _EndpointCard(
          title: 'Ver boleta del envío',
          description: 'Consulta el detalle del envío y su tarifa aplicada.',
          inputs: const [
            ApiInput(keyName: 'id_envio', label: 'UUID del envío'),
          ],
          onSubmit: (data) => api.consultarEnvio(data['id_envio'] as String),
        ),
      ],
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

class _EndpointCard extends StatefulWidget {
  const _EndpointCard({
    required this.title,
    required this.description,
    required this.inputs,
    required this.onSubmit,
    this.onSuccess,
    this.buttonLabel = 'Enviar',
  });

  final String title;
  final String description;
  final List<ApiInput> inputs;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) onSubmit;
  final Future<void> Function()? onSuccess;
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
      await widget.onSuccess?.call();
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
