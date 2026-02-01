-- =====================================================
-- SCRIPT DE VALIDACIÃ“N POST-IMPLEMENTACIÃ“N
-- Verifica estructura, permisos y configuraciÃ³n
-- =====================================================

-- ConexiÃ³n: psql -U initiative_dba -d initiative_management_db
-- Ejecutar este script para validar la instalaciÃ³n

-- =====================================================
-- 1. VERIFICAR ROLES CREADOS
-- =====================================================
SELECT 
    usename,
    usecanlogin as can_login,
    usecreatedb as create_db,
    usecreaterole as create_role,
    usecanrepl as replication,
    valuntil as password_expires
FROM pg_user
WHERE usename LIKE 'initiative_%'
ORDER BY usename;

-- Resultado esperado:
-- initiative_app       | t | f | f | f | NULL
-- initiative_auditor   | t | f | f | f | NULL
-- initiative_dba       | t | t | t | f | NULL
-- initiative_readonly  | t | f | f | f | NULL

-- =====================================================
-- 2. VERIFICAR SCHEMA CREADO
-- =====================================================
\dn+ initiative_mgmt

-- =====================================================
-- 3. VERIFICAR TODAS LAS TABLAS
-- =====================================================
SELECT 
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size,
    (SELECT count(*) FROM information_schema.columns WHERE table_name=tablename AND table_schema='initiative_mgmt') as columns
FROM pg_tables
WHERE schemaname = 'initiative_mgmt'
ORDER BY tablename;

-- Resultado esperado (12 tablas):
-- audit_log
-- artifacts
-- dev_team_members
-- dev_teams
-- initiative_changes
-- infrastructure_profiles
-- initiatives
-- reviews
-- roles
-- security_profiles
-- solution_components
-- user_roles
-- users

-- =====================================================
-- 4. VERIFICAR ÃNDICES
-- =====================================================
SELECT 
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'initiative_mgmt'
ORDER BY tablename, indexname;

-- Resultado esperado: 18+ Ã­ndices

-- =====================================================
-- 5. VERIFICAR TIPOS ENUM
-- =====================================================
SELECT 
    n.nspname as schema,
    t.typname as type,
    array_agg(e.enumlabel ORDER BY e.enumsortorder) as values
FROM pg_type t
JOIN pg_namespace n ON t.typnamespace = n.oid
JOIN pg_enum e ON t.oid = e.enumtypid
WHERE n.nspname = 'initiative_mgmt'
GROUP BY n.nspname, t.typname
ORDER BY t.typname;

-- Resultado esperado:
-- artifact_type
-- initiative_status
-- review_status
-- solution_component_type

-- =====================================================
-- 6. VERIFICAR PERMISOS EN SCHEMA
-- =====================================================
SELECT 
    grantee,
    privilege_type
FROM information_schema.schema_privileges
WHERE table_schema = 'initiative_mgmt'
ORDER BY grantee, privilege_type;

-- =====================================================
-- 7. VERIFICAR PERMISOS EN TABLAS
-- =====================================================
SELECT 
    table_name,
    grantee,
    privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'initiative_mgmt'
ORDER BY table_name, grantee;

-- Resultado esperado:
-- initiative_app:       SELECT, INSERT, UPDATE, DELETE
-- initiative_readonly:  SELECT
-- initiative_auditor:   SELECT (solo audit_log, initiative_changes)
-- initiative_dba:       ALL

-- =====================================================
-- 8. VERIFICAR EXTENSIONES
-- =====================================================
SELECT 
    extname,
    extversion
FROM pg_extension
WHERE extname IN ('uuid-ossp', 'pgcrypto')
ORDER BY extname;

-- =====================================================
-- 9. VERIFICAR DATOS INICIALES
-- =====================================================
SELECT 
    id,
    code,
    name,
    description
FROM initiative_mgmt.roles
ORDER BY id;

-- Resultado esperado (5 roles):
-- ADMIN
-- ARCHITECT
-- DEVELOPER
-- REVIEWER
-- VIEWER

-- =====================================================
-- 10. VERIFICAR CONSTRAINTS
-- =====================================================
SELECT
    t.relname as table_name,
    c.conname as constraint_name,
    c.contype as constraint_type,
    pg_get_constraintdef(c.oid) as definition
FROM pg_constraint c
JOIN pg_class t ON c.conrelid = t.oid
JOIN pg_namespace n ON t.relnamespace = n.oid
WHERE n.nspname = 'initiative_mgmt'
ORDER BY t.relname, c.contype;

-- =====================================================
-- 11. PRUEBA DE CONEXIÃ“N DESDE CADA ROL
-- =====================================================

-- Ejecutar en terminal:
echo "Probando initiative_app:"
psql -U initiative_app -d initiative_management_db -c "SELECT current_user, COUNT(*) as tables FROM information_schema.tables WHERE table_schema='initiative_mgmt';"

echo "Probando initiative_readonly:"
psql -U initiative_readonly -d initiative_management_db -c "SELECT current_user, COUNT(*) as tables FROM information_schema.tables WHERE table_schema='initiative_mgmt';"

echo "Probando initiative_auditor:"
psql -U initiative_auditor -d initiative_management_db -c "SELECT current_user, COUNT(*) as rows FROM initiative_mgmt.audit_log;"

echo "Probando initiative_dba:"
psql -U initiative_dba -d initiative_management_db -c "SELECT current_user, version();"

-- =====================================================
-- 12. PRUEBA DE PERMISOS - INSERT/UPDATE/DELETE
-- =====================================================

-- Como initiative_app (debe funcionar):
INSERT INTO initiative_mgmt.users (email, full_name) 
VALUES ('test@example.com', 'Test User');
-- Debe funcionar âœ“

-- Como initiative_readonly (debe fallar):
-- psql -U initiative_readonly -d initiative_management_db -c "INSERT INTO initiative_mgmt.users (email, full_name) VALUES ('test2@example.com', 'Test 2');"
-- ERROR: permission denied for schema initiative_mgmt âœ“

-- =====================================================
-- 13. VERIFICAR PERFORMANCE DE ÃNDICES
-- =====================================================
SELECT 
    schemaname,
    tablename,
    indexname,
    idx_scan,
    idx_tup_read,
    idx_tup_fetch
FROM pg_stat_user_indexes
WHERE schemaname = 'initiative_mgmt'
ORDER BY idx_scan DESC;

-- =====================================================
-- 14. RESUMEN GENERAL
-- =====================================================
SELECT
    'Base de Datos' as "Componente",
    datname as "Valor"
FROM pg_database
WHERE datname = 'initiative_management_db'
UNION ALL
SELECT
    'Roles Creados',
    count(*)::text
FROM pg_user
WHERE usename LIKE 'initiative_%'
UNION ALL
SELECT
    'Tablas',
    count(*)::text
FROM pg_tables
WHERE schemaname = 'initiative_mgmt'
UNION ALL
SELECT
    'Ãndices',
    count(*)::text
FROM pg_indexes
WHERE schemaname = 'initiative_mgmt'
UNION ALL
SELECT
    'Tipos ENUM',
    count(*)::text
FROM pg_type
WHERE typnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'initiative_mgmt')
AND typtype = 'e';

-- =====================================================
-- 15. REPORTE DE SEGURIDAD
-- =====================================================
SELECT
    'Usuarios sin AuditorÃ­a' as "Chequeo",
    CASE 
        WHEN COUNT(*) > 0 THEN 'WARN: ' || COUNT(*)::text || ' usuarios sin auditorÃ­a'
        ELSE 'OK'
    END as "Estado"
FROM pg_user
WHERE usename NOT LIKE 'initiative_%' AND usename NOT IN ('postgres', 'pg_', 'root')
UNION ALL
SELECT
    'Tablas sin Audit Log',
    CASE 
        WHEN COUNT(*) > 0 THEN 'WARN: ' || COUNT(*)::text || ' tablas sin triggers'
        ELSE 'OK'
    END
FROM pg_tables
WHERE schemaname = 'initiative_mgmt'
AND tablename NOT IN (SELECT event_object_table FROM information_schema.triggers WHERE trigger_schema = 'initiative_mgmt')
AND tablename NOT LIKE 'audit_%';

-- =====================================================
-- 16. SCRIPT DE CLEANUP (si es necesario deshacer)
-- =====================================================
/*
-- DESCOMENTAR SOLO SI SE REQUIERE DESHACER LOS CAMBIOS

-- Eliminar usuarios
DROP OWNED BY initiative_dba CASCADE;
DROP ROLE IF EXISTS initiative_dba;
DROP OWNED BY initiative_app CASCADE;
DROP ROLE IF EXISTS initiative_app;
DROP OWNED BY initiative_readonly CASCADE;
DROP ROLE IF EXISTS initiative_readonly;
DROP OWNED BY initiative_auditor CASCADE;
DROP ROLE IF EXISTS initiative_auditor;

-- Eliminar base de datos
DROP DATABASE IF EXISTS initiative_management_db;
*/

-- =====================================================
-- INSTRUCCIONES PARA EJECUTAR ESTE SCRIPT
-- =====================================================
/*

1. Conectar como DBA:
   psql -U initiative_dba -d initiative_management_db

2. Ejecutar el script:
   \i /path/to/validate_database.sql

3. O ejecutar comandos individuales segÃºn sea necesario

4. Para exportar reporte:
   psql -U initiative_dba -d initiative_management_db \
        -o validation_report.txt \
        -f validate_database.sql

5. Revisar que todos los "Resultado esperado" coincidan

*/