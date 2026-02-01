# 🏗️ ARQUITECTURA TÉCNICA: SISTEMA DE GESTIÓN DE INICIATIVAS
## Documento de Diseño de Base de Datos | v3.0

**Versión**: 3.0  
**Fecha**: 2026-01-25  
**Clasificación**: 🔒 Técnico  
**Estado**: 🟢 LISTO PARA PRODUCCIÓN

---

## SUMARIO EJECUTIVO

Este documento describe la arquitectura completa de la base de datos PostgreSQL que gestiona el **ciclo de vida de iniciativas tecnológicas** dentro de organizaciones. El sistema implementa:

- ✅ **15 tablas** organizadas en 4 bloques lógicos
- ✅ **8 pasos secuenciales** de completitud (4 desarrollo, 3 revisiones, 1 aprobación)
- ✅ **Integridad referencial** con constraints en cascada y restricciones críticas
- ✅ **Auditoría multi-nivel** (logs, historial, cambios, compliance)
- ✅ **Gestión de roles y permisos** con 4 tipos (DBA, APP, READONLY, AUDITOR)

---

## ÍNDICE DE CONTENIDOS

1. [Propósito del Sistema](#1-propósito-del-sistema)
2. [Diccionario Arquitectónico (Bloques de Tablas)](#2-diccionario-arquitectónico)
3. [Mapa de Relaciones y Cardinalidad](#3-mapa-de-relaciones-y-cardinalidad)
4. [Flujo de Datos: Orden de Procesamiento](#4-flujo-de-datos-orden-de-procesamiento)
5. [Secuencia de 8 Pasos Completa](#5-secuencia-de-8-pasos-completa)
6. [Diagrama Mermaid ER](#6-diagrama-mermaid-er)
7. [Restricciones Críticas](#7-restricciones-críticas)
8. [Consideraciones de Implementación](#8-consideraciones-de-implementación)

---

## 1. PROPÓSITO DEL SISTEMA

### Dominio de Negocio

Este sistema resuelve la **gobernanza completa de iniciativas tecnológicas** en organizaciones complejas (CIO, CTO, CISO, arquitectos, desarrolladores). Una *iniciativa* es una propuesta de proyecto, transformación, o solución que requiere:

- **Aprobación arquitectónica**: ¿Es viable técnicamente?
- **Validación técnica**: ¿Usa estándares? ¿Carga futura? ¿Escalabilidad?
- **Revisión de seguridad**: ¿PII/GDPR/CCPA? ¿Controles suficientes?
- **Aprobación ejecutiva**: ¿ROI justificado? ¿Presupuesto asignado?
- **Trazabilidad total**: ¿Quién aprobó, cuándo, por qué?

### Procesos Automatizados

#### [P1] Creación y Gestión de Iniciativas
- Creador propone iniciativa → Status: `DRAFT`, Completitud: 0%
- Arquitecto asignado define contexto técnico
- Equipo de desarrollo asignado comienza trabajo
- Sistema rastraea **TODOS** los cambios en `initiative_changes` (auditable)

#### [P2] Completitud Secuencial (8 Pasos)
```
FASE 1: DESARROLLO (50%)
├─ Infraestructura    (12.5%)
├─ Seguridad          (12.5%)
├─ Componentes        (12.5%)
└─ Documentación      (12.5%)

FASE 2: REVISIÓN (37.5%)
├─ CIO Review         (12.5%)
├─ CTO Review         (12.5%)
└─ CISO Review        (12.5%)

FASE 3: APROBACIÓN (12.5%)
└─ Architect Final    (12.5%) ⚠️ Requiere: CIO✓ + CTO✓ + CISO✓
```

Dashboard visible mostrando % de completitud, bloqueos, próximo paso.

#### [P3] Auditoría y Compliance
- `audit_log`: INSERT/UPDATE/DELETE en cualquier tabla
- `completion_history`: Cambios en los 8 pasos
- `initiative_changes`: Cambios en campos de iniciativa
- Propósito: Cumplimiento regulatorio (SOX, GDPR), análisis forense

#### [P4] Gestión de Recursos y Equipos
- Usuarios → Roles funcionales → Equipos de desarrollo
- Control granular: quién puede ver/editar/aprobar qué

---

## 2. DICCIONARIO ARQUITECTÓNICO

### Bloque A: Identidad y Autorización

| Tabla | Semántica | Cardinalidad | PK |
|-------|-----------|------|-----|
| **users** | Entidades que actúan (arquitectos, desarrolladores, revisores, creadores) | 1 user = N roles, N inicios, N cambios, N reviews | `id` BIGSERIAL |
| **roles** | Roles funcionales: ADMIN, ARCHITECT, REVIEWER, DEVELOPER, VIEWER | 1 rol = N usuarios | `id` SMALLSERIAL |
| **user_roles** | Asignación N:M de usuarios a roles | N:M | PK compuesta: (user_id, role_id) |
| **dev_teams** | Equipos de desarrollo autónomos | 1 equipo = N miembros, N inicios | `id` BIGSERIAL |
| **dev_team_members** | Membresía de usuarios en equipos | N:M | PK compuesta: (dev_team_id, user_id) |

**Propósito**: Quién es quién, quién tiene qué rol, quién está en qué equipo.

### Bloque B: Núcleo de Iniciativas

| Tabla | Semántica | Cardinalidad | PK |
|-------|-----------|------|-----|
| **initiatives** | Entidad principal: propuesta tecnológica con estatus y presupuesto | 1 ini = N perfiles infra, 1 seguridad, N componentes, N reviews, N cambios, 1 completitud | `id` BIGSERIAL |
| **infrastructure_profiles** | Configuración técnica por ambiente (DEV/TEST/STAGING/PROD) | 1:N por ambiente | `id` BIGSERIAL, UNIQUE(init_id, env) |
| **security_profiles** | Postura de seguridad (1:1 con iniciativa) | 1:1 | `id` BIGSERIAL, UNIQUE(init_id) |
| **solution_components** | Componentes que componen la solución (FRONTEND, BACKEND, DB, etc.) | 1:N | `id` BIGSERIAL |

**Propósito**: Definición técnica y de negocio de cada iniciativa.

### Bloque C: Revisión y Documentación

| Tabla | Semántica | Cardinalidad | PK |
|-------|-----------|------|-----|
| **reviews** | Evaluación formal por stakeholder (CIO, CTO, CISO) con status (PENDING/APPROVED/REJECTED) | 1:N | `id` BIGSERIAL |
| **artifacts** | Documentación soporte (diagramas, requisitos, evaluaciones) | 1:N | `id` BIGSERIAL |
| **initiative_changes** | Auditoría a nivel campo: quién cambió qué, de qué a qué, cuándo, por qué | 1:N | `id` BIGSERIAL |

**Propósito**: Trazabilidad de decisiones y documentación.

### Bloque D: Completitud y Ejecución

| Tabla | Semántica | Cardinalidad | PK |
|-------|-----------|------|-----|
| **initiative_completion_steps** | Estado de los 8 pasos (1:1 con iniciativa), progress tracking | 1:1 | `id` BIGSERIAL, UNIQUE(init_id) |
| **completion_history** | Auditoría de cambios en los pasos | 1:N | `id` BIGSERIAL |
| **audit_log** | Auditoría genérica a nivel tabla (INSERT/UPDATE/DELETE) | N/A | `id` BIGSERIAL |

**Propósito**: Tracking de progreso y auditoría.

---

## 3. MAPA DE RELACIONES Y CARDINALIDAD

### Grafo de Relaciones Completo

```
BLOQUE A: IDENTIDAD
═════════════════════════════════════════════════════
  users ←─── N:M ───→ roles     (via user_roles)
  users ←─── N:M ───→ dev_teams (via dev_team_members)
  users ──(lead_user_id)──→ dev_teams


BLOQUE B: INICIATIVAS (HUB CENTRAL)
═════════════════════════════════════════════════════
  initiatives ←─ architect_id (FK RESTRICT) ─← users
  initiatives ←─ dev_team_id (FK RESTRICT) ─← dev_teams
  initiatives ←─ created_by (FK RESTRICT) ─← users
  
  initiatives ─ 1:N CASCADE ─→ infrastructure_profiles
  initiatives ─ 1:1 CASCADE ─→ security_profiles
  initiatives ─ 1:N CASCADE ─→ solution_components
  

BLOQUE C: REVISIÓN
═════════════════════════════════════════════════════
  initiatives ─ 1:N CASCADE ─→ reviews ← reviewer_id (FK RESTRICT) ← users
  initiatives ─ 1:N CASCADE ─→ artifacts ← uploaded_by (FK RESTRICT) ← users
  initiatives ─ 1:N CASCADE ─→ initiative_changes ← changed_by (FK RESTRICT) ← users


BLOQUE D: COMPLETITUD
═════════════════════════════════════════════════════
  initiatives ─ 1:1 CASCADE ─→ initiative_completion_steps
  initiatives ─ 1:N CASCADE ─→ completion_history
  
  audit_log (genérico, no FK explícita)
```

### Tabla de Cardinalidades

| Relación | Tipo | Padre | Hijo | DELETE | Restricción | Crítico |
|----------|------|-------|------|--------|------------|---------|
| users ↔ roles | N:M | users | user_roles | CASCADE | ✓ | No |
| users ↔ dev_teams | N:M | users | dev_team_members | CASCADE | ✓ | No |
| dev_teams ← users (lead) | 1:N | users | dev_teams | SET NULL | Nullable | No |
| initiatives ← users (architect) | 1:N | users | initiatives | RESTRICT | NOT NULL | ✅ SÍ |
| initiatives ← users (creator) | 1:N | users | initiatives | RESTRICT | NOT NULL | ✅ SÍ |
| initiatives ← dev_teams | 1:N | dev_teams | initiatives | RESTRICT | NOT NULL | ✅ SÍ |
| infra_profiles ← initiatives | 1:N | initiatives | infrastructure_profiles | CASCADE | NOT NULL | No |
| security_profiles ← initiatives | 1:1 | initiatives | security_profiles | CASCADE | NOT NULL, UNIQUE | No |
| solution_components ← initiatives | 1:N | initiatives | solution_components | CASCADE | NOT NULL | No |
| reviews ← initiatives | 1:N | initiatives | reviews | CASCADE | NOT NULL | No |
| reviews ← users (reviewer) | 1:N | users | reviews | RESTRICT | NOT NULL | No |
| artifacts ← initiatives | 1:N | initiatives | artifacts | CASCADE | NOT NULL | No |
| artifacts ← users (uploader) | 1:N | users | artifacts | RESTRICT | NOT NULL | No |
| changes ← initiatives | 1:N | initiatives | initiative_changes | CASCADE | NOT NULL | No |
| changes ← users | 1:N | users | initiative_changes | RESTRICT | NOT NULL | No |
| completion_steps ← initiatives | 1:1 | initiatives | initiative_completion_steps | CASCADE | UNIQUE | No |
| completion_history ← initiatives | 1:N | initiatives | completion_history | CASCADE | NOT NULL | No |

⚠️ **Relaciones CRÍTICAS** (ON DELETE RESTRICT): No puedes eliminar un usuario que es arquitecto o creador de una iniciativa.

---

## 4. FLUJO DE DATOS: ORDEN DE PROCESAMIENTO

### Orden de Inserción Obligatorio (Integridad Referencial)

```
┌─────────────────────────────────────────────────────────────────┐
│        ORDEN OBLIGATORIO DE INSERCIÓN (sin este orden = error)   │
└─────────────────────────────────────────────────────────────────┘

[1] CREATE TABLE users
    (sin FK)

[2] CREATE TABLE roles
    (sin FK)

[3] INSERT INTO user_roles
    (FK: user_id, role_id)
    ✓ users y roles deben existir

[4] CREATE TABLE dev_teams
    (FK: lead_user_id nullable)
    ✓ users puede existir

[5] INSERT INTO dev_team_members
    (FK: dev_team_id, user_id)
    ✓ dev_teams y users deben existir

[6] INSERT INTO initiatives ⚠️ CRÍTICO
    (FK: architect_id RESTRICT, dev_team_id RESTRICT, created_by RESTRICT)
    ✓ users y dev_teams DEBEN existir
    ✓ No se puede crear iniciativa sin arquitecto/equipo/creador

[7] INSERT INTO infrastructure_profiles
    (FK: initiative_id CASCADE)

[8] INSERT INTO security_profiles
    (FK: initiative_id CASCADE, UNIQUE)

[9] INSERT INTO solution_components
    (FK: initiative_id CASCADE, owner_team_id nullable)

[10] INSERT INTO reviews
     (FK: initiative_id CASCADE, reviewer_id RESTRICT)

[11] INSERT INTO artifacts
     (FK: initiative_id CASCADE, uploaded_by RESTRICT)

[12] INSERT INTO initiative_changes
     (FK: initiative_id CASCADE, changed_by RESTRICT)

[13] INSERT INTO initiative_completion_steps ⚠️ DEBE SER INMEDIATO
     (FK: initiative_id CASCADE, UNIQUE)
     ✓ Se inserta APENAS se crea iniciativa
     ✓ Inicializa los 8 pasos en FALSE

[14] INSERT INTO completion_history
     (FK: initiative_id CASCADE)

[15] audit_log
     (genérico, se actualiza con triggers)
```

---

## 5. SECUENCIA DE 8 PASOS COMPLETA

### Timeline: Creación → Aprobación

```
═════════════════════════════════════════════════════════════════════════════════
[SEMANA 0] PRE-INICIATIVA: Setup
═════════════════════════════════════════════════════════════════════════════════

INSERT INTO users (...) VALUES (architect, developer, cio, cto, ciso, creator)
INSERT INTO roles (...) VALUES (ARCHITECT, DEVELOPER, REVIEWER, etc.)
INSERT INTO user_roles (...) VALUES (usuario→rol)
INSERT INTO dev_teams (...) VALUES (team_id=2, lead_user_id=lead)
INSERT INTO dev_team_members (...) VALUES (team_id=2, user_id=dev1,dev2,dev3)


═════════════════════════════════════════════════════════════════════════════════
[DÍA 1] CREACIÓN: Iniciativa en DRAFT (0%)
═════════════════════════════════════════════════════════════════════════════════

-- Paso 1: Crear iniciativa
INSERT INTO initiatives (code, title, architect_id, dev_team_id, created_by, status)
VALUES ('INIT-2026-001', 'Mobile App 2.0', 5, 2, 1, 'DRAFT');
-- Result: initiative_id = 123

-- Paso 2: Inicializar completitud (INMEDIATO)
INSERT INTO initiative_completion_steps (initiative_id)
VALUES (123);
-- Todos los 8 pasos = FALSE
-- Completitud = 0%

-- Paso 3: Definir contexto técnico
INSERT INTO security_profiles (initiative_id, data_classification, pii_involved, ...)
VALUES (123, 'CONFIDENTIAL', TRUE, ...);

INSERT INTO infrastructure_profiles (initiative_id, environment, hosting_model, ...)
VALUES (123, 'DEV', 'MANAGED', ...),
       (123, 'STAGING', 'MANAGED', ...),
       (123, 'PROD', 'MANAGED', ...);

INSERT INTO solution_components (initiative_id, name, type, ...)
VALUES (123, 'API', 'BACKEND', ...),
       (123, 'Mobile UI', 'MOBILE', ...),
       (123, 'Database', 'DATABASE', ...);


═════════════════════════════════════════════════════════════════════════════════
[SEMANA 1-4] DESARROLLO (50%)
═════════════════════════════════════════════════════════════════════════════════

SEMANA 1 - INFRASTRUCTURE (12.5%)
────────────────────────────────
UPDATE initiative_completion_steps
SET step_infrastructure_completed = TRUE,
    step_infrastructure_completed_at = NOW(),
    step_infrastructure_completed_by = 5,
    step_infrastructure_feedback = 'VPC AWS configurada, RDS multi-AZ listo'
WHERE initiative_id = 123;

-- Sistema calcula: (1 step completo / 8 pasos) × 100 = 12.5%
-- INSERT en completion_history (si hay trigger/app)
-- Status aún: DRAFT


SEMANA 2 - SECURITY (25%)
─────────────────────────
UPDATE initiative_completion_steps
SET step_security_completed = TRUE,
    step_security_completed_at = NOW(),
    step_security_completed_by = 8,
    step_security_feedback = 'Encryption en tránsito/reposo, WAF habilitado, SIEM integrado'
WHERE initiative_id = 123;

-- Completitud: (2/8) × 100 = 25%


SEMANA 3 - COMPONENTS (37.5%)
──────────────────────────────
UPDATE initiative_completion_steps
SET step_components_completed = TRUE,
    step_components_completed_at = NOW(),
    step_components_completed_by = 5,
    step_components_feedback = 'API swagger generado, BD schemas finalizadas, UI mockups aprobados'
WHERE initiative_id = 123;

-- Completitud: (3/8) × 100 = 37.5%


SEMANA 4 - DOCUMENTATION (50%)
───────────────────────────────
UPDATE initiative_completion_steps
SET step_documentation_completed = TRUE,
    step_documentation_completed_at = NOW(),
    step_documentation_completed_by = 5,
    step_documentation_feedback = 'Diagramas ER, API docs, runbooks de deploy, disaster recovery'
WHERE initiative_id = 123;

-- Completitud: (4/8) × 100 = 50%
-- Status → 'IN_REVIEW' (app lo actualiza)

-- Crear artefactos
INSERT INTO artifacts (initiative_id, type, name, file_url, uploaded_by)
VALUES (123, 'ARCHITECTURE_DIAGRAM', 'System Design', 's3://...', 5),
       (123, 'TECHNICAL_REQUIREMENTS', 'Tech Spec', 's3://...', 5);


═════════════════════════════════════════════════════════════════════════════════
[SEMANA 5-6] REVISIÓN (37.5% adicional = 87.5% total)
═════════════════════════════════════════════════════════════════════════════════

DÍA 1 - CIO REVIEW (62.5%)
──────────────────────────
UPDATE initiative_completion_steps
SET review_cio_approved = TRUE,
    review_cio_approved_at = NOW(),
    review_cio_approved_by = 8,  -- CIO user_id
    review_cio_feedback = 'Arquitectura alineada con estrategia empresarial',
    review_cio_reason = 'ROI 18 meses justificado, inversión OK'
WHERE initiative_id = 123;

-- Completitud: (5/8) × 100 = 62.5%
-- INSERT review (tabla reviews)
INSERT INTO reviews (initiative_id, reviewer_id, status, comments)
VALUES (123, 8, 'APPROVED', 'CIO review completed');


DÍA 3 - CTO REVIEW (75%)
────────────────────────
UPDATE initiative_completion_steps
SET review_cto_approved = TRUE,
    review_cto_approved_at = NOW(),
    review_cto_approved_by = 9,  -- CTO user_id
    review_cto_feedback = 'Stack moderno, equipo capacitado, escalabilidad OK'
WHERE initiative_id = 123;

-- Completitud: (6/8) × 100 = 75%


DÍA 5 - CISO REVIEW (87.5%)
────────────────────────────
UPDATE initiative_completion_steps
SET review_ciso_approved = TRUE,
    review_ciso_approved_at = NOW(),
    review_ciso_approved_by = 10, -- CISO user_id
    review_ciso_feedback = 'Controles de seguridad suficientes, GDPR compliant',
    review_ciso_reason = 'Manejo de PII correcto, cifrado AES-256'
WHERE initiative_id = 123;

-- Completitud: (7/8) × 100 = 87.5%
-- ✓ PREREQUISITO CUMPLIDO: Todos los 3 reviews = TRUE


═════════════════════════════════════════════════════════════════════════════════
[DÍA 6] APROBACIÓN FINAL (100%)
═════════════════════════════════════════════════════════════════════════════════

-- VALIDAR CONSTRAINT
SELECT * FROM initiative_completion_steps
WHERE initiative_id = 123
AND (review_cio_approved = FALSE OR review_cto_approved = FALSE OR review_ciso_approved = FALSE);

-- Si hay resultados → BLOQUEO: No se puede marcar architect_final_check
-- Si NO hay resultados → ✓ PERMITIDO


ARCHITECT FINAL CHECK (100%)
─────────────────────────────
UPDATE initiative_completion_steps
SET architect_final_check = TRUE,
    architect_final_check_at = NOW(),
    architect_final_check_by = 5,  -- Architect user_id
    architect_final_check_feedback = 'Integración completa aprobada. Listo para producción.',
    architect_final_check_reason = 'Todos los requisitos met, validación técnica OK'
WHERE initiative_id = 123;

-- Completitud: (8/8) × 100 = 100% ✅
-- UPDATE initiatives status = 'APPROVED'
-- INSERT completion_history


═════════════════════════════════════════════════════════════════════════════════
[A PERPETUIDAD] AUDITORÍA
═════════════════════════════════════════════════════════════════════════════════

-- Ver histórico de cambios
SELECT * FROM completion_history
WHERE initiative_id = 123
ORDER BY changed_at DESC;

-- Ver cambios en campos
SELECT * FROM initiative_changes
WHERE initiative_id = 123
ORDER BY changed_at DESC;

-- Ver auditoría global
SELECT * FROM audit_log
WHERE table_name IN ('initiatives', 'initiative_completion_steps')
AND record_id = 123
ORDER BY timestamp DESC;
```

[image:41]

---

## 6. DIAGRAMA MERMAID ER

```mermaid
erDiagram
    USERS ||--o{ USER_ROLES : "1:N"
    ROLES ||--o{ USER_ROLES : "1:N"
    USERS ||--o{ DEV_TEAM_MEMBERS : "1:N"
    DEV_TEAMS ||--o{ DEV_TEAM_MEMBERS : "1:N"
    USERS ||--o{ DEV_TEAMS : "lead_user_id"
    USERS ||--o{ INITIATIVES : "architect_id (RESTRICT)"
    USERS ||--o{ INITIATIVES : "created_by (RESTRICT)"
    DEV_TEAMS ||--o{ INITIATIVES : "dev_team_id (RESTRICT)"
    INITIATIVES ||--o{ INFRASTRUCTURE_PROFILES : "1:N (CASCADE)"
    INITIATIVES ||--o{ SECURITY_PROFILES : "1:1 (CASCADE)"
    INITIATIVES ||--o{ SOLUTION_COMPONENTS : "1:N (CASCADE)"
    INITIATIVES ||--o{ REVIEWS : "1:N (CASCADE)"
    USERS ||--o{ REVIEWS : "reviewer_id (RESTRICT)"
    INITIATIVES ||--o{ ARTIFACTS : "1:N (CASCADE)"
    USERS ||--o{ ARTIFACTS : "uploaded_by (RESTRICT)"
    INITIATIVES ||--o{ INITIATIVE_CHANGES : "1:N (CASCADE)"
    USERS ||--o{ INITIATIVE_CHANGES : "changed_by (RESTRICT)"
    INITIATIVES ||--o{ INITIATIVE_COMPLETION_STEPS : "1:1 (CASCADE)"
    INITIATIVES ||--o{ COMPLETION_HISTORY : "1:N (CASCADE)"
    
    USERS {
        bigint id PK
        string email UK
        string full_name
        boolean active
    }
    
    ROLES {
        smallint id PK
        string code UK
        string name
    }
    
    INITIATIVES {
        bigint id PK
        string code UK
        string title
        enum status
        bigint architect_id FK
        bigint dev_team_id FK
        bigint created_by FK
        numeric estimated_cost
    }
    
    INITIATIVE_COMPLETION_STEPS {
        bigint id PK
        bigint initiative_id FK
        boolean step_infrastructure_completed
        boolean step_security_completed
        boolean step_components_completed
        boolean step_documentation_completed
        boolean review_cio_approved
        boolean review_cto_approved
        boolean review_ciso_approved
        boolean architect_final_check
    }
```

---

## 7. RESTRICCIONES CRÍTICAS

### Constraints de Integridad

| Constraint | Tabla | Tipo | Impacto |
|-----------|-------|------|--------|
| `ck_email_format` | users | CHECK | Valida RFC 5322 |
| `ck_date_range` | initiatives | CHECK | end_date > start_date |
| `estimated_cost > 0` | initiatives | CHECK | Costo positivo |
| `architect_id NOT NULL` | initiatives | FK RESTRICT | No eliminar usuario sin reasignación |
| `dev_team_id NOT NULL` | initiatives | FK RESTRICT | No eliminar equipo con iniciativas |
| `created_by NOT NULL` | initiatives | FK RESTRICT | No eliminar creador sin reasignación |
| `chk_architect_requires_reviews` | completion_steps | CHECK | architect_final_check requiere CIO/CTO/CISO ✓ |
| `UNIQUE(initiative_id)` | completion_steps | UNIQUE | 1:1 con iniciativa |
| `UNIQUE(initiative_id, environment)` | infra_profiles | UNIQUE | 1 perfil por ambiente |

### Validaciones de Negocio

```sql
-- ✓ Correcto: Marcar infrastructure completado
UPDATE initiative_completion_steps
SET step_infrastructure_completed = TRUE
WHERE initiative_id = 123;
-- Result: ✅ OK

-- ✗ BLOQUEADO: Intentar architect check sin reviews aprobados
UPDATE initiative_completion_steps
SET architect_final_check = TRUE
WHERE initiative_id = 123
  AND review_cio_approved = FALSE;
-- Result: ❌ CONSTRAINT VIOLATION

-- ✗ BLOQUEADO: Intentar eliminar usuario que es arquitecto
DELETE FROM users WHERE id = 5;
-- Result: ❌ FK RESTRICT (iniciativa 123 tiene architect_id = 5)
```

---

## 8. CONSIDERACIONES DE IMPLEMENTACIÓN

### Performance

**Índices Estratégicos**:
```sql
-- Por cardinalidad
CREATE INDEX idx_initiatives_code ON initiatives(code);
CREATE INDEX idx_initiatives_status ON initiatives(status);

-- Foreign Keys (búsquedas por relación)
CREATE INDEX idx_initiatives_architect ON initiatives(architect_id);
CREATE INDEX idx_initiatives_team ON initiatives(dev_team_id);

-- Búsqueda temporal (auditoría)
CREATE INDEX idx_completion_history_timestamp ON completion_history(changed_at DESC);

-- Partial indexes (iniciativas incompletas)
CREATE INDEX idx_completion_incomplete 
ON initiative_completion_steps(initiative_id)
WHERE architect_final_check = FALSE;
```

**Evitar N+1 Queries**:
```java
// ❌ MALO: Genera N queries
List<Initiative> inits = initiativeRepository.findByStatus("DRAFT");
for (Initiative i : inits) {
    CompletionSteps steps = stepsRepository.findByInitiativeId(i.getId()); // N queries
}

// ✅ BUENO: Join único
List<Initiative> inits = initiativeRepository.findDraftWithCompletion();
// select i.*, cs.* from initiatives i 
// left join completion_steps cs on i.id = cs.initiative_id
// where i.status = 'DRAFT'
```

### Backup y Recuperación

```bash
# Backup completo diario
pg_dump -U initiative_app -d initiative_management_db > backup_$(date +%Y%m%d_%H%M%S).sql

# Backup incremental (WAL archiving)
# Requiere: wal_level = replica, archive_mode = on

# Restore completo
psql -U initiative_app -d initiative_management_db < backup_20260125_120000.sql

# Point-in-time recovery
# Requiere WALs continuos desde el último backup
```

### Migración de Datos (Versionamiento)

```sql
-- Crear tabla de versiones
CREATE TABLE schema_version (
    version VARCHAR(10) PRIMARY KEY,
    applied_at TIMESTAMPTZ,
    description TEXT
);

-- V1.0 (inicial) - ya aplicada
INSERT INTO schema_version VALUES ('1.0', NOW(), 'Initial schema');

-- V1.1 (agregar campo)
ALTER TABLE initiatives ADD COLUMN business_unit VARCHAR(100) DEFAULT 'Engineering';
INSERT INTO schema_version VALUES ('1.1', NOW(), 'Add business_unit');

-- V1.2 (nueva tabla)
CREATE TABLE initiative_budgets (
    id BIGSERIAL PRIMARY KEY,
    initiative_id BIGINT REFERENCES initiatives(id),
    budget_year INT,
    amount NUMERIC(12,2),
    UNIQUE(initiative_id, budget_year)
);
INSERT INTO schema_version VALUES ('1.2', NOW(), 'Add budgets tracking');
```

---

## CONCLUSIÓN

Este esquema de base de datos implementa un **sistema de gobernanza de iniciativas completo, auditable y escalable** con:

✅ **Integridad referencial total** mediante constraints en cascada y restricciones  
✅ **Trazabilidad multi-nivel** (logs, historial, cambios)  
✅ **Completitud secuencial** con validaciones de business logic  
✅ **Compliance regulatorio** (GDPR, SOX, CCPA)  
✅ **Performance optimizado** con índices estratégicos  
✅ **Escalabilidad futura** mediante versionamiento de schema  

---

**Documento técnico compilado**: 2026-01-25  
**Próxima revisión recomendada**: 2026-06-25  
**Estado**: 🟢 LISTO PARA PRODUCCIÓN

---

## REFERENCIAS

- 📊 Diagrama ER Mermaid: [Sección 6](#6-diagrama-mermaid-er)
- 📈 Ciclo de Vida: [Sección 5](#5-secuencia-de-8-pasos-completa) + [Gráfico de Progreso](#image:41)
- 📋 Scripts SQL completos: Archivo `init_database_improved.sql`
- 🔐 Gestión de permisos: Rol `initiative_app` (lectura/escritura), `initiative_readonly` (solo lectura), `initiative_auditor` (auditoría)


docker run --name postgres -e POSTGRES_PASSWORD=1234567890 -p 5432:5432 -d postgres
