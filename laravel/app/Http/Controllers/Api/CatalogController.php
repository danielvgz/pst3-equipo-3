<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;

class CatalogController extends Controller
{
    public function workerOptions(): JsonResponse
    {
        return response()->json([
            'data' => [
                'sedes' => DB::table('public.sedes')->where('activa', true)->orderBy('nombre')->get(['id', 'nombre']),
                'cargos' => DB::table('public.cargos')->where('activo', true)->orderBy('nombre')->get(['id', 'nombre', 'departamento']),
            ],
        ]);
    }
}
