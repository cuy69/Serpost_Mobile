# SERPOST Mobile

Aplicación Flutter para Android con una interfaz móvil inspirada en el sistema
de gestión postal compartido como referencia.

## Módulos

- Inicio con resumen y accesos rápidos.
- Registro, búsqueda, edición y eliminación de clientes.
- Registro y consulta de envíos.
- Cálculo y aplicación de tarifas, cobros y consulta de boletas.
- Emisión y consulta de guías.
- Clasificación, asignación de rutas, entregas y trazabilidad logística.
- Herramientas, pruebas de conexión de solo lectura y vista de arquitectura.
- Configuración local de tarifas, IGV, peso máximo y palabras restringidas.

## Conexión con el backend

Los módulos operativos consultan y registran datos mediante la API REST de
Spring Boot. La URL base se configura con `SERPOST_API_BASE_URL`; por defecto usa
`http://100.100.93.87:8081`. Para crear el APK con otra dirección:

```powershell
flutter build apk --release --dart-define=SERPOST_API_BASE_URL=http://IP_O_NOMBRE_TAILSCALE:PUERTO
```

El teléfono y el servidor deben estar conectados al mismo tailnet de Tailscale,
y las reglas de acceso deben permitir el puerto del backend. La app usa HTTP,
por lo que el servicio debe mantenerse dentro del túnel Tailscale; antes de
exponerlo fuera del tailnet, configura HTTPS y autenticación JWT en el backend.
Las pestañas de prueba consultan `/clientes` y `/envios` y no escriben datos.

Inicio consulta los conteos de Clientes y Envíos y actualiza las métricas
automáticamente cada 30 segundos; también puedes deslizar hacia abajo o usar
el botón de actualizar. Las métricas de tarifa se calculan a partir de
`tarifa_total` devuelto por el backend. La configuración de reglas desde el
icono de ajustes sigue siendo local y no modifica el tarifario del servidor.

## Ejecutar y probar

```powershell
flutter pub get
flutter test
flutter run
```

Para generar una APK de lanzamiento:

```powershell
flutter build apk --release
```

El APK se genera en
`build\app\outputs\flutter-apk\app-release.apk`.
