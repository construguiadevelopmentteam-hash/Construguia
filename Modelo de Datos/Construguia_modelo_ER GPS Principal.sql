-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE DIRECCIONES, SUCURSALES Y GEOLOCALIZACIÓN GPS
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci / Spatial SRID 4326)
-- ALCANCE: Actores Naturales y Jurídicos (Sede Principal + Múltiples Sucursales)
--          + Refactorización integral de tablas existentes (clientes_naturales,
--          clientes_juridicos, calendario_eventos y vistas públicas)
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO NORMALIZADO: TIPOS DE UBICACIÓN / ESTABLECIMIENTO
-- ----------------------------------------------------------------------------
CREATE TABLE cat_tipos_ubicacion_actor (
    tipo_ubicacion_id       INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_tipo             VARCHAR(35) NOT NULL UNIQUE COMMENT 'Ej: SEDE_PRINCIPAL, SUCURSAL_TIENDA, OFICINA_TECNICA, ALMACEN_DEPOSITO, TALLER_OBRA, SHOWROOM',
    nombre_tipo             VARCHAR(80) NOT NULL,
    aplica_a_actor          ENUM('TODOS', 'NATURAL', 'JURIDICO') NOT NULL DEFAULT 'TODOS',
    icono_mapa_ui           VARCHAR(40) NOT NULL DEFAULT 'map-pin',
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY uk_ctua_nombre (nombre_tipo),
    INDEX idx_ctua_estatus (estatus, aplica_a_actor, orden_visualizacion ASC)
) ENGINE=InnoDB COMMENT='Catálogo de tipos de direcciones y establecimientos de actores naturales y jurídicos';

-- ----------------------------------------------------------------------------
-- 2. ENTIDAD MAESTRA: UBICACIONES, SUCURSALES Y POSICIÓN GPS DE ACTORES
-- ----------------------------------------------------------------------------
CREATE TABLE actores_ubicaciones_gps (
    ubicacion_id                BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_ubicacion            VARCHAR(30) NOT NULL UNIQUE COMMENT 'Código público ej: UBI-2026-000451',
    actor_id                    BIGINT UNSIGNED NOT NULL COMMENT 'FK a actores_comerciales (NATURAL o JURIDICO)',
    tipo_ubicacion_id           INT(10) UNSIGNED NOT NULL,
    
    -- Jerarquía y Clasificación de Sede
    es_sede_principal           BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE = Dirección principal fiscal/operativa del actor (máximo 1 activa por actor)',
    nombre_ubicacion            VARCHAR(150) NOT NULL COMMENT 'Ej: Sede Principal Los Ruices, Sucursal Valencia Norte, Oficina Técnica Ing. Pérez',
    alias_corto                 VARCHAR(60) NULL COMMENT 'Nombre breve para etiquetas de mapa y selector de despacho',
    
    -- Jerarquía Geográfica Normalizada (Integrada con pais, estado, municipio)
    pais_id                     INT(10) UNSIGNED NOT NULL,
    estado_id                   INT(10) UNSIGNED NOT NULL,
    municipio_id                INT(10) UNSIGNED NOT NULL,
    parroquia_sector            VARCHAR(120) NULL COMMENT 'Urbanización, zona industrial, parroquia o sector',
    codigo_postal               VARCHAR(20) NULL,
    
    -- Dirección Física Detallada
    direccion_linea_1           VARCHAR(250) NOT NULL COMMENT 'Avenida, calle, edificio/centro comercial, piso/local',
    direccion_linea_2           VARCHAR(200) NULL COMMENT 'Complemento de dirección o acceso de carga',
    punto_referencia            VARCHAR(250) NULL COMMENT 'Referencia visual cercana para clientes y transportistas',
    
    -- Geolocalización GPS de Alta Precisión + Motor Espacial MySQL 8.0 (SRID 4326)
    latitud_gps                 DECIMAL(10, 8) NOT NULL COMMENT 'Rango válido: -90.00000000 a +90.00000000',
    longitud_gps                DECIMAL(11, 8) NOT NULL COMMENT 'Rango válido: -180.00000000 a +180.00000000',
    punto_espacial_gps          POINT SRID 4326 NOT NULL COMMENT 'Geometría nativa WGS84 (Lat/Lon) para búsquedas por radio ST_Distance_Sphere',
    precision_gps_metros        DECIMAL(8, 2) NULL COMMENT 'Precisión reportada por el dispositivo/mapa al fijar el pin',
    nivel_privacidad_gps        ENUM('EXACTO_PUBLICO', 'APROXIMADO_ZONA', 'SOLO_CONTACTO_APROBADO') NOT NULL DEFAULT 'EXACTO_PUBLICO'
                                COMMENT 'Permite a profesionales naturales ocultar su dirección exacta de residencia y mostrar radio de cobertura',
    radio_cobertura_km          SMALLINT UNSIGNED NOT NULL DEFAULT 15 COMMENT 'Radio de atención o despacho desde esta ubicación en km',
    
    -- Identificadores de Mapas Externos (Google Maps / OpenStreetMap)
    google_place_id             VARCHAR(120) NULL,
    plus_code_olc               VARCHAR(25) NULL COMMENT 'Open Location Code (ej: 87G8Q2JM+HV)',
    url_mapa_externo            VARCHAR(500) NULL,
    
    -- Datos de Contacto y Logística Propios de la Sede/Sucursal
    persona_contacto_sede       VARCHAR(120) NULL COMMENT 'Gerente de sucursal o encargado de atención',
    telefono_fijo_sede          VARCHAR(30) NULL,
    whatsapp_sede               VARCHAR(30) NULL,
    email_sede                  VARCHAR(180) NULL,
    
    -- Capacidades Operativas del Punto Físico (Mejores Prácticas Portales B2B/B2C)
    atiende_publico_presencial  BOOLEAN NOT NULL DEFAULT TRUE,
    permite_retiro_en_tienda    BOOLEAN NOT NULL DEFAULT FALSE,
    realiza_despachos_desde_aqui BOOLEAN NOT NULL DEFAULT FALSE,
    tiene_estacionamiento       BOOLEAN NOT NULL DEFAULT FALSE,
    acceso_transporte_pesado    BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Clave para ferreterías, cementeras y almacenes de materiales',
    foto_fachada_url            VARCHAR(500) NULL,
    
    -- Verificación Geográfica y Auditoría ISO 27000
    verificacion_gps_estatus    ENUM('NO_VERIFICADA', 'VERIFICADA_MAPA', 'VERIFICADA_CAMPO') NOT NULL DEFAULT 'NO_VERIFICADA',
    estatus                     ENUM('ACTIVO', 'INACTIVO', 'CERRADO_TEMPORAL', 'ELIMINADO') NOT NULL DEFAULT 'ACTIVO',
    motivo_baja                 VARCHAR(255) NULL,
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Restricciones de Integridad de Coordenadas
    CONSTRAINT chk_aug_rango_lat CHECK (latitud_gps BETWEEN -90.00000000 AND 90.00000000),
    CONSTRAINT chk_aug_rango_lon CHECK (longitud_gps BETWEEN -180.00000000 AND 180.00000000),

    -- Claves Foráneas (Integridad Referencial Estricta con ConstruGuía)
    CONSTRAINT fk_aug_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_aug_tipo_ubicacion FOREIGN KEY (tipo_ubicacion_id)
        REFERENCES cat_tipos_ubicacion_actor (tipo_ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_aug_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_aug_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_aug_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices Relacionales y Espaciales
    SPATIAL INDEX spx_aug_punto_gps (punto_espacial_gps),
    INDEX idx_aug_actor_principal (actor_id, estatus, es_sede_principal DESC),
    INDEX idx_aug_geografia_activa (estatus, pais_id, estado_id, municipio_id),
    INDEX idx_aug_coordenadas (estatus, latitud_gps, longitud_gps),
    FULLTEXT INDEX ft_aug_busqueda_direccion (nombre_ubicacion, parroquia_sector, direccion_linea_1, punto_referencia)
) ENGINE=InnoDB COMMENT='Direcciones principales, sucursales y coordenadas GPS (SRID 4326) de actores naturales y jurídicos';

-- ----------------------------------------------------------------------------
-- 3. HORARIOS DE ATENCIÓN POR UBICACIÓN / SUCURSAL (ESTÁNDAR GOOGLE BUSINESS)
-- ----------------------------------------------------------------------------
CREATE TABLE actores_ubicaciones_horarios (
    horario_id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ubicacion_id            BIGINT UNSIGNED NOT NULL,
    dia_semana              TINYINT UNSIGNED NOT NULL COMMENT '1=Lunes, 2=Martes, 3=Miércoles, 4=Jueves, 5=Viernes, 6=Sábado, 7=Domingo',
    es_cerrado              BOOLEAN NOT NULL DEFAULT FALSE,
    es_24_horas             BOOLEAN NOT NULL DEFAULT FALSE,
    hora_apertura_1         TIME NULL COMMENT 'Turno mañana / jornada continua',
    hora_cierre_1           TIME NULL,
    hora_apertura_2         TIME NULL COMMENT 'Turno tarde (si cierra al mediodía)',
    hora_cierre_2           TIME NULL,
    observacion_horario     VARCHAR(120) NULL COMMENT 'Ej: Despacho de camiones solo hasta las 3:00 PM',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT chk_auh_dia_valido CHECK (dia_semana BETWEEN 1 AND 7),
    CONSTRAINT fk_auh_ubicacion FOREIGN KEY (ubicacion_id)
        REFERENCES actores_ubicaciones_gps (ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    UNIQUE KEY uk_auh_ubicacion_dia (ubicacion_id, dia_semana)
) ENGINE=InnoDB COMMENT='Horarios semanales de atención al público y despacho por sucursal';

-- ----------------------------------------------------------------------------
-- 4. BITÁCORA INMUTABLE DE AUDITORÍA DE UBICACIONES Y GPS (ISO 27000)
-- ----------------------------------------------------------------------------
CREATE TABLE actores_ubicaciones_auditoria (
    auditoria_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    ubicacion_id            BIGINT UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL,
    accion                  ENUM('CREAR', 'EDITAR_DIRECCION', 'ACTUALIZAR_GPS', 'CAMBIO_SEDE_PRINCIPAL', 'ELIMINAR_LOGICO') NOT NULL,
    latitud_anterior        DECIMAL(10, 8) NULL,
    longitud_anterior       DECIMAL(11, 8) NULL,
    latitud_nueva           DECIMAL(10, 8) NULL,
    longitud_nueva          DECIMAL(11, 8) NULL,
    detalle_cambio          VARCHAR(255) NULL,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_aua_ubicacion FOREIGN KEY (ubicacion_id)
        REFERENCES actores_ubicaciones_gps (ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_aua_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_aua_ubicacion_fecha (ubicacion_id, creado_en DESC),
    INDEX idx_aua_actor_fecha (actor_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Trazabilidad ISO 27000 de cambios en direcciones, sucursales y coordenadas GPS';

-- ----------------------------------------------------------------------------
-- 5. REFACTORIZACIÓN DE TABLAS EXISTENTES EN CONSTRUGUÍA (INTEGRACIÓN 3FN)
-- ----------------------------------------------------------------------------

-- 5.1 Vincular ubicación principal directa en clientes_naturales
ALTER TABLE clientes_naturales
    ADD COLUMN ubicacion_principal_id BIGINT UNSIGNED NULL AFTER municipio_id,
    ADD CONSTRAINT fk_cn_ubicacion_principal FOREIGN KEY (ubicacion_principal_id)
        REFERENCES actores_ubicaciones_gps (ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE;

-- 5.2 Vincular sede principal directa en clientes_juridicos
ALTER TABLE clientes_juridicos
    ADD COLUMN ubicacion_principal_id BIGINT UNSIGNED NULL AFTER municipio_id,
    ADD CONSTRAINT fk_cj_ubicacion_principal FOREIGN KEY (ubicacion_principal_id)
        REFERENCES actores_ubicaciones_gps (ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE;

-- 5.3 Integrar sucursal/sede del anunciante en calendario_eventos (Módulo Anterior)
ALTER TABLE calendario_eventos
    ADD COLUMN ubicacion_anunciante_id BIGINT UNSIGNED NULL 
        COMMENT 'FK opcional a actores_ubicaciones_gps si el evento ocurre en la sede o sucursal del suscriptor'
        AFTER actor_anunciante_id,
    ADD CONSTRAINT fk_ce_ubicacion_anunciante FOREIGN KEY (ubicacion_anunciante_id)
        REFERENCES actores_ubicaciones_gps (ubicacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    ADD INDEX idx_ce_ubicacion_anunciante (ubicacion_anunciante_id);

-- ----------------------------------------------------------------------------
-- 6. TRIGGERS DE INTEGRIDAD ESPACIAL, JERARQUÍA GEOGRÁFICA Y SEDE PRINCIPAL
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Validar jerarquía País -> Estado -> Municipio, tipo de actor y construir POINT SRID 4326
CREATE TRIGGER trg_aug_before_insert
BEFORE INSERT ON actores_ubicaciones_gps
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_estado_actor VARCHAR(20);
    DECLARE v_pais_de_estado INT(10) UNSIGNED;
    DECLARE v_estado_de_municipio INT(10) UNSIGNED;
    DECLARE v_existe_principal INT DEFAULT 0;

    -- 1. Verificar que el actor sea NATURAL o JURIDICO (los USUARIO_APP no tienen sucursales comerciales)
    SELECT tipo_actor, estado_comercial
      INTO v_tipo_actor, v_estado_actor
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_id;

    IF v_tipo_actor IS NULL OR v_tipo_actor NOT IN ('NATURAL', 'JURIDICO') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: Solo los actores NATURALES o JURÍDICOS pueden registrar direcciones y coordenadas GPS.';
    END IF;

    -- 2. Validar coherencia geográfica estricta: Municipio pertenece al Estado y Estado pertenece al País
    SELECT pais_id INTO v_pais_de_estado FROM estado WHERE estado_id = NEW.estado_id;
    IF v_pais_de_estado IS NULL OR v_pais_de_estado <> NEW.pais_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR GEOGRÁFICO: El estado seleccionado no pertenece al país indicado.';
    END IF;

    SELECT estado_id INTO v_estado_de_municipio FROM municipio WHERE municipio_id = NEW.municipio_id;
    IF v_estado_de_municipio IS NULL OR v_estado_de_municipio <> NEW.estado_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR GEOGRÁFICO: El municipio seleccionado no pertenece al estado indicado.';
    END IF;

    -- 3. Construir automáticamente geometría espacial WGS84 (SRID 4326: Latitud, Longitud)
    SET NEW.punto_espacial_gps = ST_SRID(POINT(NEW.longitud_gps, NEW.latitud_gps), 4326);

    -- 4. Si es la primera ubicación activa del actor, promoverla automáticamente a Sede Principal
    SELECT COUNT(*) INTO v_existe_principal
      FROM actores_ubicaciones_gps
     WHERE actor_id = NEW.actor_id
       AND es_sede_principal = TRUE
       AND estatus <> 'ELIMINADO';

    IF v_existe_principal = 0 AND NEW.estatus <> 'ELIMINADO' THEN
        SET NEW.es_sede_principal = TRUE;
    END IF;

    -- 5. Generar código público único si viene vacío
    IF NEW.codigo_ubicacion IS NULL OR NEW.codigo_ubicacion = '' THEN
        SET NEW.codigo_ubicacion = CONCAT('UBI-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;
END$$

-- Trigger 2: Sincronizar Sede Principal hacia clientes_naturales / clientes_juridicos y Auditar
CREATE TRIGGER trg_aug_after_insert
AFTER INSERT ON actores_ubicaciones_gps
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);

    IF NEW.es_sede_principal = TRUE AND NEW.estatus <> 'ELIMINADO' THEN
        -- Desmarcar cualquier otra sede principal previa del mismo actor
        UPDATE actores_ubicaciones_gps
           SET es_sede_principal = FALSE
         WHERE actor_id = NEW.actor_id
           AND ubicacion_id <> NEW.ubicacion_id
           AND es_sede_principal = TRUE;

        -- Sincronizar ubicación y geografía en clientes_naturales o clientes_juridicos
        SELECT tipo_actor INTO v_tipo_actor FROM actores_comerciales WHERE actor_id = NEW.actor_id;

        IF v_tipo_actor = 'NATURAL' THEN
            UPDATE clientes_naturales
               SET ubicacion_principal_id = NEW.ubicacion_id,
                   pais_id = NEW.pais_id,
                   estado_id = NEW.estado_id,
                   municipio_id = NEW.municipio_id,
                   direccion_exacta = NEW.direccion_linea_1
             WHERE actor_id = NEW.actor_id;
        ELSEIF v_tipo_actor = 'JURIDICO' THEN
            UPDATE clientes_juridicos
               SET ubicacion_principal_id = NEW.ubicacion_id,
                   pais_id = NEW.pais_id,
                   estado_id = NEW.estado_id,
                   municipio_id = NEW.municipio_id,
                   direccion_fiscal = NEW.direccion_linea_1
             WHERE actor_id = NEW.actor_id;
        END IF;
    END IF;

    -- Registrar en bitácora ISO 27000
    INSERT INTO actores_ubicaciones_auditoria (
        ubicacion_id, actor_id, accion, latitud_nueva, longitud_nueva, detalle_cambio
    ) VALUES (
        NEW.ubicacion_id,
        NEW.actor_id,
        'CREAR',
        NEW.latitud_gps,
        NEW.longitud_gps,
        CONCAT('Registro de ubicación: ', NEW.nombre_ubicacion, IF(NEW.es_sede_principal, ' (Sede Principal)', ' (Sucursal/Adicional)'))
    );
END$$

-- Trigger 3: Validar actualizaciones de geografía, recalcular POINT SRID 4326 y proteger Sede Principal
CREATE TRIGGER trg_aug_before_update
BEFORE UPDATE ON actores_ubicaciones_gps
FOR EACH ROW
BEGIN
    DECLARE v_pais_de_estado INT(10) UNSIGNED;
    DECLARE v_estado_de_municipio INT(10) UNSIGNED;

    IF OLD.estatus = 'ELIMINADO' AND NEW.estatus <> 'ELIMINADO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR ISO 27000: Una ubicación con estatus ELIMINADO no puede ser reactivada.';
    END IF;

    -- Validar jerarquía geográfica si cambió País, Estado o Municipio
    IF NEW.pais_id <> OLD.pais_id OR NEW.estado_id <> OLD.estado_id OR NEW.municipio_id <> OLD.municipio_id THEN
        SELECT pais_id INTO v_pais_de_estado FROM estado WHERE estado_id = NEW.estado_id;
        IF v_pais_de_estado IS NULL OR v_pais_de_estado <> NEW.pais_id THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR GEOGRÁFICO: El estado seleccionado no pertenece al país indicado.';
        END IF;

        SELECT estado_id INTO v_estado_de_municipio FROM municipio WHERE municipio_id = NEW.municipio_id;
        IF v_estado_de_municipio IS NULL OR v_estado_de_municipio <> NEW.estado_id THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR GEOGRÁFICO: El municipio seleccionado no pertenece al estado indicado.';
        END IF;
    END IF;

    -- Recalcular geometría POINT SRID 4326 si cambiaron Latitud o Longitud
    IF NEW.latitud_gps <> OLD.latitud_gps OR NEW.longitud_gps <> OLD.longitud_gps THEN
        SET NEW.punto_espacial_gps = ST_SRID(POINT(NEW.longitud_gps, NEW.latitud_gps), 4326);
    END IF;

    -- Si se elimina lógicamente una ubicación, deja de ser sede principal
    IF NEW.estatus = 'ELIMINADO' THEN
        SET NEW.es_sede_principal = FALSE;
    END IF;
END$$

-- Trigger 4: Sincronizar cambios de Sede Principal y auditar cambios de GPS
CREATE TRIGGER trg_aug_after_update
AFTER UPDATE ON actores_ubicaciones_gps
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_accion VARCHAR(25) DEFAULT 'EDITAR_DIRECCION';

    IF NEW.es_sede_principal = TRUE AND NEW.estatus <> 'ELIMINADO' THEN
        UPDATE actores_ubicaciones_gps
           SET es_sede_principal = FALSE
         WHERE actor_id = NEW.actor_id
           AND ubicacion_id <> NEW.ubicacion_id
           AND es_sede_principal = TRUE;

        SELECT tipo_actor INTO v_tipo_actor FROM actores_comerciales WHERE actor_id = NEW.actor_id;

        IF v_tipo_actor = 'NATURAL' THEN
            UPDATE clientes_naturales
               SET ubicacion_principal_id = NEW.ubicacion_id,
                   pais_id = NEW.pais_id,
                   estado_id = NEW.estado_id,
                   municipio_id = NEW.municipio_id,
                   direccion_exacta = NEW.direccion_linea_1
             WHERE actor_id = NEW.actor_id;
        ELSEIF v_tipo_actor = 'JURIDICO' THEN
            UPDATE clientes_juridicos
               SET ubicacion_principal_id = NEW.ubicacion_id,
                   pais_id = NEW.pais_id,
                   estado_id = NEW.estado_id,
                   municipio_id = NEW.municipio_id,
                   direccion_fiscal = NEW.direccion_linea_1
             WHERE actor_id = NEW.actor_id;
        END IF;
    END IF;

    IF NEW.estatus = 'ELIMINADO' AND OLD.estatus <> 'ELIMINADO' THEN
        SET v_accion = 'ELIMINAR_LOGICO';
    ELSEIF OLD.es_sede_principal <> NEW.es_sede_principal THEN
        SET v_accion = 'CAMBIO_SEDE_PRINCIPAL';
    ELSEIF OLD.latitud_gps <> NEW.latitud_gps OR OLD.longitud_gps <> NEW.longitud_gps THEN
        SET v_accion = 'ACTUALIZAR_GPS';
    END IF;

    INSERT INTO actores_ubicaciones_auditoria (
        ubicacion_id, actor_id, accion,
        latitud_anterior, longitud_anterior, latitud_nueva, longitud_nueva, detalle_cambio
    ) VALUES (
        NEW.ubicacion_id,
        NEW.actor_id,
        v_accion,
        OLD.latitud_gps,
        OLD.longitud_gps,
        NEW.latitud_gps,
        NEW.longitud_gps,
        COALESCE(NEW.motivo_baja, CONCAT('Actualización de ubicación: ', NEW.nombre_ubicacion))
    );
END$$

-- Trigger 5: Heredar datos geográficos y GPS de sucursal en calendario_eventos si se vincula ubicacion_anunciante_id
CREATE TRIGGER trg_ce_heredar_ubicacion_sucursal
BEFORE INSERT ON calendario_eventos
FOR EACH ROW
BEGIN
    DECLARE v_ubi_actor_id BIGINT UNSIGNED;
    DECLARE v_pais_id INT(10) UNSIGNED;
    DECLARE v_estado_id INT(10) UNSIGNED;
    DECLARE v_municipio_id INT(10) UNSIGNED;
    DECLARE v_nombre_ubi VARCHAR(150);
    DECLARE v_dir_ubi VARCHAR(250);
    DECLARE v_lat DECIMAL(10, 8);
    DECLARE v_lon DECIMAL(11, 8);

    IF NEW.ubicacion_anunciante_id IS NOT NULL THEN
        SELECT actor_id, pais_id, estado_id, municipio_id, nombre_ubicacion, direccion_linea_1, latitud_gps, longitud_gps
          INTO v_ubi_actor_id, v_pais_id, v_estado_id, v_municipio_id, v_nombre_ubi, v_dir_ubi, v_lat, v_lon
          FROM actores_ubicaciones_gps
         WHERE ubicacion_id = NEW.ubicacion_anunciante_id
           AND estatus = 'ACTIVO';

        IF v_ubi_actor_id IS NULL OR v_ubi_actor_id <> NEW.actor_anunciante_id THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: La sucursal/ubicación seleccionada no pertenece al suscriptor anunciante o está inactiva.';
        END IF;

        SET NEW.pais_id = v_pais_id;
        SET NEW.estado_id = v_estado_id;
        SET NEW.municipio_id = v_municipio_id;
        SET NEW.nombre_recinto_lugar = COALESCE(NEW.nombre_recinto_lugar, v_nombre_ubi);
        SET NEW.direccion_exacta = COALESCE(NEW.direccion_exacta, v_dir_ubi);
        SET NEW.latitud_gps = COALESCE(NEW.latitud_gps, v_lat);
        SET NEW.longitud_gps = COALESCE(NEW.longitud_gps, v_lon);
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 7. VISTAS DE CONSULTA GEOESPACIAL Y DIRECTORIO DE SUCURSALES (3FN)
-- ----------------------------------------------------------------------------

-- Vista 1: Mapa Interactivo de Sedes Principales y Sucursales de ConstruGuía
-- Respeta nivel_privacidad_gps (enmascara coordenadas exactas si el profesional eligió APROXIMADO_ZONA)
CREATE OR REPLACE VIEW vw_actores_mapa_ubicaciones AS
SELECT
    aug.ubicacion_id,
    aug.codigo_ubicacion,
    aug.actor_id,
    ac.codigo_publico AS actor_codigo_publico,
    ac.tipo_actor,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial
    ) AS nombre_actor_publico,
    COALESCE(cj.verificado_kyb, 1) AS actor_verificado,
    aug.es_sede_principal,
    aug.nombre_ubicacion,
    aug.alias_corto,
    ctua.codigo_tipo AS tipo_ubicacion_codigo,
    ctua.nombre_tipo AS tipo_ubicacion_nombre,
    ctua.icono_mapa_ui,
    
    -- Geografía
    aug.pais_id,
    p.descripcion AS pais_nombre,
    aug.estado_id,
    e.descripcion AS estado_nombre,
    aug.municipio_id,
    m.descripcion AS municipio_nombre,
    aug.parroquia_sector,
    CASE 
        WHEN aug.nivel_privacidad_gps = 'EXACTO_PUBLICO' THEN aug.direccion_linea_1
        ELSE CONCAT(COALESCE(aug.parroquia_sector, m.descripcion), ' (Zona de Cobertura)')
    END AS direccion_visible,
    aug.punto_referencia,
    
    -- Coordenadas GPS con control de privacidad
    aug.nivel_privacidad_gps,
    CASE 
        WHEN aug.nivel_privacidad_gps = 'EXACTO_PUBLICO' THEN aug.latitud_gps
        WHEN aug.nivel_privacidad_gps = 'APROXIMADO_ZONA' THEN ROUND(aug.latitud_gps, 2)
        ELSE NULL
    END AS latitud_visible,
    CASE 
        WHEN aug.nivel_privacidad_gps = 'EXACTO_PUBLICO' THEN aug.longitud_gps
        WHEN aug.nivel_privacidad_gps = 'APROXIMADO_ZONA' THEN ROUND(aug.longitud_gps, 2)
        ELSE NULL
    END AS longitud_visible,
    aug.punto_espacial_gps,
    aug.radio_cobertura_km,
    aug.google_place_id,
    aug.plus_code_olc,
    aug.url_mapa_externo,
    
    -- Contacto y Capacidades Operativas de la Sucursal
    aug.persona_contacto_sede,
    aug.telefono_fijo_sede,
    aug.whatsapp_sede,
    aug.email_sede,
    aug.atiende_publico_presencial,
    aug.permite_retiro_en_tienda,
    aug.realiza_despachos_desde_aqui,
    aug.tiene_estacionamiento,
    aug.acceso_transporte_pesado,
    aug.foto_fachada_url,
    aug.verificacion_gps_estatus,
    aug.estatus
FROM actores_ubicaciones_gps aug
INNER JOIN actores_comerciales ac
    ON aug.actor_id = ac.actor_id
INNER JOIN cat_tipos_ubicacion_actor ctua
    ON aug.tipo_ubicacion_id = ctua.tipo_ubicacion_id
INNER JOIN pais p
    ON aug.pais_id = p.pais_id
INNER JOIN estado e
    ON aug.estado_id = e.estado_id
INNER JOIN municipio m
    ON aug.municipio_id = m.municipio_id
LEFT JOIN clientes_naturales cn
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
WHERE aug.estatus = 'ACTIVO'
  AND ac.estado_comercial = 'ACTIVO';

-- Vista 2: Actualización de vw_calendario_eventos_publico incluyendo sucursal del anunciante
CREATE OR REPLACE VIEW vw_calendario_eventos_publico AS
SELECT 
    ce.evento_id,
    ce.codigo_evento,
    ce.origen_publicacion,
    ce.titulo_evento,
    ce.slug_url,
    ce.resumen_corto,
    ce.descripcion_detallada,
    ce.imagen_afiche_url,
    ce.fecha_inicio,
    ce.hora_inicio,
    ce.fecha_fin,
    ce.hora_fin,
    ce.zona_horaria,
    ce.es_todo_el_dia,
    ce.modalidad_evento,
    ce.nombre_recinto_lugar,
    ce.direccion_exacta,
    ce.latitud_gps,
    ce.longitud_gps,
    ce.url_transmision_virtual,
    ce.pais_id,
    p.descripcion AS pais_nombre,
    ce.estado_id,
    e.descripcion AS estado_nombre,
    ce.municipio_id,
    m.descripcion AS municipio_nombre,
    ce.tipo_evento_cal_id,
    cte.codigo_tipo AS tipo_evento_codigo,
    cte.nombre_tipo AS tipo_evento_nombre,
    cte.color_calendario_hex,
    cte.icono_ui AS tipo_evento_icono,
    ce.categoria_id,
    c.descripcion AS categoria_nombre,
    ce.subespecialidad_id,
    s.descripcion AS subespecialidad_nombre,
    ce.tipo_acceso,
    ce.costo_referencial_dolar,
    ce.cupo_maximo_estimado,
    ce.url_registro_externo,
    ce.telefono_contacto_evento,
    ce.email_contacto_evento,
    ce.es_evento_destacado,
    ce.total_vistas,
    ce.total_interesados,
    ce.estatus,
    ce.actor_anunciante_id,
    ce.ubicacion_anunciante_id,
    aug.nombre_ubicacion AS sucursal_anunciante_nombre,
    ac.codigo_publico AS anunciante_codigo_publico,
    COALESCE(ac.tipo_actor, 'PORTAL_OFICIAL') AS anunciante_tipo,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial,
        'ConstruGuía Oficial'
    ) AS nombre_suscriptor_anunciante,
    COALESCE(cj.verificado_kyb, 1) AS anunciante_verificado
FROM calendario_eventos ce
INNER JOIN calendario_tipos_evento cte 
    ON ce.tipo_evento_cal_id = cte.tipo_evento_cal_id
INNER JOIN categoria c 
    ON ce.categoria_id = c.categoria_id
LEFT JOIN subespecialidad s 
    ON ce.subespecialidad_id = s.subespecialidad_id
LEFT JOIN pais p 
    ON ce.pais_id = p.pais_id
LEFT JOIN estado e 
    ON ce.estado_id = e.estado_id
LEFT JOIN municipio m 
    ON ce.municipio_id = m.municipio_id
LEFT JOIN actores_comerciales ac 
    ON ce.actor_anunciante_id = ac.actor_id
LEFT JOIN actores_ubicaciones_gps aug
    ON ce.ubicacion_anunciante_id = aug.ubicacion_id
LEFT JOIN clientes_naturales cn 
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj 
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
WHERE ce.estatus IN ('PUBLICADO', 'EN_CURSO', 'FINALIZADO')
  AND cte.estatus = 'ACTIVO';

-- ----------------------------------------------------------------------------
-- 8. DATOS SEMILLA: CATÁLOGO DE TIPOS DE UBICACIÓN / SUCURSAL
-- ----------------------------------------------------------------------------
INSERT INTO cat_tipos_ubicacion_actor 
(codigo_tipo, nombre_tipo, aplica_a_actor, icono_mapa_ui, orden_visualizacion)
VALUES
('SEDE_PRINCIPAL', 'Sede Principal / Casa Matriz', 'TODOS', 'building', 1),
('SUCURSAL_TIENDA', 'Sucursal Comercial / Tienda', 'JURIDICO', 'store', 2),
('OFICINA_TECNICA', 'Oficina Técnica / Consultorio', 'TODOS', 'briefcase', 3),
('ALMACEN_DEPOSITO', 'Almacén / Centro de Distribución', 'JURIDICO', 'warehouse', 4),
('SHOWROOM_EXHIBICION', 'Showroom / Sala de Exhibición', 'JURIDICO', 'layout-grid', 5),
('TALLER_BASE_OP', 'Taller / Base Operativa', 'TODOS', 'wrench', 6);

SET FOREIGN_KEY_CHECKS = 1;