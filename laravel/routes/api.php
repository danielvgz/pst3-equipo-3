<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CatalogController;
use App\Http\Controllers\Api\EmployeeController;
use Illuminate\Support\Facades\Route;

Route::get('/health', fn () => response()->json(['status' => 'ok']));

Route::middleware('web')->prefix('auth')->group(function (): void {
    Route::get('/csrf', [AuthController::class, 'csrf']);
    Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:login');
    Route::post('/verify-mfa', [AuthController::class, 'verifyMfa'])->middleware('throttle:login');
    Route::get('/me', [AuthController::class, 'me'])->middleware('auth');
    Route::post('/change-password', [AuthController::class, 'changePassword'])->middleware('auth');
    Route::post('/logout', [AuthController::class, 'logout'])->middleware('auth');
});

Route::middleware(['web', 'auth'])->prefix('v1')->group(function (): void {
    Route::get('/catalogos/trabajadores', [CatalogController::class, 'workerOptions'])
        ->middleware('rrhh.permission:read_all');
    Route::get('/trabajadores', [EmployeeController::class, 'index'])
        ->middleware('rrhh.permission:read_all');
    Route::get('/mi-expediente', [EmployeeController::class, 'mine'])
        ->middleware('rrhh.permission:read_own');
    Route::patch('/mi-expediente', [EmployeeController::class, 'updateMine'])
        ->middleware('rrhh.permission:update_own');
    Route::get('/trabajadores/{employee}', [EmployeeController::class, 'show'])
        ->middleware('rrhh.permission:read_all');
    Route::middleware('rrhh.permission:write')->group(function (): void {
        Route::post('/trabajadores', [EmployeeController::class, 'store']);
        Route::put('/trabajadores/{employee}', [EmployeeController::class, 'update']);
        Route::patch('/trabajadores/{employee}', [EmployeeController::class, 'update']);
        Route::delete('/trabajadores/{employee}', [EmployeeController::class, 'destroy']);
    });

    // Compatibility route is limited to roles allowed to read every worker.
    Route::get('/employees', [EmployeeController::class, 'index'])
        ->middleware('rrhh.permission:read_all');
});
