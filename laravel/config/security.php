<?php

return [
    'mfa_encryption_key' => env('MFA_ENCRYPTION_KEY'),
    'login_max_attempts' => (int) env('AUTH_MAX_ATTEMPTS', 5),
    'login_lock_minutes' => (int) env('AUTH_LOCK_MINUTES', 15),
    'admin_role_names' => array_filter(array_map('trim', explode(',', (string) env('AUTH_ADMIN_ROLES', 'ADMIN,ADMINISTRADOR')))),
    'role_permissions' => [
        'RRHH' => ['session', 'read_all', 'write'],
        'DIRECCION' => ['session', 'read_all'],
        'EMPLEADOS' => ['session', 'read_own', 'update_own'],
        'ADMIN' => ['session', 'read_all', 'write'],
        'ADMINISTRADOR' => ['session', 'read_all', 'write'],
    ],
];
