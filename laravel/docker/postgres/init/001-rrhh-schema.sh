#!/bin/sh
set -eu

if [ ! -r /schema/db_pst.sql ]; then
  echo 'db_pst.sql no está disponible en la imagen de inicialización.' >&2
  exit 1
fi

psql --set=ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" --file /schema/db_pst.sql
