-- ============================================================================
-- PROYECTO: CONSTRUGUIA - INTEGRACIÓN DE SUCURSALES DE ACTORES JURÍDICOS
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci / Spatial SRID 4326)
-- INTEGRACIÓN: Enlaza clientes_juridicos <-> clientes_juridicos_sucursales
--              <-> actores_ubicaciones_gps <-> calendario_eventos y catálogo
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. TABLA MAESTRA DE SUCURSALES DE ACTORES JURÍDICOS (EXTENSIÓN 1:1 CON GPS)
-- ----------------------------------------------------------------------------
CREATE TABLE clientes_juridicos_sucursales (
    sucursal_id                     BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_sucursal_interno         VARCHAR(30) NOT NULL COMMENT 'Código interno de tienda/sucursal del cliente jurídico ej: SUC-001, TIENDA-VAL',
    actor_id                        BIGINT UNSIGNED NOT NULL COMMENT 'FK a clientes_juridicos (actor_id de tipo JURIDICO)',
    ubicacion_id                    BIGINT UNSIGNED NOT NULL UNIQUE COMMENT 'Enlace 1:1 obligatorio con actores_ubicaciones_gps (Dirección + GPS SRID 4326)',
    
    -- Identidad Comercial y Fiscal de la Sucursal
    es_casa_matriz                  BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE = Casa Matriz / Sede Principal Jurídica (máximo 1 activa por empresa)',
    nombre_comercial_sucursal       VARCHAR(160) NOT NULL COMMENT 'Ej: Ferretería El Constructor - Sucursal Naguanagua',
    rif_establecimiento_auxiliar    VARCHAR(25) NULL COMMENT 'Si la sucursal posee código de establecimiento fiscal auxiliar',
    licencia_funcionamiento_nro     VARCHAR(60) NULL COMMENT 'Patente municipal de industria y comercio de la sucursal',
    
    -- Capacidad Comercial, Operativa y Logística de la Sucursal
    tipo_operacion_sucursal         ENUM(
                                        'VENTA_MOSTRADOR_Y_DESPACHO',
                                        'SOLO_VENTA_MOSTRADOR',
                                        'CENTRO_DISTRIBUCION_MAYORISTA',
                                        'SHOWROOM_EXHIBICION',
                                        'OFICINA_ADMINISTRATIVA_OBRA'
                                    ) NOT NULL DEFAULT 'VENTA_MOSTRADOR_Y_DESPACHO',
    acepta_pedidos_portal           BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Indica si recibe solicitudes de cotización/compra desde ConstruGuía',
    permite_retiro_pickup           BOOLEAN NOT NULL DEFAULT TRUE,
    tiene_flota_despacho_propia     BOOLEAN NOT NULL DEFAULT FALSE,
    area_almacenamiento_m2          DECIMAL(10, 2) NULL,
    capacidad_atencion_diaria       INT UNSIGNED NULL,
    
    -- Canales de Atención Directos de la Sucursal
    gerente_encargado_nombre        VARCHAR(120) NULL,
    telefono_ventas_sucursal        VARCHAR(30) NULL,
    whatsapp_ventas_sucursal        VARCHAR(30) NULL,
    email_ventas_sucursal           VARCHAR(180) NULL,
    
    -- Control de Estatus y Auditoría ISO 27000
    estatus                         ENUM('ACTIVA', 'INACTIVA', 'EN_REMODELACION', 'CERRADA_TEMPORAL', 'ELIMINADO') NOT NULL DEFAULT 'ACTIVA',
    motivo_cierre_baja              VARCHAR(255) NULL,
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Restricciones de Unicidad e Integridad Referencial
    UNIQUE KEY uk_cjs_actor_codigo (actor_id, codigo_sucursal_interno),

    CONSTRAINT fk_cjs_cliente_juridico FOREIGN KEY (actor_id)
        REFERENCES clientes_juridicos (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cjs_ubicacion_gps FOREIGN KEY (ubicacion_id)
        REFERENCES actores_ubicaciones_gps (ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_cjs_actor_estatus (actor_id, estatus, es_casa_matriz DESC),
    INDEX idx_cjs_pedidos_activos (estatus, acepta_pedidos_portal, tipo_operacion_sucursal),
    FULLTEXT INDEX ft_cjs_busqueda_sucursal (nombre_comercial_sucursal, codigo_sucursal_interno, gerente_encargado_nombre)
) ENGINE=InnoDB COMMENT='Sucursales comerciales y operativas de Actores Jurídicos integradas 1:1 con actores_ubicaciones_gps';

-- ----------------------------------------------------------------------------
-- 2. EQUIPO DE ATENCIÓN Y ASESORES COMERCIALES POR SUCURSAL JURÍDICA
-- ----------------------------------------------------------------------------
CREATE TABLE clientes_juridicos_sucursales_personal (
    personal_sucursal_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    sucursal_id                     BIGINT UNSIGNED NOT NULL,
    nombre_completo                 VARCHAR(140) NOT NULL,
    cargo_rol                       ENUM(
                                        'GERENTE_SUCURSAL',
                                        'ASESOR_VENTAS_TECNICO',
                                        'JEFE_DESPACHO_LOGISTICA',
                                        'COTIZADOR_MAYORISTA',
                                        'ATENCION_CLIENTE_PORTAL'
                                    ) NOT NULL DEFAULT 'ASESOR_VENTAS_TECNICO',
    telefono_directo                VARCHAR(30) NULL,
    whatsapp_directo                VARCHAR(30) NULL,
    email_corporativo               VARCHAR(180) NULL,
    recibe_notificaciones_cotizacion BOOLEAN NOT NULL DEFAULT TRUE,
    estatus                         ENUM('ACTIVO', 'INACTIVO', 'ELIMINADO') NOT NULL DEFAULT 'ACTIVO',
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_cjsp_sucursal FOREIGN KEY (sucursal_id)
        REFERENCES clientes_juridicos_sucursales (sucursal_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_cjsp_sucursal_activo (sucursal_id, estatus, cargo_rol)
) ENGINE=InnoDB COMMENT='Personal comercial y técnico asignado a cada sucursal de un actor jurídico';

-- ----------------------------------------------------------------------------
-- 3. ZONAS Y MUNICIPIOS DE COBERTURA DE DESPACHO POR SUCURSAL JURÍDICA
-- ----------------------------------------------------------------------------
-- Permite a una ferretería o distribuidora definir a qué estados/municipios
-- despacha materiales desde cada sucursal específica y sus condiciones de flete.
CREATE TABLE clientes_juridicos_sucursales_zonas_despacho (
    zona_despacho_id                BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    sucursal_id                     BIGINT UNSIGNED NOT NULL,
    pais_id                         INT(10) UNSIGNED NOT NULL,
    estado_id                       INT(10) UNSIGNED NOT NULL,
    municipio_id                    INT(10) UNSIGNED NULL COMMENT 'NULL = Cubre todo el Estado desde esta sucursal',
    tiempo_entrega_estimado_horas   SMALLINT UNSIGNED NOT NULL DEFAULT 24,
    costo_flete_base_dolar          DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    monto_minimo_envio_gratis_dolar DECIMAL(12, 2) NULL,
    estatus                         ENUM('ACTIVO', 'INACTIVO', 'ELIMINADO') NOT NULL DEFAULT 'ACTIVO',
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_cjszd_sucursal FOREIGN KEY (sucursal_id)
        REFERENCES clientes_juridicos_sucursales (sucursal_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cjszd_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cjszd_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cjszd_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    UNIQUE KEY uk_cjszd_sucursal_destino (sucursal_id, estado_id, municipio_id),
    INDEX idx_cjszd_cobertura_destino (estatus, pais_id, estado_id, municipio_id)
) ENGINE=InnoDB COMMENT='Cobertura geográfica de despacho logístico por sucursal de actor jurídico';

-- ----------------------------------------------------------------------------
-- 4. INTEGRACIÓN CON CATÁLOGO DE PRODUCTOS Y CALENDARIO DE EVENTOS
-- ----------------------------------------------------------------------------

-- 4.1 Disponibilidad y Precio Referencial por Sucursal (si la tabla productos existe en el esquema)
CREATE TABLE clientes_juridicos_sucursales_inventario_ref (
    sucursal_id                     BIGINT UNSIGNED NOT NULL,
    producto_id                     BIGINT UNSIGNED NOT NULL COMMENT 'FK lógica/física a productos.producto_id',
    disponibilidad_estatus          ENUM('EN_STOCK', 'BAJO_INVENTARIO', 'BAJO_PEDIDO', 'AGOTADO') NOT NULL DEFAULT 'EN_STOCK',
    cantidad_referencial            INT UNSIGNED NULL,
    precio_sucursal_dolar           DECIMAL(12, 2) NULL COMMENT 'NULL = Usa el precio base maestro del producto',
    tiempo_alistamiento_horas       SMALLINT UNSIGNED NOT NULL DEFAULT 2,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (sucursal_id, producto_id),

    CONSTRAINT fk_cjsir_sucursal FOREIGN KEY (sucursal_id)
        REFERENCES clientes_juridicos_sucursales (sucursal_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_cjsir_producto_stock (producto_id, disponibilidad_estatus)
) ENGINE=InnoDB COMMENT='Disponibilidad de productos por sucursal física de cada actor jurídico';

-- 4.2 Vincular Sucursal Jurídica directamente en calendario_eventos
ALTER TABLE calendario_eventos
    ADD COLUMN sucursal_juridica_id BIGINT UNSIGNED NULL
        COMMENT 'FK opcional a clientes_juridicos_sucursales cuando el evento se realiza en una tienda/sucursal empresarial'
        AFTER ubicacion_anunciante_id,
    ADD CONSTRAINT fk_ce_sucursal_juridica FOREIGN KEY (sucursal_juridica_id)
        REFERENCES clientes_juridicos_sucursales (sucursal_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD INDEX idx_ce_sucursal_juridica (sucursal_juridica_id);

-- ----------------------------------------------------------------------------
-- 5. TRIGGERS DE INTEGRIDAD Y SINCRONIZACIÓN SUCURSAL <-> UBICACIÓN GPS
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Validar que actor_id sea JURIDICO y que ubicacion_id pertenezca al mismo actor_id
CREATE TRIGGER trg_cjs_before_insert
BEFORE INSERT ON clientes_juridicos_sucursales
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_ubi_actor_id BIGINT UNSIGNED;
    DECLARE v_ubi_estatus VARCHAR(25);
    DECLARE v_existe_matriz INT DEFAULT 0;

    -- 1. Validar que el actor sea obligatoriamente JURIDICO
    SELECT tipo_actor INTO v_tipo_actor
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_id;

    IF v_tipo_actor IS NULL OR v_tipo_actor <> 'JURIDICO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: Solo los Actores Jurídicos pueden registrar sucursales empresariales.';
    END IF;

    -- 2. Validar que la ubicación GPS exista, esté activa y pertenezca al mismo actor jurídico
    SELECT actor_id, estatus
      INTO v_ubi_actor_id, v_ubi_estatus
      FROM actores_ubicaciones_gps
     WHERE ubicacion_id = NEW.ubicacion_id;

    IF v_ubi_actor_id IS NULL OR v_ubi_actor_id <> NEW.actor_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: La ubicación GPS vinculada no pertenece al Actor Jurídico propietario de la sucursal.';
    END IF;

    IF v_ubi_estatus = 'ELIMINADO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR ISO 27000: No se puede asociar una sucursal a una ubicación GPS con estatus ELIMINADO.';
    END IF;

    -- 3. Si no existe Casa Matriz activa para el actor, promover esta sucursal automáticamente
    SELECT COUNT(*) INTO v_existe_matriz
      FROM clientes_juridicos_sucursales
     WHERE actor_id = NEW.actor_id
       AND es_casa_matriz = TRUE
       AND estatus <> 'ELIMINADO';

    IF v_existe_matriz = 0 AND NEW.estatus <> 'ELIMINADO' THEN
        SET NEW.es_casa_matriz = TRUE;
    END IF;

    -- 4. Generar código interno de sucursal si viene vacío
    IF NEW.codigo_sucursal_interno IS NULL OR NEW.codigo_sucursal_interno = '' THEN
        SET NEW.codigo_sucursal_interno = CONCAT('SUC-', UPPER(LEFT(UUID(), 6)));
    END IF;
END$$

-- Trigger 2: Sincronizar Casa Matriz con Sede Principal GPS en actores_ubicaciones_gps
CREATE TRIGGER trg_cjs_after_insert
AFTER INSERT ON clientes_juridicos_sucursales
FOR EACH ROW
BEGIN
    IF NEW.es_casa_matriz = TRUE AND NEW.estatus <> 'ELIMINADO' THEN
        UPDATE clientes_juridicos_sucursales
           SET es_casa_matriz = FALSE
         WHERE actor_id = NEW.actor_id
           AND sucursal_id <> NEW.sucursal_id
           AND es_casa_matriz = TRUE;

        UPDATE actores_ubicaciones_gps
           SET es_sede_principal = TRUE,
               nombre_ubicacion = NEW.nombre_comercial_sucursal
         WHERE ubicacion_id = NEW.ubicacion_id;
    END IF;
END$$

-- Trigger 3: Proteger eliminación lógica ISO 27000 y mantener coherencia de Casa Matriz
CREATE TRIGGER trg_cjs_before_update
BEFORE UPDATE ON clientes_juridicos_sucursales
FOR EACH ROW
BEGIN
    IF OLD.estatus = 'ELIMINADO' AND NEW.estatus <> 'ELIMINADO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR ISO 27000: Una sucursal con estatus ELIMINADO no puede ser reactivada.';
    END IF;

    IF NEW.estatus = 'ELIMINADO' THEN
        SET NEW.es_casa_matriz = FALSE;
        SET NEW.acepta_pedidos_portal = FALSE;
    END IF;
END$$

-- Trigger 4: Propagar baja lógica y cambios de Casa Matriz hacia actores_ubicaciones_gps
CREATE TRIGGER trg_cjs_after_update
AFTER UPDATE ON clientes_juridicos_sucursales
FOR EACH ROW
BEGIN
    IF NEW.es_casa_matriz = TRUE AND NEW.estatus <> 'ELIMINADO' THEN
        UPDATE clientes_juridicos_sucursales
           SET es_casa_matriz = FALSE
         WHERE actor_id = NEW.actor_id
           AND sucursal_id <> NEW.sucursal_id
           AND es_casa_matriz = TRUE;

        UPDATE actores_ubicaciones_gps
           SET es_sede_principal = TRUE,
               nombre_ubicacion = NEW.nombre_comercial_sucursal
         WHERE ubicacion_id = NEW.ubicacion_id;
    END IF;

    -- Si la sucursal es eliminada lógicamente, propagar estatus ELIMINADO a su ubicación GPS asociada
    IF NEW.estatus = 'ELIMINADO' AND OLD.estatus <> 'ELIMINADO' THEN
        UPDATE actores_ubicaciones_gps
           SET estatus = 'ELIMINADO',
               motivo_baja = COALESCE(NEW.motivo_cierre_baja, 'Baja lógica de sucursal de actor jurídico')
         WHERE ubicacion_id = NEW.ubicacion_id
           AND estatus <> 'ELIMINADO';
    END IF;
END$$

-- Trigger 5: Heredar ubicacion_anunciante_id y GPS cuando un evento se vincula a sucursal_juridica_id
CREATE TRIGGER trg_ce_heredar_sucursal_juridica
BEFORE INSERT ON calendario_eventos
FOR EACH ROW
BEGIN
    DECLARE v_suc_actor_id BIGINT UNSIGNED;
    DECLARE v_suc_ubicacion_id BIGINT UNSIGNED;
    DECLARE v_suc_estatus VARCHAR(25);

    IF NEW.sucursal_juridica_id IS NOT NULL THEN
        SELECT actor_id, ubicacion_id, estatus
          INTO v_suc_actor_id, v_suc_ubicacion_id, v_suc_estatus
          FROM clientes_juridicos_sucursales
         WHERE sucursal_id = NEW.sucursal_juridica_id;

        IF v_suc_actor_id IS NULL OR v_suc_actor_id <> NEW.actor_anunciante_id THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: La sucursal jurídica seleccionada no pertenece al actor anunciante del evento.';
        END IF;

        IF v_suc_estatus <> 'ACTIVA' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: La sucursal jurídica seleccionada para el evento no está ACTIVA.';
        END IF;

        -- Asignar ubicacion_anunciante_id para que el trigger de ubicación complete geografía y GPS
        SET NEW.ubicacion_anunciante_id = v_suc_ubicacion_id;
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 6. VISTAS INTEGRADAS DE SUCURSALES JURÍDICAS Y GEOLOCALIZACIÓN (3FN)
-- ----------------------------------------------------------------------------

-- Vista Maestra de Sucursales de Actores Jurídicos con Coordenadas GPS y Geografía
CREATE OR REPLACE VIEW vw_clientes_juridicos_sucursales_gps AS
SELECT
    cjs.sucursal_id,
    cjs.codigo_sucursal_interno,
    cjs.actor_id,
    ac.codigo_publico AS empresa_codigo_publico,
    cj.razon_social,
    cj.nombre_comercial AS empresa_nombre_comercial,
    cj.rif_nit,
    cj.verificado_kyb,
    cjs.es_casa_matriz,
    cjs.nombre_comercial_sucursal,
    cjs.tipo_operacion_sucursal,
    cjs.acepta_pedidos_portal,
    cjs.permite_retiro_pickup,
    cjs.tiene_flota_despacho_propia,
    cjs.gerente_encargado_nombre,
    cjs.telefono_ventas_sucursal,
    cjs.whatsapp_ventas_sucursal,
    cjs.email_ventas_sucursal,
    cjs.estatus AS estatus_sucursal,
    
    -- Datos Geográficos y GPS enlazados desde actores_ubicaciones_gps
    aug.ubicacion_id,
    aug.codigo_ubicacion,
    aug.pais_id,
    p.descripcion AS pais_nombre,
    aug.estado_id,
    e.descripcion AS estado_nombre,
    aug.municipio_id,
    m.descripcion AS municipio_nombre,
    aug.parroquia_sector,
    aug.direccion_linea_1,
    aug.direccion_linea_2,
    aug.punto_referencia,
    aug.latitud_gps,
    aug.longitud_gps,
    aug.punto_espacial_gps,
    aug.radio_cobertura_km,
    aug.google_place_id,
    aug.plus_code_olc,
    aug.url_mapa_externo,
    aug.atiende_publico_presencial,
    aug.tiene_estacionamiento,
    aug.acceso_transporte_pesado,
    aug.foto_fachada_url,
    aug.verificacion_gps_estatus
FROM clientes_juridicos_sucursales cjs
INNER JOIN clientes_juridicos cj
    ON cjs.actor_id = cj.actor_id
INNER JOIN actores_comerciales ac
    ON cj.actor_id = ac.actor_id
INNER JOIN actores_ubicaciones_gps aug
    ON cjs.ubicacion_id = aug.ubicacion_id
INNER JOIN pais p
    ON aug.pais_id = p.pais_id
INNER JOIN estado e
    ON aug.estado_id = e.estado_id
INNER JOIN municipio m
    ON aug.municipio_id = m.municipio_id
WHERE cjs.estatus IN ('ACTIVA', 'EN_REMODELACION')
  AND aug.estatus = 'ACTIVO'
  AND ac.estado_comercial = 'ACTIVO';

SET FOREIGN_KEY_CHECKS = 1;