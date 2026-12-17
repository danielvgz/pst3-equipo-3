<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class ApiFoundationTest extends TestCase
{
    public function test_health_endpoint_returns_json_and_security_headers(): void
    {
        $this->getJson('/api/health')->assertOk()->assertExactJson(['status' => 'ok'])
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertHeader('X-Frame-Options', 'DENY')
            ->assertHeader('Cache-Control', 'no-store, private');
    }

    public function test_login_validation_uses_json_errors(): void
    {
        $this->postJson('/api/auth/login', [])->assertUnprocessable()
            ->assertJsonStructure(['message', 'errors' => ['email', 'password']]);
    }

    public function test_csrf_endpoint_returns_a_session_token(): void
    {
        $this->getJson('/api/auth/csrf')->assertOk()->assertJsonStructure(['token']);
    }

    public function test_passwords_use_argon2id_hashes(): void
    {
        $hash = Hash::make('UnitTestPassword7!');
        $this->assertStringStartsWith('$argon2id$', $hash);
        $this->assertTrue(Hash::check('UnitTestPassword7!', $hash));
    }

    public function test_login_creates_server_session_for_active_credential(): void
    {
        $this->createAuthenticationSchema();
        $this->seedCredential('persona@empresa.com', false);
        $this->postJson('/api/auth/login', [
            'email' => 'direccion@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk()->assertJsonPath('user.email', 'persona@empresa.com')
            ->assertJsonPath('user.name', 'Eva Trabajadora')->assertJsonPath('user.role', 'RRHH');
        $this->getJson('/api/auth/me')->assertOk()->assertJsonPath('user.email', 'persona@empresa.com');
    }

    public function test_initial_password_must_be_changed_before_session_access(): void
    {
        $this->createAuthenticationSchema();
        $this->seedCredential('temporal@empresa.com', true);
        $this->postJson('/api/auth/login', [
            'email' => 'temporal@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk()->assertJsonPath('user.must_change_password', true);
        $this->getJson('/api/auth/me')->assertForbidden();
        $this->postJson('/api/auth/change-password', [
            'password' => 'NewPassword8!', 'password_confirmation' => 'NewPassword8!',
        ])->assertOk();
        $this->getJson('/api/auth/me')->assertOk();
        $this->assertTrue(Hash::check('NewPassword8!', (string) DB::table('seguridad.credenciales')->where('correo', 'temporal@empresa.com')->value('password_hash')));
    }

    public function test_mfa_required_login_verifies_and_consumes_totp_step(): void
    {
        $this->createAuthenticationSchema();
        $this->seedCredential('mfa@empresa.com', false, true);
        $key = random_bytes(32);
        $nonce = random_bytes(12);
        $tag = '';
        $secret = 'JBSWY3DPEHPK3PXP';
        $ciphertext = openssl_encrypt($secret, 'aes-256-gcm', $key, OPENSSL_RAW_DATA, $nonce, $tag);
        $this->assertIsString($ciphertext);
        config(['security.mfa_encryption_key' => 'base64:'.base64_encode($key)]);
        DB::table('seguridad.totp_factores')->insert([
            'credencial_id' => 1, 'secreto_cifrado' => $ciphertext.$tag, 'nonce' => $nonce,
            'version_clave' => 1, 'algoritmo' => 'SHA1', 'digitos' => 6, 'periodo_segundos' => 30,
            'confirmado_en' => now(), 'activo' => true, 'creado_en' => now(),
        ]);
        $this->postJson('/api/auth/login', [
            'email' => 'mfa@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertStatus(202)->assertJson(['mfa_required' => true]);
        $code = $this->totpCode($secret, intdiv(time(), 30));
        $this->postJson('/api/auth/verify-mfa', ['code' => $code])->assertOk()->assertJsonPath('user.email', 'mfa@empresa.com');
        $this->getJson('/api/auth/me')->assertOk();
        $this->postJson('/api/auth/verify-mfa', ['code' => $code])->assertUnprocessable();
    }

    public function test_workers_read_requires_session_and_returns_database_rows(): void
    {
        $this->getJson('/api/v1/trabajadores')->assertUnauthorized();
        $this->createAuthenticationSchema();
        $this->seedCredential('direccion@empresa.com', false);
        DB::table('public.roles')->where('id', 1)->update(['nombre' => 'DIRECCION', 'nivel_acceso' => 40]);
        DB::table('public.sedes')->insert(['id' => 1, 'nombre' => 'Sede central']);
        DB::table('public.cargos')->insert(['id' => 1, 'nombre' => 'Analista', 'departamento' => 'RRHH']);
        DB::table('public.trabajadores')->insert([
            'id' => 2, 'sede_id' => 1, 'codigo_biometrico' => 'BIO-002', 'cedula' => 'V-12345678',
            'nombres' => 'Ana', 'apellidos' => 'Pérez', 'estatus' => 'Activo', 'activo' => true,
        ]);
        DB::table('public.contratos')->insert([
            'id' => 1, 'trabajador_id' => 2, 'cargo_id' => 1, 'fecha_inicio' => '2025-01-10', 'estado' => 'activo',
        ]);
        $this->postJson('/api/auth/login', [
            'email' => 'persona@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk();
        $this->getJson('/api/v1/trabajadores')->assertOk()
            ->assertJsonPath('data.0.code', 'BIO-002')
            ->assertJsonPath('data.0.name', 'Ana Pérez')
            ->assertJsonPath('data.0.sede', 'Sede central')
            ->assertJsonPath('data.0.position', 'Analista');
    }

    public function test_rrhh_role_can_manage_workers_and_uses_database(): void
    {
        $this->createAuthenticationSchema();
        $this->seedCredential('rrhh@empresa.com', false);
        DB::table('public.roles')->where('id', 1)->update(['nombre' => 'RRHH', 'nivel_acceso' => 80]);
        DB::table('public.sedes')->insert(['id' => 1, 'nombre' => 'Sede central']);
        DB::table('seguridad.credenciales')->where('correo', 'rrhh@empresa.com')->update(['sede_id' => 1]);
        DB::table('public.cargos')->insert(['id' => 1, 'nombre' => 'Analista', 'departamento' => 'RRHH']);
        $this->postJson('/api/auth/login', [
            'email' => 'rrhh@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk();
        $created = $this->postJson('/api/v1/trabajadores', [
            'sede_id' => 1, 'code' => 'BIO-CRUD-1', 'cedula' => 'V-87654321',
            'nombres' => 'Laura', 'apellidos' => 'García', 'status' => 'Activo',
        ])->assertCreated()->assertJsonPath('data.name', 'Laura García');
        $id = $created->json('data.id');
        $this->putJson("/api/v1/trabajadores/$id", ['telefono' => '04141234567'])
            ->assertOk()->assertJsonPath('data.telefono', '04141234567');
        $this->getJson("/api/v1/trabajadores/$id")->assertOk()->assertJsonPath('data.code', 'BIO-CRUD-1');
        $this->deleteJson("/api/v1/trabajadores/$id")->assertOk()->assertJsonPath('message', 'Trabajador desactivado.');
        $row = DB::table('public.trabajadores')->where('id', $id)->first();
        $this->assertFalse((bool) $row->activo);
        $this->assertSame('Inactivo', $row->estatus);
    }

    public function test_non_admin_role_cannot_write_workers(): void
    {
        $this->createAuthenticationSchema();
        $this->seedCredential('direccion@empresa.com', false);
        DB::table('public.roles')->where('id', 1)->update(['nombre' => 'DIRECCION', 'nivel_acceso' => 40]);
        $this->postJson('/api/auth/login', [
            'email' => 'direccion@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk();
        $this->postJson('/api/v1/trabajadores', [])->assertForbidden();
    }

    public function test_direction_role_can_read_workers_but_cannot_write(): void
    {
        $this->createAuthenticationSchema();
        $this->seedCredential('direccion@empresa.com', false);
        DB::table('public.roles')->where('id', 1)->update(['nombre' => 'DIRECCION', 'nivel_acceso' => 40]);
        DB::table('public.sedes')->insert(['id' => 1, 'nombre' => 'Sede central']);
        DB::table('public.trabajadores')->insert([
            'id' => 2, 'sede_id' => 1, 'codigo_biometrico' => 'BIO-DIR-1', 'cedula' => 'V-11112222',
            'nombres' => 'Luis', 'apellidos' => 'Dirección', 'estatus' => 'Activo', 'activo' => true,
        ]);
        $this->postJson('/api/auth/login', [
            'email' => 'direccion@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk();
        $this->getJson('/api/v1/trabajadores')->assertOk()->assertJsonPath('data.0.code', 'BIO-DIR-1');
        $this->postJson('/api/v1/trabajadores', [])->assertForbidden();
    }

    public function test_employee_role_can_only_read_and_update_own_profile(): void
    {
        $this->createAuthenticationSchema();
        DB::table('public.roles')->where('id', 1)->update(['nombre' => 'EMPLEADOS', 'nivel_acceso' => 10]);
        DB::table('public.sedes')->insert(['id' => 1, 'nombre' => 'Sede central']);
        DB::table('public.trabajadores')->insert([
            'id' => 2, 'sede_id' => 1, 'codigo_biometrico' => 'BIO-EMP-1', 'cedula' => 'V-33334444',
            'nombres' => 'Marta', 'apellidos' => 'Empleada', 'estatus' => 'Activo', 'activo' => true,
        ]);
        DB::table('seguridad.credenciales')->insert([
            'id' => 2, 'trabajador_id' => 2, 'rol_id' => 1, 'correo' => 'empleada@empresa.com',
            'password_hash' => Hash::make('InitialPassword7!'), 'password_algoritmo' => 'argon2id',
            'debe_cambiar_clave' => false, 'mfa_obligatorio' => false, 'intentos_fallidos' => 0,
            'activo' => true, 'creado_en' => now(),
        ]);
        $this->postJson('/api/auth/login', [
            'email' => 'empleada@empresa.com', 'password' => 'InitialPassword7!',
        ])->assertOk();
        $this->getJson('/api/v1/mi-expediente')->assertOk()->assertJsonPath('data.id', 2);
        $this->getJson('/api/v1/trabajadores')->assertForbidden();
        $this->patchJson('/api/v1/mi-expediente', ['telefono' => '04140001111'])
            ->assertOk()->assertJsonPath('data.telefono', '04140001111');
        $this->patchJson('/api/v1/mi-expediente', ['estatus' => 'Inactivo'])->assertUnprocessable();
    }

    public function test_cors_preflight_allows_configured_origin_with_credentials(): void
    {
        $this->withHeaders([
            'Origin' => 'http://localhost:8083',
            'Access-Control-Request-Method' => 'POST',
            'Access-Control-Request-Headers' => 'content-type,x-csrf-token',
        ])->options('/api/auth/login')
            ->assertHeader('Access-Control-Allow-Origin', 'http://localhost:8083')
            ->assertHeader('Access-Control-Allow-Credentials', 'true');
    }

    private function createAuthenticationSchema(): void
    {
        DB::statement("ATTACH DATABASE ':memory:' AS seguridad");
        DB::statement("ATTACH DATABASE ':memory:' AS public");
        DB::statement('CREATE TABLE public.roles (id INTEGER PRIMARY KEY, nombre TEXT NOT NULL, nivel_acceso INTEGER NOT NULL, descripcion TEXT)');
        DB::statement('CREATE TABLE public.sedes (id INTEGER PRIMARY KEY, nombre TEXT NOT NULL)');
        DB::statement('CREATE TABLE public.cargos (id INTEGER PRIMARY KEY, nombre TEXT NOT NULL, departamento TEXT)');
        DB::statement('CREATE TABLE public.contratos (id INTEGER PRIMARY KEY, trabajador_id INTEGER NOT NULL, cargo_id INTEGER NOT NULL, fecha_inicio TEXT, estado TEXT NOT NULL)');
        DB::statement('CREATE TABLE public.trabajadores (id INTEGER PRIMARY KEY, sede_id INTEGER, codigo_biometrico TEXT, cedula TEXT, rif TEXT, fecha_nacimiento TEXT, nombres TEXT NOT NULL, apellidos TEXT NOT NULL, correo TEXT, telefono TEXT, estatus TEXT, activo INTEGER DEFAULT 1, creado_en TEXT, actualizado_en TEXT)');
        DB::statement('CREATE TABLE seguridad.credenciales (id INTEGER PRIMARY KEY AUTOINCREMENT, trabajador_id INTEGER, rol_id INTEGER NOT NULL, sede_id INTEGER, correo TEXT NOT NULL, password_hash TEXT NOT NULL, password_algoritmo TEXT NOT NULL, debe_cambiar_clave INTEGER NOT NULL, mfa_obligatorio INTEGER NOT NULL, intentos_fallidos INTEGER NOT NULL, bloqueado_hasta TEXT, ultimo_acceso TEXT, activo INTEGER NOT NULL, creado_en TEXT NOT NULL, actualizado_en TEXT)');
        DB::statement('CREATE TABLE seguridad.intentos_autenticacion (id INTEGER PRIMARY KEY AUTOINCREMENT, credencial_id INTEGER, correo_intentado TEXT, dispositivo_id INTEGER, factor TEXT NOT NULL, exito INTEGER NOT NULL, motivo_fallo TEXT, ip_origen TEXT, fecha TEXT NOT NULL)');
        DB::statement('CREATE TABLE seguridad.totp_factores (id INTEGER PRIMARY KEY AUTOINCREMENT, credencial_id INTEGER NOT NULL, secreto_cifrado BLOB NOT NULL, nonce BLOB NOT NULL, version_clave INTEGER NOT NULL, algoritmo TEXT NOT NULL, digitos INTEGER NOT NULL, periodo_segundos INTEGER NOT NULL, ultimo_paso_usado INTEGER, confirmado_en TEXT, activo INTEGER NOT NULL, creado_en TEXT NOT NULL, revocado_en TEXT)');
        DB::table('public.roles')->insert(['id' => 1, 'nombre' => 'RRHH', 'nivel_acceso' => 1]);
        DB::table('public.trabajadores')->insert([
            'id' => 1, 'sede_id' => null, 'codigo_biometrico' => 'BIO-001', 'cedula' => 'V-00000000',
            'nombres' => 'Eva', 'apellidos' => 'Trabajadora', 'estatus' => 'Activo', 'activo' => true,
        ]);
    }

    private function seedCredential(string $email, bool $mustChangePassword, bool $mfaRequired = false): void
    {
        DB::table('seguridad.credenciales')->insert([
            'trabajador_id' => 1, 'rol_id' => 1, 'correo' => $email,
            'password_hash' => Hash::make('InitialPassword7!'), 'password_algoritmo' => 'argon2id',
            'debe_cambiar_clave' => $mustChangePassword, 'mfa_obligatorio' => $mfaRequired,
            'intentos_fallidos' => 0, 'activo' => true, 'creado_en' => now(),
        ]);
    }

    private function totpCode(string $base32Secret, int $step): string
    {
        $alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
        $bits = '';
        foreach (str_split($base32Secret) as $character) {
            $bits .= str_pad(decbin(strpos($alphabet, $character)), 5, '0', STR_PAD_LEFT);
        }
        $key = '';
        foreach (str_split($bits, 8) as $byte) {
            if (strlen($byte) === 8) $key .= chr(bindec($byte));
        }
        $counter = pack('N2', intdiv($step, 0x100000000), $step % 0x100000000);
        $digest = hash_hmac('sha1', $counter, $key, true);
        $offset = ord($digest[19]) & 0x0F;
        $binary = ((ord($digest[$offset]) & 0x7F) << 24) | (ord($digest[$offset + 1]) << 16) | (ord($digest[$offset + 2]) << 8) | ord($digest[$offset + 3]);
        return str_pad((string) ($binary % 1_000_000), 6, '0', STR_PAD_LEFT);
    }
}
