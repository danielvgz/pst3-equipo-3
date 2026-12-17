<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\AuthService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\Rules\Password;

class AuthController extends Controller
{
    public function csrf(Request $request): JsonResponse
    {
        return response()->json(['token' => $request->session()->token()]);
    }

    public function login(Request $request, AuthService $auth): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'email', 'max:120'],
            'password' => ['required', 'string', 'max:128'],
        ]);
        $result = $auth->login($validated['email'], $validated['password'], $request);

        return response()->json($result, ! empty($result['mfa_required']) ? 202 : 200);
    }

    public function verifyMfa(Request $request, AuthService $auth): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['required', 'regex:/^\d{6}$/'],
        ]);

        return response()->json($auth->verifyMfa($validated['code'], $request));
    }

    public function me(): JsonResponse
    {
        $credential = Auth::guard('web')->user();
        if ($credential->debe_cambiar_clave) {
            return response()->json(['message' => 'Debe cambiar la contraseña inicial antes de continuar.'], 403);
        }
        $credential->loadMissing(['trabajador', 'rol']);

        return response()->json([
            'user' => [
                'id' => $credential->getKey(),
                'email' => $credential->correo,
                'name' => trim(($credential->trabajador?->nombres ?? '').' '.($credential->trabajador?->apellidos ?? ''))
                    ?: $credential->correo,
                'role' => $credential->rol?->nombre ?? 'SIN_ROL',
                'must_change_password' => (bool) $credential->debe_cambiar_clave,
            ],
        ]);
    }

    public function changePassword(Request $request, AuthService $auth): JsonResponse
    {
        $validated = $request->validate([
            'password' => [
                'required',
                'string',
                'confirmed',
                Password::min(8)->mixedCase()->numbers()->symbols(),
            ],
        ]);

        $auth->changeInitialPassword($validated['password'], $request);

        return response()->json(['message' => 'Contraseña actualizada.']);
    }

    public function logout(AuthService $auth): JsonResponse
    {
        $auth->logout();

        return response()->json(['message' => 'Sesión cerrada.']);
    }
}
