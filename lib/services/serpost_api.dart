import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class SerpostApi {
  SerpostApi({required String baseUrl, http.Client? client})
    : _baseUri = _parseBaseUri(baseUrl),
      _client = client ?? http.Client();

  final Uri _baseUri;
  final http.Client _client;

  static const _timeout = Duration(seconds: 20);

  Uri _clientesUri([String? idCliente]) {
    return _apiUri(['clientes', ?idCliente]);
  }

  Uri _apiUri(List<String> relativePath) {
    final pathSegments = <String>[
      ..._baseUri.pathSegments.where((segment) => segment.isNotEmpty),
      ...relativePath,
    ];
    return _baseUri.replace(pathSegments: pathSegments);
  }

  Future<List<Map<String, dynamic>>> listarEnvios() => _getList(['envios']);

  Future<Map<String, dynamic>> consultarEnvio(String idEnvio) =>
      _getObject(['envios', idEnvio]);

  Future<Map<String, dynamic>> registrarEnvio(Map<String, dynamic> request) =>
      _postObject(['envios'], request, expectedStatus: 201);

  Future<Map<String, dynamic>> calcularTarifa(Map<String, dynamic> request) =>
      _postObject(['tarifas', 'calculos'], request, expectedStatus: 200);

  Future<Map<String, dynamic>> aplicarTarifa(
    String idEnvio,
    Map<String, dynamic> request,
  ) => _putObject(['envios', idEnvio, 'tarifa'], request);

  Future<Map<String, dynamic>> registrarCobro(Map<String, dynamic> request) =>
      _postObject(['cobros'], request, expectedStatus: 201);

  Future<Map<String, dynamic>> consultarCobro(String idCobro) =>
      _getObject(['cobros', idCobro]);

  Future<Map<String, dynamic>> generarGuia(Map<String, dynamic> request) =>
      _postObject(['guias'], request, expectedStatus: 201);

  Future<Map<String, dynamic>> consultarGuia(String codigoGuia) =>
      _getObject(['guias', codigoGuia]);

  Future<Map<String, dynamic>> clasificarEnvio(Map<String, dynamic> request) =>
      _postObject(['clasificaciones'], request, expectedStatus: 202);

  Future<Map<String, dynamic>> asignarRuta(Map<String, dynamic> request) =>
      _postObject(['rutas'], request, expectedStatus: 202);

  Future<Map<String, dynamic>> registrarEntrega(Map<String, dynamic> request) =>
      _postObject(['entregas'], request, expectedStatus: 202);

  Future<Map<String, dynamic>> consultarSolicitud(String idSolicitud) =>
      _getObject(['solicitudes', idSolicitud]);

  Future<Map<String, dynamic>> consultarRuta(String idRuta) =>
      _getObject(['rutas', idRuta]);

  Future<Map<String, dynamic>> consultarEntrega(String idIntento) =>
      _getObject(['entregas', idIntento]);

  Future<Map<String, dynamic>> actualizarEstadoEnvio(
    String codigoGuia,
    Map<String, dynamic> request,
  ) => _postObject(['envios', codigoGuia, 'estados'], request);

  Future<List<Map<String, dynamic>>> consultarHistorialEnvio(
    String codigoGuia,
  ) => _getList(['envios', codigoGuia, 'estados']);

  Future<List<Map<String, dynamic>>> consultarEventosPendientes() =>
      _getList(['eventos']);

  Future<Map<String, dynamic>> publicarEvento(String idEvento) =>
      _postObject(['eventos', idEvento, 'publicar'], const {});

  Future<Map<String, dynamic>> enviarNotificacion(
    Map<String, dynamic> request,
  ) => _postObject(['notificaciones'], request, expectedStatus: 202);

  Future<Map<String, dynamic>> consultarNotificacion(String idNotificacion) =>
      _getObject(['notificaciones', idNotificacion]);

  Future<List<Map<String, dynamic>>> _getList(List<String> path) async {
    final response = await _send(
      () => _client.get(_apiUri(path), headers: _headers),
    );
    _requireStatus(response, 200);
    final json = _decodeJson(response);
    if (json is! List) {
      throw const FormatException('Se esperaba una lista en la respuesta.');
    }
    return json.map(_asJsonObject).toList(growable: false);
  }

  Future<Map<String, dynamic>> _getObject(List<String> path) async {
    final response = await _send(
      () => _client.get(_apiUri(path), headers: _headers),
    );
    _requireStatus(response, 200);
    return _decodeObject(response);
  }

  Future<Map<String, dynamic>> _postObject(
    List<String> path,
    Map<String, dynamic> request, {
    int expectedStatus = 200,
  }) async {
    final response = await _send(
      () => _client.post(
        _apiUri(path),
        headers: _jsonHeaders,
        body: jsonEncode(request),
      ),
    );
    _requireStatus(response, expectedStatus);
    return _decodeObject(response);
  }

  Future<Map<String, dynamic>> _putObject(
    List<String> path,
    Map<String, dynamic> request, {
    int expectedStatus = 200,
  }) async {
    final response = await _send(
      () => _client.put(
        _apiUri(path),
        headers: _jsonHeaders,
        body: jsonEncode(request),
      ),
    );
    _requireStatus(response, expectedStatus);
    return _decodeObject(response);
  }

  Map<String, dynamic> _asJsonObject(dynamic value) {
    if (value is! Map) {
      throw const FormatException('Un elemento no tiene formato JSON válido.');
    }
    return Map<String, dynamic>.from(value);
  }

  static Uri _parseBaseUri(String baseUrl) {
    final uri = Uri.parse(baseUrl);
    if ((uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError.value(
        baseUrl,
        'baseUrl',
        'Debe ser una URL HTTP(S) sin parámetros ni fragmento.',
      );
    }
    return uri;
  }

  Future<List<Map<String, dynamic>>> listarClientes() async {
    final response = await _send(
      () => _client.get(_clientesUri(), headers: _headers),
    );
    _requireStatus(response, 200);

    final json = _decodeJson(response);
    if (json is! List) {
      throw const FormatException('Se esperaba una lista de clientes.');
    }

    return json.map(_asJsonObject).toList(growable: false);
  }

  Future<Map<String, dynamic>> consultarCliente(String idCliente) async {
    final response = await _send(
      () => _client.get(_clientesUri(idCliente), headers: _headers),
    );
    _requireStatus(response, 200);
    return _decodeObject(response);
  }

  Future<Map<String, dynamic>> registrarCliente(
    Map<String, dynamic> request,
  ) async {
    final response = await _send(
      () => _client.post(
        _clientesUri(),
        headers: _jsonHeaders,
        body: jsonEncode(request),
      ),
    );
    _requireStatus(response, 201);
    return _decodeObject(response);
  }

  Future<Map<String, dynamic>> actualizarCliente(
    String idCliente,
    Map<String, dynamic> request,
  ) async {
    final response = await _send(
      () => _client.put(
        _clientesUri(idCliente),
        headers: _jsonHeaders,
        body: jsonEncode(request),
      ),
    );
    _requireStatus(response, 200);
    return _decodeObject(response);
  }

  Future<void> eliminarCliente(String idCliente) async {
    final response = await _send(
      () => _client.delete(_clientesUri(idCliente), headers: _headers),
    );
    _requireStatus(response, 204);
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on http.ClientException catch (error) {
      throw ApiConnectionException(error.message);
    } on TimeoutException {
      throw const ApiConnectionException(
        'El backend tardó demasiado en responder.',
      );
    }
  }

  Map<String, String> get _headers => const {'Accept': 'application/json'};

  Map<String, String> get _jsonHeaders => const {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  dynamic _decodeJson(http.Response response) {
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    final json = _decodeJson(response);
    if (json is! Map) {
      throw const FormatException('Se esperaba un objeto JSON de cliente.');
    }
    return Map<String, dynamic>.from(json);
  }

  void _requireStatus(http.Response response, int expectedStatus) {
    if (response.statusCode != expectedStatus) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  void close() {
    _client.close();
  }
}

class ApiException implements Exception {
  const ApiException(this.statusCode, [this.responseBody = '']);

  final int statusCode;
  final String responseBody;

  @override
  String toString() {
    final body = responseBody.trim();
    return body.isEmpty
        ? 'La API respondió con HTTP $statusCode.'
        : 'La API respondió con HTTP $statusCode: $body';
  }
}

class ApiConnectionException implements Exception {
  const ApiConnectionException(this.message);

  final String message;

  @override
  String toString() => 'No se pudo conectar con el backend: $message';
}

typedef ClientesApi = SerpostApi;
