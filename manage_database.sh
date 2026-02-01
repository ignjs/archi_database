#!/bin/bash
# =====================================================
# Script para Inicializar o Limpiar la Base de Datos
# GestiÃ³n de iniciativas tecnolÃ³gicas - PostgreSQL en Docker
# =====================================================

set -e  # Salir si hay algÃºn error

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# ConfiguraciÃ³n
CONTAINER_NAME="postgres"
DB_USER="postgres"
DB_NAME="initiative_management_db"
SCRIPT_DIR="/Users/ignacio/Documents/architecture-hub"

# =====================================================
# FUNCIONES
# =====================================================

show_menu() {
    echo ""
    echo "############################################################################"
    echo "Gestion Base de Datos - Initiative Management. Selecciona una opcion"
    echo "############################################################################"
    echo ""
    echo "1) INICIALIZAR - Crear base de datos desde cero"
    echo "2) LIMPIAR - Eliminar todo y empezar de 0"
    echo "3) VERIFICAR - Validar el estado actual"
    echo "4) SALIR"
    echo ""
}

init_database() {
    echo -e "${YELLOW}############################################################################${NC}"
    echo -e "${YELLOW} Inicializando Base de Datos...${NC}"
    echo -e "${YELLOW}############################################################################${NC}"

    # Ejecutar script de inicializaciÃ³n completa
    bash "$SCRIPT_DIR/database/init_complete_v2.sh"
    
    echo -e "${GREEN}Base de datos inicializada correctamente${NC}"
}

drop_database() {
    echo -e "${RED}############################################################################${NC}"
    echo -e "${RED}  ADVERTENCIA: Se eliminará TODA la base de datos${NC}"
    echo -e "${RED}############################################################################${NC}"
    echo ""
    echo "Estas seguro? (s/n)"
    read -r response
    
    if [[ "$response" =~ ^[Ss]$ ]]; then
        echo "Eliminando base de datos..."
        docker cp "$SCRIPT_DIR/database/drop_database_v2.sql" "$CONTAINER_NAME:/tmp/"
        docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d postgres -f /tmp/drop_database.sql
        echo -e "${GREEN}Base de datos eliminada${NC}"
    else
        echo -e "${YELLOW}âŒ OperaciÃ³n cancelada${NC}"
    fi
}

verify_database() {
    echo -e "${YELLOW}############################################################################${NC}"
    echo -e "${YELLOW} Verificando estado de la base de datos...${NC}"
    echo -e "${YELLOW}############################################################################${NC}"
    echo ""
    
    # Verificar BD
    echo "Bases de datos:"
    docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d postgres -c "\l" | grep initiative_management_db || echo "  âŒ Base de datos NO existe"
    echo ""
    
    # Verificar roles
    echo "Roles:"
    docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d postgres -c "\du initiative_*" 2>/dev/null || echo "  âš ï¸  Roles no encontrados"
    echo ""
    
    # Verificar tablas (si BD existe)
    if docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "\dt" &>/dev/null; then
        echo "Tablas:"
        COUNT=$(docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "SELECT COUNT(*) FROM pg_tables WHERE schemaname = 'initiative_mgmt';" | tail -1)
        echo "Total de tablas en schema initiative_mgmt: $COUNT"
        echo ""
        
        echo "indices:"
        INDEXES=$(docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "SELECT COUNT(*) FROM pg_indexes WHERE schemaname = 'initiative_mgmt';" | tail -1)
        echo "Total de índices: $INDEXES"
    else
        echo -e "${RED}  âŒ No se puede conectar a la base de datos${NC}"
    fi
}

# =====================================================
# PROGRAMA PRINCIPAL
# =====================================================

while true; do
    show_menu
    read -p "Selecciona opcion (1-4): " option
    
    case $option in
        1)
            init_database
            ;;
        2)
            drop_database
            ;;
        3)
            verify_database
            ;;
        4)
            echo "Hasta luego!"
            exit 0
            ;;
        *)
            echo -e "${RED} Opcion invalida. Intenta nuevamente.${NC}"
            ;;
    esac
done