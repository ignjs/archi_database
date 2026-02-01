#!/bin/bash
# =====================================================
# Script de INICIALIZACIÃ“N COMPLETA - v2 CON COMPLETITUD
# GestiÃ³n de iniciativas tecnolÃ³gicas - PostgreSQL en Docker
# =====================================================

set -e

CONTAINER_NAME="postgres"
DB_USER="postgres"
DB_NAME="initiative_management_db"
SCRIPT_DIR="/Users/ignacio/Documents/architecture-hub/database"

echo "Inicializando base de datos..."

# PASO 1: Preparar (terminar conexiones, dropear, crear BD)
echo "PASO 1: Preparando..."

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d postgres -c "
SELECT pg_terminate_backend(pg_stat_activity.pid)
FROM pg_stat_activity
WHERE pg_stat_activity.datname = 'initiative_management_db'
  AND pid <> pg_backend_pid();" > /dev/null 2>&1 || true

sleep 1

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d postgres -c "DROP DATABASE IF EXISTS $DB_NAME;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d postgres -c "CREATE DATABASE $DB_NAME TEMPLATE template0 ENCODING 'UTF8';"

echo "Base de datos creada"

# PASO 2: Crear extensiones y roles en la nueva BD
echo "PASO 2: Configurando extensiones y roles..."

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\";"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "CREATE EXTENSION IF NOT EXISTS \"pgcrypto\";"

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "DROP ROLE IF EXISTS initiative_dba;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
CREATE ROLE initiative_dba WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    CREATEDB
    CREATEROLE
    INHERIT
    NOREPLICATION
    CONNECTION LIMIT 10;"

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "DROP ROLE IF EXISTS initiative_app;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
CREATE ROLE initiative_app WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    NOSUPERUSER 
    NOCREATEROLE 
    INHERIT 
    NOREPLICATION 
    CONNECTION LIMIT 100;"

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "DROP ROLE IF EXISTS initiative_readonly;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
CREATE ROLE initiative_readonly WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    NOSUPERUSER 
    NOCREATEROLE 
    INHERIT 
    NOREPLICATION 
    CONNECTION LIMIT 50;"

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "DROP ROLE IF EXISTS initiative_auditor;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
CREATE ROLE initiative_auditor WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    NOSUPERUSER 
    NOCREATEROLE 
    INHERIT 
    NOREPLICATION
    CONNECTION LIMIT 20;"

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "GRANT ALL PRIVILEGES ON DATABASE $DB_NAME TO initiative_dba;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "GRANT CONNECT, TEMP ON DATABASE $DB_NAME TO initiative_app;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "GRANT CONNECT, TEMP ON DATABASE $DB_NAME TO initiative_readonly;"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "GRANT CONNECT, TEMP ON DATABASE $DB_NAME TO initiative_auditor;"

echo "Roles configurados"

# PASO 3: Crear tablas base
echo "PASO 3: Creando tablas, indices, vistas y módulo de completitud..."
docker cp "$SCRIPT_DIR/init_database_improved.sql" "$CONTAINER_NAME:/tmp/"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -f /tmp/init_database_improved.sql > /dev/null 2>&1

echo "Base de datos, objetos y módulo de completitud creados"
# PASO 4: Aplicar permisos adicionales
echo "PASO 4: Aplicando seguridad..."
docker cp "$SCRIPT_DIR/fix_permissions.sql" "$CONTAINER_NAME:/tmp/"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -f /tmp/fix_permissions.sql > /dev/null 2>&1

echo "Configuración de seguridad aplicada"

# VERIFICACIÓN FINAL
echo ""
echo "BASE DE DATOS INICIALIZADA COMPLETAMENTE"
echo ""
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
SELECT 
    'Tablas' as componente, COUNT(*) as cantidad 
FROM pg_tables 
WHERE schemaname = 'initiative_mgmt'
UNION ALL
SELECT 'Índices', COUNT(*) FROM pg_indexes WHERE schemaname = 'initiative_mgmt'
UNION ALL
SELECT 'Vistas', COUNT(*) FROM pg_views WHERE schemaname = 'initiative_mgmt';"

echo ""
echo "Usuarios creados:"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "SELECT rolname, rolsuper, rolinherit FROM pg_roles WHERE rolname LIKE 'initiative_%' ORDER BY rolname;"

echo ""
echo "Módulos instalados:"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "SELECT COUNT(*) as functions FROM pg_proc WHERE pronamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'initiative_mgmt');"