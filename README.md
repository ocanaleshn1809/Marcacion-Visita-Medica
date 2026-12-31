# Mercurius

Aplicación Flutter para gestionar entradas y salidas de visitas médicas.

## Ejecutar

La API se configura con `API_BASE_URL`. El valor predeterminado es:

```bash
https://staging-back.interactivecore.app/api/v1
```

Para usar otro entorno sin modificar el código:

```bash
flutter run --dart-define=API_BASE_URL=https://servidor.example/api/v1
```

## Avisar que hay una versión nueva

1. Sube la versión en `pubspec.yaml` y en `AppConfig.appVersion` (una prueba
   revisa que coincidan), compila y publica el APK. Fírmalo siempre con la
   misma clave: con otra, Android no lo instala encima.
2. En las variables del backend de Interactive Core:
   - `MOBILE_APP_VERSION`: la versión publicada. Quien tenga una anterior ve un
     aviso pequeño una sola vez y un botón para actualizar en la pantalla
     principal.
   - `MOBILE_APP_DOWNLOAD_URL`: enlace `https` de descarga.
   - `MOBILE_APP_MIN_VERSION`: solo si es urgente. Las versiones anteriores a
     esta no pueden seguir sin actualizar.
3. Reinicia el backend. La app consulta `GET /mobile-app/version` al abrir, al
   volver a ella y cada 5 minutos. Con las variables vacías no avisa nada.

## Módulo disponible

- Login mediante `POST /auth/login`.
- Selección de unidad y rol mediante `POST /auth/select-unit/`.
- Token almacenado con almacenamiento seguro del dispositivo.
- Opción para recordar el usuario y restaurar su sesión.
- Cierre de sesión mediante `POST /auth/logout`.
- Visitas del día mediante `GET /medical-visits`.
- Inicio y finalización local de visita con hora y coordenadas GPS.

La marcación de la visita aún no se envía al backend; al finalizar se presenta
un resumen local de los datos capturados.
