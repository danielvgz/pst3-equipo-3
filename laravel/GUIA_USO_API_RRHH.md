# Guía de uso de la API RRHH

Esta guía corresponde al backend que está en `E:\U.P.T.P J.J Montilla\PNFI\Trayecto III\Semestre V\PTP339\laravel`. La web se sirve desde `C:\laragon\www\rrhh-template_auth\rrhh-template`; Flutter desde `PTP339\App_mobile_flutter_apk\flutter_application_1`.

## 1. Servicios y URL

Con Docker Compose, la configuración actual usa:

| Servicio | URL / puerto |
|---|---|
| Frontend web | `http://localhost:8083/login.html` |
| API Laravel | `http://localhost:8082/api` |
| Salud de Laravel | `http://localhost:8082/api/health` |
| PostgreSQL desde Windows | `localhost:5433` |
| PostgreSQL desde Laravel Compose | `db:5432` |
| Base de datos de RRHH | `db_pst_III` |
| Admin local de pruebas | Se crea con el seeder optativo de desarrollo |

El puerto `8083` sirve la plantilla HTML de `C:\laragon\www\rrhh-template_auth\rrhh-template` y proxy de `/api/*` hacia Laravel. Así el navegador web usa el mismo origen para HTML y API, cookies de sesión y CSRF. El puerto host `5433` evita chocar con el PostgreSQL de Laragon en `5432`.

El contenedor anterior `laravel-db-1` y el volumen `laravel_pgdata` son independientes. La nueva API usa el volumen `rrhh_api_pgdata`; no borres ninguno con `docker compose down -v` si necesitas conservar sus datos.

## 2. Levantar y comprobar la API

Desde PowerShell:

```powershell
Set-Location 'E:\U.P.T.P J.J Montilla\PNFI\Trayecto III\Semestre V\PTP339\laravel'
docker compose config --quiet
docker compose up -d --build
docker compose ps -a
Invoke-RestMethod http://localhost:8082/api/health
Invoke-WebRequest http://localhost:8083/login.html
```

El primer inicio realiza, en este orden:

1. `db` espera a que PostgreSQL esté saludable.
2. `schema-init` crea `db_pst_III` si falta e importa `db_pst.sql` únicamente si no encuentra `public.sedes`.
3. `migrate` registra las migraciones auxiliares de Laravel y adopta las 18 tablas RRHH existentes.
4. `app`, `queue`, `web` y `frontend` arrancan después de la migración exitosa.

Confirma esquema y migraciones:

```powershell
docker compose exec db psql -U postgres -d db_pst_III -c "select current_database();"
docker compose exec db psql -U postgres -d db_pst_III -c "select table_schema, count(*) from information_schema.tables where table_schema in ('public','seguridad') group by table_schema;"
docker compose exec app php artisan route:list --path=api
docker compose logs migrate
```

`/api/health` solo confirma que responde Laravel; no prueba la conexión SQL. Los comandos `migrate:fresh`, `db:wipe` y `docker compose down -v` pueden destruir datos. No los uses para una base que quieras conservar.

## 3. Crear la cuenta local para pruebas

El SQL crea roles, credenciales y trabajadores, pero no trae usuarios ni contraseñas. El seeder de desarrollo crea un rol `ADMIN`, una sede/cargo de desarrollo si faltan y la credencial indicada en `.env`. **Solo funciona si `APP_ENV=local` y si la contraseña tiene al menos 12 caracteres.** No es alta administrativa de producción y debe cambiarse antes de cualquier publicación.

En `laravel/.env`, configura `RRHH_TEST_USER_EMAIL` y `RRHH_TEST_USER_PASSWORD` con valores propios y locales. No publiques ese archivo ni reutilices esa clave. Luego ejecuta:

```powershell
docker compose --profile dev-seed run --rm api-seed
```

El comando vuelve a asignar la contraseña configurada a esa credencial si ya existe; evita ejecutarlo sobre una cuenta real. No hay contraseñas universales ni credenciales de demostración cargadas por defecto.

La clave `APP_KEY` y la clave MFA (`MFA_ENCRYPTION_KEY`) se crean y conservan en `storage/app/docker-keys.env` dentro del volumen `rrhh_storage`. No elimines ese volumen mientras existan factores TOTP cifrados que deban seguir leyéndose. Para producción real, establece claves persistentes desde un gestor de secretos antes del primer arranque; la clave MFA debe ser una clave independiente de 32 bytes compatible con el formato `base64:...`.

## 4. Sesión, CSRF y login

La API utiliza **sesión de servidor con cookie HttpOnly**, no access tokens Bearer ni tokens personales. Flutter persiste la cookie en almacenamiento seguro. Para solicitudes que escriben, el cliente conserva esa cookie, solicita CSRF para la sesión y envía `X-CSRF-TOKEN`. Nunca almacenes contraseñas, secretos TOTP o cookies en `localStorage`.

Endpoints disponibles:

| Método | Ruta | Acceso / finalidad |
|---|---|---|
| `GET` | `/api/health` | Público, estado de la API. |
| `GET` | `/api/auth/csrf` | Público, inicia/recupera sesión y devuelve `{token}`. |
| `POST` | `/api/auth/login` | Público, JSON `{email,password}`; responde usuario o HTTP 202 `{mfa_required:true}`. |
| `POST` | `/api/auth/verify-mfa` | Sesión con MFA pendiente; JSON `{code}` de seis dígitos. |
| `GET` | `/api/auth/me` | Sesión autenticada, devuelve identidad. |
| `POST` | `/api/auth/change-password` | Sesión autenticada; `password` y `password_confirmation`. |
| `POST` | `/api/auth/logout` | Sesión autenticada, CSRF obligatorio. |

Laravel aplica límite de intentos, bloquea cuentas tras repetidos fallos y registra eventos de autenticación. Si la cuenta exige MFA, utiliza el código TOTP actual de su autenticador. `123456` no es un código general.

### Ejemplo de consola PowerShell

Desde PowerShell, guarda cookie de sesión en memoria con `WebRequestSession`; solicita el CSRF otra vez después del login porque Laravel regenera la sesión:

```powershell
$api = 'http://localhost:8083/api'
$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$headers = @{ Accept = 'application/json' }

$csrf = Invoke-RestMethod "$api/auth/csrf" -Headers $headers -WebSession $session
$credentials = @{
  email = 'el-correo-configurado-en-env'
  password = 'la-clave-configurada-en-env'
} | ConvertTo-Json

$login = Invoke-RestMethod "$api/auth/login" -Method Post `
  -Headers (@{ Accept = 'application/json'; 'X-CSRF-TOKEN' = $csrf.token }) `
  -ContentType 'application/json' -Body $credentials -WebSession $session
$login

$csrf = Invoke-RestMethod "$api/auth/csrf" -Headers $headers -WebSession $session
$csrf.token
Invoke-RestMethod "$api/auth/me" -Headers $headers -WebSession $session
```

Si el login devuelve `mfa_required`, conserva el mismo `$session`, solicita CSRF y completa el reto:

```powershell
$csrf = Invoke-RestMethod "$api/auth/csrf" -Headers $headers -WebSession $session
$totp = @{ code = 'CODIGO_TOTP_ACTUAL' } | ConvertTo-Json
Invoke-RestMethod "$api/auth/verify-mfa" -Method Post `
  -Headers (@{ Accept = 'application/json'; 'X-CSRF-TOKEN' = $csrf.token }) `
  -ContentType 'application/json' -Body $totp -WebSession $session
```

No imprimas ni compartas cookies o contraseñas. No hay un token estático que generar con Artisan; usa la sesión/cookie y CSRF descritos.

## 5. CRUD de trabajadores

La API implementa CRUD de trabajadores sobre `public.trabajadores`, con sede/cargo desde los catálogos PostgreSQL. Estas escrituras requieren sesión y rol `ADMIN`/`ADMINISTRADOR` (o `nivel_acceso >= 80`). El resto de roles puede consultar, pero recibe HTTP `403` si intenta escribir.

| Método | Ruta | Función |
|---|---|---|
| `GET` | `/api/v1/catalogos/trabajadores` | Lista sedes y cargos activos para los formularios. |
| `GET` | `/api/v1/trabajadores` | Lista trabajadores. |
| `GET` | `/api/v1/trabajadores/{id}` | Consulta un trabajador. |
| `POST` | `/api/v1/trabajadores` | Crea trabajador. |
| `PUT` / `PATCH` | `/api/v1/trabajadores/{id}` | Actualiza campos permitidos. |
| `DELETE` | `/api/v1/trabajadores/{id}` | Baja lógica, conserva el registro y marca `activo=false`. |

Campos de alta admitidos: `sede_id`, `code`, `cedula`, `rif`, `nombres`, `apellidos`, `fecha_nacimiento`, `email`, `telefono`, `status`, `activo`. La combinación de cargo/contrato no se crea en este formulario porque el alta de relaciones requiere flujo propio.

PowerShell: primero autentícate con el ejemplo anterior; después:

```powershell
$csrf = Invoke-RestMethod "$api/auth/csrf" -Headers $headers -WebSession $session
$catalogos = Invoke-RestMethod "$api/v1/catalogos/trabajadores" -Headers $headers -WebSession $session
$sedeId = $catalogos.data.sedes[0].id

$worker = @{
  sede_id = $sedeId
  code = 'BIO-LOCAL-001'
  cedula = 'V-12345678'
  nombres = 'Ana'
  apellidos = 'Pérez'
  status = 'Activo'
  activo = $true
} | ConvertTo-Json

$created = Invoke-RestMethod "$api/v1/trabajadores" -Method Post `
  -Headers (@{ Accept = 'application/json'; 'X-CSRF-TOKEN' = $csrf.token }) `
  -ContentType 'application/json' -Body $worker -WebSession $session
$workerId = $created.data.id

$csrf = Invoke-RestMethod "$api/auth/csrf" -Headers $headers -WebSession $session
$changes = @{ telefono = '04140000000' } | ConvertTo-Json
Invoke-RestMethod "$api/v1/trabajadores/$workerId" -Method Put `
  -Headers (@{ Accept = 'application/json'; 'X-CSRF-TOKEN' = $csrf.token }) `
  -ContentType 'application/json' -Body $changes -WebSession $session

$csrf = Invoke-RestMethod "$api/auth/csrf" -Headers $headers -WebSession $session
Invoke-RestMethod "$api/v1/trabajadores/$workerId" -Method Delete `
  -Headers (@{ Accept = 'application/json'; 'X-CSRF-TOKEN' = $csrf.token }) `
  -ContentType 'application/json' -Body '{}' -WebSession $session
```

El campo `code` se persiste como `codigo_biometrico`; `DELETE` es baja lógica. La lista web Flutter y HTML se alimenta de esta API. La plantilla muestra crear/editar/desactivar para trabajadores; Flutter ofrece las mismas operaciones en su pantalla de trabajadores.

## 6. Web, Flutter, emulador y teléfono Wi-Fi

- Web: `http://localhost:8083/login.html`; el HTML y `/api` usan mismo origen mediante proxy Nginx.
- Web `js/config.js`: usa por defecto `window.location.origin + '/api'`; `demoMode` está apagado.
- Flutter Android Emulator: base `http://10.0.2.2:8082/api`.
- Flutter escritorio en la PC: `http://localhost:8082/api`.
- Teléfono físico: compila con la IP LAN del PC:

```powershell
flutter build apk --debug --no-pub --dart-define=RRHH_API_BASE_URL=http://192.168.1.20:8082/api
```

Sustituye la IP del ejemplo. La PC y el teléfono deben estar en la misma Wi-Fi; permite TCP 8082 en Firewall de Windows para la red privada. Comprueba primero en el teléfono `http://192.168.1.20:8082/api/health`. HTTP plano es solo para desarrollo en LAN; para redes externas utiliza HTTPS.

## 7. Pruebas y alcance restante

En `PTP339\laravel`:

```powershell
docker compose exec app php artisan route:list --path=api
docker compose exec db psql -U postgres -d db_pst_III -c "select count(*) from public.trabajadores;"
```

La suite Laravel se ejecuta en target de prueba con vendor dev y SQLite en memoria; `flutter test` y `flutter analyze` se ejecutan desde la carpeta Flutter. El APK de este workspace puede fallar si Flutter Gradle intenta leer una ruta de proyecto con espacios; compílalo desde ruta temporal corta si reaparece `IndexOutOfBoundsException`.

CRUD implementado: **trabajadores**. Los módulos de contratos, horarios, marcaciones, nómina, vacaciones, candidatos, documentos, roles y permisos todavía no tienen endpoints CRUD completos. No interpretes botones de esos módulos como persistencia PostgreSQL hasta que se implementen sus rutas, validaciones y autorización del lado del servidor. La app Flutter aún no sincroniza marcaciones biométricas con la tabla `public.marcaciones`.
