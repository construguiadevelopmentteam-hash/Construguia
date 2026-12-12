-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE PUBLICIDAD EN BANNER PRINCIPAL (LANDING)
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, planes_afiliacion,
--              suscripciones_clientes, clientes_naturales, clientes_juridicos,
--              usuarios y notificaciones_bandeja
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 0. EXTENSIÓN DE CAPACIDADES EN PLANES_AFILIACION (CONTROL DE CUOTA DE BANNER)
-- ----------------------------------------------------------------------------
-- Nota: planes_afiliacion ya posee `opcion_banner BOOLEAN NOT NULL DEFAULT TRUE`.
-- Se agregan límites operativos por plan para controlar campañas simultáneas y duración.
ALTER TABLE planes_afiliacion
    ADD COLUMN max_campanas_banner_activas TINYINT UNSIGNED NOT NULL DEFAULT 0
        COMMENT '0 = Plan sin acceso a publicidad en banner; >=1 = Máximo de campañas activas simultáneas' AFTER opcion_banner,
    ADD COLUMN max_dias_duracion_banner SMALLINT UNSIGNED NOT NULL DEFAULT 30
        COMMENT 'Duración máxima permitida por campaña publicitaria en días' AFTER max_campanas_banner_activas,
    ADD COLUMN prioridad_rotacion_banner TINYINT UNSIGNED NOT NULL DEFAULT 10
        COMMENT 'Peso/prioridad en el carrusel (1 = Máxima prioridad VIP, 10 = Estándar)' AFTER max_dias_duracion_banner;

-- ----------------------------------------------------------------------------
-- 1. TABLA MAESTRA: PUBLICIDAD_BANNER_CAMPANAS
-- ----------------------------------------------------------------------------
CREATE TABLE publicidad_banner_campanas (
    campana_id                  BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_campana              VARCHAR(25) NOT NULL UNIQUE COMMENT 'Código público ej: PUB-2026-000089',
    
    -- Sujeto Anunciante y Respaldo de Suscripción Vigente
    actor_id                    BIGINT UNSIGNED NOT NULL COMMENT 'Solo actores NATURAL o JURIDICO (Nunca USUARIO_APP)',
    suscripcion_id              BIGINT UNSIGNED NOT NULL COMMENT 'Suscripción activa que respalda el derecho a pautar',
    
    -- Identificación Comercial de la Campaña
    nombre_campana              VARCHAR(140) NOT NULL COMMENT 'Nombre interno/comercial de la campaña',
    titulo_overlay_ui           VARCHAR(120) NULL COMMENT 'Titular opcional superpuesto en el carrusel del Landing',
    subtitulo_overlay_ui        VARCHAR(220) NULL COMMENT 'Texto secundario o llamada a la acción',
    texto_boton_cta             VARCHAR(40) NULL DEFAULT 'Ver más' COMMENT 'Ej: Cotizar ahora, Visitar tienda',
    url_destino_clic            VARCHAR(500) NOT NULL COMMENT 'URL interna (/tienda/slug) o externa al hacer clic',
    abrir_en_nueva_pestana      BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Archivo Multimedia del Carrusel (Imagen o Video) y Tiempo de Exposición
    tipo_archivo                ENUM('IMAGEN', 'VIDEO') NOT NULL DEFAULT 'IMAGEN',
    url_archivo_desktop         VARCHAR(500) NOT NULL COMMENT 'Recurso multimedia principal (1920x600px o MP4/WebM)',
    url_archivo_mobile          VARCHAR(500) NULL COMMENT 'Versión adaptada móvil opcional (800x600px)',
    mime_type_archivo           VARCHAR(60) NOT NULL COMMENT 'Ej: image/webp, image/jpeg, video/mp4',
    peso_archivo_bytes          BIGINT UNSIGNED NULL,
    tiempo_exposicion_seg       TINYINT UNSIGNED NOT NULL DEFAULT 6 COMMENT 'Segundos de exposición del slide en el carrusel (3 a 30 seg)',
    
    -- Vigencia Global de la Campaña (Fecha Desde y Fecha Hasta)
    fecha_desde                 DATETIME NOT NULL COMMENT 'Fecha y hora de inicio de pauta en el banner',
    fecha_hasta                 DATETIME NOT NULL COMMENT 'Fecha y hora de finalización de pauta en el banner',
    
    -- Control de Flujo de Aprobación / Moderación y Estatus (ISO 27000)
    estatus                     ENUM(
                                    'BORRADOR',
                                    'PENDIENTE_APROBACION',
                                    'PROGRAMADA',
                                    'ACTIVA',
                                    'PAUSADA_ACTOR',
                                    'RECHAZADA',
                                    'FINALIZADA',
                                    'SUSPENDIDA_MODERACION'
                                ) NOT NULL DEFAULT 'PENDIENTE_APROBACION',
    usuario_moderador_id        BIGINT UNSIGNED NULL COMMENT 'Administrador interno (usuarios) que aprobó/rechazó la pieza',
    fecha_moderacion            DATETIME NULL,
    motivo_rechazo_suspension   VARCHAR(255) NULL,
    
    -- Métricas de Rendimiento del Ad-Server (Impresiones y Clics)
    total_impresiones           BIGINT UNSIGNED NOT NULL DEFAULT 0,
    total_clics                 BIGINT UNSIGNED NOT NULL DEFAULT 0,
    
    -- Auditoría ISO 27000 (Sin borrado físico)
    fecha_creacion              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de creación de la campaña',
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Restricciones de Integridad de Negocio
    CONSTRAINT chk_pbc_rango_fechas CHECK (fecha_hasta > fecha_desde),
    CONSTRAINT chk_pbc_tiempo_exposicion CHECK (tiempo_exposicion_seg BETWEEN 3 AND 30),
    CONSTRAINT chk_pbc_mime_valido CHECK (
        (tipo_archivo = 'IMAGEN' AND mime_type_archivo LIKE 'image/%')
        OR
        (tipo_archivo = 'VIDEO' AND mime_type_archivo LIKE 'video/%')
    ),

    -- Claves Foráneas (Integridad Referencial Estricta con el resto de ConstruGuía)
    CONSTRAINT fk_pbc_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pbc_suscripcion FOREIGN KEY (suscripcion_id)
        REFERENCES suscripciones_clientes (suscripcion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pbc_usuario_moderador FOREIGN KEY (usuario_moderador_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices para Consulta de Carrusel en Vivo y Gestión del Anunciante
    INDEX idx_pbc_carrusel_vivo (estatus, fecha_desde, fecha_hasta),
    INDEX idx_pbc_actor_estatus (actor_id, estatus, fecha_creacion DESC),
    INDEX idx_pbc_suscripcion (suscripcion_id, estatus),
    INDEX idx_pbc_moderacion (estatus, fecha_creacion ASC)
) ENGINE=InnoDB COMMENT='Campañas publicitarias del banner principal del Landing Page';

-- ----------------------------------------------------------------------------
-- 2. PROGRAMACIÓN DE DÍAS DE LA SEMANA Y FRANJAS HORARIAS (DAYPARTING 3FN)
-- ----------------------------------------------------------------------------
CREATE TABLE publicidad_banner_programacion (
    programacion_id         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campana_id              BIGINT UNSIGNED NOT NULL,
    
    -- Estándar ISO-8601: 1=Lunes, 2=Martes, 3=Miércoles, 4=Jueves, 5=Viernes, 6=Sábado, 7=Domingo
    dia_semana              TINYINT UNSIGNED NOT NULL COMMENT '1=Lunes, 2=Martes, 3=Miércoles, 4=Jueves, 5=Viernes, 6=Sábado, 7=Domingo',
    hora_inicio             TIME NOT NULL COMMENT 'Hora de inicio de exposición ej: 08:00:00',
    hora_fin                TIME NOT NULL COMMENT 'Hora de fin de exposición ej: 18:00:00',
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Evitar franjas idénticas duplicadas en el mismo día
    UNIQUE KEY uk_pbp_campana_dia_horario (campana_id, dia_semana, hora_inicio, hora_fin),

    CONSTRAINT chk_pbp_dia_valido CHECK (dia_semana BETWEEN 1 AND 7),
    CONSTRAINT chk_pbp_horario_valido CHECK (hora_fin > hora_inicio),

    CONSTRAINT fk_pbp_campana FOREIGN KEY (campana_id)
        REFERENCES publicidad_banner_campanas (campana_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índice crítico para filtrar qué anuncios salen al aire en el día y hora actual
    INDEX idx_pbp_dia_hora_activo (estatus, dia_semana, hora_inicio, hora_fin, campana_id)
) ENGINE=InnoDB COMMENT='Días de la semana y franjas horarias en que se exhibe cada campaña publicitaria';

-- ----------------------------------------------------------------------------
-- 3. TELEMETRÍA AGREGADA DIARIA DE RENDIMIENTO (IMPRESIONES Y CLICS)
-- ----------------------------------------------------------------------------
CREATE TABLE publicidad_banner_metricas_diarias (
    campana_id              BIGINT UNSIGNED NOT NULL,
    fecha_metrica           DATE NOT NULL,
    impresiones_dia         INT UNSIGNED NOT NULL DEFAULT 0,
    clics_dia               INT UNSIGNED NOT NULL DEFAULT 0,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (campana_id, fecha_metrica),

    CONSTRAINT fk_pbmd_campana FOREIGN KEY (campana_id)
        REFERENCES publicidad_banner_campanas (campana_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Estadísticas diarias de impresiones y clics por campaña para panel del anunciante';

-- ----------------------------------------------------------------------------
-- 4. BITÁCORA INMUTABLE DE AUDITORÍA DE CAMPAÑAS (ISO 27000)
-- ----------------------------------------------------------------------------
CREATE TABLE publicidad_banner_historial (
    historial_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campana_id              BIGINT UNSIGNED NOT NULL,
    estatus_anterior        VARCHAR(30) NULL,
    estatus_nuevo           VARCHAR(30) NOT NULL,
    actor_accion_id         BIGINT UNSIGNED NULL COMMENT 'Actor anunciante si pausó/reactivó',
    usuario_admin_id        BIGINT UNSIGNED NULL COMMENT 'Usuario interno si aprobó/rechazó/suspendió',
    observacion             VARCHAR(255) NULL,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_pbh_campana FOREIGN KEY (campana_id)
        REFERENCES publicidad_banner_campanas (campana_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pbh_actor FOREIGN KEY (actor_accion_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pbh_usuario FOREIGN KEY (usuario_admin_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_pbh_campana_fecha (campana_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Auditoría ISO 27000 de cambios de estado de las campañas del banner principal';

-- ----------------------------------------------------------------------------
-- 5. TRIGGERS DE REGLAS DE NEGOCIO ESTRICTAS (VALIDACIÓN DE PLAN Y ACTOR)
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Validar Actor (NATURAL/JURIDICO), Suscripción Activa y Plan con Banner
CREATE TRIGGER trg_pbc_before_insert
BEFORE INSERT ON publicidad_banner_campanas
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_estado_actor VARCHAR(20);
    DECLARE v_sub_actor_id BIGINT UNSIGNED;
    DECLARE v_sub_estado VARCHAR(20);
    DECLARE v_sub_fecha_fin DATETIME;
    DECLARE v_plan_id SMALLINT UNSIGNED;
    DECLARE v_opcion_banner BOOLEAN;
    DECLARE v_max_campanas TINYINT UNSIGNED;
    DECLARE v_max_dias SMALLINT UNSIGNED;
    DECLARE v_campanas_vigentes INT UNSIGNED;

    -- 1. Validar que el actor exista, esté ACTIVO y sea NATURAL o JURIDICO (NUNCA USUARIO_APP)
    SELECT tipo_actor, estado_comercial
      INTO v_tipo_actor, v_estado_actor
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_id;

    IF v_tipo_actor IS NULL OR v_tipo_actor NOT IN ('NATURAL', 'JURIDICO') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Solo clientes NATURALES o JURÍDICOS pueden pautar publicidad. Usuarios de aplicación no permitidos.';
    END IF;

    IF v_estado_actor <> 'ACTIVO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: La cuenta del cliente debe estar ACTIVA para registrar campañas publicitarias.';
    END IF;

    -- 2. Validar que la suscripción pertenezca al actor, esté ACTIVA y vigente
    SELECT actor_id, estado_suscripcion, fecha_fin, plan_id
      INTO v_sub_actor_id, v_sub_estado, v_sub_fecha_fin, v_plan_id
      FROM suscripciones_clientes
     WHERE suscripcion_id = NEW.suscripcion_id;

    IF v_sub_actor_id IS NULL OR v_sub_actor_id <> NEW.actor_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: La suscripción indicada no pertenece al actor anunciante.';
    END IF;

    IF v_sub_estado <> 'ACTIVA' OR (v_sub_fecha_fin IS NOT NULL AND v_sub_fecha_fin < NOW()) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SUSCRIPCIÓN: El cliente no posee una suscripción ACTIVA vigente para publicar anuncios.';
    END IF;

    -- 3. Validar que el plan asociado incluya publicidad en el banner principal
    SELECT opcion_banner, max_campanas_banner_activas, max_dias_duracion_banner
      INTO v_opcion_banner, v_max_campanas, v_max_dias
      FROM planes_afiliacion
     WHERE plan_id = v_plan_id
       AND activo = 'ACTIVO';

    IF COALESCE(v_opcion_banner, FALSE) = FALSE OR COALESCE(v_max_campanas, 0) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE PLAN: El plan suscrito actualmente no incluye pauta publicitaria en el banner principal.';
    END IF;

    -- 4. Validar que la duración de la campaña no exceda el máximo permitido por el plan
    IF TIMESTAMPDIFF(DAY, NEW.fecha_desde, NEW.fecha_hasta) > v_max_dias THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE PLAN: La duración de la campaña excede los días permitidos por su plan de afiliación.';
    END IF;

    -- 5. Validar cuota de campañas simultáneas permitidas por el plan
    SELECT COUNT(*)
      INTO v_campanas_vigentes
      FROM publicidad_banner_campanas
     WHERE actor_id = NEW.actor_id
       AND estatus IN ('PENDIENTE_APROBACION', 'PROGRAMADA', 'ACTIVA', 'PAUSADA_ACTOR');

    IF v_campanas_vigentes >= v_max_campanas THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE CUOTA: Ha alcanzado el límite máximo de campañas publicitarias permitidas por su plan.';
    END IF;

    -- Generar código único de campaña si no fue suministrado
    IF NEW.codigo_campana IS NULL OR NEW.codigo_campana = '' THEN
        SET NEW.codigo_campana = CONCAT('PUB-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;
END$$

-- Trigger 2: Registrar creación en bitácora ISO 27000
CREATE TRIGGER trg_pbc_after_insert
AFTER INSERT ON publicidad_banner_campanas
FOR EACH ROW
BEGIN
    INSERT INTO publicidad_banner_historial (
        campana_id, estatus_anterior, estatus_nuevo, actor_accion_id, observacion
    ) VALUES (
        NEW.campana_id, NULL, NEW.estatus, NEW.actor_id, 'Campaña publicitaria registrada por el suscriptor'
    );
END$$

-- Trigger 3: Auditar cambios de estatus y notificar al anunciante (Épica 3)
CREATE TRIGGER trg_pbc_after_update
AFTER UPDATE ON publicidad_banner_campanas
FOR EACH ROW
BEGIN
    DECLARE v_tipo_evento_id SMALLINT UNSIGNED;
    DECLARE v_dias_vigencia SMALLINT UNSIGNED DEFAULT 15;
    DECLARE v_titulo_notif VARCHAR(160);
    DECLARE v_mensaje_notif TEXT;

    IF OLD.estatus <> NEW.estatus THEN
        INSERT INTO publicidad_banner_historial (
            campana_id, estatus_anterior, estatus_nuevo, actor_accion_id, usuario_admin_id, observacion
        ) VALUES (
            NEW.campana_id,
            OLD.estatus,
            NEW.estatus,
            IF(NEW.estatus IN ('PAUSADA_ACTOR', 'ACTIVA'), NEW.actor_id, NULL),
            NEW.usuario_moderador_id,
            COALESCE(NEW.motivo_rechazo_suspension, CONCAT('Cambio de estatus: ', OLD.estatus, ' -> ', NEW.estatus))
        );

        -- Notificar al anunciante cuando el administrador aprueba o rechaza su campaña
        IF NEW.estatus IN ('ACTIVA', 'PROGRAMADA', 'RECHAZADA') THEN
            SELECT tipo_evento_id, dias_vigencia_default
              INTO v_tipo_evento_id, v_dias_vigencia
              FROM notificaciones_tipos_evento
             WHERE codigo_evento = 'PUB_ESTADO_CAMPANA'
               AND estatus = 'ACTIVO'
             LIMIT 1;

            IF v_tipo_evento_id IS NOT NULL THEN
                IF NEW.estatus = 'RECHAZADA' THEN
                    SET v_titulo_notif = 'Tu campaña publicitaria requiere ajustes';
                    SET v_mensaje_notif = CONCAT('La campaña "', NEW.nombre_campana, '" fue rechazada. Motivo: ', COALESCE(NEW.motivo_rechazo_suspension, 'Revisar políticas de diseño.'));
                ELSE
                    SET v_titulo_notif = '¡Tu campaña publicitaria ha sido aprobada!';
                    SET v_mensaje_notif = CONCAT('Tu anuncio "', NEW.nombre_campana, '" ya está autorizado para exhibirse en el banner principal.');
                END IF;

                INSERT INTO notificaciones_bandeja (
                    codigo_notificacion, tipo_evento_id, actor_receptor_id, actor_emisor_id,
                    titulo, mensaje, entidad_origen_tipo, entidad_origen_id,
                    url_accion_interna, fecha_inicio_vigencia, fecha_expiracion, estatus_bandeja
                ) VALUES (
                    UUID(),
                    v_tipo_evento_id,
                    NEW.actor_id,
                    NULL,
                    v_titulo_notif,
                    v_mensaje_notif,
                    'SUSCRIPCION',
                    NEW.campana_id,
                    CONCAT('/mi-cuenta/publicidad/campana/', NEW.campana_id),
                    NOW(),
                    DATE_ADD(NOW(), INTERVAL v_dias_vigencia DAY),
                    'ACTIVA'
                );
            END IF;
        END IF;
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 6. VISTA EN TIEMPO REAL PARA EL CARRUSEL DEL BANNER PRINCIPAL (LANDING PAGE)
-- ----------------------------------------------------------------------------
-- Evalúa automáticamente:
--   1. Estatus de campaña = 'ACTIVA' y suscripción vigente
--   2. Fecha actual dentro del rango [fecha_desde, fecha_hasta]
--   3. Día de la semana actual (WEEKDAY(NOW()) + 1 => 1=Lunes ... 7=Domingo)
--   4. Hora actual dentro de [hora_inicio, hora_fin]
CREATE OR REPLACE VIEW vw_banner_principal_landing_activo AS
SELECT DISTINCT
    c.campana_id,
    c.codigo_campana,
    c.nombre_campana,
    c.titulo_overlay_ui,
    c.subtitulo_overlay_ui,
    c.texto_boton_cta,
    c.url_destino_clic,
    c.abrir_en_nueva_pestana,
    c.tipo_archivo,
    c.url_archivo_desktop,
    c.url_archivo_mobile,
    c.mime_type_archivo,
    c.tiempo_exposicion_seg,
    pa.prioridad_rotacion_banner,
    
    -- Identidad del Anunciante (Natural o Jurídico)
    c.actor_id,
    ac.tipo_actor AS anunciante_tipo,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial
    ) AS anunciante_nombre,
    COALESCE(cj.verificado_kyb, 0) AS anunciante_verificado
FROM publicidad_banner_campanas c
INNER JOIN publicidad_banner_programacion prog
    ON c.campana_id = prog.campana_id
   AND prog.estatus = 'ACTIVO'
INNER JOIN actores_comerciales ac
    ON c.actor_id = ac.actor_id
   AND ac.estado_comercial = 'ACTIVO'
   AND ac.tipo_actor IN ('NATURAL', 'JURIDICO')
INNER JOIN suscripciones_clientes sc
    ON c.suscripcion_id = sc.suscripcion_id
   AND sc.estado_suscripcion = 'ACTIVA'
   AND (sc.fecha_fin IS NULL OR sc.fecha_fin >= NOW())
INNER JOIN planes_afiliacion pa
    ON sc.plan_id = pa.plan_id
   AND pa.activo = 'ACTIVO'
   AND pa.opcion_banner = TRUE
LEFT JOIN clientes_naturales cn
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
WHERE c.estatus = 'ACTIVA'
  AND NOW() BETWEEN c.fecha_desde AND c.fecha_hasta
  AND prog.dia_semana = (WEEKDAY(NOW()) + 1)
  AND CURTIME() BETWEEN prog.hora_inicio AND prog.hora_fin
ORDER BY pa.prioridad_rotacion_banner ASC, c.fecha_creacion ASC;

-- ----------------------------------------------------------------------------
-- 7. EVENTO PROGRAMADO: TRANSICIÓN AUTOMÁTICA DE CAMPAÑAS PROGRAMADAS/VENCIDAS
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE EVENT IF NOT EXISTS evt_gestionar_ciclo_campanas_banner
ON SCHEDULE EVERY 5 MINUTE
STARTS CURRENT_TIMESTAMP
DO
BEGIN
    -- Activar campañas aprobadas (PROGRAMADA) cuya fecha_desde ya inició
    UPDATE publicidad_banner_campanas
       SET estatus = 'ACTIVA'
     WHERE estatus = 'PROGRAMADA'
       AND fecha_desde <= NOW()
       AND fecha_hasta > NOW();

    -- Finalizar campañas cuya fecha_hasta ya expiró
    UPDATE publicidad_banner_campanas
       SET estatus = 'FINALIZADA'
     WHERE estatus IN ('ACTIVA', 'PROGRAMADA', 'PAUSADA_ACTOR')
       AND fecha_hasta <= NOW();
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 8. REGISTRO DE EVENTO EN CATÁLOGO DE NOTIFICACIONES (ÉPICA 3)
-- ----------------------------------------------------------------------------
INSERT IGNORE INTO notificaciones_tipos_evento 
(codigo_evento, categoria_evento, nombre_evento, titulo_template, cuerpo_template, icono_ui, nivel_prioridad, dias_vigencia_default, permite_respuesta_directa, es_obligatoria)
VALUES
('PUB_ESTADO_CAMPANA', 'SUSCRIPCION_PLANES', 'Actualización de Campaña Publicitaria', 'Actualización en tu campaña "{nombre_campana}"', 'El estado de tu campaña en el banner principal ha cambiado a {estatus}.', 'megaphone', 'ALTA', 15, FALSE, TRUE);

SET FOREIGN_KEY_CHECKS = 1;