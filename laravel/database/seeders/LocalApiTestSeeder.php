<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use RuntimeException;

class LocalApiTestSeeder extends Seeder
{
    public function run(): void
    {
        if (! app()->environment(['local', 'testing'])) {
            throw new RuntimeException('This development seeder only runs in local/testing.');
        }

        $email = mb_strtolower(trim((string) env('RRHH_TEST_USER_EMAIL')));
        $password = (string) env('RRHH_TEST_USER_PASSWORD');
        if (! filter_var($email, FILTER_VALIDATE_EMAIL) || mb_strlen($password) < 12) {
            throw new RuntimeException('Configure RRHH_TEST_USER_EMAIL and a password of at least 12 characters.');
        }

        foreach (['public.sedes', 'public.cargos', 'public.roles', 'seguridad.credenciales', 'seguridad.intentos_autenticacion'] as $table) {
            if (! Schema::hasTable($table)) {
                throw new RuntimeException("Required table $table is missing.");
            }
        }

        DB::transaction(function () use ($email, $password): void {
            $siteId = DB::table('public.sedes')->where('nombre', 'Sede de desarrollo')->value('id');
            if ($siteId === null) {
                $siteId = DB::table('public.sedes')->insertGetId([
                    'nombre' => 'Sede de desarrollo',
                    'ciudad' => 'Local',
                    'tipo' => 'oficina',
                    'activa' => true,
                ], 'id');
            }
            if (! DB::table('public.cargos')->where('nombre', 'Cargo de desarrollo')->exists()) {
                DB::table('public.cargos')->insert([
                    'nombre' => 'Cargo de desarrollo',
                    'departamento' => 'Desarrollo',
                    'descripcion' => 'Catálogo local para probar el CRUD de trabajadores.',
                    'activo' => true,
                ]);
            }

            $roleId = DB::table('public.roles')->where('nombre', 'ADMIN')->value('id');
            if ($roleId === null) {
                $roleId = DB::table('public.roles')->insertGetId([
                    'nombre' => 'ADMIN',
                    'nivel_acceso' => 100,
                    'descripcion' => 'Administrador local para pruebas API.',
                ], 'id');
            }

            $hash = Hash::make($password);
            $values = [
                'trabajador_id' => null,
                'rol_id' => $roleId,
                'sede_id' => $siteId,
                'correo' => $email,
                'password_hash' => $hash,
                'password_algoritmo' => str_starts_with($hash, '$argon2id$') ? 'argon2id' : 'bcrypt',
                'debe_cambiar_clave' => false,
                'mfa_obligatorio' => false,
                'intentos_fallidos' => 0,
                'bloqueado_hasta' => null,
                'activo' => true,
                'actualizado_en' => now(),
            ];
            $existing = DB::table('seguridad.credenciales')->whereRaw('LOWER(correo) = ?', [$email])->first();
            if ($existing) {
                DB::table('seguridad.credenciales')->where('id', $existing->id)->update($values);
            } else {
                DB::table('seguridad.credenciales')->insert([...$values, 'creado_en' => now()]);
            }
        });
    }
}
