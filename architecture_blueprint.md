# 🏗️ DOCUMENTO TÉCNICO DE ARQUITECTURA
## Sistema de Gestión de Iniciativas Tecnológicas

**Versión**: 3.0  
**Fecha**: 2026-01-25  
**Autor**: Arquitecto de Software Senior  
**Clasificación**: Técnico  
**Estado**: 🟢 Finalizado

---

## TABLA DE CONTENIDOS

1. [Propósito del Sistema](#1-propósito-del-sistema)
2. [Diccionario Arquitectónico](#2-diccionario-arquitectónico)
3. [Mapa de Relaciones y Cardinalidad](#3-mapa-de-relaciones-y-cardinalidad)
4. [Flujo de Datos y Orden de Procesamiento](#4-flujo-de-datos-y-orden-de-procesamiento)
5. [Visualización Técnica](#5-visualización-técnica)
6. [Modelo de Datos Físico](#6-modelo-de-datos-físico)
7. [Consideraciones de Implementación](#7-consideraciones-de-implementación)

---

## 1. PROPÓSITO DEL SISTEMA

### 1.1 Dominio de Negocio

Este sistema resuelve la **gestión integral del ciclo de vida de iniciativas tecnológicas** dentro de organizaciones complejas. Una *iniciativa* es una propuesta de proyecto, solución o transformación tecnológica que requiere:

- **Evaluación arquitectónica** (¿es viable?)
- **Validación técnica** (¿cumple estándares?)
- **Revisión de seguridad** (¿qué riesgos conlleva?)
- **Aprobación ejecutiva** (¿se aprueba?)
- **Trazabilidad completa** (¿cómo llegamos aquí?)

### 1.2 Procesos Automatizados

#### Proceso 1: Creación y Gestión de Iniciativas
**Flujo**:
- Creador (usuario) propone iniciativa → Status: `DRAFT`
- Arquitecto asignado define contexto técnico (infraestructura, seguridad, componentes)
- Equipo de desarrollo asignado inicia trabajo
- Sistema rastraea todos los cambios en `initiative_changes`

**Valor**: Centraliza decisiones, evita silos, mantiene historial auditable.

#### Proceso 2: Completitud Secuencial (8 Pasos)
**Fases**:
- **Desarrollo (50%)**: 4 pasos: Infrastructure, Security, Components, Documentation
- **Revisión (37.5%)**: 3 pasos: CIO, CTO, CISO reviews
- **Aprobación (12.5%)**: 1 paso: Architect final check (requiere ✓ en todos los reviews)

**Valor**: Dashboard de avance, identificación de bloqueos, transparencia de progreso.

#### Proceso 3: Auditoría y Compliance
**Mecanismos**:
- Tabla `audit_log` registra INSERT/UPDATE/DELETE en todas las tablas
- Tabla `completion_history` registra cambios en los 8 pasos
- Tabla `initiative_changes` registra cambios en campos de iniciativa
- 4 roles con permisos granulares: DBA (control total), APP (lectura/escritura), READONLY (solo lectura), AUDITOR (solo logs)

**Valor**: Cumplimiento regulatorio (SOX, GDPR), análisis forense, auditoría interna.

#### Proceso 4: Gestión de Equipos y Recursos
**Estructuras**:
- `users`: Usuarios del sistema (arquitectos, desarrolladores, revisores, etc.)
- `roles`: Roles funcionales del sistema (ADMIN, ARCHITECT, REVIEWER, DEVELOPER, VIEWER)
- `user_roles`: Asignación N:M de usuarios a roles
- `dev_teams`: Equipos de desarrollo (con líder)
- `dev_team_members`: Asignación N:M de usuarios a equipos

**Valor**: Matriz de responsabilidades clara, escalabilidad de equipos, gestión de permisos centralizada.

---

## 2. DICCIONARIO ARQUITECTÓNICO

### 2.1 Grupos de Tablas

#### Bloque A: Identidad y Autorización
```
┌─────────────────────────────────────────────────────────────┐
│                    IDENTIDAD (Identity)                      │
├─────────────────────────────────────────────────────────────┤
│ • users          → Entidades que actúan en el sistema        │
│ • roles          → Roles funcionales definidos               │
│ • user_roles     → Asignación de roles a usuarios (N:M)     │
│ • dev_teams      → Equipos de desarrollo                    │
│ • dev_team_members → Membresía en equipos (N:M)            │
│                                                              │
│ Propósito: Quién puede hacer qué en el sistema              │
│ Seguridad: Control de acceso, auditoría de actores         │
└─────────────────────────────────────────────────────────────┘
```

**Tablas principales**:
| Tabla | Semántica | Cardinalidad |
|-------|-----------|--------------|
| `users` | Representación de personas/servicios en el sistema. PK: id. Campos: email (UNIQUE), full_name, avatar_url, active, timestamps. Validaciones: email con regex, active=true por defecto. | 1 usuario = N roles, N iniciativas (como creador), N equipos (como miembro) |
| `roles` | Roles funcionales del sistema (ADMIN, ARCHITECT, REVIEWER, DEVELOPER, VIEWER). Immutable después de creación. PK: id. Campos: code (UNIQUE), name, description, created_at. | 1 rol = N usuarios |
| `user_roles` | Tabla de unión (junction table) que implementa relación N:M entre users y roles. PK compuesta: (user_id, role_id). Campos: assigned_at, assigned_by (quién asignó). | N:M |
| `dev_teams` | Equipos de desarrollo autónomos con líder opcional. PK: id. Campos: code (UNIQUE), name, description, lead_user_id (FK a users, nullable), active, timestamps. | 1 equipo = N miembros, N iniciativas asignadas |
| `dev_team_members` | Membresía de usuarios en equipos. PK compuesta: (dev_team_id, user_id). Campos: role_in_team, joined_at. | N:M |

#### Bloque B: Núcleo de Iniciativas
```
┌─────────────────────────────────────────────────────────────┐
│                 INICIATIVAS (Core Domain)                    │
├─────────────────────────────────────────────────────────────┤
│ • initiatives              → Proposición principal           │
│ • infrastructure_profiles  → Config técnica por ambiente     │
│ • security_profiles        → Postura de seguridad            │
│ • solution_components      → Piezas técnicas de la solución  │
│                                                              │
│ Propósito: Definición técnica y de negocio de iniciativas   │
│ Relaciones: Todas dependen de initiatives (FK CASCADE)      │
└─────────────────────────────────────────────────────────────┘
```

**Tablas principales**:
| Tabla | Semántica | Cardinalidad |
|-------|-----------|--------------|
| `initiatives` | Entidad principal: propuesta tecnológica. PK: id. Campos: code (UNIQUE), title, description, status (ENUM: DRAFT→DEV_PENDING→IN_REVIEW→CHANGES_REQUESTED→APPROVED/REJECTED/CANCELLED), architect_id (FK NOT NULL RESTRICT), dev_team_id (FK NOT NULL RESTRICT), business_owner_name/email, expected_start/end_date, estimated_cost (CHECK > 0), priority_level (ENUM: LOW/MEDIUM/HIGH/CRITICAL), created_by (FK NOT NULL RESTRICT), timestamps. Constraints: ck_date_range (end_date > start_date si no null). | 1 iniciativa = N perfiles infra (por ambiente), 1 perfil seguridad, N componentes, N reviews, N artefactos, N cambios, 1 completitud |
| `infrastructure_profiles` | Configuración técnica por iniciativa y ambiente (DEV/TEST/STAGING/PROD). PK: id. FK: initiative_id (CASCADE), UNIQUE(initiative_id, environment). Campos: hosting_model, cloud_provider, region, vpc_network, db_engine, db_version, db_high_availability, estimated CPU/memory/storage, notes, timestamps. | 1:N. Una iniciativa puede tener hasta 4 ambientes |
| `security_profiles` | Postura de seguridad (1:1 con iniciativa). PK: id. FK: initiative_id (UNIQUE, CASCADE). Campos: data_classification (ENUM: PUBLIC/INTERNAL/CONFIDENTIAL/RESTRICTED), pii_involved (BOOLEAN), pci_dss_required, gdpr_required, regulatory_frameworks, authentication_mechanism, authorization_model, security_controls, identified_risks, mitigation_measures, timestamps. | 1:1 |
| `solution_components` | Componentes técnicos que componen la solución (microservicios, librerías, datos). PK: id. FK: initiative_id (CASCADE), owner_team_id (nullable, SET NULL). Campos: name, type (ENUM: FRONTEND/BACKEND/DATABASE/INTEGRATION/INFRASTRUCTURE/SECURITY/MOBILE/OTHER), description, tech_stack, external_dependency, dependency_details, estimated_effort_hours (CHECK > 0), timestamps. | 1:N. Una iniciativa puede tener muchos componentes |

#### Bloque C: Revisión y Artefactos
```
┌─────────────────────────────────────────────────────────────┐
│          REVISIÓN Y DOCUMENTACIÓN (Approval)                 │
├─────────────────────────────────────────────────────────────┤
│ • reviews          → Decisiones de stakeholders              │
│ • artifacts        → Documentación soporte                   │
│ • initiative_changes → Historial de cambios                 │
│                                                              │
│ Propósito: Trazabilidad de decisiones y documentación       │
│ Relaciones: Todas auditables y trazables                    │
└─────────────────────────────────────────────────────────────┘
```

**Tablas principales**:
| Tabla | Semántica | Cardinalidad |
|-------|-----------|--------------|
| `reviews` | Evaluación formal de una iniciativa por un revisor (CIO, CTO, CISO, etc.). PK: id. FK: initiative_id (CASCADE), reviewer_id (RESTRICT). Campos: status (ENUM: PENDING/CHANGES_REQUESTED/APPROVED/REJECTED), comments, review_date, resolution_date, timestamps. | 1:N. Una iniciativa puede tener múltiples reviews (1 por revisor tipo) |
| `artifacts` | Archivos de soporte (diagramas, evaluaciones, requisitos, documentación). PK: id. FK: initiative_id (CASCADE), uploaded_by (RESTRICT). Campos: type (ENUM: ARCHITECTURE_DIAGRAM/SECURITY_ASSESSMENT/INFRA_DOC/BUSINESS_REQUIREMENTS/TECHNICAL_REQUIREMENTS/OTHER), name, description, file_url, file_size_kb, uploaded_at, last_modified. | 1:N |
| `initiative_changes` | Auditoría a nivel de campo: quién cambió qué, de qué valor a cuál, cuándo y por qué. PK: id. FK: initiative_id (CASCADE), changed_by (RESTRICT). Campos: changed_field, old_value, new_value, changed_at, reason. Uso: revertir cambios, auditoría, análisis forense. | 1:N |

#### Bloque D: Completitud y Auditoría
```
┌─────────────────────────────────────────────────────────────┐
│          COMPLETITUD Y AUDITORÍA (Execution)                 │
├─────────────────────────────────────────────────────────────┤
│ • initiative_completion_steps → 8 pasos del ciclo            │
│ • completion_history          → Historial de avances         │
│ • audit_log                   → Auditoría a nivel tabla      │
│                                                              │
│ Propósito: Tracking de progreso, auditoría de cambios       │
│ Relaciones: 1:1 (steps), 1:N (history, logs)               │
└─────────────────────────────────────────────────────────────┘
```

**Tablas principales**:
| Tabla | Semántica | Cardinalidad |
|-------|-----------|--------------|
| `initiative_completion_steps` | Estado de los 8 pasos (1:1 con iniciativa). PK: id. FK: initiative_id (UNIQUE, CASCADE). Campos por paso: step_xxx_completed (BOOLEAN), step_xxx_completed_at, step_xxx_completed_by, step_xxx_feedback, step_xxx_reason. Fases: (1) Infrastructure 12.5%, (2) Security 12.5%, (3) Components 12.5%, (4) Documentation 12.5%, (5) CIO Review 12.5%, (6) CTO Review 12.5%, (7) CISO Review 12.5%, (8) Architect Check 12.5% (requiere ✓ en 5,6,7). Constraints: chk_architect_requires_reviews (architect_final_check requiere 3 reviews ✓). Timestamps: created_at, updated_at. | 1:1 |
| `completion_history` | Auditoría de cambios en los 8 pasos (1:N con iniciativa). PK: id. FK: initiative_id (CASCADE). Campos: step_name, old_status, new_status, changed_by, changed_at, reason. Cada vez que se marca un paso como complete, se registra aquí. | 1:N |
| `audit_log` | Auditoría genérica a nivel tabla (INSERT/UPDATE/DELETE). PK: id. Campos: table_name, operation (INSERT/UPDATE/DELETE), record_id, user_name, changed_columns (JSONB), old_values (JSONB), new_values (JSONB), timestamp, ip_address, session_id. Propósito: Cumplimiento SOX, GDPR, análisis forense. | 1:N (global) |

---

## 3. MAPA DE RELACIONES Y CARDINALIDAD

### 3.1 Grafo de Relaciones Completo

```
┌──────────────────────────────────────────────────────────────────┐
│                         RELACIONES CRÍTICAS                       │
└──────────────────────────────────────────────────────────────────┘

1. USERS → ROLES (N:M via user_roles)
   ┌─────────┐                    ┌────────┐
   │  users  │ ─────────N:M────── │ roles  │
   │   (id)  │                    │ (id)   │
   └─────────┘                    └────────┘
   
   Semántica: Un usuario puede tener múltiples roles (ADMIN, ARCHITECT, REVIEWER...)
   FK Restricciones: ON DELETE CASCADE (eliminar usuario → eliminar asignaciones)


2. USERS → DEV_TEAMS (N:M via dev_team_members)
   ┌─────────┐                           ┌────────────┐
   │  users  │ ─────────N:M────────────  │ dev_teams  │
   │   (id)  │  (dev_team_members)       │    (id)    │
   └─────────┘                           └────────────┘
                                               ↑
                                         lead_user_id (FK, nullable, SET NULL)
   
   Semántica: Usuarios son miembros de equipos; equipo tiene un líder opcional


3. USERS → INITIATIVES (1:N relaciones múltiples)
   
   ┌─────────┐ architect_id (NOT NULL, RESTRICT)
   │  users  │ ────────────────────→ ┌──────────────┐
   │   (id)  │ created_by (NOT NULL, RESTRICT)    │ initiatives │
   │         │ ────────────────────→ │    (id)     │
   └─────────┘                        └──────────────┘
   
   Semántica: Cada iniciativa DEBE tener un arquitecto asignado y creador
   FK Restricciones: RESTRICT (no puedes eliminar usuario que es arquitecto/creador)


4. DEV_TEAMS → INITIATIVES (1:N)
   ┌────────────┐ dev_team_id (NOT NULL, RESTRICT)
   │ dev_teams  │ ────────────────────→ ┌──────────────┐
   │    (id)    │                        │ initiatives  │
   └────────────┘                        │     (id)     │
                                         └──────────────┘
   
   Semántica: Cada iniciativa asignada a un equipo responsable


5. INITIATIVES → INFRASTRUCTURE_PROFILES (1:N)
   ┌──────────────┐                    ┌─────────────────────────┐
   │ initiatives  │ ────────1:N────→ │ infrastructure_profiles │
   │    (id)      │ (CASCADE)         │    (id)                 │
   └──────────────┘                    │ Ambientes: DEV,TEST...  │
                                       └─────────────────────────┘
   
   Semántica: Una iniciativa → múltiples ambientes


6. INITIATIVES → SECURITY_PROFILES (1:1)
   ┌──────────────┐                    ┌──────────────────┐
   │ initiatives  │ ────────1:1────→ │ security_profiles│
   │    (id)      │ (CASCADE)         │      (id)        │
   └──────────────┘ (UNIQUE)          │ (UNIQUE on init) │
                                       └──────────────────┘
   
   Semántica: Cada iniciativa tiene UN perfil de seguridad


7. INITIATIVES → SOLUTION_COMPONENTS (1:N)
   ┌──────────────┐                    ┌─────────────────────┐
   │ initiatives  │ ────────1:N────→ │ solution_components │
   │    (id)      │ (CASCADE)         │      (id)           │
   └──────────────┘                    │ (FK to dev_teams)   │
                                       └─────────────────────┘
   
   Semántica: Componentes de frontend, backend, database, etc. de la iniciativa


8. INITIATIVES → REVIEWS (1:N)
   ┌──────────────┐                    ┌────────┐
   │ initiatives  │ ────────1:N────→ │ reviews│
   │    (id)      │ (CASCADE)         │  (id)  │
   └──────────────┘                    └────────┘
                                            ↓
                                      reviewer_id (FK, RESTRICT)
                                      → references users
   
   Semántica: Múltiples revisores pueden evaluar una iniciativa


9. INITIATIVES → ARTIFACTS (1:N)
   ┌──────────────┐                    ┌───────────┐
   │ initiatives  │ ────────1:N────→ │ artifacts │
   │    (id)      │ (CASCADE)         │   (id)    │
   └──────────────┘                    └───────────┘
                                            ↓
                                      uploaded_by (FK, RESTRICT)
                                      → references users
   
   Semántica: Documentación soporte (diagrama, requisitos, evaluaciones)


10. INITIATIVES → INITIATIVE_CHANGES (1:N)
    ┌──────────────┐                           ┌────────────────────┐
    │ initiatives  │ ────────1:N────────────→ │ initiative_changes │
    │    (id)      │ (CASCADE)                 │      (id)          │
    └──────────────┘                           │ changed_field      │
                                               │ old_value/new_value│
                                               └────────────────────┘
    
    Semántica: Auditoría de cambios a nivel campo


11. INITIATIVES → INITIATIVE_COMPLETION_STEPS (1:1)
    ┌──────────────┐                                ┌──────────────────────┐
    │ initiatives  │ ────────1:1────────────────→ │ initiative_completion│
    │    (id)      │ (CASCADE, UNIQUE)             │      _steps          │
    └──────────────┘                                │  (8 pasos)           │
                                                    └──────────────────────┘
    
    Semántica: Seguimiento de los 8 pasos (Infrastructure→Documentation→Reviews→Architect)


12. INITIATIVES → COMPLETION_HISTORY (1:N)
    ┌──────────────┐                             ┌────────────────────┐
    │ initiatives  │ ────────1:N────────────────→│ completion_history │
    │    (id)      │ (CASCADE)                    │      (id)          │
    └──────────────┘                             │  step_name         │
                                                 │  old/new_status    │
                                                 └────────────────────┘
    
    Semántica: Auditoría de progreso en los 8 pasos
```

### 3.2 Resumen de Cardinalidades

| Relación | Tipo | Tabla Padre | Tabla Hija | Acción DELETE | Restricción FK |
|----------|------|-------------|------------|---------------|----------------|
| users ↔ roles | N:M | users | user_roles | CASCADE | cascade |
| users ↔ dev_teams | N:M | users | dev_team_members | CASCADE | cascade |
| dev_teams ← users (lead) | 1:N | users | dev_teams | SET NULL | nullable |
| initiatives ← users (architect) | 1:N | users | initiatives | RESTRICT | NOT NULL |
| initiatives ← users (creator) | 1:N | users | initiatives | RESTRICT | NOT NULL |
| initiatives ← dev_teams | 1:N | dev_teams | initiatives | RESTRICT | NOT NULL |
| infrastructure_profiles ← initiatives | 1:N | initiatives | infrastructure_profiles | CASCADE | NOT NULL |
| security_profiles ← initiatives | 1:1 | initiatives | security_profiles | CASCADE | NOT NULL, UNIQUE |
| solution_components ← initiatives | 1:N | initiatives | solution_components | CASCADE | NOT NULL |
| reviews ← initiatives | 1:N | initiatives | reviews | CASCADE | NOT NULL |
| reviews ← users (reviewer) | 1:N | users | reviews | RESTRICT | NOT NULL |
| artifacts ← initiatives | 1:N | initiatives | artifacts | CASCADE | NOT NULL |
| artifacts ← users (uploader) | 1:N | users | artifacts | RESTRICT | NOT NULL |
| initiative_changes ← initiatives | 1:N | initiatives | initiative_changes | CASCADE | NOT NULL |
| initiative_changes ← users (changer) | 1:N | users | initiative_changes | RESTRICT | NOT NULL |
| initiative_completion_steps ← initiatives | 1:1 | initiatives | initiative_completion_steps | CASCADE | NOT NULL, UNIQUE |
| completion_history ← initiatives | 1:N | initiatives | completion_history | CASCADE | NOT NULL |
| audit_log | N/A | N/A | N/A | N/A | Genérico |

---

## 4. FLUJO DE DATOS Y ORDEN DE PROCESAMIENTO

### 4.1 Ciclo de Vida de una Iniciativa (Timeline Completo)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│         CICLO DE VIDA: CREACIÓN → APROBACIÓN → CIERRE                       │
└─────────────────────────────────────────────────────────────────────────────┘

═══════════════════════════════════════════════════════════════════════════════
FASE 1: PRE-INICIATIVA (Prerequisitos)
═══════════════════════════════════════════════════════════════════════════════

[1] Crear usuarios (Usuarios del sistema deben existir)
    INSERT INTO users (email, full_name, active) VALUES
    - Arquitecto (architect_id)
    - Creador de iniciativa (created_by)
    - Miembros del equipo de desarrollo
    - Revisores (CIO, CTO, CISO)

[2] Crear equipos de desarrollo
    INSERT INTO dev_teams (code, name, lead_user_id) VALUES ...
    → lead_user_id debe existir en users
    → Cada equipo puede tener múltiples miembros

[3] Asignar usuarios a equipos
    INSERT INTO dev_team_members (dev_team_id, user_id, role_in_team) VALUES ...
    → user_id y dev_team_id deben existir

[4] Asignar roles a usuarios
    INSERT INTO user_roles (user_id, role_id) VALUES ...
    → Relaciona ARCHITECT, REVIEWER, DEVELOPER, VIEWER roles

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
FASE 2: CREACIÓN DE INICIATIVA
═══════════════════════════════════════════════════════════════════════════════

[5] Crear iniciativa principal
    INSERT INTO initiatives (
        code, title, description, status, architect_id, dev_team_id,
        business_owner_name, business_owner_email,
        expected_start_date, expected_end_date, estimated_cost,
        priority_level, created_by
    ) VALUES ('INIT-2026-001', 'Mobile App 2.0', ..., 'DRAFT', 5, 2, ..., 1);
    
    ✓ architect_id debe existir en users (FK RESTRICT)
    ✓ dev_team_id debe existir en dev_teams (FK RESTRICT)
    ✓ created_by debe existir en users (FK RESTRICT)
    ✓ status = 'DRAFT' (inicial)
    ✓ Se registra INSERT en audit_log (si hay trigger)
    
    RESULTADO: initiative_id = 123

[6] Crear inicialización de completitud (debe hacerse YA)
    INSERT INTO initiative_completion_steps (initiative_id)
    VALUES (123);
    
    ✓ Todos los 8 pasos inician en FALSE
    ✓ Timestamps: created_at = NOW()
    ✓ CONSTRAINT: 1:1 relationship, UNIQUE(initiative_id)

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
FASE 3: DEFINICIÓN TÉCNICA
═══════════════════════════════════════════════════════════════════════════════

[7] Crear perfil de seguridad
    INSERT INTO security_profiles (
        initiative_id, data_classification, pii_involved,
        pci_dss_required, gdpr_required, authentication_mechanism,
        authorization_model, security_controls, identified_risks, mitigation_measures
    ) VALUES (123, 'CONFIDENTIAL', TRUE, TRUE, TRUE, ..., ..., ..., ..., ...);
    
    ✓ initiative_id FK CASCADE
    ✓ UNIQUE(initiative_id) → máximo 1 perfil por iniciativa
    ✓ Se registra INSERT en audit_log

[8] Crear perfiles de infraestructura (por ambiente)
    INSERT INTO infrastructure_profiles (
        initiative_id, environment, hosting_model, cloud_provider,
        region, vpc_network, db_engine, db_version, db_high_availability,
        estimated_cpu, estimated_memory_gb, estimated_storage_gb
    ) VALUES (123, 'DEV', 'MANAGED', 'AWS', 'us-east-1', ..., ..., ..., ...);
    
    Repetir para TEST, STAGING, PROD según corresponda
    
    ✓ UNIQUE(initiative_id, environment) → 1 perfil por ambiente
    ✓ Todos los FK CASCADE

[9] Crear componentes de solución
    INSERT INTO solution_components (
        initiative_id, name, type, description, tech_stack,
        owner_team_id, external_dependency, dependency_details,
        estimated_effort_hours
    ) VALUES
    (123, 'API Gateway', 'BACKEND', 'REST API', 'Spring Boot', 2, FALSE, '', 160),
    (123, 'Mobile UI', 'MOBILE', 'iOS/Android', 'React Native', 2, FALSE, '', 240),
    (123, 'Database', 'DATABASE', 'PostgreSQL', 'PostgreSQL 16', 2, FALSE, '', 80);
    
    ✓ owner_team_id FK SET NULL (equipo dueño, puede no existir)
    ✓ initiative_id FK CASCADE

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
FASE 4: DESARROLLO (SEMANAS 1-4)
═══════════════════════════════════════════════════════════════════════════════

[10] Semana 1: Infrastructure completado
     UPDATE initiative_completion_steps
     SET step_infrastructure_completed = TRUE,
         step_infrastructure_completed_at = NOW(),
         step_infrastructure_completed_by = 5,  -- User ID del arquitecto
         step_infrastructure_feedback = 'AWS VPC configurada, RDS multi-AZ',
         updated_at = NOW()
     WHERE initiative_id = 123;
     
     ✓ INSERT en completion_history (si hay trigger/app lo hace)
     ✓ Completitud actual: 12.5%
     ✓ Status iniciativa AÚN = 'DRAFT'

[11] Semana 2: Security completado
     UPDATE initiative_completion_steps
     SET step_security_completed = TRUE,
         step_security_completed_at = NOW(),
         step_security_completed_by = 8,
         step_security_feedback = 'Encryption en tránsito y reposo, WAF habilitado'
     WHERE initiative_id = 123;
     
     ✓ Completitud: 25%

[12] Semana 3: Components completado
     UPDATE initiative_completion_steps
     SET step_components_completed = TRUE,
         step_components_completed_at = NOW(),
         step_components_completed_by = 5,
         step_components_feedback = 'API, Mobile UI, Database schemas finalizadas'
     WHERE initiative_id = 123;
     
     ✓ Completitud: 37.5%

[13] Semana 4: Documentation completado
     UPDATE initiative_completion_steps
     SET step_documentation_completed = TRUE,
         step_documentation_completed_at = NOW(),
         step_documentation_completed_by = 5,
         step_documentation_feedback = 'Diagramas, API docs, runbooks completados'
     WHERE initiative_id = 123;
     
     ✓ Completitud: 50%
     ✓ Status iniciativa → 'IN_REVIEW' (pueden actualizar en la app)

[14] Crear artefactos de soporte
     INSERT INTO artifacts (
         initiative_id, type, name, description, file_url,
         file_size_kb, uploaded_by
     ) VALUES
     (123, 'ARCHITECTURE_DIAGRAM', 'System Design', '...', 's3://...diagram.pdf', 2048, 5),
     (123, 'TECHNICAL_REQUIREMENTS', 'Tech Spec', '...', 's3://...spec.docx', 512, 5);
     
     ✓ uploaded_by FK RESTRICT (usuario que sube debe existir)

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
FASE 5: REVISIÓN (SEMANAS 5-6)
═══════════════════════════════════════════════════════════════════════════════

[15] Día 1: CIO Review
     UPDATE initiative_completion_steps
     SET review_cio_approved = TRUE,
         review_cio_approved_at = NOW(),
         review_cio_approved_by = 8,  -- CIO User ID
         review_cio_feedback = 'Arquitectura empresarial OK, alineada con estrategia',
         review_cio_reason = 'Inversión justificada, ROI esperado 18 meses'
     WHERE initiative_id = 123;
     
     ✓ Completitud: 62.5%
     ✓ INSERT en completion_history

[16] Día 3: CTO Review
     UPDATE initiative_completion_steps
     SET review_cto_approved = TRUE,
         review_cto_approved_at = NOW(),
         review_cto_approved_by = 9,  -- CTO User ID
         review_cto_feedback = 'Stack tecnológico moderno, equipo capacitado'
     WHERE initiative_id = 123;
     
     ✓ Completitud: 75%

[17] Día 5: CISO Review
     UPDATE initiative_completion_steps
     SET review_ciso_approved = TRUE,
         review_ciso_approved_at = NOW(),
         review_ciso_approved_by = 10, -- CISO User ID
         review_ciso_feedback = 'Controles de seguridad suficientes, PII manejado correctamente'
     WHERE initiative_id = 123;
     
     ✓ Completitud: 87.5%
     ✓ CONSTRAINT: architect_final_check SOLO si todos 3 reviews = TRUE

[18] Registrar reviews formales (opcional, para documentar evaluaciones)
     INSERT INTO reviews (
         initiative_id, reviewer_id, status, comments, review_date
     ) VALUES
     (123, 8, 'APPROVED', 'CIO review passed', NOW()),
     (123, 9, 'APPROVED', 'CTO review passed', NOW()),
     (123, 10, 'APPROVED', 'CISO review passed', NOW());

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
FASE 6: APROBACIÓN FINAL (DÍA 6)
═══════════════════════════════════════════════════════════════════════════════

[19] CONSTRAINT CHECK: ¿Se cumplen prerequisitos?
     SELECT * FROM initiative_completion_steps
     WHERE initiative_id = 123
     AND review_cio_approved = FALSE
     OR review_cto_approved = FALSE
     OR review_ciso_approved = FALSE;
     
     ✓ Si hay resultado → BLOQUEO: No se puede marcar architect_final_check
     ✓ Si no hay resultado → PERMITIDO: Proceder

[20] Architect Final Check
     UPDATE initiative_completion_steps
     SET architect_final_check = TRUE,
         architect_final_check_at = NOW(),
         architect_final_check_by = 5,  -- Architect User ID
         architect_final_check_feedback = 'Integración completa aprobada, lista para producción'
     WHERE initiative_id = 123;
     
     ✓ CONSTRAINT: Only allowed if review_cio/cto/ciso_approved = TRUE
     ✓ Completitud: 100%
     ✓ INSERT en completion_history
     ✓ Status iniciativa → 'APPROVED' (actualizar en app)

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
FASE 7: CAMBIOS Y AUDITORÍA
═══════════════════════════════════════════════════════════════════════════════

[21] Si usuario actualiza iniciativa (ej. fecha de inicio)
     UPDATE initiatives
     SET expected_start_date = '2026-02-15'
     WHERE id = 123;
     
     ✓ updated_at = NOW() automático
     ✓ INSERT en initiative_changes:
       (initiative_id=123, changed_field='expected_start_date',
        old_value='2026-01-15', new_value='2026-02-15',
        changed_by=<user_id>, changed_at=NOW(), reason='Coordinación con otro proyecto')

[22] Auditoría global
     SELECT * FROM audit_log
     WHERE table_name = 'initiatives' AND record_id = 123
     ORDER BY timestamp DESC;
     
     ✓ INSERT en iniciativas
     ✓ UPDATE en completitud
     ✓ INSERT en artefactos
     ✓ etc.

───────────────────────────────────────────────────────────────────────────────

═══════════════════════════════════════════════════════════════════════════════
ORDEN DE INSERCIÓN OBLIGATORIO (INTEGRIDAD REFERENCIAL)
═══════════════════════════════════════════════════════════════════════════════

1. users (sin FK)
2. roles (sin FK)
3. user_roles (FK: user_id, role_id)
4. dev_teams (FK: lead_user_id nullable)
5. dev_team_members (FK: dev_team_id, user_id)
6. initiatives (FK: architect_id, dev_team_id, created_by - RESTRICT)
7. infrastructure_profiles (FK: initiative_id - CASCADE)
8. security_profiles (FK: initiative_id - CASCADE, UNIQUE)
9. solution_components (FK: initiative_id - CASCADE, owner_team_id nullable)
10. reviews (FK: initiative_id - CASCADE, reviewer_id - RESTRICT)
11. artifacts (FK: initiative_id - CASCADE, uploaded_by - RESTRICT)
12. initiative_changes (FK: initiative_id - CASCADE, changed_by - RESTRICT)
13. initiative_completion_steps (FK: initiative_id - CASCADE, UNIQUE)
14. completion_history (FK: initiative_id - CASCADE)
15. audit_log (sin FK, genérico)

⚠️ CRÍTICO: No puedes insertar en initiatives si users o dev_teams no existen
⚠️ CRÍTICO: No puedes insertar en initiative_completion_steps si initiatives no existe
```

### 4.2 Escenario de Rechazo (Cambios Requeridos)

```
┌─────────────────────────────────────────────────────────────┐
│         FLUJO ALTERNATIVO: RECHAZO → CAMBIOS → RE-REVISIÓN │
└─────────────────────────────────────────────────────────────┘

[Escenario] CISO rechaza en Día 5 debido a gaps de seguridad

[23] CISO hace UPDATE en review
     UPDATE initiative_completion_steps
     SET review_ciso_approved = FALSE,  -- Rechazo
         review_ciso_approved_by = NULL,
         review_ciso_feedback = 'Falta: encryption de datos en reposo, WAF rules'
     WHERE initiative_id = 123;
     
     ✓ Completitud vuelve a: 75% (pierde 12.5% del CISO)
     ✓ INSERT en completion_history (old=FALSE, new=FALSE es NO-OP)

[24] Team vuelve a Fase 4 (Desarrollo)
     UPDATE initiative_completion_steps
     SET step_security_completed = FALSE,  -- Revert
         step_security_completed_by = NULL,
         step_security_feedback = NULL
     WHERE initiative_id = 123;
     
     ✓ Completitud: 50% (vuelve a documentación)
     ✓ Status: 'CHANGES_REQUESTED'

[25] Equipo implementa cambios, vuelve a marcar Security
     -- [Mismo que [11]]

[26] CISO re-revisa
     -- [Mismo que [17], pero ahora aprobado]

[27] Architect puede proceder
     -- [Mismo que [20]]
```

---

## 5. VISUALIZACIÓN TÉCNICA

### 5.1 Diagrama Entidad-Relación (Mermaid)

```mermaid
erDiagram
    USERS ||--o{ USER_ROLES : "1:N"
    ROLES ||--o{ USER_ROLES : "1:N"
    USERS ||--o{ DEV_TEAM_MEMBERS : "1:N"
    DEV_TEAMS ||--o{ DEV_TEAM_MEMBERS : "1:N"
    USERS ||--o{ DEV_TEAMS : "lead_user_id"
    USERS ||--o{ INITIATIVES : "architect_id"
    USERS ||--o{ INITIATIVES : "created_by"
    DEV_TEAMS ||--o{ INITIATIVES : "dev_team_id"
    INITIATIVES ||--o{ INFRASTRUCTURE_PROFILES : "1:N"
    INITIATIVES ||--o{ SECURITY_PROFILES : "1:1"
    INITIATIVES ||--o{ SOLUTION_COMPONENTS : "1:N"
    INITIATIVES ||--o{ REVIEWS : "1:N"
    USERS ||--o{ REVIEWS : "reviewer_id"
    INITIATIVES ||--o{ ARTIFACTS : "1:N"
    USERS ||--o{ ARTIFACTS : "uploaded_by"
    INITIATIVES ||--o{ INITIATIVE_CHANGES : "1:N"
    USERS ||--o{ INITIATIVE_CHANGES : "changed_by"
    INITIATIVES ||--o{ INITIATIVE_COMPLETION_STEPS : "1:1"
    INITIATIVES ||--o{ COMPLETION_HISTORY : "1:N"
    
    USERS {
        bigint id PK
        varchar email UK
        varchar full_name
        text avatar_url
        boolean active
        timestamptz created_at
        timestamptz updated_at
    }
    
    ROLES {
        smallint id PK
        varchar code UK
        varchar name
        text description
    }
    
    DEV_TEAMS {
        bigint id PK
        varchar code UK
        varchar name
        text description
        bigint lead_user_id FK
        boolean active
    }
    
    INITIATIVES {
        bigint id PK
        varchar code UK
        varchar title
        text description
        initiative_status status
        bigint architect_id FK
        bigint dev_team_id FK
        bigint created_by FK
        date expected_start_date
        date expected_end_date
        numeric estimated_cost
        varchar priority_level
    }
    
    INFRASTRUCTURE_PROFILES {
        bigint id PK
        bigint initiative_id FK
        varchar environment
        varchar hosting_model
        varchar cloud_provider
        varchar region
    }
    
    SECURITY_PROFILES {
        bigint id PK
        bigint initiative_id FK
        varchar data_classification
        boolean pii_involved
        boolean pci_dss_required
        boolean gdpr_required
    }
    
    SOLUTION_COMPONENTS {
        bigint id PK
        bigint initiative_id FK
        varchar name
        component_type type
        text description
        varchar tech_stack
    }
    
    REVIEWS {
        bigint id PK
        bigint initiative_id FK
        bigint reviewer_id FK
        review_status status
        text comments
    }
    
    ARTIFACTS {
        bigint id PK
        bigint initiative_id FK
        artifact_type type
        varchar name
        text file_url
        bigint uploaded_by FK
    }
    
    INITIATIVE_CHANGES {
        bigint id PK
        bigint initiative_id FK
        varchar changed_field
        text old_value
        text new_value
        bigint changed_by FK
        timestamptz changed_at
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
    
    COMPLETION_HISTORY {
        bigint id PK
        bigint initiative_id FK
        varchar step_name
        boolean old_status
        boolean new_status
        bigint changed_by FK
    }
```

### 5.2 Diagrama de Secuencia: Creación → Aprobación

```mermaid
sequenceDiagram
    participant Usuario as Usuario <br/>(Creador)
    participant App as Aplicación
    participant DB as Base de Datos
    participant Escaladores as Revisores <br/>(CIO/CTO/CISO)
    
    Usuario->>App: 1. Propone iniciativa <br/>(título, equipo, arquitecto)
    App->>DB: INSERT initiatives (status=DRAFT)
    DB-->>App: id=123, Completitud=0%
    App->>DB: INSERT initiative_completion_steps
    DB-->>App: ✓ Inicializado
    
    Usuario->>App: 2. Define contexto técnico <br/>(infraestructura, seguridad, componentes)
    App->>DB: INSERT security_profiles, <br/>infrastructure_profiles, <br/>solution_components
    DB-->>App: ✓ Definido
    
    rect rgb(200, 220, 255)
    note over Usuario,DB: FASE DE DESARROLLO (4 pasos)
    Usuario->>App: 3a. Marca Infrastructure completado
    App->>DB: UPDATE initiative_completion_steps <br/>step_infrastructure_completed=TRUE
    DB-->>App: Completitud=12.5%
    
    Usuario->>App: 3b-3d. Marca Security, <br/>Components, Documentation
    App->>DB: UPDATE iniciativecompletionsteps <br/>(x3)
    DB-->>App: Completitud=50%
    end
    
    rect rgb(220, 255, 200)
    note over Escaladores,DB: FASE DE REVISIÓN (3 pasos)
    Escaladores->>App: 4a. CIO revisa y aprueba
    App->>DB: UPDATE review_cio_approved=TRUE
    DB-->>App: Completitud=62.5%
    
    Escaladores->>App: 4b. CTO revisa y aprueba
    App->>DB: UPDATE review_cto_approved=TRUE
    DB-->>App: Completitud=75%
    
    Escaladores->>App: 4c. CISO revisa y aprueba
    App->>DB: UPDATE review_ciso_approved=TRUE
    DB-->>App: Completitud=87.5%
    end
    
    rect rgb(255, 220, 220)
    note over Usuario,DB: FASE DE APROBACIÓN (1 paso)
    App->>DB: VALIDAR: ¿Todos 3 reviews=TRUE?
    DB-->>App: ✓ Constraint passed
    
    Usuario->>App: 5. Architect aprueba
    App->>DB: UPDATE architect_final_check=TRUE
    DB-->>App: Completitud=100%
    
    App->>DB: UPDATE initiatives status=APPROVED
    DB-->>App: ✓ Iniciativa APROBADA
    end
    
    Usuario->>App: 6. Ver dashboard
    App->>DB: SELECT v_initiatives_completion <br/>WHERE id=123
    DB-->>App: Code, Title, Completitud=100%, <br/>Status=APPROVED
    App-->>Usuario: ✓ Visualización completa
```

---

## 6. MODELO DE DATOS FÍSICO

### 6.1 DDL Resumido (Estructura de Creación)

```sql
-- Crear base de datos
CREATE DATABASE initiative_management_db
    TEMPLATE template0 ENCODING 'UTF8';

-- Crear schema
CREATE SCHEMA initiative_mgmt AUTHORIZATION initiative_dba;

-- Crear tipos enum
CREATE TYPE initiative_mgmt.initiative_status AS ENUM (
    'DRAFT', 'DEV_PENDING', 'IN_REVIEW', 'CHANGES_REQUESTED',
    'APPROVED', 'REJECTED', 'CANCELLED'
);

CREATE TYPE initiative_mgmt.solution_component_type AS ENUM (
    'FRONTEND', 'BACKEND', 'DATABASE', 'INTEGRATION',
    'INFRASTRUCTURE', 'SECURITY', 'MOBILE', 'OTHER'
);

-- Crear tablas principales (simplificado)
CREATE TABLE initiative_mgmt.users (
    id BIGSERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    full_name VARCHAR(255) NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT ck_email_format CHECK (email ~ '^[A-Za-z0-9._%+-]+@...')
);

CREATE TABLE initiative_mgmt.initiatives (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    title VARCHAR(255) NOT NULL,
    status initiative_mgmt.initiative_status NOT NULL DEFAULT 'DRAFT',
    architect_id BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    dev_team_id BIGINT NOT NULL REFERENCES initiative_mgmt.dev_teams(id) ON DELETE RESTRICT,
    created_by BIGINT NOT NULL REFERENCES initiative_mgmt.users(id) ON DELETE RESTRICT,
    expected_start_date DATE,
    expected_end_date DATE,
    estimated_cost NUMERIC(12,2) CHECK (estimated_cost > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT ck_date_range CHECK (expected_end_date IS NULL OR expected_start_date IS NULL OR expected_end_date > expected_start_date)
);

CREATE TABLE initiative_mgmt.initiative_completion_steps (
    id BIGSERIAL PRIMARY KEY,
    initiative_id BIGINT NOT NULL UNIQUE REFERENCES initiative_mgmt.initiatives(id) ON DELETE CASCADE,
    step_infrastructure_completed BOOLEAN DEFAULT FALSE,
    step_security_completed BOOLEAN DEFAULT FALSE,
    step_components_completed BOOLEAN DEFAULT FALSE,
    step_documentation_completed BOOLEAN DEFAULT FALSE,
    review_cio_approved BOOLEAN DEFAULT FALSE,
    review_cto_approved BOOLEAN DEFAULT FALSE,
    review_ciso_approved BOOLEAN DEFAULT FALSE,
    architect_final_check BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_architect_requires_reviews CHECK (
        architect_final_check = FALSE OR 
        (review_cio_approved = TRUE AND review_cto_approved = TRUE AND review_ciso_approved = TRUE)
    )
);

-- Crear índices
CREATE INDEX idx_initiatives_code ON initiative_mgmt.initiatives(code);
CREATE INDEX idx_initiatives_status ON initiative_mgmt.initiatives(status);
CREATE INDEX idx_initiatives_architect ON initiative_mgmt.initiatives(architect_id);
CREATE INDEX idx_completion_steps_initiative ON initiative_mgmt.initiative_completion_steps(initiative_id);
```

### 6.2 Estadísticas de Tablas

| Tabla | Filas Est. | Tamaño/Fila | Índices | Constraints |
|-------|-----------|------------|---------|------------|
| users | 100-500 | 256 B | 2 (email, active) | 1 (email format) |
| roles | 5 | 128 B | 1 (code) | 0 |
| user_roles | 500-2000 | 48 B | 2 (user_id, role_id) | 2 (PK composite) |
| dev_teams | 20-100 | 512 B | 3 (code, lead, active) | 0 |
| initiatives | 100-5000 | 1024 B | 5 (code, status, architect, team, creator) | 3 (date range, cost > 0) |
| security_profiles | 100-5000 | 2048 B | 2 (initiative, pii) | 1 (UNIQUE) |
| infrastructure_profiles | 400-20K | 512 B | 2 (initiative, env) | 1 (UNIQUE composite) |
| solution_components | 500-50K | 768 B | 3 (initiative, type, owner) | 0 |
| initiative_completion_steps | 100-5000 | 2048 B | 7 (índices especializados) | 4 (checks de lógica) |
| completion_history | 1000-100K | 256 B | 2 (initiative, changed_at) | 0 |
| reviews | 300-15K | 512 B | 3 (initiative, reviewer, status) | 0 |
| artifacts | 500-50K | 512 B | 3 (initiative, type, uploader) | 0 |
| initiative_changes | 2000-200K | 512 B | 3 (initiative, changed_by, timestamp) | 0 |
| audit_log | 10K-1M | 512 B | 2 (timestamp, table+record) | 1 (operation check) |

---

## 7. CONSIDERACIONES DE IMPLEMENTACIÓN

### 7.1 Restricciones de Integridad (Constraints Críticos)

| Constraint | Tipo | Tabla | Propósito | Impacto |
|-----------|------|-------|----------|--------|
| `ck_email_format` | CHECK | users | Valida formato email | Previene emails inválidos |
| `ck_date_range` | CHECK | initiatives | expected_end_date > expected_start_date | Valida rango de fechas |
| `estimated_cost > 0` | CHECK | initiatives | Costo positivo | Previene costos negativos |
| `architect_id NOT NULL` | FK RESTRICT | initiatives | Arquitecto obligatorio | No puedes eliminar usuario si es arquitecto de iniciativa |
| `dev_team_id NOT NULL` | FK RESTRICT | initiatives | Equipo obligatorio | No puedes eliminar equipo si tiene iniciativas |
| `created_by NOT NULL` | FK RESTRICT | initiatives | Creador obligatorio | No puedes eliminar usuario que creó iniciativa |
| `chk_architect_requires_reviews` | CHECK | initiative_completion_steps | Architect check requiere 3 reviews | Enforce business logic |
| `UNIQUE(initiative_id)` | UNIQUE | initiative_completion_steps | 1:1 con iniciativa | Max 1 completitud por iniciativa |
| `UNIQUE(initiative_id, environment)` | UNIQUE | infrastructure_profiles | 1 perfil por ambiente | Max DEV, TEST, STAGING, PROD |

### 7.2 Consideraciones de Performance

**Índices Recomendados** (ya incluidos en script):
- Todas las FK: Escaneo rápido en joins
- Campos de búsqueda frecuente: `code`, `status`, `email`, `active`
- Timestamps: Para queries de auditoría por rango temporal
- Partial indexes: Iniciativas incompletas (`WHERE architect_final_check = FALSE`)

**Queries N+1**:
```sql
-- ❌ MALO: Genera N queries (una por iniciativa)
SELECT * FROM initiatives WHERE status = 'DRAFT';
-- → Para cada fila, query separada para completion_steps

-- ✅ BUENO: Join único
SELECT i.*, cs.step_infrastructure_completed, cs.completion_percentage
FROM initiatives i
LEFT JOIN initiative_completion_steps cs ON i.id = cs.initiative_id
WHERE i.status = 'DRAFT';
```

**Auditoría Masiva**:
```sql
-- Para 1M registros en audit_log, considerar:
-- - Particionar por año: audit_log_2025, audit_log_2026
-- - Archivar logs antiguos a tabla histórica
-- - Índice: (table_name, timestamp DESC)
```

### 7.3 Estrategia de Backups y Recuperación

```bash
# Backup completo
pg_dump -U initiative_dba -d initiative_management_db > backup_$(date +%Y%m%d).sql

# Backup solo schema (DDL)
pg_dump -s -U initiative_dba -d initiative_management_db > schema_backup.sql

# Restore completo
psql -U initiative_dba -d initiative_management_db < backup_20260125.sql

# Point-in-time recovery (PITR)
# Requiere archivos WAL continuos
```

### 7.4 Migraciones de Datos (Versionamiento)

Si necesitas agregar tablas en el futuro:

```sql
-- Versión 1.0 (actual)
CREATE TABLE initiative_mgmt.initiatives (...);

-- Versión 1.1 (futura: agregar campo)
ALTER TABLE initiative_mgmt.initiatives
ADD COLUMN business_unit VARCHAR(100) DEFAULT 'Engineering';

-- Versión 1.2 (futura: nueva tabla)
CREATE TABLE initiative_mgmt.initiative_budgets (
    id BIGSERIAL PRIMARY KEY,
    initiative_id BIGINT NOT NULL REFERENCES initiative_mgmt.initiatives(id),
    budget_year INT,
    amount NUMERIC(12,2),
    UNIQUE(initiative_id, budget_year)
);

-- Version table
CREATE TABLE initiative_mgmt.schema_version (
    version VARCHAR(10) PRIMARY KEY,
    applied_at TIMESTAMPTZ,
    description TEXT
);
```

---

## CONCLUSIÓN

Este esquema de base de datos implementa un **sistema completo de gobernanza de iniciativas tecnológicas** con:

✅ **Trazabilidad total**: Quién, qué, cuándo, por qué  
✅ **Integridad referencial**: Constraints en cascada y restricciones  
✅ **Auditoría multi-nivel**: Tablas de logs, historial, cambios  
✅ **Completitud secuencial**: 8 pasos con validaciones  
✅ **Escalabilidad**: Índices optimizados, roles granulares, particionamiento futuro  
✅ **Compliance**: GDPR, SOX, regulatorio  

---

**Documento compilado**: 2026-01-25  
**Próxima revisión**: 2026-06-25  
**Status**: 🟢 LISTO PARA PRODUCCIÓN
