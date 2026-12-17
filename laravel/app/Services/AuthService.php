<?php

namespace App\Services;

use App\Models\Credencial;
use Illuminate\Database\Query\Builder;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;
use RuntimeException;

class AuthService
{
    public function login(string $email, string $password, Request $request): array
    {
        $email = mb_strtolower(trim($email));
        $credential = Credencial::query()
            ->whereRaw('LOWER(correo) = ?', [$email])
            ->first();

        if (
            ! $credential
            || ! $credential->activo
            || ($credential->bloqueado_hasta && $credential->bloqueado_hasta->isFuture())
            || ! password_verify($password, (string) $credential->password_hash)
        ) {
            $this->recordFailure($credential, $email, 'password', $request);
            throw ValidationException::withMessages([
                'email' => 'Las credenciales no son válidas o la cuenta no está disponible.',
            ]);
        }

        if ($credential->mfa_obligatorio) {
            $this->recordSuccess($credential, 'password', $request);
            session()->regenerate();
            session([
                'auth.mfa_pending' => $credential->getKey(),
                'auth.mfa_pending_expires' => now()->addMinutes(5)->timestamp,
            ]);

            return ['mfa_required' => true];
        }

        $this->recordSuccess($credential, 'password', $request);

        return ['user' => $this->finishLogin($credential)];
    }

    public function verifyMfa(string $code, Request $request): array
    {
        $credentialId = session('auth.mfa_pending');
        $expiresAt = (int) session('auth.mfa_pending_expires', 0);
        $credential = $credentialId
            ? Credencial::query()->with(['trabajador', 'rol'])->find($credentialId)
            : null;

        if (! $credential || ! $credential->activo || $expiresAt < time()) {
            session()->forget(['auth.mfa_pending', 'auth.mfa_pending_expires']);
            throw ValidationException::withMessages(['code' => 'La verificación expiró. Inicie sesión nuevamente.']);
        }

        if ($credential->bloqueado_hasta && $credential->bloqueado_hasta->isFuture()) {
            session()->forget(['auth.mfa_pending', 'auth.mfa_pending_expires']);
            throw ValidationException::withMessages(['code' => 'La cuenta está bloqueada temporalmente.']);
        }

        $factor = DB::table('seguridad.totp_factores')
            ->where('credencial_id', $credential->getKey())
            ->where('activo', true)
            ->whereNotNull('confirmado_en')
            ->first();

        if (! $factor) {
            $this->recordFailure($credential, $credential->correo, 'totp', $request, 'factor_unavailable');
            throw ValidationException::withMessages(['code' => 'No hay un factor de verificación activo para esta cuenta.']);
        }

        $secret = $this->decryptTotpSecret($factor);
        $matchedStep = $this->matchingTotpStep($secret, $code);
        $lastStep = $factor->ultimo_paso_usado === null ? -1 : (int) $factor->ultimo_paso_usado;

        if ($matchedStep === null || $matchedStep <= $lastStep) {
            $this->recordFailure($credential, $credential->correo, 'totp', $request, 'invalid_code');
            throw ValidationException::withMessages(['code' => 'El código no es válido o ya fue utilizado.']);
        }

        $updated = DB::table('seguridad.totp_factores')
            ->where('id', $factor->id)
            ->where(function (Builder $query) use ($matchedStep): void {
                $query->whereNull('ultimo_paso_usado')
                    ->orWhere('ultimo_paso_usado', '<', $matchedStep);
            })
            ->update(['ultimo_paso_usado' => $matchedStep]);

        if ($updated !== 1) {
            throw ValidationException::withMessages(['code' => 'El código no es válido o ya fue utilizado.']);
        }

        $this->recordSuccess($credential, 'totp', $request);

        return ['user' => $this->finishLogin($credential)];
    }

    public function changeInitialPassword(string $password, Request $request): void
    {
        /** @var Credencial $credential */
        $credential = Auth::guard('web')->user();

        if (! $credential->debe_cambiar_clave) {
            throw ValidationException::withMessages(['password' => 'La cuenta no requiere un cambio inicial de contraseña.']);
        }

        $hash = Hash::make($password);
        $credential->forceFill([
            'password_hash' => $hash,
            'password_algoritmo' => str_starts_with($hash, '$argon2id$') ? 'argon2id' : 'bcrypt',
            'debe_cambiar_clave' => false,
            'actualizado_en' => now(),
        ])->save();

        DB::table('seguridad.intentos_autenticacion')->insert([
            'credencial_id' => $credential->getKey(),
            'correo_intentado' => $credential->correo,
            'factor' => 'password',
            'exito' => true,
            'ip_origen' => $request->ip(),
            'fecha' => now(),
        ]);
    }

    public function logout(): void
    {
        Auth::guard('web')->logout();
        session()->invalidate();
        session()->regenerateToken();
    }

    private function finishLogin(Credencial $credential): array
    {
        $credential->forceFill([
            'intentos_fallidos' => 0,
            'bloqueado_hasta' => null,
            'ultimo_acceso' => now(),
            'actualizado_en' => now(),
        ])->save();

        Auth::guard('web')->login($credential);
        session()->regenerate();
        session()->forget(['auth.mfa_pending', 'auth.mfa_pending_expires']);

        return [
            'id' => $credential->getKey(),
            'email' => $credential->correo,
            'name' => trim(($credential->trabajador?->nombres ?? '').' '.($credential->trabajador?->apellidos ?? ''))
                ?: $credential->correo,
            'role' => $credential->rol?->nombre ?? 'SIN_ROL',
            'must_change_password' => (bool) $credential->debe_cambiar_clave,
        ];
    }

    private function recordFailure(
        ?Credencial $credential,
        string $email,
        string $factor,
        Request $request,
        string $reason = 'invalid_credentials',
    ): void {
        if ($credential) {
            $attempts = (int) $credential->intentos_fallidos + 1;
            $locked = $attempts >= config('security.login_max_attempts');

            $credential->forceFill([
                'intentos_fallidos' => $locked ? 0 : $attempts,
                'bloqueado_hasta' => $locked
                    ? now()->addMinutes(config('security.login_lock_minutes'))
                    : null,
                'actualizado_en' => now(),
            ])->save();
        }

        DB::table('seguridad.intentos_autenticacion')->insert([
            'credencial_id' => $credential?->getKey(),
            'correo_intentado' => mb_substr($email, 0, 120),
            'factor' => $factor,
            'exito' => false,
            'motivo_fallo' => $reason,
            'ip_origen' => $request->ip(),
            'fecha' => now(),
        ]);
    }

    private function recordSuccess(Credencial $credential, string $factor, Request $request): void
    {
        DB::table('seguridad.intentos_autenticacion')->insert([
            'credencial_id' => $credential->getKey(),
            'correo_intentado' => $credential->correo,
            'factor' => $factor,
            'exito' => true,
            'ip_origen' => $request->ip(),
            'fecha' => now(),
        ]);
    }

    private function decryptTotpSecret(object $factor): string
    {
        $keyValue = config('security.mfa_encryption_key');
        $key = is_string($keyValue) && str_starts_with($keyValue, 'base64:')
            ? base64_decode(substr($keyValue, 7), true)
            : $keyValue;

        if (! is_string($key) || strlen($key) !== 32) {
            throw new RuntimeException('MFA_ENCRYPTION_KEY must decode to 32 bytes.');
        }

        $ciphertext = $this->databaseBytes($factor->secreto_cifrado);
        $nonce = $this->databaseBytes($factor->nonce);

        if (strlen($ciphertext) <= 16 || strlen($nonce) !== 12) {
            throw new RuntimeException('The stored TOTP factor has an invalid encryption format.');
        }

        $tag = substr($ciphertext, -16);
        $secret = openssl_decrypt(
            substr($ciphertext, 0, -16),
            'aes-256-gcm',
            $key,
            OPENSSL_RAW_DATA,
            $nonce,
            $tag,
        );

        if (! is_string($secret)) {
            throw new RuntimeException('The stored TOTP factor could not be decrypted.');
        }

        return $secret;
    }

    private function databaseBytes(mixed $value): string
    {
        if (is_resource($value)) {
            $value = stream_get_contents($value);
        }

        if (! is_string($value)) {
            throw new RuntimeException('The stored TOTP factor is not binary data.');
        }

        if (str_starts_with($value, '\\x')) {
            $decoded = hex2bin(substr($value, 2));
            if ($decoded === false) {
                throw new RuntimeException('The stored TOTP factor has invalid hex encoding.');
            }

            return $decoded;
        }

        return $value;
    }

    private function matchingTotpStep(string $secret, string $code): ?int
    {
        $key = $this->decodeBase32($secret);
        $currentStep = intdiv(time(), 30);

        foreach ([$currentStep - 1, $currentStep, $currentStep + 1] as $step) {
            $counter = pack('N2', intdiv($step, 0x100000000), $step % 0x100000000);
            $digest = hash_hmac('sha1', $counter, $key, true);
            $offset = ord($digest[19]) & 0x0F;
            $binary = ((ord($digest[$offset]) & 0x7F) << 24)
                | (ord($digest[$offset + 1]) << 16)
                | (ord($digest[$offset + 2]) << 8)
                | ord($digest[$offset + 3]);
            $expected = str_pad((string) ($binary % 1_000_000), 6, '0', STR_PAD_LEFT);

            if (hash_equals($expected, $code)) {
                return $step;
            }
        }

        return null;
    }

    private function decodeBase32(string $secret): string
    {
        $alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
        $secret = strtoupper(rtrim($secret, '='));
        $bits = '';

        foreach (str_split($secret) as $character) {
            $value = strpos($alphabet, $character);
            if ($value === false) {
                throw new RuntimeException('The stored TOTP secret is not valid base32.');
            }
            $bits .= str_pad(decbin($value), 5, '0', STR_PAD_LEFT);
        }

        $binary = '';
        foreach (str_split($bits, 8) as $byte) {
            if (strlen($byte) === 8) {
                $binary .= chr(bindec($byte));
            }
        }

        if ($binary === '') {
            throw new RuntimeException('The stored TOTP secret is empty.');
        }

        return $binary;
    }
}
