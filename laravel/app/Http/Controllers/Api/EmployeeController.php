<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class EmployeeController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = $this->queryBuilder();
        $siteId = $request->attributes->get('rrhh_site_id');
        if ($siteId !== null) {
            $query->where('t.sede_id', $siteId);
        }

        return response()->json(['data' => $query]);
    }

    public function mine(Request $request): JsonResponse
    {
        $workerId = $request->attributes->get('rrhh_worker_id');
        abort_if($workerId === null, 403, 'La cuenta EMPLEADOS no está vinculada a un trabajador.');
        $worker = $this->query()->firstWhere('id', $workerId);
        abort_if($worker === null, 404, 'El expediente del empleado no existe.');

        return response()->json(['data' => $worker]);
    }

    public function updateMine(Request $request): JsonResponse
    {
        $workerId = $request->attributes->get('rrhh_worker_id');
        abort_if($workerId === null, 403, 'La cuenta EMPLEADOS no está vinculada a un trabajador.');

        $validated = $request->validate([
            'telefono' => ['sometimes', 'nullable', 'string', 'max:30'],
            'email' => ['sometimes', 'nullable', 'email', 'max:120'],
        ]);
        if (array_key_exists('email', $validated) && $validated['email'] !== null) {
            $duplicate = DB::table('public.trabajadores')
                ->whereRaw('LOWER(correo) = ?', [mb_strtolower($validated['email'])])
                ->where('id', '<>', $workerId)
                ->exists();
            abort_if($duplicate, 422, 'El correo ya está asociado a otro trabajador.');
        }
        $values = [];
        if (array_key_exists('telefono', $validated)) $values['telefono'] = $validated['telefono'];
        if (array_key_exists('email', $validated)) $values['correo'] = $validated['email'];
        abort_if($values === [], 422, 'No se enviaron campos permitidos para actualizar.');

        DB::table('public.trabajadores')->where('id', $workerId)->update($values);

        return response()->json(['data' => $this->query()->firstWhere('id', $workerId)]);
    }

    public function show(int $employee): JsonResponse
    {
        $siteId = request()->attributes->get('rrhh_site_id');
        $query = $this->queryBuilder()->where('t.id', $employee);
        if ($siteId !== null) {
            $query->where('t.sede_id', $siteId);
        }
        $row = $query->get()->map(static fn (object $item): array => self::mapRow($item))->first();

        abort_if($row === null, 404, 'Trabajador no encontrado.');

        return response()->json(['data' => $row]);
    }

    public function store(Request $request): JsonResponse
    {
        abort_unless($this->canWrite(), 403, 'No tiene permiso para modificar trabajadores.');
        $validated = $request->validate([
            'sede_id' => ['required', 'integer', \Illuminate\Validation\Rule::exists('sedes', 'id')],
            'code' => ['required', 'string', 'max:50'],
            'cedula' => ['required', 'string', 'max:25'],
            'rif' => ['nullable', 'string', 'max:25'],
            'nombres' => ['required', 'string', 'max:100'],
            'apellidos' => ['required', 'string', 'max:100'],
            'fecha_nacimiento' => ['nullable', 'date'],
            'email' => ['nullable', 'email', 'max:120'],
            'telefono' => ['nullable', 'string', 'max:30'],
            'status' => ['required', 'string', 'max:25'],
            'activo' => ['sometimes', 'boolean'],
        ]);

        if (DB::table('public.trabajadores')->where('codigo_biometrico', $validated['code'])->exists()) {
            return response()->json(['message' => 'El código biométrico ya está registrado.'], 422);
        }

        $siteId = $request->attributes->get('rrhh_site_id');
        if ($siteId !== null && (int) $validated['sede_id'] !== $siteId) {
            return response()->json(['message' => 'No puede crear trabajadores fuera de su sede.'], 403);
        }
        $id = DB::table('public.trabajadores')->insertGetId([
            ...$this->toDatabase($validated),
            'creado_en' => now(),
        ], 'id');

        return response()->json(['data' => $this->query()->firstWhere('id', $id)], 201);
    }

    public function update(Request $request, int $employee): JsonResponse
    {
        abort_unless($this->canWrite(), 403, 'No tiene permiso para modificar trabajadores.');
        abort_unless(DB::table('public.trabajadores')->where('id', $employee)->exists(), 404, 'Trabajador no encontrado.');
        $siteId = request()->attributes->get('rrhh_site_id');
        if ($siteId !== null) {
            abort_unless(DB::table('public.trabajadores')->where('id', $employee)->where('sede_id', $siteId)->exists(), 403, 'No puede modificar trabajadores de otra sede.');
        }

        $validated = $request->validate([
            'sede_id' => ['sometimes', 'required', 'integer', \Illuminate\Validation\Rule::exists('sedes', 'id')],
            'code' => ['sometimes', 'required', 'string', 'max:50'],
            'cedula' => ['sometimes', 'required', 'string', 'max:25'],
            'rif' => ['nullable', 'string', 'max:25'],
            'nombres' => ['sometimes', 'required', 'string', 'max:100'],
            'apellidos' => ['sometimes', 'required', 'string', 'max:100'],
            'fecha_nacimiento' => ['nullable', 'date'],
            'email' => ['nullable', 'email', 'max:120'],
            'telefono' => ['nullable', 'string', 'max:30'],
            'status' => ['sometimes', 'required', 'string', 'max:25'],
            'activo' => ['sometimes', 'boolean'],
        ]);

        if (isset($validated['code']) && DB::table('public.trabajadores')
            ->where('codigo_biometrico', $validated['code'])
            ->where('id', '<>', $employee)
            ->exists()) {
            return response()->json(['message' => 'El código biométrico ya está registrado.'], 422);
        }

        $siteId = request()->attributes->get('rrhh_site_id');
        if ($siteId !== null && isset($validated['sede_id']) && (int) $validated['sede_id'] !== $siteId) {
            return response()->json(['message' => 'No puede transferir trabajadores fuera de su sede.'], 403);
        }
        $siteId = request()->attributes->get('rrhh_site_id');
        if ($siteId !== null && isset($validated['sede_id']) && (int) $validated['sede_id'] !== $siteId) {
            return response()->json(['message' => 'No puede transferir trabajadores fuera de su sede.'], 403);
        }
        DB::table('public.trabajadores')->where('id', $employee)->update(
            $this->toDatabase($validated),
        );

        return response()->json(['data' => $this->query()->firstWhere('id', $employee)]);
    }

    public function destroy(int $employee): JsonResponse
    {
        abort_unless($this->canWrite(), 403, 'No tiene permiso para modificar trabajadores.');
        $siteId = request()->attributes->get('rrhh_site_id');
        $query = DB::table('public.trabajadores')->where('id', $employee);
        if ($siteId !== null) {
            $query->where('sede_id', $siteId);
        }
        $updated = $query
            ->where('id', $employee)
            ->update(['activo' => false, 'estatus' => 'Inactivo']);

        abort_if($updated === 0, 404, 'Trabajador no encontrado.');

        return response()->json(['message' => 'Trabajador desactivado.']);
    }

    private function canWrite(): bool
    {
        $credential = \Illuminate\Support\Facades\Auth::guard('web')->user();
        $role = mb_strtoupper((string) ($credential?->rol?->nombre ?? ''));

        return in_array('write', config('security.role_permissions.'.$role, []), true);
    }

    private function query(): \Illuminate\Support\Collection
    {
        return $this->queryBuilder()->get()
            ->map(static fn (object $row): array => self::mapRow($row));
    }

    private function queryBuilder(): \Illuminate\Database\Query\Builder
    {
        return DB::table('public.trabajadores as t')
            ->leftJoin('public.sedes as s', 's.id', '=', 't.sede_id')
            ->leftJoin('public.contratos as ct', function ($join): void {
                $join->on('ct.trabajador_id', '=', 't.id')
                    ->where('ct.estado', '=', 'activo');
            })
            ->leftJoin('public.cargos as c', 'c.id', '=', 'ct.cargo_id')
            ->select(
                't.id',
                't.codigo_biometrico as code',
                't.cedula',
                't.rif',
                't.nombres',
                't.apellidos',
                't.correo as email',
                't.telefono',
                't.estatus',
                't.activo',
                't.sede_id',
                's.nombre as sede',
                'ct.fecha_inicio as start_date',
                'c.id as cargo_id',
                'c.nombre as position',
                'c.departamento',
            )
            ->orderBy('t.apellidos')
            ->orderBy('t.nombres');
    }

    private static function mapRow(object $row): array
    {
        return [
                'id' => (int) $row->id,
                'code' => $row->code,
                'cedula' => $row->cedula,
                'rif' => $row->rif,
                'name' => trim($row->nombres.' '.$row->apellidos),
                'nombres' => $row->nombres,
                'apellidos' => $row->apellidos,
                'email' => $row->email,
                'telefono' => $row->telefono,
                'status' => $row->activo ? $row->estatus : 'Inactivo',
                'active' => (bool) $row->activo,
                'start_date' => $row->start_date,
                'cargo_id' => $row->cargo_id,
                'position' => $row->position,
                'department' => $row->departamento,
                'sede_id' => (int) $row->sede_id,
                'sede' => $row->sede,
            ];
    }

    private function toDatabase(array $values): array
    {
        $columns = [
            'sede_id' => 'sede_id',
            'code' => 'codigo_biometrico',
            'cedula' => 'cedula',
            'rif' => 'rif',
            'nombres' => 'nombres',
            'apellidos' => 'apellidos',
            'fecha_nacimiento' => 'fecha_nacimiento',
            'email' => 'correo',
            'telefono' => 'telefono',
            'status' => 'estatus',
            'activo' => 'activo',
        ];
        $result = [];
        foreach ($columns as $input => $column) {
            if (array_key_exists($input, $values)) {
                $result[$column] = $values[$input];
            }
        }
        return $result;
    }
}
