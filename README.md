# RRHH Admin

Prototipo multiplataforma de una aplicación de gestión de recursos humanos, creado con Flutter.

## Módulos incluidos

- Pantalla de inicio con correo, contraseña y código TOTP.
- Tablero con indicadores, asistencia semanal, solicitudes y cumpleaños.
- Fichas de empleados con búsqueda, filtros y operaciones locales para crear, editar, consultar y eliminar.
- Organización, asistencia, nómina, vacaciones y permisos, reclutamiento, desempeño y capacitación, reportes y configuración.
- Listas y formularios móviles para empleados, contratos, documentos, cargos, sucursales, turnos, marcaciones, ausencias y solicitudes.
- Usuarios, perfiles, permisos, auditoría, perfil personal, seguridad y recuperación de contraseña.
- Navegación adaptable a móvil y escritorio.
- En Android, consentimiento biométrico y clave P-256 no exportable en Keystore, protegida por biometría fuerte para cada firma.
- Marcaciones de prueba firmadas con la clave del dispositivo, con ubicación capturada al marcar y guardado cifrado localmente.

## Requisitos para marcaciones reales

El inicio de sesión usa la API Laravel y las credenciales de `seguridad.credenciales`. La app mantiene la cookie de sesión en almacenamiento seguro, envía el token CSRF y solicita el TOTP solo si la cuenta lo requiere. La opción **Entrar en modo demostración** sigue siendo una sesión local no autenticada, limitada al tablero, reportes y la pantalla informativa de marcación.

**Probar marcación local** permite probar en Android el enrolamiento biométrico y guardar eventos firmados en el almacenamiento cifrado del teléfono. Es una prueba no autenticada: no identifica al trabajador, no valida la geocerca, no se sincroniza y no escribe en `db_pst.sql`. La ubicación solo se solicita al intentar marcar. La app no guarda plantillas de huella o rostro.

La autenticación está conectada, pero los módulos de RRHH y marcaciones todavía no tienen endpoints de datos; sus operaciones siguen siendo demostrativas/locales. No conectes Flutter directamente a PostgreSQL ni consideres los eventos locales como marcaciones oficiales. La API debe validar en el servidor las firmas, permisos, geocerca y horarios antes de aceptar marcaciones.

Los demás módulos y sus datos siguen siendo prototipos locales. Nómina y reportes no sustituyen cálculos legales ni sistemas contables.

## Conectar con Laravel

Inicia Laravel para que el emulador Android pueda acceder al servidor:

```powershell
Set-Location 'C:\laragon\www\rrhh-template_auth\api'
php artisan serve --host=0.0.0.0 --port=8000
```

En otra terminal, desde esta carpeta:

```powershell
flutter run --dart-define=RRHH_API_BASE_URL=http://10.0.2.2:8000/api
```

`10.0.2.2` apunta al equipo anfitrión desde el emulador Android. En un teléfono físico, usa la IP local del equipo en `RRHH_API_BASE_URL` y permite el puerto 8000 en el firewall. HTTP está habilitado solo en el manifiesto de depuración; producción debe usar HTTPS. El cliente nativo no requiere CORS.

## Ejecutar

```shell
flutter pub get
flutter run
```
