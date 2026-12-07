import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:serpost_mobile/services/serpost_api.dart';

void main() {
  group('ClientesApi', () {
    test(
      'uses the backend routes and success statuses for postal workflows',
      () async {
        const shipmentId = '8d4f9a2c-0e3b-4f61-9c72-5a1b3d7e8f90';
        final requests = <String>[];
        final api = ClientesApi(
          baseUrl: 'http://localhost:8081',
          client: MockClient((request) async {
            requests.add('${request.method} ${request.url.path}');
            final status = switch ('${request.method} ${request.url.path}') {
              'POST /envios' => 201,
              'POST /tarifas/calculos' => 200,
              'PUT /envios/$shipmentId/tarifa' => 200,
              'POST /cobros' => 201,
              'POST /guias' => 201,
              'POST /clasificaciones' => 202,
              _ => 404,
            };
            return http.Response('{}', status);
          }),
        );

        await api.registrarEnvio({'contenido': 'Documentos'});
        await api.calcularTarifa({'linea_negocio': 'Encomienda'});
        await api.aplicarTarifa(shipmentId, {'moneda': 'PEN'});
        await api.registrarCobro({'id_envio': shipmentId});
        await api.generarGuia({'id_envio': shipmentId});
        await api.clasificarEnvio({'codigo_guia': 'SP123'});

        expect(requests, [
          'POST /envios',
          'POST /tarifas/calculos',
          'PUT /envios/$shipmentId/tarifa',
          'POST /cobros',
          'POST /guias',
          'POST /clasificaciones',
        ]);
        api.close();
      },
    );

    test('lists clients from the backend', () async {
      final api = ClientesApi(
        baseUrl: 'http://localhost:8080',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.toString(), 'http://localhost:8080/clientes');
          return http.Response(
            jsonEncode([
              {'idCliente': 'abc', 'nombre': 'Ana'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(await api.listarClientes(), [
        {'idCliente': 'abc', 'nombre': 'Ana'},
      ]);
      api.close();
    });

    test('uses the request JSON and created status when registering', () async {
      final api = ClientesApi(
        baseUrl: 'http://localhost:8080/api/',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.toString(), 'http://localhost:8080/api/clientes');
          expect(request.headers['content-type'], 'application/json');
          expect(jsonDecode(request.body), {'nombre': 'Ana'});
          return http.Response(
            jsonEncode({'idCliente': 'abc', 'nombre': 'Ana'}),
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(await api.registrarCliente({'nombre': 'Ana'}), {
        'idCliente': 'abc',
        'nombre': 'Ana',
      });
      api.close();
    });

    test('uses the client UUID for detail and update routes', () async {
      const id = 'd864df5f-3e54-45a2-a66c-a411b2248f11';
      final api = ClientesApi(
        baseUrl: 'http://localhost:8080',
        client: MockClient((request) async {
          if (request.method == 'GET') {
            expect(request.url.path, '/clientes/$id');
            return http.Response(
              jsonEncode({'id_cliente': id, 'nombres': 'Ana Pérez'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }

          expect(request.method, 'PUT');
          expect(request.url.path, '/clientes/$id');
          expect(jsonDecode(request.body), {'nombres': 'Ana Juarez'});
          return http.Response(
            jsonEncode({'id_cliente': id, 'estado': 'actualizado'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect((await api.consultarCliente(id))['nombres'], 'Ana Pérez');
      expect(
        (await api.actualizarCliente(id, {'nombres': 'Ana Juarez'}))['estado'],
        'actualizado',
      );
      api.close();
    });

    test('does not parse the empty delete response', () async {
      final api = ClientesApi(
        baseUrl: 'http://localhost:8080',
        client: MockClient((request) async {
          expect(request.method, 'DELETE');
          expect(request.url.path, '/clientes/abc');
          return http.Response('', 204);
        }),
      );

      await expectLater(api.eliminarCliente('abc'), completes);
      api.close();
    });

    test('reports unexpected HTTP statuses', () async {
      final api = ClientesApi(
        baseUrl: 'http://localhost:8080',
        client: MockClient((_) async => http.Response('', 500)),
      );

      await expectLater(
        api.listarClientes(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            500,
          ),
        ),
      );
      api.close();
    });
  });
}
