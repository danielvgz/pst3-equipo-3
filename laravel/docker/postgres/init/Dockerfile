FROM postgres:17-alpine
COPY db_pst.sql /schema/db_pst.sql
COPY docker/postgres/init/001-rrhh-schema.sh /docker-entrypoint-initdb.d/001-rrhh-schema.sh
RUN chmod 0555 /docker-entrypoint-initdb.d/001-rrhh-schema.sh
