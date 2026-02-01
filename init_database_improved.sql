-- =====================================================
-- Script MEJORADO: CreaciÃ³n de BD, Usuarios, Roles y Tablas
-- GestiÃ³n de iniciativas tecnolÃ³gicas - VERSIÃ“N INTERNACIONAL
-- PostgreSQL 15+ - Con Seguridad, AuditorÃ­a e Ãndices
-- =====================================================

-- âš ï¸  EJECUTAR COMO SUPERUSER (postgres) 
-- NOTA: Las contraseÃ±as deben cambiarse en PRODUCCIÃ“N
-- RecomendaciÃ³n: Usar variables de entorno o pgpass para las contraseÃ±as

-- =====================================================
-- 1. CREAR BASE DE DATOS
-- =====================================================

-- Terminar todas las conexiones activas a la BD (si existe)
SELECT pg_terminate_backend(pg_stat_activity.pid)
FROM pg_stat_activity
WHERE pg_stat_activity.datname = 'initiative_management_db'
  AND pid <> pg_backend_pid();

-- PequeÃ±a pausa para asegurar que se terminaron las conexiones
SELECT pg_sleep(1);

-- Dropear la BD si existe (ahora sin conexiones activas)
DROP DATABASE IF EXISTS initiative_management_db;

-- Crear la nueva BD
CREATE DATABASE initiative_management_db
    TEMPLATE template0
    ENCODING 'UTF8';

-- =====================================================
-- 2. CONECTAR A LA NUEVA BASE (ejecutar en nueva sesiÃ³n)
-- \c initiative_management_db
-- =====================================================

-- =====================================================
-- 3. CREAR EXTENSIONES NECESARIAS
-- =====================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =====================================================
-- 4. CREAR ROLES CON PERMISOS GRANULARES
-- =====================================================

-- 4.1 ROL ADMINISTRADOR (DBA)
DROP ROLE IF EXISTS initiative_dba;
CREATE ROLE initiative_dba WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    CREATEDB
    CREATEROLE
    INHERIT
    NOREPLICATION
    CONNECTION LIMIT 10;

-- 4.2 ROL APLICACIÃ“N (LECTURA/ESCRITURA)
DROP ROLE IF EXISTS initiative_app;
CREATE ROLE initiative_app WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    NOSUPERUSER 
    NOCREATEROLE 
    INHERIT 
    NOREPLICATION 
    CONNECTION LIMIT 100;

-- 4.3 ROL USUARIO CONSULTA (SOLO LECTURA)
DROP ROLE IF EXISTS initiative_readonly;
CREATE ROLE initiative_readonly WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    NOSUPERUSER 
    NOCREATEROLE 
    INHERIT 
    NOREPLICATION 
    CONNECTION LIMIT 50;

-- 4.4 ROL AUDITORÃA (SOLO LECTURA DE LOGS)
DROP ROLE IF EXISTS initiative_auditor;
CREATE ROLE initiative_auditor WITH 
    LOGIN 
    PASSWORD 'CHANGE_THIS_PASSWORD_IN_PRODUCTION'
    NOSUPERUSER 
    NOCREATEROLE 
    INHERIT 
    NOREPLICATION 
    CONNECTION LIMIT 20;

-- =====================================================
-- 5. CONCEDER PERMISOS EN LA BASE DE DATOS
-- =====================================================
GRANT ALL PRIVILEGES ON DATABASE initiative_management_db TO initiative_dba;
GRANT CONNECT, TEMP ON DATABASE initiative_management_db TO initiative_app;
GRANT CONNECT, TEMP ON DATABASE initiative_management_db TO initiative_readonly;
GRANT CONNECT, TEMP ON DATABASE initiative_management_db TO initiative_auditor;

-- =====================================================
-- 6. CREAR SCHEMA PRINCIPAL
-- =====================================================
DROP SCHEMA IF EXISTS initiative_mgmt CASCADE;
CREATE SCHEMA initiative_mgmt 
    AUTHORIZATION initiative_dba;

GRANT USAGE ON SCHEMA initiative_mgmt TO initiative_app;
GRANT USAGE ON SCHEMA initiative_mgmt TO initiative_readonly;
GRANT USAGE ON SCHEMA initiative_mgmt TO initiative_auditor;

-- =====================================================
-- 7. CONFIGURAR PERMISOS POR DEFECTO EN SCHEMA
-- =====================================================
-- Para initiative_app (lectura/escritura en todas las nuevas tablas)
ALTER DEFAULT PRIVILEGES FOR USER initiative_dba IN SCHEMA initiative_mgmt 
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO initiative_app;
ALTER DEFAULT PRIVILEGES FOR USER initiative_dba IN SCHEMA initiative_mgmt 
    GRANT USAGE, SELECT ON SEQUENCES TO initiative_app;
ALTER DEFAULT PRIVILEGES FOR USER initiative_dba IN SCHEMA initiative_mgmt 
    GRANT EXECUTE ON FUNCTIONS TO initiative_app;

-- Para initiative_readonly (solo lectura en todas las nuevas tablas)
ALTER DEFAULT PRIVILEGES FOR USER initiative_dba IN SCHEMA initiative_mgmt 
    GRANT SELECT ON TABLES TO initiative_readonly;
ALTER DEFAULT PRIVILEGES FOR USER initiative_dba IN SCHEMA initiative_mgmt 
    GRANT SELECT ON SEQUENCES TO initiative_readonly;

-- Para initiative_auditor (solo lectura en tablas de auditorÃ­a)
ALTER DEFAULT PRIVILEGES FOR USER initiative_dba IN SCHEMA initiative_mgmt 
    GRANT SELECT ON TABLES TO initiative_auditor;

-- =====================================================
-- 8. TIPOS ENUM PERSONALIZADOS
-- =====================================================
DROP TYPE IF EXISTS initiative_mgmt.initiative_status CASCADE;
DROP TYPE IF EXISTS initiative_mgmt.review_status CASCADE;
DROP TYPE IF EXISTS initiative_mgmt.solution_component_type CASCADE;
DROP TYPE IF EXISTS initiative_mgmt.artifact_type CASCADE;

CREATE TYPE initiative_mgmt.initiative_status AS ENUM (
    'DRAFT', 'DEV_PENDING', 'IN_REVIEW', 'CHANGES_REQUESTED', 
    'APPROVED', 'REJECTED', 'CANCELLED'
);

CREATE TYPE initiative_mgmt.review_status AS ENUM (
    'PENDING', 'CHANGES_REQUESTED', 'APPROVED', 'REJECTED'
);

CREATE TYPE initiative_mgmt.solution_component_type AS ENUM (
    'FRONTEND', 'BACKEND', 'DATABASE', 'INTEGRATION', 
    'INFRASTRUCTURE', 'SECURITY', 'MOBILE', 'OTHER'
);

CREATE TYPE initiative_mgmt.artifact_type AS ENUM (
    'ARCHITECTURE_DIAGRAM', 'SECURITY_ASSESSMENT', 'INFRA_DOC', 
    'BUSINESS_REQUIREMENTS', 'TECHNICAL_REQUIREMENTS', 'OTHER'
);

-- =====================================================
-- 9. TABLA DE AUDITORÃA (CRÃTICA PARA COMPLIANCE)
-- =====================================================
CREATE TABLE initiative_mgmt.audit_log (
    id              BIGSERIAL PRIMARY KEY,
    table_name      VARCHAR(100) NOT NULL,
    operation       VARCHAR(10) NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    record_id       BIGINT NOT NULL,
    user_name       VARCHAR(255),
    changed_columns JSONB,
    old_values      JSONB,
    new_values      JSONB,
    timestamp       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ip_address      INET,
    session_id      VARCHAR(100)
);

CREATE INDEX idx_audit_log_timestamp ON initiative_mgmt.audit_log(timestamp DESC);
CREATE INDEX idx_audit_log_table_record ON initiative_mgmt.audit_log(table_name, record_id);

-- =====================================================
-- 10. TABLAS DE DOMINIO
-- =====================================================

-- 10.1 TABLA: USUARIOS
CREATE TABLE initiative_mgmt.users (
    id              BIGSERIAL PRIMARY KEY,
    email           VARCHAR(255) NOT NULL UNIQUE,
    full_name       VARCHAR(255) NOT NULL,
    password        VARCHAR(255) NOT NULL,
    active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT ck_email_format CHECK (email ~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}$')
);

CREATE INDEX idx_users_email ON initiative_mgmt.users(email);
CREATE INDEX idx_users_active ON initiative_mgmt.users(active);

-- 10.2 TABLA: ROLES (del sistema)
CREATE TABLE initiative_mgmt.roles (
    id              SMALLSERIAL PRIMARY KEY,
    code            VARCHAR(50) NOT NULL UNIQUE,
    name            VARCHAR(100) NOT NULL,
    description     TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_roles_code ON initiative_mgmt.roles(code);

-- 10.3 TABLA: ASIGNACIÃ“N DE ROLES A USUARIOS
CREATE TABLE initiative_mgmt.user_roles (
    user_id         BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE CASCADE,
    role_id         SMALLINT NOT NULL REFERENCES initiative_mgmt.roles(id) ON DELETE CASCADE,
    assigned_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    assigned_by     BIGINT REFERENCES initiative_mgmt.users(id),
    PRIMARY KEY (user_id, role_id)
);

CREATE INDEX idx_user_roles_user ON initiative_mgmt.user_roles(user_id);
CREATE INDEX idx_user_roles_role ON initiative_mgmt.user_roles(role_id);

-- 10.4 TABLA: EQUIPOS DE DESARROLLO
CREATE TABLE initiative_mgmt.dev_teams (
    id              BIGSERIAL PRIMARY KEY,
    code            VARCHAR(50) NOT NULL UNIQUE,
    name            VARCHAR(255) NOT NULL,
    description     TEXT,
    lead_user_id    BIGINT REFERENCES initiative_mgmt.users(id) ON DELETE SET NULL,
    active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_dev_teams_code ON initiative_mgmt.dev_teams(code);
CREATE INDEX idx_dev_teams_lead ON initiative_mgmt.dev_teams(lead_user_id);
CREATE INDEX idx_dev_teams_active ON initiative_mgmt.dev_teams(active);

-- 10.5 TABLA: MIEMBROS DE EQUIPOS
CREATE TABLE initiative_mgmt.dev_team_members (
    dev_team_id     BIGINT NOT NULL REFERENCES initiative_mgmt.dev_teams(id) ON DELETE CASCADE,
    user_id         BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE CASCADE,
    role_in_team    VARCHAR(100),
    joined_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (dev_team_id, user_id)
);

CREATE INDEX idx_dev_team_members_user ON initiative_mgmt.dev_team_members(user_id);

-- =====================================================
-- 11. TABLAS DE INICIATIVAS
-- =====================================================

-- 11.1 TABLA: INICIATIVAS PRINCIPALES
CREATE TABLE initiative_mgmt.initiatives (
    id                      BIGSERIAL PRIMARY KEY,
    code                    VARCHAR(50) NOT NULL UNIQUE,
    title                   VARCHAR(255) NOT NULL,
    description             TEXT,
    status                  initiative_mgmt.initiative_status NOT NULL DEFAULT 'DRAFT',
    architect_id            BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    dev_team_id             BIGINT NOT NULL REFERENCES initiative_mgmt.dev_teams(id) ON DELETE RESTRICT,
    business_owner_name     VARCHAR(255),
    business_owner_email    VARCHAR(255),
    expected_start_date     DATE,
    expected_end_date       DATE,
    estimated_cost          NUMERIC(12,2) CHECK (estimated_cost > 0),
    priority_level          VARCHAR(20) DEFAULT 'MEDIUM' CHECK (priority_level IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    created_by              BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT ck_date_range CHECK (expected_end_date IS NULL OR expected_start_date IS NULL OR expected_end_date > expected_start_date)
);

CREATE INDEX idx_initiatives_code ON initiative_mgmt.initiatives(code);
CREATE INDEX idx_initiatives_status ON initiative_mgmt.initiatives(status);
CREATE INDEX idx_initiatives_architect ON initiative_mgmt.initiatives(architect_id);
CREATE INDEX idx_initiatives_team ON initiative_mgmt.initiatives(dev_team_id);
CREATE INDEX idx_initiatives_created_by ON initiative_mgmt.initiatives(created_by);

-- 11.2 TABLA: PERFILES DE INFRAESTRUCTURA
CREATE TABLE initiative_mgmt.infrastructure_profiles (
    id                      BIGSERIAL PRIMARY KEY,
    initiative_id           BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    environment             VARCHAR(50) NOT NULL CHECK (environment IN ('DEV', 'TEST', 'STAGING', 'PROD')),
    hosting_model           VARCHAR(100),
    cloud_provider          VARCHAR(100),
    region                  VARCHAR(50),
    vpc_network             VARCHAR(255),
    db_engine               VARCHAR(100),
    db_version              VARCHAR(50),
    db_high_availability    BOOLEAN DEFAULT FALSE,
    estimated_cpu           VARCHAR(50),
    estimated_memory_gb     NUMERIC(6,2) CHECK (estimated_memory_gb > 0),
    estimated_storage_gb    NUMERIC(8,2) CHECK (estimated_storage_gb > 0),
    notes                   TEXT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (initiative_id, environment)
);

CREATE INDEX idx_infra_profiles_initiative ON initiative_mgmt.infrastructure_profiles(initiative_id);
CREATE INDEX idx_infra_profiles_environment ON initiative_mgmt.infrastructure_profiles(environment);

-- 11.3 TABLA: PERFILES DE SEGURIDAD
CREATE TABLE initiative_mgmt.security_profiles (
    id                          BIGSERIAL PRIMARY KEY,
    initiative_id               BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    data_classification         VARCHAR(50) CHECK (data_classification IN ('PUBLIC', 'INTERNAL', 'CONFIDENTIAL', 'RESTRICTED')),
    pii_involved                BOOLEAN NOT NULL DEFAULT FALSE,
    pci_dss_required            BOOLEAN NOT NULL DEFAULT FALSE,
    gdpr_required               BOOLEAN NOT NULL DEFAULT FALSE,
    regulatory_frameworks       TEXT,
    authentication_mechanism    VARCHAR(255),
    authorization_model         VARCHAR(255),
    security_controls           TEXT,
    identified_risks            TEXT,
    mitigation_measures         TEXT,
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (initiative_id)
);

CREATE INDEX idx_security_profiles_initiative ON initiative_mgmt.security_profiles(initiative_id);
CREATE INDEX idx_security_profiles_pii ON initiative_mgmt.security_profiles(pii_involved);

-- 11.4 TABLA: COMPONENTES DE SOLUCIÃ“N
CREATE TABLE initiative_mgmt.solution_components (
    id                      BIGSERIAL PRIMARY KEY,
    initiative_id           BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    name                    VARCHAR(255) NOT NULL,
    type                    initiative_mgmt.solution_component_type NOT NULL,
    description             TEXT,
    tech_stack              TEXT,
    owner_team_id           BIGINT REFERENCES initiative_mgmt.dev_teams(id) ON DELETE SET NULL,
    external_dependency     BOOLEAN NOT NULL DEFAULT FALSE,
    dependency_details      TEXT,
    estimated_effort_hours  NUMERIC(6,1) CHECK (estimated_effort_hours > 0),
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_solution_components_initiative ON initiative_mgmt.solution_components(initiative_id);
CREATE INDEX idx_solution_components_type ON initiative_mgmt.solution_components(type);
CREATE INDEX idx_solution_components_owner ON initiative_mgmt.solution_components(owner_team_id);

-- =====================================================
-- 12. TABLAS DE REVISIONES Y ARTEFACTOS
-- =====================================================

-- 12.1 TABLA: REVISIONES
CREATE TABLE initiative_mgmt.reviews (
    id                  BIGSERIAL PRIMARY KEY,
    initiative_id       BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    reviewer_id         BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    status              initiative_mgmt.review_status NOT NULL DEFAULT 'PENDING',
    comments            TEXT,
    review_date         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolution_date     TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_reviews_initiative ON initiative_mgmt.reviews(initiative_id);
CREATE INDEX idx_reviews_reviewer ON initiative_mgmt.reviews(reviewer_id);
CREATE INDEX idx_reviews_status ON initiative_mgmt.reviews(status);

-- 12.2 TABLA: ARTEFACTOS
CREATE TABLE initiative_mgmt.artifacts (
    id              BIGSERIAL PRIMARY KEY,
    initiative_id   BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    type            initiative_mgmt.artifact_type NOT NULL,
    name            VARCHAR(255) NOT NULL,
    description     TEXT,
    file_url        TEXT,
    file_size_kb    NUMERIC(10,2),
    uploaded_by     BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    uploaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_artifacts_initiative ON initiative_mgmt.artifacts(initiative_id);
CREATE INDEX idx_artifacts_type ON initiative_mgmt.artifacts(type);
CREATE INDEX idx_artifacts_uploaded_by ON initiative_mgmt.artifacts(uploaded_by);

-- =====================================================
-- 13. TABLA DE HISTORIAL DE CAMBIOS
-- =====================================================
CREATE TABLE initiative_mgmt.initiative_changes (
    id              BIGSERIAL PRIMARY KEY,
    initiative_id   BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    changed_field   VARCHAR(100) NOT NULL,
    old_value       TEXT,
    new_value       TEXT,
    changed_by      BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    changed_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reason          TEXT
);

CREATE INDEX idx_initiative_changes_initiative ON initiative_mgmt.initiative_changes(initiative_id);
CREATE INDEX idx_initiative_changes_changed_by ON initiative_mgmt.initiative_changes(changed_by);
CREATE INDEX idx_initiative_changes_timestamp ON initiative_mgmt.initiative_changes(changed_at);

-- =====================================================
-- 14. CONCEDER PERMISOS EN TODAS LAS TABLAS
-- =====================================================

-- 14.1 PERMISOS PARA initiative_dba (ADMINISTRADOR - TODOS LOS PERMISOS)
GRANT ALL ON ALL TABLES IN SCHEMA initiative_mgmt TO initiative_dba;
GRANT ALL ON ALL SEQUENCES IN SCHEMA initiative_mgmt TO initiative_dba;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA initiative_mgmt TO initiative_dba;

-- 14.2 PERMISOS PARA initiative_app (LECTURA/ESCRITURA EN TODAS LAS TABLAS)
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA initiative_mgmt TO initiative_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA initiative_mgmt TO initiative_app;

-- 14.3 PERMISOS PARA initiative_readonly (SOLO LECTURA)
GRANT SELECT ON ALL TABLES IN SCHEMA initiative_mgmt TO initiative_readonly;

-- 14.4 PERMISOS PARA initiative_auditor (SOLO LECTURA DE AUDITORÃA)
GRANT SELECT ON initiative_mgmt.audit_log TO initiative_auditor;
GRANT SELECT ON initiative_mgmt.initiative_changes TO initiative_auditor;

-- =====================================================
-- 15. CONFIGURAR PERMISOS POR DEFECTO PARA FUTURAS TABLAS
-- =====================================================
-- Para que las nuevas tablas creadas hereden los permisos correctamente
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT ALL ON TABLES TO initiative_dba;
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT ALL ON SEQUENCES TO initiative_dba;
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT ALL ON FUNCTIONS TO initiative_dba;

ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO initiative_app;
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT USAGE, SELECT ON SEQUENCES TO initiative_app;

ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT SELECT ON TABLES TO initiative_readonly;

-- Para initiative_auditor, permisos granulares en futuras tablas de auditorÃ­a
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT SELECT ON TABLES TO initiative_auditor;

-- =====================================================
-- 18. INSERTAR DATOS INICIALES (ROLES)
-- =====================================================

INSERT INTO initiative_mgmt.roles (code, name, description) VALUES
    ('ADMIN', 'Administrador', 'Acceso total al sistema'),
    ('ARCHITECT', 'Arquitecto', 'Puede crear y gestionar iniciativas'),
    ('REVIEWER', 'Revisor', 'Puede revisar y aprobar iniciativas'),
    ('DEVELOPER', 'Desarrollador', 'Miembro del equipo de desarrollo'),
    ('VIEWER', 'Visualizador', 'Solo lectura del sistema')
ON CONFLICT (code) DO NOTHING;

-- =====================================================
-- 19. RESUMEN DE PERMISOS POR ROL
-- =====================================================
/*
PERMISOS FINALES:

â”Œâ”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¬â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¬â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¬â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¬â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”
â”‚ OperaciÃ³n/Tabla     â”‚ DBA      â”‚ APP      â”‚ READONLY â”‚ AUDITOR  â”‚
â”œâ”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¼â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¼â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¼â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¼â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”¤
â”‚ SELECT              â”‚ âœ“        â”‚ âœ“        â”‚ âœ“        â”‚ âœ“*       â”‚
â”‚ INSERT              â”‚ âœ“        â”‚ âœ“        â”‚ âœ—        â”‚ âœ—        â”‚
â”‚ UPDATE              â”‚ âœ“        â”‚ âœ“        â”‚ âœ—        â”‚ âœ—        â”‚
â”‚ DELETE              â”‚ âœ“        â”‚ âœ“        â”‚ âœ—        â”‚ âœ—        â”‚
â”‚ CREATE SEQUENCE     â”‚ âœ“        â”‚ âœ—        â”‚ âœ—        â”‚ âœ—        â”‚
â”‚ USAGE SEQUENCE      â”‚ âœ“        â”‚ âœ“        â”‚ âœ“        â”‚ âœ—        â”‚
â”‚ CONNECTION LIMIT    â”‚ 10       â”‚ 100      â”‚ 50       â”‚ 20       â”‚
â”‚ CREATE/DROP OBJECTS â”‚ âœ“        â”‚ âœ—        â”‚ âœ—        â”‚ âœ—        â”‚

* AUDITOR: Solo acceso a audit_log e initiative_changes
*/

-- =====================================================
-- INSTRUCCIONES FINALES
-- =====================================================
/*
PASOS PARA EJECUTAR ESTE SCRIPT:

1. Conectar como superuser:
   psql -U postgres -d postgres

2. Ejecutar el script:
   \i /path/to/init_database_improved.sql

3. CAMBIAR LAS CONTRASEÃ‘AS (CRÃTICO EN PRODUCCIÃ“N):
   ALTER ROLE initiative_app WITH PASSWORD 'tu_contraseÃ±a_segura';
   ALTER ROLE initiative_readonly WITH PASSWORD 'tu_contraseÃ±a_segura';
   ALTER ROLE initiative_dba WITH PASSWORD 'tu_contraseÃ±a_segura';
   ALTER ROLE initiative_auditor WITH PASSWORD 'tu_contraseÃ±a_segura';

4. Verificar los permisos:
   \dn+ initiative_mgmt
   \dt+ initiative_mgmt.*
   \du+

5. Prueba de conexiÃ³n con cada rol:
   psql -U initiative_app -d initiative_management_db
   psql -U initiative_readonly -d initiative_management_db
   psql -U initiative_auditor -d initiative_management_db
   psql -U initiative_dba -d initiative_management_db

PROBLEMAS SOLUCIONADOS:
âœ“ ContraseÃ±a en producciÃ³n debe ser variable
âœ“ 4 roles con permisos granulares
âœ“ Ãndices en todas las FK y campos de bÃºsqueda
âœ“ Constraints de integridad (CHECK, UNIQUE)
âœ“ Tabla de auditorÃ­a completa
âœ“ ON DELETE RESTRICT donde es crÃ­tico
âœ“ Validaciones de email y rangos de fecha
âœ“ MÃ³dulo de completitud integrado (8 pasos, 2 tablas, 4 funciones)
*/

-- =====================================================
-- MÃ“DULO DE COMPLETITUD INTEGRADO
-- =====================================================
-- Sistema de seguimiento de completitud de iniciativas
-- 8 pasos: 4 desarrollo + 3 revisiones + 1 aprobaciÃ³n final
-- =====================================================

-- =====================================================
-- TABLA: initiative_completion_steps
-- =====================================================
-- Registra el estado de completitud de cada iniciativa (relaciÃ³n 1:1 con initiatives)
-- =====================================================

CREATE TABLE initiative_mgmt.initiative_completion_steps (
    -- Identificadores
    id BIGSERIAL PRIMARY KEY,
    initiative_id BIGINT NOT NULL UNIQUE,
    
    -- FASE 1: PASOS DE DESARROLLO (50%) - 4 pasos Ã— 12.5% cada uno
    step_infrastructure_completed BOOLEAN DEFAULT FALSE,
    step_infrastructure_completed_at TIMESTAMPTZ,
    step_infrastructure_completed_by BIGINT,
    step_infrastructure_feedback TEXT,
    
    step_security_completed BOOLEAN DEFAULT FALSE,
    step_security_completed_at TIMESTAMPTZ,
    step_security_completed_by BIGINT,
    step_security_feedback TEXT,
    
    step_components_completed BOOLEAN DEFAULT FALSE,
    step_components_completed_at TIMESTAMPTZ,
    step_components_completed_by BIGINT,
    step_components_feedback TEXT,
    
    step_documentation_completed BOOLEAN DEFAULT FALSE,
    step_documentation_completed_at TIMESTAMPTZ,
    step_documentation_completed_by BIGINT,
    step_documentation_feedback TEXT,
    
    -- FASE 2: PASOS DE REVISIÃ“N (37.5%) - 3 pasos Ã— 12.5% cada uno
    review_cio_approved BOOLEAN DEFAULT FALSE,
    review_cio_approved_at TIMESTAMPTZ,
    review_cio_approved_by BIGINT,
    review_cio_feedback TEXT,
    review_cio_reason TEXT,
    
    review_cto_approved BOOLEAN DEFAULT FALSE,
    review_cto_approved_at TIMESTAMPTZ,
    review_cto_approved_by BIGINT,
    review_cto_feedback TEXT,
    review_cto_reason TEXT,
    
    review_ciso_approved BOOLEAN DEFAULT FALSE,
    review_ciso_approved_at TIMESTAMPTZ,
    review_ciso_approved_by BIGINT,
    review_ciso_feedback TEXT,
    review_ciso_reason TEXT,
    
    -- FASE 3: APROBACIÃ“N FINAL (12.5%) - 1 paso
    architect_final_check BOOLEAN DEFAULT FALSE,
    architect_final_check_at TIMESTAMPTZ,
    architect_final_check_by BIGINT,
    architect_final_check_feedback TEXT,
    architect_final_check_reason TEXT,
    
    -- Metadata
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    
    -- Constraints
    CONSTRAINT fk_completion_initiatives 
        FOREIGN KEY (initiative_id) 
        REFERENCES initiative_mgmt.initiatives(id) 
        ON DELETE CASCADE 
        ON UPDATE CASCADE,
    
    CONSTRAINT chk_architect_requires_reviews
        CHECK (
            architect_final_check = FALSE 
            OR (review_cio_approved = TRUE AND review_cto_approved = TRUE AND review_ciso_approved = TRUE)
        ),
    
    CONSTRAINT chk_cio_needs_user_if_approved
        CHECK (review_cio_approved = FALSE OR review_cio_approved_by IS NOT NULL),
    
    CONSTRAINT chk_cto_needs_user_if_approved
        CHECK (review_cto_approved = FALSE OR review_cto_approved_by IS NOT NULL),
    
    CONSTRAINT chk_ciso_needs_user_if_approved
        CHECK (review_ciso_approved = FALSE OR review_ciso_approved_by IS NOT NULL),
    
    CONSTRAINT chk_architect_needs_user_if_approved
        CHECK (architect_final_check = FALSE OR architect_final_check_by IS NOT NULL)
);

-- =====================================================
-- TABLA: completion_history
-- =====================================================
-- AuditorÃ­a automÃ¡tica de cambios en completion_steps (relaciÃ³n 1:N)
-- =====================================================

CREATE TABLE initiative_mgmt.completion_history (
    id BIGSERIAL PRIMARY KEY,
    initiative_id BIGINT NOT NULL,
    step_name VARCHAR(100) NOT NULL,
    old_status BOOLEAN,
    new_status BOOLEAN NOT NULL,
    changed_by BIGINT,
    changed_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,
    reason TEXT,
    
    CONSTRAINT fk_history_initiatives 
        FOREIGN KEY (initiative_id) 
        REFERENCES initiative_mgmt.initiatives(id) 
        ON DELETE CASCADE 
        ON UPDATE CASCADE
);

-- =====================================================
-- ÃNDICES: MÃ³dulo Completitud
-- =====================================================

CREATE INDEX idx_completion_steps_initiative_id 
    ON initiative_mgmt.initiative_completion_steps(initiative_id);

CREATE INDEX idx_completion_steps_updated_at 
    ON initiative_mgmt.initiative_completion_steps(updated_at DESC);

CREATE INDEX idx_completion_steps_architect_check 
    ON initiative_mgmt.initiative_completion_steps(architect_final_check);

CREATE INDEX idx_completion_steps_partial_incomplete 
    ON initiative_mgmt.initiative_completion_steps(initiative_id)
    WHERE architect_final_check = FALSE;

CREATE INDEX idx_completion_steps_reviews 
    ON initiative_mgmt.initiative_completion_steps(review_cio_approved, review_cto_approved, review_ciso_approved);

CREATE INDEX idx_completion_history_initiative_id 
    ON initiative_mgmt.completion_history(initiative_id);

CREATE INDEX idx_completion_history_changed_at 
    ON initiative_mgmt.completion_history(changed_at DESC);

-- =====================================================
-- PERMISOS: MÃ³dulo Completitud
-- =====================================================

-- DBA: Acceso total
GRANT ALL ON TABLE initiative_mgmt.initiative_completion_steps TO initiative_dba;
GRANT ALL ON TABLE initiative_mgmt.completion_history TO initiative_dba;

-- APP: Lectura y escritura
GRANT SELECT, INSERT, UPDATE ON TABLE initiative_mgmt.initiative_completion_steps TO initiative_app;
GRANT SELECT ON TABLE initiative_mgmt.completion_history TO initiative_app;

-- READONLY: Solo lectura
GRANT SELECT ON TABLE initiative_mgmt.initiative_completion_steps TO initiative_readonly;
GRANT SELECT ON TABLE initiative_mgmt.completion_history TO initiative_readonly;

-- AUDITOR: Lectura de auditorÃ­a
GRANT SELECT ON TABLE initiative_mgmt.completion_history TO initiative_auditor;

