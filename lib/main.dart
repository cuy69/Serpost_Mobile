import 'dart:async';

import 'package:flutter/material.dart';

import 'mobile_workflows.dart';
import 'models.dart';
import 'services/serpost_api.dart';

const _clientesApiBaseUrl = String.fromEnvironment(
  'SERPOST_API_BASE_URL',
  defaultValue: 'http://100.100.93.87:8081',
);
const _navy = Color(0xFF123456);
const _navyDark = Color(0xFF0B2745);
const _red = Color(0xFFD52B35);
const _canvas = Color(0xFFF3F6FA);
const _muted = Color(0xFF66758A);
const _green = Color(0xFF16836B);

void main() {
  runApp(const SerpostApp());
}

class SerpostApp extends StatelessWidget {
  const SerpostApp({super.key, this.serpostApi});

  final SerpostApi? serpostApi;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _navy,
      primary: _navy,
      secondary: _red,
      surface: Colors.white,
    );
    return MaterialApp(
      title: 'SERPOST | Gestión postal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: _canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: _navyDark,
          foregroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE6EBF1)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDCE3EB)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _navy, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: SerpostShell(serpostApi: serpostApi),
    );
  }
}

class SerpostShell extends StatefulWidget {
  const SerpostShell({super.key, this.serpostApi});

  final SerpostApi? serpostApi;

  @override
  State<SerpostShell> createState() => _SerpostShellState();
}

class _SerpostShellState extends State<SerpostShell> {
  final SerpostStore _store = SerpostStore();
  late final SerpostApi _serpostApi;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _serpostApi = widget.serpostApi ?? SerpostApi(baseUrl: _clientesApiBaseUrl);
  }

  @override
  void dispose() {
    _serpostApi.close();
    _store.dispose();
    super.dispose();
  }

  void _openAdmin() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => AdminPage(store: _store)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          toolbarHeight: 68,
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_post_office_rounded, size: 22),
              ),
              const SizedBox(width: 11),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SERPOST',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  Text(
                    'GESTIÓN POSTAL',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.2,
                      color: Color(0xFFCED8E5),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Reglas y administración',
              onPressed: _openAdmin,
              icon: const Icon(Icons.tune_rounded),
            ),
            const SizedBox(width: 5),
          ],
        ),
        body: IndexedStack(
          index: _tab,
          children: [
            HomePage(
              api: _serpostApi,
              onSelectTab: (index) => setState(() => _tab = index),
            ),
            ClientsPage(api: _serpostApi),
            BackendShipmentsPage(api: _serpostApi),
            BackendOperationsPage(api: _serpostApi),
            BackendToolsPage(api: _serpostApi),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined),
              selectedIcon: Icon(Icons.space_dashboard_rounded),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_alt_outlined),
              selectedIcon: Icon(Icons.people_alt_rounded),
              label: 'Clientes',
            ),
            NavigationDestination(
              icon: Icon(Icons.local_shipping_outlined),
              selectedIcon: Icon(Icons.local_shipping_rounded),
              label: 'Envíos',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_tree_outlined),
              selectedIcon: Icon(Icons.account_tree_rounded),
              label: 'Procesos',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Más',
            ),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({required this.api, required this.onSelectTab, super.key});

  final SerpostApi api;
  final ValueChanged<int> onSelectTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Map<String, dynamic>>? _clients;
  List<Map<String, dynamic>>? _shipments;
  DateTime? _lastUpdated;
  Timer? _refreshTimer;
  String? _error;
  bool _loading = true;
  bool _requestInProgress = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refresh(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_requestInProgress) return;
    _requestInProgress = true;
    try {
      final clients = await widget.api.listarClientes();
      final shipments = await widget.api.listarEnvios();
      if (!mounted) return;
      setState(() {
        _clients = clients;
        _shipments = shipments;
        _lastUpdated = DateTime.now();
        _error = null;
        _loading = false;
      });
    } on ApiException catch (error) {
      _setError(error.toString());
    } on ApiConnectionException catch (error) {
      _setError(error.toString());
    } on FormatException catch (error) {
      _setError(error.message);
    } finally {
      _requestInProgress = false;
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final shipments = _shipments;
    final clients = _clients;
    final tariffed = shipments
        ?.where((shipment) => shipment['tarifa_total'] is num)
        .length;
    final withoutTariff = shipments == null || tariffed == null
        ? null
        : shipments.length - tariffed;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
        children: [
          Text(
            'Hola, equipo Serpost',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: _navyDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Gestiona la operación postal desde tu móvil.',
            style: TextStyle(color: _muted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                _error == null ? Icons.cloud_done_outlined : Icons.cloud_off,
                size: 18,
                color: _error == null ? _green : _red,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _lastUpdated == null
                      ? (_loading
                            ? 'Consultando el backend…'
                            : 'Datos del backend no disponibles')
                      : 'Backend · actualizado ${_formatTime(_lastUpdated!)} · '
                            'cada 30 s',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ),
              IconButton(
                tooltip: 'Actualizar datos',
                onPressed: _requestInProgress ? null : _refresh,
                icon: _requestInProgress
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _lastUpdated == null
                    ? 'No se pudieron cargar los datos: $_error'
                    : 'No se pudo actualizar. Se muestran los últimos datos '
                          'recibidos: $_error',
                style: const TextStyle(color: Color(0xFF9F242B), fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Clientes',
                  value: _countLabel(clients?.length),
                  valueKey: const Key('dashboard-clients-count'),
                  icon: Icons.people_alt_rounded,
                  tint: const Color(0xFFEAF1FC),
                  onTap: () => widget.onSelectTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Envíos',
                  value: _countLabel(shipments?.length),
                  valueKey: const Key('dashboard-shipments-count'),
                  icon: Icons.inventory_2_rounded,
                  tint: const Color(0xFFFFEBEC),
                  onTap: () => widget.onSelectTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Tarifados',
                  value: _countLabel(tariffed),
                  valueKey: const Key('dashboard-tariffed-count'),
                  icon: Icons.receipt_long_rounded,
                  tint: const Color(0xFFFFF3E2),
                  onTap: () => widget.onSelectTab(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Por tarifar',
                  value: _countLabel(withoutTariff),
                  valueKey: const Key('dashboard-pending-tariff-count'),
                  icon: Icons.price_change_outlined,
                  tint: const Color(0xFFE4F4EF),
                  onTap: () => widget.onSelectTab(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _SectionHeading(
            title: 'Accesos rápidos',
            subtitle: 'Continúa con una tarea',
          ),
          const SizedBox(height: 12),
          _QuickAction(
            icon: Icons.person_add_alt_1_rounded,
            title: 'Registrar cliente',
            subtitle: 'Crea o actualiza un remitente o destinatario',
            onTap: () => widget.onSelectTab(1),
          ),
          const SizedBox(height: 9),
          _QuickAction(
            icon: Icons.add_box_rounded,
            title: 'Crear envío',
            subtitle: 'Registra un paquete en el backend',
            onTap: () => widget.onSelectTab(2),
          ),
          const SizedBox(height: 9),
          _QuickAction(
            icon: Icons.calculate_rounded,
            title: 'Cotizar y cobrar',
            subtitle: 'Calcula la tarifa y registra el pago',
            onTap: () => widget.onSelectTab(3),
          ),
          const SizedBox(height: 24),
          _SectionHeading(
            title: 'Envíos del backend',
            subtitle: shipments == null
                ? 'Se mostrarán al conectar con el servicio'
                : '${shipments.length} registros compartidos',
          ),
          const SizedBox(height: 12),
          if (shipments == null || shipments.isEmpty)
            _DashboardInfoCard(
              title: shipments == null ? 'Datos no disponibles' : 'Sin envíos',
              message: shipments == null
                  ? 'Desliza hacia abajo para volver a consultar.'
                  : 'Los nuevos envíos aparecerán aquí al sincronizar.',
            )
          else
            ...shipments.take(3).map(_BackendShipmentCard.new),
        ],
      ),
    );
  }
}

String _countLabel(int? value) => value?.toString() ?? '—';

String _formatTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}:'
    '${value.second.toString().padLeft(2, '0')}';

class _BackendShipmentCard extends StatelessWidget {
  const _BackendShipmentCard(this.shipment);

  final Map<String, dynamic> shipment;

  @override
  Widget build(BuildContext context) {
    final content = shipment['contenido']?.toString();
    final total = shipment['tarifa_total'];
    final totalText = total == null
        ? 'Sin tarifa'
        : '$total ${shipment['moneda'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Card(
        child: ListTile(
          leading: const CircleAvatar(
            backgroundColor: Color(0xFFEAF1FC),
            child: Icon(Icons.local_shipping_outlined, color: _navy),
          ),
          title: Text(
            content == null || content.isEmpty ? 'Envío' : content,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${shipment['origen'] ?? '—'} → ${shipment['destino'] ?? '—'}\n'
            '${shipment['estado'] ?? 'Sin estado'} · $totalText',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
        ),
      ),
    );
  }
}

class _DashboardInfoCard extends StatelessWidget {
  const _DashboardInfoCard({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.info_outline, color: _navy),
        title: Text(title),
        subtitle: Text(message),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    this.valueKey,
    required this.icon,
    required this.tint,
    required this.onTap,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: _navy),
              ),
              const SizedBox(height: 13),
              Text(
                value,
                key: valueKey,
                style: const TextStyle(
                  fontSize: 23,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: _navyDark,
                ),
              ),
              const SizedBox(height: 5),
              Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF1FC),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: _navy, size: 21),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: _muted, fontSize: 11, height: 1.25),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navyDark,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(subtitle!, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ],
    );
  }
}

class ClientsPage extends StatefulWidget {
  const ClientsPage({required this.api, super.key});

  final SerpostApi api;

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final TextEditingController _search = TextEditingController();
  List<PostalClient> _clients = [];
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<bool> _loadClients() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final clients = (await widget.api.listarClientes())
          .map(PostalClient.fromApiJson)
          .toList(growable: false);
      if (!mounted) return false;
      setState(() {
        _clients = clients;
        _isLoading = false;
      });
      return true;
    } on ApiException catch (error) {
      return _setLoadError(error.toString());
    } on ApiConnectionException catch (error) {
      return _setLoadError(error.toString());
    } on FormatException catch (error) {
      return _setLoadError('Respuesta inválida del backend: ${error.message}');
    }
  }

  bool _setLoadError(String message) {
    if (!mounted) return false;
    setState(() {
      _isLoading = false;
      _loadError = message;
    });
    return false;
  }

  Future<void> _openEditor({PostalClient? client}) async {
    final draft = await showDialog<_ClientDraft>(
      context: context,
      builder: (_) => ClientEditorDialog(client: client),
    );
    if (draft == null || !mounted) return;
    try {
      final response = client == null
          ? await widget.api.registrarCliente(draft.toApiRequest())
          : await widget.api.actualizarCliente(client.id, draft.toApiRequest());
      if (response['id_cliente'] is! String) {
        throw const FormatException(
          'El backend no devolvió el identificador del cliente.',
        );
      }

      final refreshed = await _loadClients();
      if (!mounted) return;
      _showMessage(
        context,
        refreshed
            ? client == null
                  ? 'Cliente registrado.'
                  : 'Cliente actualizado.'
            : 'El cambio se guardó, pero no se pudo actualizar la lista.',
        error: !refreshed,
      );
    } on ApiException catch (error) {
      _showMessage(context, error.toString(), error: true);
    } on ApiConnectionException catch (error) {
      _showMessage(context, error.toString(), error: true);
    } on FormatException catch (error) {
      _showMessage(context, error.message, error: true);
    }
  }

  Future<void> _deleteClient(PostalClient client) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text('¿Deseas eliminar a ${client.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: _red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.api.eliminarCliente(client.id);
      if (!mounted) return;
      setState(() {
        _clients.removeWhere((existing) => existing.id == client.id);
      });
      _showMessage(context, 'Cliente eliminado.');
    } on ApiException catch (error) {
      _showMessage(context, error.toString(), error: true);
    } on ApiConnectionException catch (error) {
      _showMessage(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final clients = _clients.where((client) {
      return client.name.toLowerCase().contains(query) ||
          client.documentNumber.toLowerCase().contains(query) ||
          client.email.toLowerCase().contains(query);
    }).toList();
    return RefreshIndicator(
      onRefresh: () async {
        await _loadClients();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          _PageHeading(
            title: 'Clientes',
            subtitle: 'Administra remitentes y destinatarios.',
            action: FilledButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nuevo'),
            ),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Buscar por nombre, documento o correo',
            ),
          ),
          const SizedBox(height: 13),
          Text(
            '${clients.length} clientes',
            style: const TextStyle(
              color: _muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 9),
          if (_loadError != null)
            _EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'No se pudieron cargar los clientes',
              message: '${_loadError!}\nDesliza hacia abajo para reintentar.',
            )
          else if (_isLoading && _clients.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (clients.isEmpty)
            const _EmptyState(
              icon: Icons.person_search_rounded,
              title: 'No encontramos clientes',
              message: 'Prueba otra búsqueda o registra un cliente nuevo.',
            )
          else
            ...clients.map(
              (client) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ClientCard(
                  client: client,
                  onEdit: () => _openEditor(client: client),
                  onDelete: () => _deleteClient(client),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.onEdit,
    required this.onDelete,
  });

  final PostalClient client;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFFEAF1FC),
                  child: Text(
                    client.name.trim().isEmpty
                        ? '?'
                        : client.name.trim()[0].toUpperCase(),
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _navyDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${client.documentType} ${client.documentNumber}',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _RolePill(role: client.role),
                PopupMenuButton<String>(
                  onSelected: (value) =>
                      value == 'edit' ? onEdit() : onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                  ],
                ),
              ],
            ),
            const Divider(height: 19),
            _InfoLine(icon: Icons.phone_outlined, text: client.phone),
            const SizedBox(height: 7),
            _InfoLine(icon: Icons.mail_outline_rounded, text: client.email),
            const SizedBox(height: 7),
            _InfoLine(icon: Icons.location_on_outlined, text: client.address),
            const SizedBox(height: 7),
            Row(
              children: [
                const Icon(Icons.fingerprint, size: 15, color: _muted),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    client.id,
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1FC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        role,
        style: const TextStyle(
          fontSize: 10,
          color: _navy,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class ShipmentsPage extends StatelessWidget {
  const ShipmentsPage({required this.store, super.key});

  final SerpostStore store;

  Future<void> _createShipment(BuildContext context) async {
    if (store.clients.length < 2) {
      _showMessage(
        context,
        'Registra al menos dos clientes primero.',
        error: true,
      );
      return;
    }
    final draft = await showDialog<_ShipmentDraft>(
      context: context,
      builder: (_) => ShipmentEditorDialog(
        clients: store.clients,
        maxWeight: store.rules.maxWeight,
      ),
    );
    if (draft == null || !context.mounted) return;
    try {
      store.addShipment(
        senderId: draft.senderId,
        recipientId: draft.recipientId,
        origin: draft.origin,
        destination: draft.destination,
        content: draft.content,
        service: draft.service,
        weight: draft.weight,
      );
      _showMessage(context, 'Envío creado y tarifa calculada.');
    } on ArgumentError catch (error) {
      _showMessage(context, error.message.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        _PageHeading(
          title: 'Envíos',
          subtitle: 'Registro de paquetes y cálculo de tarifa.',
          action: FilledButton.icon(
            onPressed: () => _createShipment(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Crear'),
          ),
        ),
        const SizedBox(height: 16),
        if (store.shipments.isEmpty)
          const _EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Aún no hay envíos',
            message: 'Crea el primer envío para iniciar el flujo postal.',
          )
        else
          ...store.shipments.map(
            (shipment) => Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: _ShipmentCard(shipment: shipment),
            ),
          ),
      ],
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({required this.shipment});

  final PostalShipment shipment;

  @override
  Widget build(BuildContext context) {
    final status = shipment.guideCode != null
        ? shipment.trackingStatus ?? 'Guía emitida'
        : shipment.isPaid
        ? 'Pagado · falta guía'
        : 'Pendiente de pago';
    final statusColor = shipment.guideCode != null
        ? _green
        : shipment.isPaid
        ? _navy
        : const Color(0xFF9A5B1D);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    shipment.id,
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _StatusPill(label: status, color: statusColor),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${shipment.senderName}  →  ${shipment.recipientName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _navyDark,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            _InfoLine(
              icon: Icons.route_outlined,
              text: '${shipment.origin}  →  ${shipment.destination}',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _DetailChip(label: shipment.service),
                _DetailChip(label: '${shipment.weight.toStringAsFixed(1)} kg'),
                _DetailChip(label: shipment.content),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  _money(shipment.quote.total),
                  style: const TextStyle(
                    color: _navyDark,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const Spacer(),
                if (shipment.guideCode != null)
                  Text(
                    shipment.guideCode!,
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class RatesPaymentsPage extends StatefulWidget {
  const RatesPaymentsPage({required this.store, super.key});

  final SerpostStore store;

  @override
  State<RatesPaymentsPage> createState() => _RatesPaymentsPageState();
}

class _RatesPaymentsPageState extends State<RatesPaymentsPage> {
  final TextEditingController _weightController = TextEditingController(
    text: '2.5',
  );
  String _service = 'Personal';

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _registerPayment(PostalShipment shipment) async {
    final method = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Registrar pago',
                style: TextStyle(
                  color: _navyDark,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${shipment.id} · ${_money(shipment.quote.total)}',
                style: const TextStyle(color: _muted),
              ),
              const SizedBox(height: 12),
              for (final method in ['Efectivo', 'Tarjeta', 'Transferencia'])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.payments_outlined, color: _navy),
                  title: Text(method),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pop(context, method),
                ),
            ],
          ),
        ),
      ),
    );
    if (method == null || !mounted) return;
    try {
      widget.store.registerPayment(shipment.id, method);
      _showMessage(context, 'Pago registrado. Ya puedes emitir la guía.');
    } on StateError catch (error) {
      _showMessage(context, error.message.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final weight = double.tryParse(_weightController.text.replaceAll(',', '.'));
    final validWeight =
        weight != null && weight > 0 && weight <= widget.store.rules.maxWeight;
    final quote = validWeight
        ? widget.store.rules.calculate(weight: weight, service: _service)
        : null;
    final pending = widget.store.shipments
        .where((shipment) => !shipment.isPaid)
        .toList();
    final paid = widget.store.shipments
        .where((shipment) => shipment.isPaid)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        const _PageHeading(
          title: 'Tarifas y boletas',
          subtitle: 'Cotiza el servicio y registra cobros.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.calculate_rounded, color: _navy),
                    SizedBox(width: 9),
                    Text(
                      'Cotizador postal',
                      style: TextStyle(
                        color: _navyDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Peso (kg)',
                          suffixText: 'kg',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _service,
                        decoration: const InputDecoration(
                          labelText: 'Servicio',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Personal',
                            child: Text('Personal'),
                          ),
                          DropdownMenuItem(
                            value: 'Empresarial',
                            child: Text('Empresarial'),
                          ),
                          DropdownMenuItem(
                            value: 'Expreso',
                            child: Text('Expreso'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _service = value);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (!validWeight)
                  Text(
                    'Ingresa un peso mayor que 0 y hasta '
                    '${widget.store.rules.maxWeight.toStringAsFixed(1)} kg.',
                    style: const TextStyle(color: _red, fontSize: 12),
                  )
                else ...[
                  _PriceLine(label: 'Subtotal', amount: quote!.subtotal),
                  const SizedBox(height: 7),
                  _PriceLine(
                    label:
                        'IGV (${(widget.store.rules.taxRate * 100).round()}%)',
                    amount: quote.tax,
                  ),
                  const Divider(height: 20),
                  _PriceLine(
                    label: 'Total estimado',
                    amount: quote.total,
                    emphasized: true,
                  ),
                ],
                const SizedBox(height: 10),
                const Text(
                  'Los valores se calculan con las reglas locales de demostración.',
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        _SectionHeading(
          title: 'Pendientes de pago',
          subtitle: '${pending.length} envíos por cobrar',
        ),
        const SizedBox(height: 10),
        if (pending.isEmpty)
          const _EmptyState(
            icon: Icons.task_alt_rounded,
            title: 'Todo al día',
            message: 'No hay envíos pendientes de pago.',
          )
        else
          ...pending.map(
            (shipment) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _PaymentCard(
                shipment: shipment,
                action: FilledButton.tonalIcon(
                  onPressed: () => _registerPayment(shipment),
                  icon: const Icon(Icons.payments_outlined, size: 17),
                  label: const Text('Cobrar'),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        _SectionHeading(
          title: 'Pagos registrados',
          subtitle: '${paid.length} boletas pagadas',
        ),
        const SizedBox(height: 10),
        if (paid.isEmpty)
          const Text(
            'Los pagos confirmados aparecerán aquí.',
            style: TextStyle(color: _muted, fontSize: 12),
          )
        else
          ...paid.map(
            (shipment) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _PaymentCard(
                shipment: shipment,
                action: _StatusPill(
                  label: shipment.paymentMethod ?? 'Pagado',
                  color: _green,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.shipment, required this.action});

  final PostalShipment shipment;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FC),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.receipt_long_rounded, color: _navy),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shipment.id,
                    style: const TextStyle(
                      color: _navyDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${shipment.recipientName} · ${_money(shipment.quote.total)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            action,
          ],
        ),
      ),
    );
  }
}

class GuidesPage extends StatelessWidget {
  const GuidesPage({required this.store, super.key});

  final SerpostStore store;

  void _issueGuide(BuildContext context, PostalShipment shipment) {
    try {
      store.issueGuide(shipment.id);
      _showMessage(context, 'Guía emitida para ${shipment.id}.');
    } on StateError catch (error) {
      _showMessage(context, error.message.toString(), error: true);
    }
  }

  void _advanceTracking(BuildContext context, PostalShipment shipment) {
    try {
      store.advanceTracking(shipment.id);
      _showMessage(context, 'Estado de seguimiento actualizado.');
    } on StateError catch (error) {
      _showMessage(context, error.message.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidates = store.shipments.where((shipment) => shipment.isPaid);
    final withGuide = candidates.where(
      (shipment) => shipment.guideCode != null,
    );
    final withoutGuide = candidates.where(
      (shipment) => shipment.guideCode == null,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        const _PageHeading(
          title: 'Guías y seguimiento',
          subtitle: 'Emite guías para pagos aprobados y avanza el rastreo.',
        ),
        const SizedBox(height: 17),
        _SectionHeading(
          title: 'Listos para emitir',
          subtitle: '${withoutGuide.length} pagos confirmados sin guía',
        ),
        const SizedBox(height: 10),
        if (withoutGuide.isEmpty)
          const _EmptyState(
            icon: Icons.mark_email_read_outlined,
            title: 'No hay guías pendientes',
            message: 'Los envíos pagados aparecerán aquí para emitir su guía.',
          )
        else
          ...withoutGuide.map(
            (shipment) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GuideCard(
                shipment: shipment,
                action: FilledButton.icon(
                  onPressed: () => _issueGuide(context, shipment),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  label: const Text('Emitir guía'),
                ),
              ),
            ),
          ),
        const SizedBox(height: 15),
        _SectionHeading(
          title: 'Seguimiento',
          subtitle: '${withGuide.length} guías emitidas',
        ),
        const SizedBox(height: 10),
        if (withGuide.isEmpty)
          const Text(
            'Aún no se han emitido guías de seguimiento.',
            style: TextStyle(color: _muted, fontSize: 12),
          )
        else
          ...withGuide.map(
            (shipment) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GuideCard(
                shipment: shipment,
                action: shipment.trackingStatus == 'Entregado'
                    ? const _StatusPill(label: 'Entregado', color: _green)
                    : OutlinedButton.icon(
                        onPressed: () => _advanceTracking(context, shipment),
                        icon: const Icon(Icons.update_rounded, size: 17),
                        label: const Text('Avanzar estado'),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.shipment, required this.action});

  final PostalShipment shipment;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.local_shipping_rounded,
                  color: _navy,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    shipment.id,
                    style: const TextStyle(
                      color: _navyDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (shipment.trackingStatus != null)
                  _StatusPill(
                    label: shipment.trackingStatus!,
                    color: shipment.trackingStatus == 'Entregado'
                        ? _green
                        : _navy,
                  ),
              ],
            ),
            const SizedBox(height: 9),
            _InfoLine(
              icon: Icons.person_outline_rounded,
              text: '${shipment.senderName} → ${shipment.recipientName}',
            ),
            const SizedBox(height: 7),
            _InfoLine(
              icon: Icons.route_outlined,
              text: '${shipment.origin} → ${shipment.destination}',
            ),
            if (shipment.guideCode != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F7FA),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CÓDIGO DE SEGUIMIENTO',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 0.8,
                        color: _muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SelectableText(
                      shipment.guideCode!,
                      style: const TextStyle(
                        fontSize: 14,
                        letterSpacing: 0.6,
                        color: _navy,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ),
      ),
    );
  }
}

class AdminPage extends StatefulWidget {
  const AdminPage({required this.store, super.key});

  final SerpostStore store;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _base;
  late final TextEditingController _perKg;
  late final TextEditingController _tax;
  late final TextEditingController _maxWeight;
  late final TextEditingController _words;

  @override
  void initState() {
    super.initState();
    final rules = widget.store.rules;
    _base = TextEditingController(text: rules.baseRate.toStringAsFixed(2));
    _perKg = TextEditingController(text: rules.ratePerKg.toStringAsFixed(2));
    _tax = TextEditingController(
      text: (rules.taxRate * 100).toStringAsFixed(0),
    );
    _maxWeight = TextEditingController(
      text: rules.maxWeight.toStringAsFixed(1),
    );
    _words = TextEditingController(text: rules.prohibitedWords.join(', '));
  }

  @override
  void dispose() {
    _base.dispose();
    _perKg.dispose();
    _tax.dispose();
    _maxWeight.dispose();
    _words.dispose();
    super.dispose();
  }

  void _saveRules() {
    if (!_formKey.currentState!.validate()) return;
    try {
      widget.store.updateRules(
        baseRate: double.parse(_base.text),
        ratePerKg: double.parse(_perKg.text),
        taxRate: double.parse(_tax.text) / 100,
        maxWeight: double.parse(_maxWeight.text),
        prohibitedWords: _words.text
            .split(',')
            .map((word) => word.trim())
            .where((word) => word.isNotEmpty)
            .toList(),
      );
      _showMessage(context, 'Reglas actualizadas para esta sesión.');
    } on ArgumentError catch (error) {
      _showMessage(context, error.message.toString(), error: true);
    }
  }

  String? _validateNumber(String? value, {required bool allowZero}) {
    final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
    if (parsed == null ||
        !parsed.isFinite ||
        (allowZero ? parsed < 0 : parsed <= 0)) {
      return allowZero ? 'Ingresa un número válido.' : 'Debe ser mayor que 0.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reglas y administración')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
        children: [
          const _PageHeading(
            title: 'Reglas del servicio',
            subtitle: 'Los cambios solo afectan esta sesión de demostración.',
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tarifario y validaciones',
                      style: TextStyle(
                        color: _navyDark,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 15),
                    _NumberField(
                      controller: _base,
                      label: 'Tarifa base (S/)',
                      validator: (value) =>
                          _validateNumber(value, allowZero: true),
                    ),
                    const SizedBox(height: 12),
                    _NumberField(
                      controller: _perKg,
                      label: 'Costo por kg (S/)',
                      validator: (value) =>
                          _validateNumber(value, allowZero: true),
                    ),
                    const SizedBox(height: 12),
                    _NumberField(
                      controller: _tax,
                      label: 'IGV (%)',
                      validator: (value) =>
                          _validateNumber(value, allowZero: true),
                    ),
                    const SizedBox(height: 12),
                    _NumberField(
                      controller: _maxWeight,
                      label: 'Peso máximo (kg)',
                      validator: (value) =>
                          _validateNumber(value, allowZero: false),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _words,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Palabras restringidas',
                        hintText: 'Separadas por coma',
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saveRules,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Guardar reglas'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_outlined, color: _green),
              title: const Text(
                'Integración de clientes con el backend',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Otros módulos todavía usan datos locales de demostración.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ClientEditorDialog extends StatefulWidget {
  const ClientEditorDialog({this.client, super.key});

  final PostalClient? client;

  @override
  State<ClientEditorDialog> createState() => _ClientEditorDialogState();
}

class _ClientEditorDialogState extends State<ClientEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _document;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _email;
  late String _documentType;
  late String _role;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    _document = TextEditingController(text: client?.documentNumber ?? '');
    _name = TextEditingController(text: client?.name ?? '');
    _phone = TextEditingController(text: client?.phone ?? '');
    _address = TextEditingController(text: client?.address ?? '');
    _email = TextEditingController(text: client?.email ?? '');
    _documentType = client?.documentType ?? 'DNI';
    _role = client?.role ?? 'Remitente';
  }

  @override
  void dispose() {
    _document.dispose();
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _email.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Campo obligatorio.' : null;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.client == null ? 'Nuevo cliente' : 'Editar cliente'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _documentType,
                decoration: const InputDecoration(
                  labelText: 'Tipo de documento',
                ),
                items: const [
                  DropdownMenuItem(value: 'DNI', child: Text('DNI')),
                  DropdownMenuItem(value: 'RUC', child: Text('RUC')),
                  DropdownMenuItem(
                    value: 'CE',
                    child: Text('Carné de extranjería'),
                  ),
                  DropdownMenuItem(
                    value: 'PASAPORTE',
                    child: Text('Pasaporte'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _documentType = value);
                },
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _document,
                validator: _required,
                decoration: const InputDecoration(
                  labelText: 'N.º de documento',
                ),
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _name,
                validator: _required,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombres y apellidos',
                ),
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono (opcional)',
                ),
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _address,
                validator: _required,
                decoration: const InputDecoration(labelText: 'Dirección'),
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _email,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  if (!value.contains('@')) return 'Ingresa un correo válido.';
                  return null;
                },
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico (opcional)',
                ),
              ),
              const SizedBox(height: 11),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Rol'),
                items: const [
                  DropdownMenuItem(
                    value: 'Remitente',
                    child: Text('Remitente'),
                  ),
                  DropdownMenuItem(
                    value: 'Destinatario',
                    child: Text('Destinatario'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _role = value);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _ClientDraft(
                documentType: _documentType,
                documentNumber: _document.text.trim(),
                name: _name.text.trim(),
                phone: _phone.text.trim(),
                address: _address.text.trim(),
                email: _email.text.trim(),
                role: _role,
              ),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class ShipmentEditorDialog extends StatefulWidget {
  const ShipmentEditorDialog({
    required this.clients,
    required this.maxWeight,
    super.key,
  });

  final List<PostalClient> clients;
  final double maxWeight;

  @override
  State<ShipmentEditorDialog> createState() => _ShipmentEditorDialogState();
}

class _ShipmentEditorDialogState extends State<ShipmentEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _origin;
  late final TextEditingController _destination;
  late final TextEditingController _content;
  late final TextEditingController _weight;
  late String _senderId;
  late String _recipientId;
  String _service = 'Personal';

  @override
  void initState() {
    super.initState();
    _origin = TextEditingController();
    _destination = TextEditingController();
    _content = TextEditingController();
    _weight = TextEditingController(text: '1.0');
    _senderId = widget.clients.first.id;
    _recipientId = widget.clients.length > 1
        ? widget.clients[1].id
        : widget.clients.first.id;
  }

  @override
  void dispose() {
    _origin.dispose();
    _destination.dispose();
    _content.dispose();
    _weight.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Campo obligatorio.' : null;

  String? _validateWeight(String? value) {
    final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return 'Ingresa un peso válido.';
    }
    if (parsed > widget.maxWeight) {
      return 'Máximo ${widget.maxWeight.toStringAsFixed(1)} kg.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Crear envío'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _senderId,
                decoration: const InputDecoration(labelText: 'Remitente'),
                items: widget.clients
                    .map(
                      (client) => DropdownMenuItem(
                        value: client.id,
                        child: Text(
                          client.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _senderId = value);
                },
              ),
              const SizedBox(height: 11),
              DropdownButtonFormField<String>(
                initialValue: _recipientId,
                decoration: const InputDecoration(labelText: 'Destinatario'),
                items: widget.clients
                    .map(
                      (client) => DropdownMenuItem(
                        value: client.id,
                        child: Text(
                          client.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _recipientId = value);
                },
              ),
              if (_senderId == _recipientId) ...[
                const SizedBox(height: 6),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Remitente y destinatario deben ser distintos.',
                    style: TextStyle(color: _red, fontSize: 11),
                  ),
                ),
              ],
              const SizedBox(height: 11),
              TextFormField(
                controller: _origin,
                validator: _required,
                decoration: const InputDecoration(
                  labelText: 'Dirección de origen',
                ),
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _destination,
                validator: _required,
                decoration: const InputDecoration(
                  labelText: 'Dirección de destino',
                ),
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _content,
                validator: _required,
                decoration: const InputDecoration(
                  labelText: 'Contenido declarado',
                ),
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _weight,
                      validator: _validateWeight,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Peso (kg)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _service,
                      decoration: const InputDecoration(labelText: 'Servicio'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Personal',
                          child: Text('Personal'),
                        ),
                        DropdownMenuItem(
                          value: 'Empresarial',
                          child: Text('Empresarial'),
                        ),
                        DropdownMenuItem(
                          value: 'Expreso',
                          child: Text('Expreso'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _service = value);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate() ||
                _senderId == _recipientId) {
              return;
            }
            Navigator.pop(
              context,
              _ShipmentDraft(
                senderId: _senderId,
                recipientId: _recipientId,
                origin: _origin.text.trim(),
                destination: _destination.text.trim(),
                content: _content.text.trim(),
                service: _service,
                weight: double.parse(_weight.text.replaceAll(',', '.')),
              ),
            );
          },
          child: const Text('Crear y cotizar'),
        ),
      ],
    );
  }
}

class _ClientDraft {
  const _ClientDraft({
    required this.documentType,
    required this.documentNumber,
    required this.name,
    required this.phone,
    required this.address,
    required this.email,
    required this.role,
  });

  final String documentType;
  final String documentNumber;
  final String name;
  final String phone;
  final String address;
  final String email;
  final String role;

  Map<String, dynamic> toApiRequest() => PostalClient.apiRequest(
    documentType: documentType,
    documentNumber: documentNumber,
    name: name,
    phone: phone,
    address: address,
    email: email,
    role: role,
  );
}

class _ShipmentDraft {
  const _ShipmentDraft({
    required this.senderId,
    required this.recipientId,
    required this.origin,
    required this.destination,
    required this.content,
    required this.service,
    required this.weight,
  });

  final String senderId;
  final String recipientId;
  final String origin;
  final String destination;
  final String content;
  final String service;
  final double weight;
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: _navyDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 23,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 8), action!],
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            Icon(icon, color: _muted, size: 34),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                color: _navyDark,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _muted),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F4F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _muted, fontSize: 10),
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    required this.label,
    required this.amount,
    this.emphasized = false,
  });

  final String label;
  final double amount;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: emphasized ? _navyDark : _muted,
      fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
      fontSize: emphasized ? 15 : 12,
    );
    return Row(
      children: [
        Text(label, style: style),
        const Spacer(),
        Text(_money(amount), style: style),
      ],
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.validator,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
  }
}

String _money(double amount) => 'S/ ${amount.toStringAsFixed(2)}';

void _showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? _red : _navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
}
