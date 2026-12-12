-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO PIZARRA INTERACTIVA (SALA INTERACTIVA RFQ)
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, clientes_naturales,
--              clientes_juridicos, planes_afiliacion, suscripciones_clientes,
--              categoria, subespecialidad, productos_inventario, pais,
--              estado, municipio y notificaciones_bandeja
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. TABLA MAESTRA: PIZARRA_SOLICITUDES (STICKERS COLGADOS EN LA PIZARRA)
-- ----------------------------------------------------------------------------
CREATE TABLE pizarra_solicitudes (
    solicitud_id                    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_sticker                  VARCHAR(25) NOT NULL UNIQUE COMMENT 'Código visible en UI ej: STK-2026-000142',
    actor_solicitante_id            BIGINT UNSIGNED NOT NULL COMMENT 'Usuario registrado (NATURAL o JURIDICO) que cuelga el sticker',
    
    -- Clasificación del Requerimiento (Producto o Servicio)
    tipo_requerimiento              ENUM('PRODUCTO', 'SERVICIO') NOT NULL DEFAULT 'PRODUCTO',
    categoria_id                    INT(10) UNSIGNED NOT NULL,
    subespecialidad_id              INT(10) UNSIGNED NOT NULL,
    producto_id                     BIGINT UNSIGNED NULL COMMENT 'Opcional: FK a productos_inventario si selecciona un ítem del catálogo',
    
    -- Detalle del Sticker (Texto libre, cantidad y condiciones)
    titulo_sticker                  VARCHAR(140) NOT NULL COMMENT 'Encabezado breve del sticker en el tablero',
    descripcion_solicitud           TEXT NOT NULL COMMENT 'Texto libre detallando el producto o servicio que necesita',
    cantidad_condiciones            VARCHAR(500) NOT NULL COMMENT 'Texto indicando cantidad requerida y condiciones de entrega/pago',
    color_sticker_ui                VARCHAR(20) NOT NULL DEFAULT '#FFF59D' COMMENT 'Color visual del sticker en la pizarra',
    
    -- Ubicación Geográfica donde se requiere el Producto o Servicio
    pais_id                         INT(10) UNSIGNED NOT NULL,
    estado_id                       INT(10) UNSIGNED NOT NULL,
    municipio_id                    INT(10) UNSIGNED NOT NULL,
    
    -- Control de Estatus y Ciclo de Vida (Paso 4 y Paso 5)
    estatus                         ENUM('CREADA', 'ACTIVA', 'INACTIVA', 'CERRADA') NOT NULL DEFAULT 'CREADA',
    motivo_cierre                   ENUM('ATENDIDA_PROVEEDOR', 'CANCELADA_SOLICITANTE', 'EXPIRADA_VIGENCIA', 'MODERACION') NULL,
    actor_proveedor_elegido_id      BIGINT UNSIGNED NULL COMMENT 'Opcional: Proveedor con quien concretó la solicitud al cerrar',
    
    -- Métricas y Trazabilidad Temporal
    total_proveedores_notificados   INT UNSIGNED NOT NULL DEFAULT 0,
    total_respuestas_recibidas      INT UNSIGNED NOT NULL DEFAULT 0,
    fecha_primera_activacion        DATETIME NULL,
    fecha_ultima_activacion         DATETIME NULL,
    fecha_inactivacion              DATETIME NULL,
    fecha_cierre                    DATETIME NULL,
    
    -- Auditoría ISO 27000 (Sin borrado físico)
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Claves Foráneas (Integridad Referencial Estricta con Modelos Existentes)
    CONSTRAINT fk_ps_actor_solicitante FOREIGN KEY (actor_solicitante_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_subespecialidad FOREIGN KEY (subespecialidad_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ps_proveedor_elegido FOREIGN KEY (actor_proveedor_elegido_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices para renderizado del tablero, filtros geográficos y gestión del usuario
    INDEX idx_ps_tablero_activo (estatus, pais_id, estado_id, municipio_id, categoria_id, creado_en DESC),
    INDEX idx_ps_solicitante (actor_solicitante_id, estatus, creado_en DESC),
    INDEX idx_ps_categoria_subesp (categoria_id, subespecialidad_id, estatus),
    FULLTEXT INDEX ft_ps_texto_sticker (titulo_sticker, descripcion_solicitud, cantidad_condiciones)
) ENGINE=InnoDB COMMENT='Stickers de solicitudes de productos y servicios colgados en la Pizarra Interactiva';

-- ----------------------------------------------------------------------------
-- 2. EMPAREJAMIENTO DE PROVEEDORES SELECCIONADOS (MATCHING & NOTIFICACIONES)
-- ----------------------------------------------------------------------------
CREATE TABLE pizarra_solicitudes_proveedores_match (
    match_id                        BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    solicitud_id                    BIGINT UNSIGNED NOT NULL,
    actor_proveedor_id              BIGINT UNSIGNED NOT NULL COMMENT 'Proveedor (NATURAL o JURIDICO) seleccionado para atender',
    tipo_actor_proveedor            ENUM('NATURAL', 'JURIDICO') NOT NULL,
    
    -- Criterio mediante el cual el backend determinó que puede satisfacer la demanda
    criterio_seleccion              ENUM(
                                        'INVENTARIO_PRODUCTO_EXACTO',
                                        'INVENTARIO_CATEGORIA_ZONA',
                                        'ESPECIALIDAD_Y_MUNICIPIO',
                                        'ESPECIALIDAD_Y_ESTADO'
                                    ) NOT NULL,
    score_relevancia                DECIMAL(5, 2) NOT NULL DEFAULT 100.00,
    
    -- Trazabilidad de Notificaciones In-App (Épica 3) y Correos por cada Cambio de Estado
    notificacion_activacion_id      BIGINT UNSIGNED NULL COMMENT 'FK a notificaciones_bandeja al pasar a ACTIVA',
    email_activacion_enviado        BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_email_activacion          DATETIME NULL,
    
    notificacion_inactiva_id        BIGINT UNSIGNED NULL COMMENT 'FK a notificaciones_bandeja al pasar a INACTIVA',
    email_inactiva_enviado          BOOLEAN NOT NULL DEFAULT FALSE,
    
    notificacion_cierre_id          BIGINT UNSIGNED NULL COMMENT 'FK a notificaciones_bandeja al pasar a CERRADA',
    email_cierre_enviado            BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Estado de Atención del Proveedor
    estado_atencion                 ENUM('NOTIFICADO', 'LEIDO_PROVEEDOR', 'RESPONDIDO', 'DESCARTADO') NOT NULL DEFAULT 'NOTIFICADO',
    fecha_lectura_proveedor         DATETIME NULL,
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY uk_pspm_solicitud_proveedor (solicitud_id, actor_proveedor_id),

    CONSTRAINT fk_pspm_solicitud FOREIGN KEY (solicitud_id)
        REFERENCES pizarra_solicitudes (solicitud_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pspm_proveedor FOREIGN KEY (actor_proveedor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pspm_notif_act FOREIGN KEY (notificacion_activacion_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pspm_notif_inact FOREIGN KEY (notificacion_inactiva_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pspm_notif_cierre FOREIGN KEY (notificacion_cierre_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_pspm_proveedor_estado (actor_proveedor_id, estado_atencion, creado_en DESC),
    INDEX idx_pspm_solicitud (solicitud_id, estado_atencion)
) ENGINE=InnoDB COMMENT='Proveedores naturales y jurídicos seleccionados y notificados por cada sticker';

-- ----------------------------------------------------------------------------
-- 3. RESPUESTAS Y COTIZACIONES DE PROVEEDORES A LOS STICKERS
-- ----------------------------------------------------------------------------
CREATE TABLE pizarra_solicitudes_respuestas (
    respuesta_id                    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    solicitud_id                    BIGINT UNSIGNED NOT NULL,
    actor_proveedor_id              BIGINT UNSIGNED NOT NULL COMMENT 'Proveedor (Jurídico o Natural) que atiende el sticker',
    producto_ofertado_id            BIGINT UNSIGNED NULL COMMENT 'Opcional: producto de su inventario en productos_inventario',
    
    -- Contenido de la Respuesta / Propuesta Comercial
    mensaje_respuesta               TEXT NOT NULL COMMENT 'Detalle de disponibilidad, precios y condiciones ofrecidas',
    precio_referencial_dolar        DECIMAL(14, 4) NULL COMMENT 'Monto cotizado referencial en USD',
    tiempo_entrega                  VARCHAR(80) NULL COMMENT 'Ej: Inmediato en obra / 48 horas',
    
    -- Enlace con Notificación y Correo enviados al Solicitante
    notificacion_solicitante_id     BIGINT UNSIGNED NULL COMMENT 'FK a notificaciones_bandeja (SALA_RESPUESTA_PROVEEDOR)',
    email_solicitante_enviado       BOOLEAN NOT NULL DEFAULT FALSE,
    leida_por_solicitante           BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_lectura_solicitante       DATETIME NULL,
    
    estatus                         ENUM('ENVIADA', 'PRESELECCIONADA', 'ADJUDICADA', 'RECHAZADA', 'RETIRADA') NOT NULL DEFAULT 'ENVIADA',
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en                  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_psr_solicitud FOREIGN KEY (solicitud_id)
        REFERENCES pizarra_solicitudes (solicitud_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_psr_proveedor FOREIGN KEY (actor_proveedor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_psr_producto FOREIGN KEY (producto_ofertado_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_psr_notificacion FOREIGN KEY (notificacion_solicitante_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_psr_solicitud_fecha (solicitud_id, estatus, creado_en DESC),
    INDEX idx_psr_proveedor (actor_proveedor_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Respuestas de los proveedores a las solicitudes colgadas en la Pizarra Interactiva';

-- ----------------------------------------------------------------------------
-- 4. BITÁCORA INMUTABLE DEL CICLO DE VIDA (ISO 27000 + COLA DE EVENTOS EMAIL)
-- ----------------------------------------------------------------------------
CREATE TABLE pizarra_solicitudes_historial_estados (
    historial_id                    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    solicitud_id                    BIGINT UNSIGNED NOT NULL,
    estado_anterior                 ENUM('CREADA', 'ACTIVA', 'INACTIVA', 'CERRADA') NULL,
    estado_nuevo                    ENUM('CREADA', 'ACTIVA', 'INACTIVA', 'CERRADA') NOT NULL,
    actor_cambio_id                 BIGINT UNSIGNED NOT NULL,
    observacion                     VARCHAR(255) NULL,
    disparar_alertas_proveedores    BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE cuando pasa a ACTIVA, INACTIVA o CERRADA',
    alertas_procesadas              BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Control para el worker asíncrono de correos/notificaciones',
    creado_en                       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_pshe_solicitud FOREIGN KEY (solicitud_id)
        REFERENCES pizarra_solicitudes (solicitud_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pshe_actor FOREIGN KEY (actor_cambio_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_pshe_cola_worker (alertas_procesadas, disparar_alertas_proveedores, creado_en ASC),
    INDEX idx_pshe_solicitud (solicitud_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Auditoría ISO 27000 de cambios de estado y cola de disparo de notificaciones/correos';

-- ----------------------------------------------------------------------------
-- 5. TRIGGERS DE REGLAS DE NEGOCIO Y MÁQUINA DE ESTADOS ESTRICTA
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Validar usuario registrado activo y forzar estado inicial 'CREADA'
CREATE TRIGGER trg_ps_before_insert
BEFORE INSERT ON pizarra_solicitudes
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_estado_actor VARCHAR(20);

    SELECT tipo_actor, estado_comercial
      INTO v_tipo_actor, v_estado_actor
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_solicitante_id;

    -- Regla 1: Usuario registrado (Natural o Jurídico) mandatorio
    IF v_tipo_actor IS NULL OR v_tipo_actor NOT IN ('NATURAL', 'JURIDICO') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Solo clientes NATURALES o JURÍDICOS registrados pueden crear stickers.';
    END IF;

    IF v_estado_actor <> 'ACTIVO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: La cuenta del actor debe estar ACTIVA para publicar en la Pizarra Interactiva.';
    END IF;

    -- Regla 5.a: Toda solicitud nace obligatoriamente en estado CREADA
    SET NEW.estatus = 'CREADA';

    IF NEW.codigo_sticker IS NULL OR NEW.codigo_sticker = '' THEN
        SET NEW.codigo_sticker = CONCAT('STK-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;
END$$

-- Trigger 2: Registrar creación inicial en bitácora ISO 27000
CREATE TRIGGER trg_ps_after_insert
AFTER INSERT ON pizarra_solicitudes
FOR EACH ROW
BEGIN
    INSERT INTO pizarra_solicitudes_historial_estados (
        solicitud_id, estado_anterior, estado_nuevo, actor_cambio_id, observacion, disparar_alertas_proveedores
    ) VALUES (
        NEW.solicitud_id, NULL, 'CREADA', NEW.actor_solicitante_id, 'Sticker creado en estado CREADA por el usuario', FALSE
    );
END$$

-- Trigger 3: Garantizar Máquina de Estados (CERRADA es irreversible)
CREATE TRIGGER trg_ps_before_update_ciclo_vida
BEFORE UPDATE ON pizarra_solicitudes
FOR EACH ROW
BEGIN
    -- Regla 5.d: Si está CERRADA no puede volver a ACTIVA, INACTIVA ni CREADA
    IF OLD.estatus = 'CERRADA' AND NEW.estatus <> 'CERRADA' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE CICLO DE VIDA: Una solicitud CERRADA no puede volver a estar ACTIVA ni cambiar de estado.';
    END IF;

    -- Regla 5.a: No permitir volver al estado inicial CREADA
    IF OLD.estatus <> 'CREADA' AND NEW.estatus = 'CREADA' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE CICLO DE VIDA: No se permite regresar una solicitud al estado CREADA.';
    END IF;

    -- Control de marcas temporales según transición
    IF OLD.estatus <> 'ACTIVA' AND NEW.estatus = 'ACTIVA' THEN
        IF OLD.fecha_primera_activacion IS NULL THEN
            SET NEW.fecha_primera_activacion = NOW();
        END IF;
        SET NEW.fecha_ultima_activacion = NOW();
    END IF;

    IF OLD.estatus <> 'INACTIVA' AND NEW.estatus = 'INACTIVA' THEN
        SET NEW.fecha_inactivacion = NOW();
    END IF;

    IF OLD.estatus <> 'CERRADA' AND NEW.estatus = 'CERRADA' THEN
        SET NEW.fecha_cierre = NOW();
    END IF;
END$$

-- Trigger 4: Auditar transición y encolar disparo de notificaciones/correos (ACTIVA / INACTIVA / CERRADA)
CREATE TRIGGER trg_ps_after_update_auditoria
AFTER UPDATE ON pizarra_solicitudes
FOR EACH ROW
BEGIN
    IF OLD.estatus <> NEW.estatus THEN
        INSERT INTO pizarra_solicitudes_historial_estados (
            solicitud_id,
            estado_anterior,
            estado_nuevo,
            actor_cambio_id,
            observacion,
            disparar_alertas_proveedores
        ) VALUES (
            NEW.solicitud_id,
            OLD.estatus,
            NEW.estatus,
            NEW.actor_solicitante_id,
            CONCAT('Cambio de estatus: ', OLD.estatus, ' -> ', NEW.estatus),
            IF(NEW.estatus IN ('ACTIVA', 'INACTIVA', 'CERRADA'), TRUE, FALSE)
        );
    END IF;
END$$

-- Trigger 5: Incrementar contador de respuestas y actualizar estado en tabla de match
CREATE TRIGGER trg_psr_after_insert
AFTER INSERT ON pizarra_solicitudes_respuestas
FOR EACH ROW
BEGIN
    UPDATE pizarra_solicitudes
       SET total_respuestas_recibidas = total_respuestas_recibidas + 1
     WHERE solicitud_id = NEW.solicitud_id;

    UPDATE pizarra_solicitudes_proveedores_match
       SET estado_atencion = 'RESPONDIDO'
     WHERE solicitud_id = NEW.solicitud_id
       AND actor_proveedor_id = NEW.actor_proveedor_id;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 6. PROCEDIMIENTO ALMACENADO: MATCHING Y NOTIFICACIÓN IN-APP POR ESTADO
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE PROCEDURE sp_pizarra_procesar_evento_estado(
    IN p_solicitud_id BIGINT UNSIGNED
)
BEGIN
    DECLARE v_solicitante_id BIGINT UNSIGNED;
    DECLARE v_categoria_id INT(10) UNSIGNED;
    DECLARE v_subesp_id INT(10) UNSIGNED;
    DECLARE v_producto_id BIGINT UNSIGNED;
    DECLARE v_pais_id INT(10) UNSIGNED;
    DECLARE v_estado_id INT(10) UNSIGNED;
    DECLARE v_municipio_id INT(10) UNSIGNED;
    DECLARE v_titulo VARCHAR(140);
    DECLARE v_estatus VARCHAR(20);
    DECLARE v_tipo_evento_id SMALLINT UNSIGNED;
    DECLARE v_dias_vigencia SMALLINT UNSIGNED DEFAULT 10;

    SELECT actor_solicitante_id, categoria_id, subespecialidad_id, producto_id,
           pais_id, estado_id, municipio_id, titulo_sticker, estatus
      INTO v_solicitante_id, v_categoria_id, v_subesp_id, v_producto_id,
           v_pais_id, v_estado_id, v_municipio_id, v_titulo, v_estatus
      FROM pizarra_solicitudes
     WHERE solicitud_id = p_solicitud_id;

    -- CASO A: SOLICITUD PASA A 'ACTIVA' (Ejecuta búsqueda de proveedores y notifica)
    IF v_estatus = 'ACTIVA' THEN
        SELECT tipo_evento_id, dias_vigencia_default
          INTO v_tipo_evento_id, v_dias_vigencia
          FROM notificaciones_tipos_evento
         WHERE codigo_evento = 'SALA_PROVEEDOR_SELECCIONADO'
           AND estatus = 'ACTIVO'
         LIMIT 1;

        -- A.1 Buscar Jurídicos con el producto exacto en productos_inventario (Máxima prioridad)
        IF v_producto_id IS NOT NULL THEN
            INSERT IGNORE INTO pizarra_solicitudes_proveedores_match (
                solicitud_id, actor_proveedor_id, tipo_actor_proveedor, criterio_seleccion, score_relevancia
            )
            SELECT DISTINCT
                p_solicitud_id,
                pi.actor_id,
                'JURIDICO',
                'INVENTARIO_PRODUCTO_EXACTO',
                100.00
            FROM productos_inventario pi
            INNER JOIN clientes_juridicos cj ON pi.actor_id = cj.actor_id
            INNER JOIN actores_comerciales ac ON cj.actor_id = ac.actor_id
            WHERE pi.producto_id = v_producto_id
              AND pi.estatus = 'DISPONIBLE'
              AND ac.estado_comercial = 'ACTIVO'
              AND cj.actor_id <> v_solicitante_id
              AND cj.pais_id = v_pais_id
              AND cj.estado_id = v_estado_id;
        END IF;

        -- A.2 Buscar Clientes Jurídicos por Categoría, Subespecialidad y Ubicación
        INSERT IGNORE INTO pizarra_solicitudes_proveedores_match (
            solicitud_id, actor_proveedor_id, tipo_actor_proveedor, criterio_seleccion, score_relevancia
        )
        SELECT 
            p_solicitud_id,
            cj.actor_id,
            'JURIDICO',
            IF(cj.municipio_id = v_municipio_id, 'ESPECIALIDAD_Y_MUNICIPIO', 'ESPECIALIDAD_Y_ESTADO'),
            IF(cj.municipio_id = v_municipio_id, 95.00, 85.00)
        FROM clientes_juridicos cj
        INNER JOIN actores_comerciales ac ON cj.actor_id = ac.actor_id
        WHERE ac.estado_comercial = 'ACTIVO'
          AND cj.actor_id <> v_solicitante_id
          AND cj.pais_id = v_pais_id
          AND cj.estado_id = v_estado_id
          AND cj.categoria_id = v_categoria_id
          AND (cj.subespecialidad1_id = v_subesp_id OR cj.subespecialidad2_id = v_subesp_id OR cj.subespecialidad3_id = v_subesp_id);

        -- A.3 Buscar Clientes Naturales disponibles por Categoría, Subespecialidad y Ubicación
        INSERT IGNORE INTO pizarra_solicitudes_proveedores_match (
            solicitud_id, actor_proveedor_id, tipo_actor_proveedor, criterio_seleccion, score_relevancia
        )
        SELECT 
            p_solicitud_id,
            cn.actor_id,
            'NATURAL',
            IF(cn.municipio_id = v_municipio_id, 'ESPECIALIDAD_Y_MUNICIPIO', 'ESPECIALIDAD_Y_ESTADO'),
            IF(cn.municipio_id = v_municipio_id, 90.00, 80.00)
        FROM clientes_naturales cn
        INNER JOIN actores_comerciales ac ON cn.actor_id = ac.actor_id
        WHERE ac.estado_comercial = 'ACTIVO'
          AND cn.disponibilidad = TRUE
          AND cn.actor_id <> v_solicitante_id
          AND cn.pais_id = v_pais_id
          AND cn.estado_id = v_estado_id
          AND cn.categoria_id = v_categoria_id
          AND (cn.subespecialidad1_id = v_subesp_id OR cn.subespecialidad2_id = v_subesp_id OR cn.subespecialidad3_id = v_subesp_id);

        -- A.4 Insertar notificación en panel vertical (notificaciones_bandeja) para proveedores aún no notificados
        IF v_tipo_evento_id IS NOT NULL THEN
            INSERT INTO notificaciones_bandeja (
                codigo_notificacion, tipo_evento_id, actor_receptor_id, actor_emisor_id,
                titulo, mensaje, entidad_origen_tipo, entidad_origen_id,
                url_accion_interna, fecha_inicio_vigencia, fecha_expiracion, estatus_bandeja
            )
            SELECT 
                UUID(),
                v_tipo_evento_id,
                m.actor_proveedor_id,
                v_solicitante_id,
                '¡Un cliente requiere tus productos/servicios!',
                CONCAT('Has sido seleccionado para atender la solicitud en Pizarra Interactiva: "', v_titulo, '".'),
                'SALA_SOLICITUD',
                p_solicitud_id,
                CONCAT('/pizarra-interactiva/solicitud/', p_solicitud_id),
                NOW(),
                DATE_ADD(NOW(), INTERVAL v_dias_vigencia DAY),
                'ACTIVA'
            FROM pizarra_solicitudes_proveedores_match m
            WHERE m.solicitud_id = p_solicitud_id
              AND m.notificacion_activacion_id IS NULL;

            UPDATE pizarra_solicitudes_proveedores_match m
            INNER JOIN notificaciones_bandeja nb
                ON nb.actor_receptor_id = m.actor_proveedor_id
               AND nb.entidad_origen_tipo = 'SALA_SOLICITUD'
               AND nb.entidad_origen_id = p_solicitud_id
               AND nb.tipo_evento_id = v_tipo_evento_id
               SET m.notificacion_activacion_id = nb.notificacion_id
             WHERE m.solicitud_id = p_solicitud_id
               AND m.notificacion_activacion_id IS NULL;
        END IF;

        UPDATE pizarra_solicitudes
           SET total_proveedores_notificados = (
               SELECT COUNT(*) FROM pizarra_solicitudes_proveedores_match WHERE solicitud_id = p_solicitud_id
           )
         WHERE solicitud_id = p_solicitud_id;

    -- CASO B: SOLICITUD PASA A 'INACTIVA' (Notifica a los proveedores previamente seleccionados)
    ELSEIF v_estatus = 'INACTIVA' THEN
        SELECT tipo_evento_id, dias_vigencia_default
          INTO v_tipo_evento_id, v_dias_vigencia
          FROM notificaciones_tipos_evento
         WHERE codigo_evento = 'SALA_SOLICITUD_INACTIVA'
           AND estatus = 'ACTIVO'
         LIMIT 1;

        IF v_tipo_evento_id IS NOT NULL THEN
            INSERT INTO notificaciones_bandeja (
                codigo_notificacion, tipo_evento_id, actor_receptor_id, actor_emisor_id,
                titulo, mensaje, entidad_origen_tipo, entidad_origen_id,
                url_accion_interna, fecha_inicio_vigencia, fecha_expiracion, estatus_bandeja
            )
            SELECT 
                UUID(),
                v_tipo_evento_id,
                m.actor_proveedor_id,
                v_solicitante_id,
                'Solicitud pausada en Pizarra Interactiva',
                CONCAT('El solicitante colocó en estado INACTIVA la solicitud "', v_titulo, '".'),
                'SALA_SOLICITUD',
                p_solicitud_id,
                CONCAT('/pizarra-interactiva/solicitud/', p_solicitud_id),
                NOW(),
                DATE_ADD(NOW(), INTERVAL v_dias_vigencia DAY),
                'ACTIVA'
            FROM pizarra_solicitudes_proveedores_match m
            WHERE m.solicitud_id = p_solicitud_id;
        END IF;

    -- CASO C: SOLICITUD PASA A 'CERRADA' (Notifica cierre definitivo a proveedores seleccionados)
    ELSEIF v_estatus = 'CERRADA' THEN
        SELECT tipo_evento_id, dias_vigencia_default
          INTO v_tipo_evento_id, v_dias_vigencia
          FROM notificaciones_tipos_evento
         WHERE codigo_evento = 'SALA_SOLICITUD_CERRADA'
           AND estatus = 'ACTIVO'
         LIMIT 1;

        IF v_tipo_evento_id IS NOT NULL THEN
            INSERT INTO notificaciones_bandeja (
                codigo_notificacion, tipo_evento_id, actor_receptor_id, actor_emisor_id,
                titulo, mensaje, entidad_origen_tipo, entidad_origen_id,
                url_accion_interna, fecha_inicio_vigencia, fecha_expiracion, estatus_bandeja
            )
            SELECT 
                UUID(),
                v_tipo_evento_id,
                m.actor_proveedor_id,
                v_solicitante_id,
                'Solicitud cerrada en Pizarra Interactiva',
                CONCAT('La solicitud "', v_titulo, '" quedó CERRADA definitivamente por el solicitante.'),
                'SALA_SOLICITUD',
                p_solicitud_id,
                CONCAT('/pizarra-interactiva/solicitud/', p_solicitud_id),
                NOW(),
                DATE_ADD(NOW(), INTERVAL v_dias_vigencia DAY),
                'ACTIVA'
            FROM pizarra_solicitudes_proveedores_match m
            WHERE m.solicitud_id = p_solicitud_id;
        END IF;
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 7. VISTA DE RENDERIZADO DE LA PIZARRA INTERACTIVA (CON DATOS DEL SOLICITANTE)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_pizarra_stickers_tablero AS
SELECT 
    ps.solicitud_id,
    ps.codigo_sticker,
    ps.tipo_requerimiento,
    ps.titulo_sticker,
    ps.descripcion_solicitud,
    ps.cantidad_condiciones,
    ps.color_sticker_ui,
    ps.estatus,
    ps.total_proveedores_notificados,
    ps.total_respuestas_recibidas,
    ps.fecha_ultima_activacion,
    ps.creado_en,
    
    -- Clasificación y Producto
    ps.categoria_id,
    c.descripcion AS categoria_nombre,
    ps.subespecialidad_id,
    s.descripcion AS subespecialidad_nombre,
    ps.producto_id,
    pi.nombre_producto AS producto_referencia_nombre,
    
    -- Ubicación Geográfica
    ps.pais_id,
    p.descripcion AS pais_nombre,
    ps.estado_id,
    e.descripcion AS estado_nombre,
    ps.municipio_id,
    m.descripcion AS municipio_nombre,
    
    -- Identidad Pública del Solicitante
    ps.actor_solicitante_id,
    ac.tipo_actor AS solicitante_tipo,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial
    ) AS solicitante_nombre
FROM pizarra_solicitudes ps
INNER JOIN actores_comerciales ac ON ps.actor_solicitante_id = ac.actor_id
INNER JOIN categoria c ON ps.categoria_id = c.categoria_id
INNER JOIN subespecialidad s ON ps.subespecialidad_id = s.subespecialidad_id
INNER JOIN pais p ON ps.pais_id = p.pais_id
INNER JOIN estado e ON ps.estado_id = e.estado_id
INNER JOIN municipio m ON ps.municipio_id = m.municipio_id
LEFT JOIN productos_inventario pi ON ps.producto_id = pi.producto_id
LEFT JOIN clientes_naturales cn ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO';

-- ----------------------------------------------------------------------------
-- 8. REGISTRO DE EVENTOS EN CATÁLOGO DE NOTIFICACIONES (ÉPICA 3)
-- ----------------------------------------------------------------------------
INSERT IGNORE INTO notificaciones_tipos_evento 
(codigo_evento, categoria_evento, nombre_evento, titulo_template, cuerpo_template, icono_ui, nivel_prioridad, dias_vigencia_default, permite_respuesta_directa, es_obligatoria)
VALUES
('SALA_SOLICITUD_INACTIVA', 'SALA_INTERACTIVA', 'Solicitud Pausada en Pizarra', 'Solicitud pausada en Pizarra Interactiva', 'El solicitante colocó en estado INACTIVA la solicitud "{titulo_solicitud}".', 'pause-circle', 'NORMAL', 7, FALSE, FALSE),
('SALA_SOLICITUD_CERRADA', 'SALA_INTERACTIVA', 'Solicitud Cerrada Definitivamente', 'Solicitud cerrada en Pizarra Interactiva', 'La solicitud "{titulo_solicitud}" quedó CERRADA definitivamente.', 'lock', 'NORMAL', 7, FALSE, FALSE);

SET FOREIGN_KEY_CHECKS = 1;