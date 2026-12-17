<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    private const TABLES = [
        'public.sedes',
        'public.cargos',
        'public.roles',
        'public.trabajadores',
        'public.contratos',
        'seguridad.credenciales',
        'seguridad.dispositivos',
        'seguridad.consentimientos_biometricos',
        'seguridad.biometria_enrolamientos',
        'seguridad.totp_factores',
        'seguridad.codigos_recuperacion',
        'seguridad.sesiones',
        'seguridad.intentos_autenticacion',
        'public.turnos',
        'public.horarios',
        'public.sede_geocercas',
        'public.marcaciones',
        'public.marcacion_correcciones',
    ];

    public function up(): void
    {
        if (DB::connection()->getDriverName() !== 'pgsql') {
            throw new RuntimeException('The RRHH schema migration requires PostgreSQL.');
        }

        $existingTables = array_filter(
            self::TABLES,
            static fn (string $table): bool => Schema::hasTable($table),
        );

        if (count($existingTables) === count(self::TABLES)) {
            return;
        }

        if ($existingTables !== []) {
            throw new RuntimeException(
                'The RRHH schema is incomplete. Restore it from ../db_pst.sql before running migrations.',
            );
        }

        DB::unprepared(<<<'SQL'
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE SCHEMA IF NOT EXISTS seguridad;

CREATE TABLE public.sedes (
  id bigserial PRIMARY KEY,
  nombre varchar(100) NOT NULL,
  ciudad varchar(80),
  tipo varchar(30),
  activa boolean NOT NULL DEFAULT true,
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.cargos (
  id bigserial PRIMARY KEY,
  nombre varchar(100) NOT NULL,
  departamento varchar(80),
  descripcion text,
  activo boolean NOT NULL DEFAULT true,
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.roles (
  id bigserial PRIMARY KEY,
  nombre varchar(60) NOT NULL,
  nivel_acceso smallint NOT NULL,
  descripcion text
);

CREATE TABLE public.trabajadores (
  id bigserial PRIMARY KEY,
  sede_id bigint NOT NULL REFERENCES public.sedes(id),
  codigo_biometrico varchar(50) NOT NULL,
  cedula varchar(25) NOT NULL,
  rif varchar(25),
  nombres varchar(100) NOT NULL,
  apellidos varchar(100) NOT NULL,
  fecha_nacimiento date,
  correo varchar(120),
  telefono varchar(30),
  estatus varchar(25) NOT NULL,
  activo boolean NOT NULL DEFAULT true,
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.contratos (
  id bigserial PRIMARY KEY,
  trabajador_id bigint NOT NULL REFERENCES public.trabajadores(id),
  cargo_id bigint NOT NULL REFERENCES public.cargos(id),
  sede_id bigint NOT NULL REFERENCES public.sedes(id),
  numero_contrato varchar(50),
  tipo_contrato varchar(40) NOT NULL,
  jornada varchar(40) NOT NULL,
  horas_semanales smallint NOT NULL,
  fecha_inicio date NOT NULL,
  fecha_fin date,
  periodo_prueba_dias smallint,
  salario_base numeric(14,2) NOT NULL,
  moneda varchar(10) NOT NULL,
  estado varchar(20) NOT NULL,
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE seguridad.credenciales (
  id bigserial PRIMARY KEY,
  trabajador_id bigint REFERENCES public.trabajadores(id),
  rol_id bigint NOT NULL REFERENCES public.roles(id),
  sede_id bigint REFERENCES public.sedes(id),
  correo varchar(120) NOT NULL,
  password_hash text NOT NULL,
  password_algoritmo varchar(20) NOT NULL DEFAULT 'argon2id',
  debe_cambiar_clave boolean NOT NULL DEFAULT true,
  mfa_obligatorio boolean NOT NULL DEFAULT true,
  intentos_fallidos smallint NOT NULL DEFAULT 0,
  bloqueado_hasta timestamptz,
  ultimo_acceso timestamptz,
  activo boolean NOT NULL DEFAULT true,
  creado_en timestamptz NOT NULL DEFAULT now(),
  actualizado_en timestamptz,
  CONSTRAINT uq_credencial_trabajador UNIQUE (trabajador_id)
);

CREATE UNIQUE INDEX uq_credencial_correo ON seguridad.credenciales (lower(correo));

CREATE TABLE seguridad.dispositivos (
  id bigserial PRIMARY KEY,
  tipo varchar(25) NOT NULL,
  sede_id bigint REFERENCES public.sedes(id),
  trabajador_id bigint REFERENCES public.trabajadores(id),
  nombre varchar(100) NOT NULL,
  fabricante varchar(50),
  modelo varchar(50),
  numero_serie varchar(100),
  clave_publica text,
  activo boolean NOT NULL DEFAULT true,
  registrado_en timestamptz NOT NULL DEFAULT now(),
  revocado_en timestamptz
);

CREATE TABLE seguridad.consentimientos_biometricos (
  id bigserial PRIMARY KEY,
  trabajador_id bigint NOT NULL REFERENCES public.trabajadores(id),
  version_texto varchar(40) NOT NULL,
  aceptado_en timestamptz NOT NULL DEFAULT now(),
  revocado_en timestamptz,
  ip_origen varchar(45)
);

CREATE TABLE seguridad.biometria_enrolamientos (
  id bigserial PRIMARY KEY,
  trabajador_id bigint NOT NULL REFERENCES public.trabajadores(id),
  dispositivo_id bigint NOT NULL REFERENCES seguridad.dispositivos(id),
  consentimiento_id bigint NOT NULL REFERENCES seguridad.consentimientos_biometricos(id),
  metodo varchar(30) NOT NULL,
  plantilla_ref varchar(255) NOT NULL,
  autorizado_por bigint REFERENCES seguridad.credenciales(id),
  creado_en timestamptz NOT NULL DEFAULT now(),
  revocado_en timestamptz,
  CONSTRAINT uq_biometria_dispositivo_ref UNIQUE (dispositivo_id, plantilla_ref)
);

CREATE TABLE seguridad.totp_factores (
  id bigserial PRIMARY KEY,
  credencial_id bigint NOT NULL REFERENCES seguridad.credenciales(id),
  secreto_cifrado bytea NOT NULL,
  nonce bytea NOT NULL,
  version_clave smallint NOT NULL DEFAULT 1,
  algoritmo varchar(10) NOT NULL DEFAULT 'SHA1',
  digitos smallint NOT NULL DEFAULT 6,
  periodo_segundos smallint NOT NULL DEFAULT 30,
  ultimo_paso_usado bigint,
  confirmado_en timestamptz,
  activo boolean NOT NULL DEFAULT true,
  creado_en timestamptz NOT NULL DEFAULT now(),
  revocado_en timestamptz
);

CREATE UNIQUE INDEX uq_totp_activo_por_credencial
  ON seguridad.totp_factores (credencial_id)
  WHERE activo = true;

CREATE TABLE seguridad.codigos_recuperacion (
  id bigserial PRIMARY KEY,
  credencial_id bigint NOT NULL REFERENCES seguridad.credenciales(id),
  codigo_hash text NOT NULL,
  usado_en timestamptz,
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE seguridad.sesiones (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  credencial_id bigint NOT NULL REFERENCES seguridad.credenciales(id),
  dispositivo_id bigint REFERENCES seguridad.dispositivos(id),
  token_hash text NOT NULL UNIQUE,
  mfa_verificado boolean NOT NULL DEFAULT false,
  ip_origen varchar(45),
  user_agent text,
  creada_en timestamptz NOT NULL DEFAULT now(),
  ultima_actividad timestamptz,
  expira_en timestamptz NOT NULL,
  cerrada_en timestamptz
);

CREATE TABLE seguridad.intentos_autenticacion (
  id bigserial PRIMARY KEY,
  credencial_id bigint REFERENCES seguridad.credenciales(id),
  correo_intentado varchar(120),
  dispositivo_id bigint REFERENCES seguridad.dispositivos(id),
  factor varchar(30) NOT NULL,
  exito boolean NOT NULL,
  motivo_fallo varchar(120),
  ip_origen varchar(45),
  fecha timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX ix_intentos_credencial_fecha
  ON seguridad.intentos_autenticacion (credencial_id, fecha);

CREATE TABLE public.turnos (
  id bigserial PRIMARY KEY,
  sede_id bigint NOT NULL REFERENCES public.sedes(id),
  nombre varchar(80) NOT NULL,
  hora_entrada time NOT NULL,
  hora_salida time NOT NULL,
  cruza_medianoche boolean NOT NULL DEFAULT false,
  descanso_fin time,
  tolerancia_entrada_min smallint NOT NULL DEFAULT 0,
  tolerancia_salida_min smallint NOT NULL DEFAULT 0,
  activo boolean NOT NULL DEFAULT true
);

CREATE TABLE public.horarios (
  id bigserial PRIMARY KEY,
  trabajador_id bigint NOT NULL REFERENCES public.trabajadores(id),
  turno_id bigint NOT NULL REFERENCES public.turnos(id),
  contrato_id bigint REFERENCES public.contratos(id),
  dia_semana smallint NOT NULL,
  fecha_desde date NOT NULL,
  fecha_hasta date,
  es_dia_libre boolean NOT NULL DEFAULT false,
  observaciones text,
  creado_por bigint REFERENCES seguridad.credenciales(id),
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.sede_geocercas (
  id bigserial PRIMARY KEY,
  sede_id bigint NOT NULL REFERENCES public.sedes(id),
  nombre varchar(80),
  latitud numeric(10,7) NOT NULL,
  longitud numeric(10,7) NOT NULL,
  radio_metros integer NOT NULL DEFAULT 100,
  activa boolean NOT NULL DEFAULT true,
  creado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.marcaciones (
  id bigserial PRIMARY KEY,
  trabajador_id bigint NOT NULL REFERENCES public.trabajadores(id),
  sede_id bigint NOT NULL REFERENCES public.sedes(id),
  tipo varchar(20) NOT NULL,
  origen varchar(25) NOT NULL,
  metodo_verificacion varchar(25) NOT NULL,
  dispositivo_id bigint REFERENCES seguridad.dispositivos(id),
  enrolamiento_id bigint REFERENCES seguridad.biometria_enrolamientos(id),
  sesion_id uuid REFERENCES seguridad.sesiones(id),
  totp_verificado boolean NOT NULL DEFAULT false,
  firma_valida boolean,
  fecha_hora_dispositivo timestamptz NOT NULL,
  fecha_hora_servidor timestamptz NOT NULL DEFAULT now(),
  latitud numeric(10,7),
  longitud numeric(10,7),
  precision_metros numeric(8,2),
  dentro_geocerca boolean NOT NULL DEFAULT false,
  evento_externo_id varchar(100),
  registrado_por bigint REFERENCES seguridad.credenciales(id),
  estado varchar(20) NOT NULL DEFAULT 'valida',
  motivo_rechazo varchar(100),
  observaciones text,
  CONSTRAINT uq_marcacion_evento_externo UNIQUE (dispositivo_id, evento_externo_id)
);

CREATE INDEX ix_marcaciones_trabajador_fecha
  ON public.marcaciones (trabajador_id, fecha_hora_servidor);

CREATE TABLE public.marcacion_correcciones (
  id bigserial PRIMARY KEY,
  marcacion_id bigint NOT NULL REFERENCES public.marcaciones(id),
  campo varchar(50) NOT NULL,
  valor_anterior text,
  valor_nuevo text,
  motivo text NOT NULL,
  solicitado_por bigint NOT NULL REFERENCES seguridad.credenciales(id),
  aprobado_por bigint REFERENCES seguridad.credenciales(id),
  estado varchar(20) NOT NULL DEFAULT 'pendiente',
  creado_en timestamptz NOT NULL DEFAULT now()
);
SQL);
    }

    public function down(): void
    {
        foreach (self::TABLES as $table) {
            if (DB::table($table)->exists()) {
                throw new RuntimeException(
                    'Refusing to drop the RRHH schema because it contains data. Back it up and remove data explicitly before rollback.',
                );
            }
        }

        foreach (array_reverse(self::TABLES) as $table) {
            Schema::dropIfExists($table);
        }
    }
};
