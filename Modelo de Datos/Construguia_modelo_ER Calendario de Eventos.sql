-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE CALENDARIO DE EVENTOS DEL SECTOR
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con usuarios, actores_comerciales, clientes_naturales,
--              clientes_juridicos, categoria, subespecialidad, pais, estado,
--              municipio y notificaciones_bandeja
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 0. EXTENSIÓN DE ENLACE POLIMÓRFICO EN NOTIFICACIONES_BANDEJA (ÉPICA 3)
-- ----------------------------------------------------------------------------
ALTER TABLE notificaciones_bandeja
    MODIFY COLUMN entidad_origen_tipo ENUM(
        'SISTEMA',
        'SUSCRIPCION',
        'SALA_SOLICITUD',
        'SALA_OFERTA',
        'PRODUCTO',
        'PREGUNTA_PRODUCTO',
        'COMENTARIO_PRODUCTO',
        'ORDEN_COMPRA',
        'BLOG_NOTICIA',
        'CALENDARIO_EVENTO'
    ) NOT NULL DEFAULT 'SISTEMA';

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO NORMALIZADO: TIPOS DE EVENTO DEL SECTOR CONSTRUCCIÓN
-- ----------------------------------------------------------------------------
CREATE TABLE calendario_tipos_evento (
    tipo_evento_cal_id      INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_tipo             VARCHAR(40) NOT NULL UNIQUE COMMENT 'Ej: FERIA_EXPO, CONGRESO, WEBINAR_TECNICO, LANZAMIENTO, TALLER_OBRA',
    nombre_tipo             VARCHAR(80) NOT NULL COMMENT 'Nombre visible en filtros y badges del calendario',
    descripcion             VARCHAR(255) NULL,
    color_calendario_hex    VARCHAR(7) NOT NULL DEFAULT '#0F766E' COMMENT 'Color identificativo en grilla mensual/semanal UI',
    icono_ui                VARCHAR(40) NOT NULL DEFAULT 'calendar',
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY uk_cte_nombre (nombre_tipo),
    INDEX idx_cte_estatus_orden (estatus, orden_visualizacion ASC)
) ENGINE=InnoDB COMMENT='Catálogo de tipos de eventos del calendario (Ferias, Congresos, Webinars, Talleres)';

-- ----------------------------------------------------------------------------
-- 2. TABLA MAESTRA: CALENDARIO_EVENTOS
-- ----------------------------------------------------------------------------
CREATE TABLE calendario_eventos (
    evento_id                   BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_evento               VARCHAR(25) NOT NULL UNIQUE COMMENT 'Código público ej: EVT-2026-000120',
    tipo_evento_cal_id          INT(10) UNSIGNED NOT NULL,
    
    -- Origen de la Publicación y Suscriptor Anunciante
    origen_publicacion          ENUM('PETICION_SUSCRIPTOR', 'DETERMINACION_PORTAL') NOT NULL DEFAULT 'PETICION_SUSCRIPTOR',
    actor_anunciante_id         BIGINT UNSIGNED NULL COMMENT 'Actor NATURAL o JURIDICO que anuncia el evento (NULL si es iniciativa propia del portal)',
    
    -- Clasificación Sectorial (Integrada con Catálogos Maestros de ConstruGuía)
    categoria_id                INT(10) UNSIGNED NOT NULL,
    subespecialidad_id          INT(10) UNSIGNED NULL,
    
    -- Información Descriptiva del Evento
    titulo_evento               VARCHAR(200) NOT NULL,
    slug_url                    VARCHAR(220) NOT NULL UNIQUE COMMENT 'URL SEO ej: /eventos/expo-construccion-caracas-2026',
    resumen_corto               VARCHAR(350) NOT NULL COMMENT 'Texto breve mostrado en la tarjeta del calendario',
    descripcion_detallada       LONGTEXT NOT NULL COMMENT 'Agenda, ponentes, requisitos y detalles completos',
    imagen_afiche_url           VARCHAR(500) NOT NULL COMMENT 'Banner o flyer promocional del evento',
    
    -- Fecha, Hora y Zona Horaria (Estándar Portales de Eventos)
    fecha_inicio                DATE NOT NULL,
    hora_inicio                 TIME NOT NULL,
    fecha_fin                   DATE NOT NULL,
    hora_fin                    TIME NOT NULL,
    zona_horaria                VARCHAR(50) NOT NULL DEFAULT 'America/Caracas',
    es_todo_el_dia              BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Modalidad y Lugar de Realización (Presencial, Virtual o Híbrido)
    modalidad_evento            ENUM('PRESENCIAL', 'VIRTUAL', 'HIBRIDO') NOT NULL DEFAULT 'PRESENCIAL',
    pais_id                     INT(10) UNSIGNED NULL COMMENT 'Obligatorio si es PRESENCIAL o HIBRIDO',
    estado_id                   INT(10) UNSIGNED NULL COMMENT 'Obligatorio si es PRESENCIAL o HIBRIDO',
    municipio_id                INT(10) UNSIGNED NULL COMMENT 'Obligatorio si es PRESENCIAL o HIBRIDO',
    nombre_recinto_lugar        VARCHAR(160) NULL COMMENT 'Ej: Centro de Convenciones CCCT, Hotel Eurobuilding, Sede Ferretería',
    direccion_exacta            VARCHAR(250) NULL,
    latitud_gps                 DECIMAL(10, 8) NULL,
    longitud_gps                DECIMAL(11, 8) NULL,
    url_transmision_virtual     VARCHAR(500) NULL COMMENT 'Enlace Zoom/Teams/YouTube si es VIRTUAL o HIBRIDO',
    
    -- Acceso, Aforo e Inscripción Externa
    tipo_acceso                 ENUM('GRATUITO', 'PAGO', 'SOLO_INVITACION', 'SUSCRIPTORES_PORTAL') NOT NULL DEFAULT 'GRATUITO',
    costo_referencial_dolar     DECIMAL(10, 2) NULL DEFAULT 0.00,
    cupo_maximo_estimado        INT UNSIGNED NULL,
    url_registro_externo        VARCHAR(500) NULL COMMENT 'Landing de inscripción o contacto del organizador',
    telefono_contacto_evento    VARCHAR(30) NULL,
    email_contacto_evento       VARCHAR(180) NULL,
    
    -- Curaduría y Métricas de Interés
    es_evento_destacado         BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Fija el evento en el bloque superior del calendario',
    total_vistas                BIGINT UNSIGNED NOT NULL DEFAULT 0,
    total_interesados           INT UNSIGNED NOT NULL DEFAULT 0,
    
    -- Gobernanza Exclusiva de Usuarios de App (Administradores) + Auditoría ISO 27000
    usuario_creador_id          BIGINT UNSIGNED NOT NULL COMMENT 'Usuario de App (Admin) que registra el evento',
    usuario_editor_id           BIGINT UNSIGNED NULL COMMENT 'Último Usuario de App (Admin) que editó o eliminó lógicamente',
    estatus                     ENUM(
                                    'BORRADOR',
                                    'PROGRAMADO',
                                    'PUBLICADO',
                                    'EN_CURSO',
                                    'FINALIZADO',
                                    'CANCELADO',
                                    'ELIMINADO'
                                ) NOT NULL DEFAULT 'PUBLICADO',
    motivo_cancelacion_elim     VARCHAR(255) NULL,
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Restricciones de Integridad de Negocio
    CONSTRAINT chk_ce_origen_anunciante CHECK (
        (origen_publicacion = 'PETICION_SUSCRIPTOR' AND actor_anunciante_id IS NOT NULL)
        OR
        (origen_publicacion = 'DETERMINACION_PORTAL' AND actor_anunciante_id IS NULL)
    ),
    CONSTRAINT chk_ce_fechas_validas CHECK (
        fecha_fin > fecha_inicio
        OR (fecha_fin = fecha_inicio AND hora_fin > hora_inicio)
    ),
    CONSTRAINT chk_ce_lugar_modalidad CHECK (
        (modalidad_evento = 'VIRTUAL' AND url_transmision_virtual IS NOT NULL)
        OR
        (modalidad_evento IN ('PRESENCIAL', 'HIBRIDO') AND pais_id IS NOT NULL AND estado_id IS NOT NULL AND municipio_id IS NOT NULL AND nombre_recinto_lugar IS NOT NULL)
    ),

    -- Claves Foráneas (Integridad Referencial Estricta con ConstruGuía)
    CONSTRAINT fk_ce_tipo_evento FOREIGN KEY (tipo_evento_cal_id)
        REFERENCES calendario_tipos_evento (tipo_evento_cal_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_actor_anunciante FOREIGN KEY (actor_anunciante_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_subespecialidad FOREIGN KEY (subespecialidad_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_usuario_creador FOREIGN KEY (usuario_creador_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ce_usuario_editor FOREIGN KEY (usuario_editor_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices optimizados para navegación mensual/semanal, filtros geográficos y búsqueda
    INDEX idx_ce_agenda_publica (estatus, fecha_inicio ASC, hora_inicio ASC, es_evento_destacado DESC),
    INDEX idx_ce_ubicacion_fecha (estatus, pais_id, estado_id, municipio_id, fecha_inicio ASC),
    INDEX idx_ce_categoria_fecha (categoria_id, subespecialidad_id, estatus, fecha_inicio ASC),
    INDEX idx_ce_anunciante (actor_anunciante_id, estatus, fecha_inicio DESC),
    FULLTEXT INDEX ft_ce_busqueda_eventos (titulo_evento, resumen_corto, descripcion_detallada, nombre_recinto_lugar)
) ENGINE=InnoDB COMMENT='Calendario maestro de eventos del sector construcción gestionado por Usuarios de App';

-- ----------------------------------------------------------------------------
-- 3. INTERÉS / RECORDATORIOS DE SUSCRIPTORES EN EVENTOS ("ASISTIRÉ / GUARDAR")
-- ----------------------------------------------------------------------------
-- Permite a los suscriptores (Naturales o Jurídicos) agendar el evento en su
-- calendario personal y recibir recordatorios automáticos, sin editar el evento.
CREATE TABLE calendario_eventos_suscriptores_interes (
    evento_id               BIGINT UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL COMMENT 'Suscriptor NATURAL o JURIDICO interesado',
    estado_asistencia       ENUM('INTERESADO', 'ASISTENCIA_CONFIRMADA', 'CANCELADO') NOT NULL DEFAULT 'INTERESADO',
    recordatorio_enviado    BOOLEAN NOT NULL DEFAULT FALSE,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (evento_id, actor_id),

    CONSTRAINT fk_cesi_evento FOREIGN KEY (evento_id)
        REFERENCES calendario_eventos (evento_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cesi_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_cesi_actor (actor_id, estado_asistencia, creado_en DESC)
) ENGINE=InnoDB COMMENT='Registro de interés y recordatorios de suscriptores sobre eventos publicados';

-- ----------------------------------------------------------------------------
-- 4. BITÁCORA INMUTABLE DE AUDITORÍA DEL CALENDARIO (ISO 27000)
-- ----------------------------------------------------------------------------
CREATE TABLE calendario_eventos_auditoria (
    auditoria_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    evento_id               BIGINT UNSIGNED NOT NULL,
    usuario_app_id          BIGINT UNSIGNED NOT NULL COMMENT 'Usuario de App que ejecutó CREAR, EDITAR o ELIMINAR_LOGICO',
    accion                  ENUM('CREAR', 'EDITAR', 'CAMBIO_ESTATUS', 'ELIMINAR_LOGICO') NOT NULL,
    estatus_anterior        VARCHAR(25) NULL,
    estatus_nuevo           VARCHAR(25) NOT NULL,
    detalle_cambio          VARCHAR(255) NULL,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_cea_evento FOREIGN KEY (evento_id)
        REFERENCES calendario_eventos (evento_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cea_usuario FOREIGN KEY (usuario_app_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_cea_evento_fecha (evento_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Trazabilidad ISO 27000 de acciones administrativas sobre el calendario de eventos';

-- ----------------------------------------------------------------------------
-- 5. TRIGGERS DE SEGURIDAD ESTRICTA (SOLO USUARIOS DE APP GESTIONAN EVENTOS)
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Validar que creador sea USUARIO_APP activo y anunciante sea NATURAL/JURIDICO
CREATE TRIGGER trg_ce_before_insert
BEFORE INSERT ON calendario_eventos
FOR EACH ROW
BEGIN
    DECLARE v_usr_estado VARCHAR(25);
    DECLARE v_usr_actor_id BIGINT UNSIGNED;
    DECLARE v_usr_tipo_actor VARCHAR(20);
    DECLARE v_anu_tipo_actor VARCHAR(20);
    DECLARE v_anu_estado VARCHAR(20);

    -- 1. Verificar que el creador pertenezca a tabla usuarios (Usuarios de App) y esté ACTIVO
    SELECT u.estado_cuenta, u.actor_id, ac.tipo_actor
      INTO v_usr_estado, v_usr_actor_id, v_usr_tipo_actor
      FROM usuarios u
      LEFT JOIN actores_comerciales ac ON u.actor_id = ac.actor_id
     WHERE u.usuario_id = NEW.usuario_creador_id;

    IF v_usr_estado IS NULL OR v_usr_estado <> 'ACTIVO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Solo un Usuario de App ACTIVO puede crear eventos en el calendario.';
    END IF;

    IF v_usr_actor_id IS NOT NULL AND v_usr_tipo_actor <> 'USUARIO_APP' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: El creador del evento debe ser obligatoriamente un USUARIO_APP.';
    END IF;

    -- 2. Si el evento es a petición de un suscriptor, validar que actor_anunciante_id sea NATURAL o JURIDICO activo
    IF NEW.actor_anunciante_id IS NOT NULL THEN
        SELECT tipo_actor, estado_comercial
          INTO v_anu_tipo_actor, v_anu_estado
          FROM actores_comerciales
         WHERE actor_id = NEW.actor_anunciante_id;

        IF v_anu_tipo_actor IS NULL OR v_anu_tipo_actor NOT IN ('NATURAL', 'JURIDICO') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: El suscriptor anunciante debe ser un cliente NATURAL o JURÍDICO.';
        END IF;

        IF v_anu_estado <> 'ACTIVO' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: El suscriptor que solicita anunciar el evento debe estar ACTIVO.';
        END IF;
    END IF;

    -- Generar código único de evento si no se envía
    IF NEW.codigo_evento IS NULL OR NEW.codigo_evento = '' THEN
        SET NEW.codigo_evento = CONCAT('EVT-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;
END$$

-- Trigger 2: Registrar creación en auditoría ISO 27000
CREATE TRIGGER trg_ce_after_insert
AFTER INSERT ON calendario_eventos
FOR EACH ROW
BEGIN
    INSERT INTO calendario_eventos_auditoria (
        evento_id, usuario_app_id, accion, estatus_anterior, estatus_nuevo, detalle_cambio
    ) VALUES (
        NEW.evento_id,
        NEW.usuario_creador_id,
        'CREAR',
        NULL,
        NEW.estatus,
        CONCAT('Evento creado por Usuario App ID ', NEW.usuario_creador_id)
    );
END$$

-- Trigger 3: Exigir que toda edición o eliminación lógica sea ejecutada por un USUARIO_APP
CREATE TRIGGER trg_ce_before_update
BEFORE UPDATE ON calendario_eventos
FOR EACH ROW
BEGIN
    DECLARE v_usr_estado VARCHAR(25);
    DECLARE v_usr_actor_id BIGINT UNSIGNED;
    DECLARE v_usr_tipo_actor VARCHAR(20);

    IF NEW.usuario_editor_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Debe especificarse el Usuario de App que edita o elimina el evento.';
    END IF;

    SELECT u.estado_cuenta, u.actor_id, ac.tipo_actor
      INTO v_usr_estado, v_usr_actor_id, v_usr_tipo_actor
      FROM usuarios u
      LEFT JOIN actores_comerciales ac ON u.actor_id = ac.actor_id
     WHERE u.usuario_id = NEW.usuario_editor_id;

    IF v_usr_estado IS NULL OR v_usr_estado <> 'ACTIVO' OR (v_usr_actor_id IS NOT NULL AND v_usr_tipo_actor <> 'USUARIO_APP') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Solo Usuarios de App ACTIVOS pueden editar o eliminar eventos del calendario.';
    END IF;

    IF OLD.estatus = 'ELIMINADO' AND NEW.estatus <> 'ELIMINADO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR ISO 27000: Un evento con estatus ELIMINADO no puede ser reactivado.';
    END IF;
END$$

-- Trigger 4: Auditar ediciones y eliminaciones lógicas en bitácora ISO 27000
CREATE TRIGGER trg_ce_after_update
AFTER UPDATE ON calendario_eventos
FOR EACH ROW
BEGIN
    DECLARE v_accion VARCHAR(20) DEFAULT 'EDITAR';

    IF NEW.estatus = 'ELIMINADO' AND OLD.estatus <> 'ELIMINADO' THEN
        SET v_accion = 'ELIMINAR_LOGICO';
    ELSEIF OLD.estatus <> NEW.estatus THEN
        SET v_accion = 'CAMBIO_ESTATUS';
    END IF;

    INSERT INTO calendario_eventos_auditoria (
        evento_id, usuario_app_id, accion, estatus_anterior, estatus_nuevo, detalle_cambio
    ) VALUES (
        NEW.evento_id,
        NEW.usuario_editor_id,
        v_accion,
        OLD.estatus,
        NEW.estatus,
        COALESCE(NEW.motivo_cancelacion_elim, CONCAT('Actualización de evento: ', OLD.estatus, ' -> ', NEW.estatus))
    );
END$$

-- Trigger 5: Mantener contador de suscriptores interesados
CREATE TRIGGER trg_cesi_after_insert
AFTER INSERT ON calendario_eventos_suscriptores_interes
FOR EACH ROW
BEGIN
    IF NEW.estado_asistencia IN ('INTERESADO', 'ASISTENCIA_CONFIRMADA') THEN
        UPDATE calendario_eventos
           SET total_interesados = total_interesados + 1
         WHERE evento_id = NEW.evento_id;
    END IF;
END$$

CREATE TRIGGER trg_cesi_after_update
AFTER UPDATE ON calendario_eventos_suscriptores_interes
FOR EACH ROW
BEGIN
    IF OLD.estado_asistencia <> 'CANCELADO' AND NEW.estado_asistencia = 'CANCELADO' THEN
        UPDATE calendario_eventos
           SET total_interesados = GREATEST(total_interesados - 1, 0)
         WHERE evento_id = NEW.evento_id;
    ELSEIF OLD.estado_asistencia = 'CANCELADO' AND NEW.estado_asistencia <> 'CANCELADO' THEN
        UPDATE calendario_eventos
           SET total_interesados = total_interesados + 1
         WHERE evento_id = NEW.evento_id;
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 6. VISTA DE CONSULTA PÚBLICA DEL CALENDARIO (CON NOMBRE DEL ANUNCIANTE 3FN)
-- ----------------------------------------------------------------------------
-- Resuelve automáticamente:
--   * Nombre del suscriptor anunciante (clientes_naturales o clientes_juridicos)
--     o 'ConstruGuía Oficial' si fue publicado por determinación propia del portal.
--   * Ubicación geográfica completa (País, Estado, Municipio) y Categoría.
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
    
    -- Fecha y Hora
    ce.fecha_inicio,
    ce.hora_inicio,
    ce.fecha_fin,
    ce.hora_fin,
    ce.zona_horaria,
    ce.es_todo_el_dia,
    
    -- Modalidad y Lugar
    ce.modalidad_evento,
    ce.nombre_recinto_lugar,
    ce.direccion_exacta,
    ce.latitud_gps,
    ce.longitud_gps,
    ce.url_transmision_virtual,
    
    -- Ubicación Geográfica Normalizada
    ce.pais_id,
    p.descripcion AS pais_nombre,
    ce.estado_id,
    e.descripcion AS estado_nombre,
    ce.municipio_id,
    m.descripcion AS municipio_nombre,
    
    -- Tipo de Evento y Categoría del Sector Construcción
    ce.tipo_evento_cal_id,
    cte.codigo_tipo AS tipo_evento_codigo,
    cte.nombre_tipo AS tipo_evento_nombre,
    cte.color_calendario_hex,
    cte.icono_ui AS tipo_evento_icono,
    ce.categoria_id,
    c.descripcion AS categoria_nombre,
    ce.subespecialidad_id,
    s.descripcion AS subespecialidad_nombre,
    
    -- Datos de Acceso y Contacto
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
    
    -- Identidad del Suscriptor que Anuncia el Evento (3FN)
    ce.actor_anunciante_id,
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
LEFT JOIN clientes_naturales cn 
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj 
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
WHERE ce.estatus IN ('PUBLICADO', 'EN_CURSO', 'FINALIZADO')
  AND cte.estatus = 'ACTIVO';

-- ----------------------------------------------------------------------------
-- 7. EVENTO PROGRAMADO: ACTUALIZACIÓN AUTOMÁTICA DE ESTADOS POR FECHA/HORA
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE EVENT IF NOT EXISTS evt_actualizar_estados_calendario_eventos
ON SCHEDULE EVERY 10 MINUTE
STARTS CURRENT_TIMESTAMP
DO
BEGIN
    -- Pasar de PROGRAMADO a PUBLICADO cuando inicia el día de exhibición
    UPDATE calendario_eventos
       SET estatus = 'PUBLICADO'
     WHERE estatus = 'PROGRAMADO'
       AND TIMESTAMP(fecha_inicio, hora_inicio) <= DATE_ADD(NOW(), INTERVAL 7 DAY);

    -- Marcar como EN_CURSO los eventos que están ocurriendo en este momento
    UPDATE calendario_eventos
       SET estatus = 'EN_CURSO'
     WHERE estatus = 'PUBLICADO'
       AND NOW() BETWEEN TIMESTAMP(fecha_inicio, hora_inicio) AND TIMESTAMP(fecha_fin, hora_fin);

    -- Marcar como FINALIZADO los eventos cuya fecha y hora de fin ya pasaron
    UPDATE calendario_eventos
       SET estatus = 'FINALIZADO'
     WHERE estatus IN ('PUBLICADO', 'EN_CURSO')
       AND TIMESTAMP(fecha_fin, hora_fin) < NOW();
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 8. DATOS SEMILLA (CATÁLOGO DE TIPOS DE EVENTO Y NOTIFICACIÓN)
-- ----------------------------------------------------------------------------
INSERT INTO calendario_tipos_evento 
(codigo_tipo, nombre_tipo, descripcion, color_calendario_hex, icono_ui, orden_visualizacion)
VALUES
('FERIA_EXPO', 'Feria y Exposición Comercial', 'Exposiciones de materiales, maquinaria pesada y proveedores del sector construcción', '#1E3A8A', 'building-2', 1),
('CONGRESO_FORO', 'Congreso y Foro Técnico', 'Encuentros gremiales de ingeniería, arquitectura, urbanismo y sostenibilidad', '#047857', 'mic', 2),
('WEBINAR_CHARLA', 'Webinar / Charla Técnica', 'Sesiones virtuales de capacitación, normativas y demostración de productos', '#6D28D9', 'video', 3),
('TALLER_OBRA', 'Taller Práctico en Obra', 'Capacitación presencial sobre instalación de sistemas constructivos y seguridad', '#B45309', 'hard-hat', 4),
('LANZAMIENTO_MARCA', 'Lanzamiento de Producto / Marca', 'Presentación oficial de nuevas líneas de productos o apertura de sucursales', '#DC2626', 'sparkles', 5);

INSERT IGNORE INTO notificaciones_tipos_evento 
(codigo_evento, categoria_evento, nombre_evento, titulo_template, cuerpo_template, icono_ui, nivel_prioridad, dias_vigencia_default, permite_respuesta_directa, es_obligatoria)
VALUES
('CAL_NUEVO_EVENTO', 'PROMOCIONES_ALERTAS', 'Nuevo Evento Publicado en Calendario', 'Nuevo evento: {titulo_evento}', 'Se ha programado el evento "{titulo_evento}" anunciado por {anunciante_nombre} para el {fecha_inicio}.', 'calendar', 'NORMAL', 15, FALSE, FALSE);

SET FOREIGN_KEY_CHECKS = 1;