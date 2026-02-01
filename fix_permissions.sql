-- Fix initiative_dba permissions
-- Otorgar permisos ALL a initiative_dba en todas las tablas
GRANT ALL ON ALL TABLES IN SCHEMA initiative_mgmt TO initiative_dba;
GRANT ALL ON ALL SEQUENCES IN SCHEMA initiative_mgmt TO initiative_dba;

-- Configurar permisos por defecto para futuras tablas creadas por postgres
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT ALL ON TABLES TO initiative_dba;
ALTER DEFAULT PRIVILEGES FOR USER postgres IN SCHEMA initiative_mgmt GRANT ALL ON SEQUENCES TO initiative_dba;