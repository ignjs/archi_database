-- =====================================================
-- Script DESTRUCCIÃ“N - Eliminar toda la base de datos
-- GestiÃ³n de iniciativas tecnolÃ³gicas con mÃ³dulo completitud
-- PostgreSQL 15+
-- =====================================================

-- âš ï¸ ADVERTENCIA: ESTE SCRIPT ELIMINA TODOS LOS DATOS
-- âš ï¸ EJECUTAR SOLO COMO SUPERUSER (postgres)
-- âš ï¸ NO HAY FORMA DE RECUPERAR LOS DATOS DESPUÃ‰S

-- =====================================================
-- 1. VERIFICACIÃ“N ANTES DE EJECUTAR
-- =====================================================
/*
ASEGÃšRATE DE:
1. âœ“ Tener un backup actualizado
2. âœ“ Estar en el usuario correcto (superuser postgres)
3. âœ“ Estar en el servidor correcto (producciÃ³n vs desarrollo)
4. âœ“ Haber verificado el nombre de la base de datos

Para continuar DESCOMENTAR el resto del script
*/

-- =====================================================
-- 2. DESCONECTAR TODAS LAS CONEXIONES ACTIVAS
-- =====================================================

SELECT pg_terminate_backend(pg_stat_activity.pid)
FROM pg_stat_activity
WHERE pg_stat_activity.datname = 'initiative_management_db'
  AND pid <> pg_backend_pid();

-- Esperar a que se terminen las conexiones
SELECT pg_sleep(2);

-- =====================================================
-- 3. ELIMINAR EL SCHEMA (con todas sus tablas, Ã­ndices, vistas obsoletas)
-- =====================================================
DROP SCHEMA IF EXISTS initiative_mgmt CASCADE;

-- =====================================================
-- 4. ELIMINAR LA BASE DE DATOS
-- =====================================================
DROP DATABASE IF EXISTS initiative_management_db;

-- =====================================================
-- 5. ELIMINAR TODOS LOS ROLES
-- =====================================================
DROP ROLE IF EXISTS initiative_auditor;
DROP ROLE IF EXISTS initiative_readonly;
DROP ROLE IF EXISTS initiative_app;
DROP ROLE IF EXISTS initiative_dba;

-- =====================================================
-- 6. VERIFICACIÃ“N - Confirmar que se eliminÃ³ todo
-- =====================================================
-- Ejecutar estas consultas para verificar
-- \l initiative_management_db         (verificar BD eliminada)
-- \du initiative_*                    (verificar roles eliminados)

-- =====================================================
-- RESUMEN
-- =====================================================
/*
âœ“ Base de datos 'initiative_management_db' ELIMINADA
âœ“ Schema 'initiative_mgmt' ELIMINADO
âœ“ Todas las tablas ELIMINADAS
âœ“ Todos los roles ELIMINADOS
âœ“ Todos los Ã­ndices ELIMINADOS
âœ“ MÃ³dulo de completitud ELIMINADO

SIGUIENTE PASO:
- Ejecutar init_database_improved.sql para crear todo nuevamente
*/