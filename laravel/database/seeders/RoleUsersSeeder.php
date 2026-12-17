<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use RuntimeException;

class RoleUsersSeeder extends Seeder
{
    private const USERS = [
        'RRHH' => ['email' => 'RRHH_USER_EMAIL', 'password' => 'RRHH_USER_PASSWORD', 'level' => 80],
        'DIRECCION' => ['email' => 'DIRECCION_USER_EMAIL', 'password' => 'DIRECCION_USER_PASSWORD', 'level' => 40],
        'EMPLEADOS' => ['email' => 'EMPLEADOS_USER_EMAIL', 'password' => 'EMPLEADOS_USER_PASSWORD', 'level' => 10],
    ];

    public function run(): void
    {
        if (! app()->environment(['local', 'testing'])) {
            throw new RuntimeException('RoleUsersSeeder is restricted to local/testing.');
        }
        foreach (['public.roles', 'public.trabajadores', 'seguridad.credenciales'] as $table) {
            if (! Schema::hasTable($table)) {
                throw new RuntimeException("Required RRHH table $table is missing.");
            }
        }

        foreach (self::USERS as $role => $configuration) {
            $email = trim((string) env($configuration['email']));
            $password = (string) env($configuration['password']);
            if ($email === '' && $password === '') {
                continue;
            }
            if (! filter_var($email, FILTER_VALIDATE_EMAIL) || mb_strlen($password) < 12) {
                throw new RuntimeException("Set a valid {$configuration['email']} and {$configuration['password']} (at least 12 characters) in .env.");
            }
        }

        $roleIds = [];
        DB::transaction(function () use (&$roleIds): void {
            foreach (self::USERS as $role => $configuration) {
                $roleId = DB::table('public.roles')->whereRaw('UPPER(nombre) = ?', [$role])->value('id');
                if ($roleId === null) {
                    $roleId = DB::table('public.roles')->insertGetId([
                        'nombre' => $role,
                        'nivel_acceso' => $configuration['level'],
                        'descripcion' => $this->roleDescription($role),
                    ], 'id');
                } else {
                    DB::table('public.roles')->where('id', $roleId)->update([
                        'nivel_acceso' => $configuration['level'],
                        'descripcion' => $this->roleDescription($role),
                    ]);
                }
                $roleIds[$role] = $roleId;
            }

            foreach (self::USERS as $role => $configuration) {
                $email = mb_strtolower(trim((string) env($configuration['email'])));
                $password = (string) env($configuration['password']);
                if ($email === '' && $password === '') {
                    continue;
                }

                $workerId = $this->workerIdFor($role, $email);
                $hash = Hash::make($password);
                $values = [
                    'trabajador_id' => $workerId,
                    'rol_id' => $roleIds[$role],
                    'sede_id' => $workerId === null ? null : DB::table('public.trabajadores')->where('id', $workerId)->value('sede_id'),
                    'correo' => $email,
                    'password_hash' => $hash,
                    'password_algoritmo' => str_starts_with($hash, '$argon2id$') ? 'argon2id' : 'bcrypt',
                    'debe_cambiar_clave' => true,
                    'mfa_obligatorio' => (bool) env('ROLE_USERS_MFA_REQUIRED', false),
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
            }
        });
    }

    private function workerIdFor(string $role, string $email): ?int
    {
        if ($role !== 'EMPLEADOS') {
            return null;
        }

        $workerId = DB::table('public.trabajadores')->whereRaw('LOWER(correo) = ?', [$email])->value('id');
        if ($workerId !== null) {
            return (int) $workerId;
        }

        $siteId = DB::table('public.sedes')->where('nombre', 'Sede de desarrollo')->value('id');
        if ($siteId === null) {
            $siteId = DB::table('public.sedes')->insertGetId([
                'nombre' => 'Sede de desarrollo',
                'ciudad' => 'Local',
                'tipo' => 'oficina',
                'activa' => true,
            ], 'id');
        }

        return (int) DB::table('public.trabajadores')->insertGetId([
            'sede_id' => $siteId,
            'codigo_biometrico' => $this->uniqueWorkerCode((string) env('EMPLEADOS_USER_CODE', 'DEV-EMPLEADO-001')),
            'cedula' => (string) env('EMPLEADOS_USER_CEDULA', 'DEV-EMPLEADO-001'),
            'nombres' => (string) env('EMPLEADOS_USER_NOMBRES', 'Empleado'),
            'apellidos' => (string) env('EMPLEADOS_USER_APELLIDOS', 'Desarrollo'),
            'correo' => $email,
            'estatus' => 'Activo',
            'activo' => true,
            'creado_en' => now(),
        ], 'id');
    }

    private function uniqueWorkerCode(string $preferred): string
    {
        if (! DB::table('public.trabajadores')->where('codigo_biometrico', $preferred)->exists()) {
            return $preferred;
        }

        return $preferred.'-'.substr(bin2hex(random_bytes(4)), 0, 8);
    }

    private function roleDescription(string $role): string
    {
        return match ($role) {
            'RRHH' => 'Gestiona trabajadores y catálogos de recursos humanos.',
            'DIRECCION' => 'Consulta información y reportes de recursos humanos.',
            default => 'Consulta sus propios datos y servicios de empleado.',
        };
    }
}
