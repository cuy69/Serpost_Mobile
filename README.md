# SERPOST Mobile

Aplicación Flutter para Android con una interfaz móvil inspirada en el sistema
de gestión postal compartido como referencia.

## Módulos

- Inicio con resumen y accesos rápidos.
- Registro, búsqueda, edición y eliminación de clientes.
- Creación de envíos con validación de peso y contenido y cálculo de tarifa.
- Cotizador, registro de pagos de demostración y consulta de boletas.
- Emisión de guías para envíos pagados y actualización del seguimiento.
- Configuración local de tarifas, IGV, peso máximo y palabras restringidas.

## Modo actual

La app funciona en modo demo local con datos de ejemplo. Los cambios se guardan
solo en memoria y se pierden al cerrar la app; todavía no está conectada al
backend REST de escritorio. Para conectar un teléfono real, el backend debe
tener una dirección accesible desde la red del teléfono; `localhost` no apunta
a la PC desde Android.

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
