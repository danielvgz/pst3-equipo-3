<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureRrhhPermission
{
    public function handle(Request $request, Closure $next, string $permission = 'read'): Response
    {
        $credential = $request->user();
        $role = mb_strtoupper((string) ($credential?->rol?->nombre ?? ''));
        $rolePermissions = config('security.role_permissions', []);
        $allowed = $rolePermissions[$role] ?? [];

        if (! in_array($permission, $allowed, true)) {
            return response()->json(['message' => 'No tiene permiso para realizar esta operación.'], 403);
        }

        if ($role === 'RRHH' && $credential?->sede_id !== null) {
            $request->attributes->set('rrhh_site_id', (int) $credential->sede_id);
        }

        if (in_array($permission, ['read_own', 'update_own'], true)) {
            if ($role !== 'EMPLEADOS' || $credential?->trabajador_id === null) {
                return response()->json(['message' => 'La cuenta no tiene un trabajador vinculado.'], 403);
            }
            $request->attributes->set('rrhh_worker_id', (int) $credential->trabajador_id);
        }

        return $next($request);
    }
}
