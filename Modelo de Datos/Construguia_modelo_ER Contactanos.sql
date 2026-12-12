-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE CONTACTO, SOPORTE TÉCNICO Y ADMINISTRATIVO
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, usuarios, clientes_naturales,
--              clientes_juridicos y notificaciones_bandeja
-- DISEÑO: Isabela Durán - Principal DBA & Database Architect
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO NORMALIZADO: TIPOS DE SOLICITUD Y ENRUTAMIENTO POR ÁREA
-- ----------------------------------------------------------------------------
CREATE TABLE contacto_tipos_solicitud (
    tipo_solicitud_id       INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_tipo             VARCHAR(40) NOT NULL UNIQUE COMMENT 'Ej: INFO_GENERAL, REG_PROVEEDOR, AFIL_PROFESIONAL, SOPORTE_PEDIDOS',
    descripcion             VARCHAR(80) NOT NULL COMMENT 'Texto mostrado en dropdown de UI',
    area_responsable        ENUM('TECNICA', 'ADMINISTRATIVA', 'COMERCIAL_AFILIACIONES', 'SOPORTE_OPERACIONES') NOT NULL,
    email_destino_area      VARCHAR(180) NOT NULL COMMENT 'Ej: contacto@construguia.com o soporte@construguia.com',
    sla_respuesta_horas     SMALLINT UNSIGNED NOT NULL DEFAULT 24 COMMENT 'Tiempo máximo objetivo de primera respuesta',
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_cts_estatus_orden (estatus, orden_visualizacion)
) ENGINE=InnoDB COMMENT='Catálogo de tipos de solicitud y enrutamiento técnico/administrativo';

-- ----------------------------------------------------------------------------
-- 2. PARÁMETROS DE CANALES INSTITUCIONALES (PANEL DERECHO DE LA UI)
-- ----------------------------------------------------------------------------
CREATE TABLE portal_canales_atencion (
    canal_id                SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo_canal              ENUM('CORREO', 'TELEFONO_WHATSAPP', 'HORARIO', 'UBICACION') NOT NULL,
    titulo_mostrar          VARCHAR(80) NOT NULL,
    valor_principal         VARCHAR(180) NOT NULL,
    valor_secundario        VARCHAR(180) NULL,
    icono_ui                VARCHAR(40) NOT NULL DEFAULT 'info',
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB COMMENT='Información institucional mostrada en el bloque Canales de Atención';

-- ----------------------------------------------------------------------------
-- 3. TABLA MAESTRA: CONTACTO_SOLICITUDES (TICKETS DE USUARIOS Y VISITANTES)
-- ----------------------------------------------------------------------------
CREATE TABLE contacto_solicitudes (
    solicitud_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_ticket           VARCHAR(25) NOT NULL UNIQUE COMMENT 'Código legible ej: CG-2026-000145',
    tipo_solicitud_id       INT(10) UNSIGNED NOT NULL,
    
    -- Identificación del Remitente (NULL si es visitante no registrado)
    actor_id                BIGINT UNSIGNED NULL COMMENT 'FK a actores_comerciales si el usuario está autenticado',
    es_usuario_registrado   BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Datos Básicos (Obligatorios por CHECK cuando es_usuario_registrado = FALSE / actor_id IS NULL)
    nombre_apellido         VARCHAR(150) NULL COMMENT 'Campo: Nombre y Apellido *',
    correo_electronico      VARCHAR(254) NULL COMMENT 'Campo: Correo Electrónico *',
    telefono_whatsapp       VARCHAR(30) NULL COMMENT 'Campo: Teléfono / WhatsApp',
    
    -- Contenido de la Solicitud
    asunto                  VARCHAR(180) NOT NULL COMMENT 'Campo: Asunto *',
    mensaje_detalle         TEXT NOT NULL COMMENT 'Campo: Mensaje / Detalle de Solicitud *',
    
    -- Gestión Interna Técnica / Administrativa
    usuario_asignado_id     BIGINT UNSIGNED NULL COMMENT 'Agente técnico o administrativo que atiende el caso',
    prioridad               ENUM('BAJA', 'MEDIA', 'ALTA', 'URGENTE') NOT NULL DEFAULT 'MEDIA',
    estado_ticket           ENUM(
                                'ABIERTO',
                                'EN_REVISION_TECNICA',
                                'EN_REVISION_ADMIN',
                                'PENDIENTE_RESPUESTA_USUARIO',
                                'RESUELTO',
                                'CERRADO'
                            ) NOT NULL DEFAULT 'ABIERTO',
    fecha_limite_sla        DATETIME NOT NULL,
    fecha_primera_respuesta DATETIME NULL,
    fecha_cierre            DATETIME NULL,
    
    -- Auditoría y Seguridad (ISO 27000)
    ip_origen               VARCHAR(45) NOT NULL,
    user_agent              VARCHAR(255) NULL,
    estatus_registro        ENUM('ACTIVO', 'ARCHIVADO', 'SPAM_BLOQUEADO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Regla de Integridad: Si no es actor registrado, exige Nombre y Correo Electrónico obligatorios
    CONSTRAINT chk_cs_datos_remitente CHECK (
        (actor_id IS NOT NULL AND es_usuario_registrado = TRUE)
        OR
        (actor_id IS NULL AND es_usuario_registrado = FALSE 
         AND nombre_apellido IS NOT NULL AND CHAR_LENGTH(TRIM(nombre_apellido)) >= 3
         AND correo_electronico IS NOT NULL AND correo_electronico LIKE '%_@_%._%')
    ),

    -- Claves Foráneas
    CONSTRAINT fk_cs_tipo_solicitud FOREIGN KEY (tipo_solicitud_id)
        REFERENCES contacto_tipos_solicitud (tipo_solicitud_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cs_actor_remitente FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cs_usuario_asignado FOREIGN KEY (usuario_asignado_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices para Bandeja de Soporte Técnico y Administrativo
    INDEX idx_cs_estado_area (estado_ticket, tipo_solicitud_id, prioridad, creado_en DESC),
    INDEX idx_cs_actor (actor_id, creado_en DESC),
    INDEX idx_cs_asignado (usuario_asignado_id, estado_ticket),
    INDEX idx_cs_correo_visitante (correo_electronico)
) ENGINE=InnoDB COMMENT='Solicitudes de contacto técnico y administrativo de usuarios registrados e invitados';

-- ----------------------------------------------------------------------------
-- 4. ENTIDAD DÉBIL: SEGUIMIENTO Y RESPUESTAS DEL TICKET (HILO DE ATENCIÓN)
-- ----------------------------------------------------------------------------
CREATE TABLE contacto_solicitudes_seguimiento (
    seguimiento_id          BIGINT UNSIGNED AUTO_INCREMENT,
    solicitud_id            BIGINT UNSIGNED NOT NULL,
    
    -- Autor de la intervención (Agente interno de Construguía o Actor registrado)
    usuario_agente_id       BIGINT UNSIGNED NULL COMMENT 'FK a usuarios cuando responde el área técnica/administrativa',
    actor_cliente_id        BIGINT UNSIGNED NULL COMMENT 'FK a actores_comerciales si el cliente replica',
    origen_mensaje          ENUM('AREA_TECNICA', 'AREA_ADMINISTRATIVA', 'CLIENTE_REGISTRADO', 'VISITANTE_EMAIL') NOT NULL,
    
    tipo_interaccion        ENUM('RESPUESTA_PUBLICA', 'NOTA_INTERNA', 'CAMBIO_ESTADO', 'ESCALAMIENTO') NOT NULL DEFAULT 'RESPUESTA_PUBLICA',
    mensaje_respuesta       TEXT NOT NULL,
    notificado_por_email    BOOLEAN NOT NULL DEFAULT FALSE,
    notificado_in_app       BOOLEAN NOT NULL DEFAULT FALSE,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- PK Compuesta (Entidad Débil de contacto_solicitudes)
    PRIMARY KEY (solicitud_id, seguimiento_id),
    UNIQUE KEY uk_css_seguimiento_id (seguimiento_id),

    CONSTRAINT fk_css_solicitud FOREIGN KEY (solicitud_id)
        REFERENCES contacto_solicitudes (solicitud_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_css_usuario_agente FOREIGN KEY (usuario_agente_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_css_actor_cliente FOREIGN KEY (actor_cliente_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_css_solicitud_fecha (solicitud_id, creado_en ASC)
) ENGINE=InnoDB COMMENT='Entidad débil con el historial de respuestas técnicas, administrativas y réplicas';

-- ----------------------------------------------------------------------------
-- 5. VISTA CONSOLIDADA 3FN (UNIFICA DATOS DE ACTORES REGISTRADOS E INVITADOS)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_contacto_solicitudes_consolidadas AS
SELECT 
    cs.solicitud_id,
    cs.codigo_ticket,
    cts.codigo_tipo,
    cts.descripcion AS tipo_solicitud_nombre,
    cts.area_responsable,
    cts.email_destino_area,
    cs.es_usuario_registrado,
    cs.actor_id,
    ac.tipo_actor,
    
    -- Resuelve nombre, correo y teléfono desde el perfil maestro si está registrado, o desde el formulario si es invitado
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial,
        cs.nombre_apellido
    ) AS remitente_nombre,
    COALESCE(cn.correo_e, cj.correo_e, cs.correo_electronico) AS remitente_correo,
    COALESCE(cn.telefono_movil, cj.telefono_corporativo, cs.telefono_whatsapp) AS remitente_telefono,
    
    cs.asunto,
    cs.mensaje_detalle,
    cs.prioridad,
    cs.estado_ticket,
    cs.usuario_asignado_id,
    u.nombre_mostrar AS agente_asignado_nombre,
    cs.fecha_limite_sla,
    cs.creado_en
FROM contacto_solicitudes cs
INNER JOIN contacto_tipos_solicitud cts 
    ON cs.tipo_solicitud_id = cts.tipo_solicitud_id
LEFT JOIN actores_comerciales ac 
    ON cs.actor_id = ac.actor_id
LEFT JOIN clientes_naturales cn 
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj 
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
LEFT JOIN usuarios u 
    ON cs.usuario_asignado_id = u.usuario_id
WHERE cs.estatus_registro = 'ACTIVO';

-- ----------------------------------------------------------------------------
-- 6. TRIGGER PARA CÁLCULO AUTOMÁTICO DE SLA Y CÓDIGO DE TICKET
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE TRIGGER trg_cs_before_insert
BEFORE INSERT ON contacto_solicitudes
FOR EACH ROW
BEGIN
    DECLARE v_sla_horas SMALLINT UNSIGNED DEFAULT 24;

    SELECT sla_respuesta_horas
      INTO v_sla_horas
      FROM contacto_tipos_solicitud
     WHERE tipo_solicitud_id = NEW.tipo_solicitud_id;

    -- Calcular fecha límite de atención según el área
    IF NEW.fecha_limite_sla IS NULL THEN
        SET NEW.fecha_limite_sla = DATE_ADD(NOW(), INTERVAL v_sla_horas HOUR);
    END IF;

    -- Generar código único preliminar si el backend no lo envía
    IF NEW.codigo_ticket IS NULL OR NEW.codigo_ticket = '' THEN
        SET NEW.codigo_ticket = CONCAT('CG-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 7. DATOS SEMILLA (VALORES EXACTOS DE LA INTERFAZ DE CONSTRUGUÍA)
-- ----------------------------------------------------------------------------
INSERT INTO contacto_tipos_solicitud 
(codigo_tipo, descripcion, area_responsable, email_destino_area, sla_respuesta_horas, orden_visualizacion)
VALUES
('INFO_GENERAL', 'Información General', 'ADMINISTRATIVA', 'contacto@construguia.com', 24, 1),
('REG_PROVEEDOR', 'Registro de Proveedor / Empresa', 'COMERCIAL_AFILIACIONES', 'contacto@construguia.com', 12, 2),
('AFIL_PROFESIONAL', 'Afiliación Profesional / Técnico', 'COMERCIAL_AFILIACIONES', 'contacto@construguia.com', 12, 3),
('SOPORTE_PEDIDOS', 'Soporte de Pedidos y Cotizaciones', 'SOPORTE_OPERACIONES', 'soporte@construguia.com', 6, 4),
('SOPORTE_TECNICO_APP', 'Soporte Técnico de Plataforma / Acceso', 'TECNICA', 'soporte@construguia.com', 4, 5);

INSERT INTO portal_canales_atencion 
(tipo_canal, titulo_mostrar, valor_principal, valor_secundario, icono_ui, orden_visualizacion)
VALUES
('CORREO', 'Correo Electrónico', 'contacto@construguia.com', 'soporte@construguia.com', 'mail', 1),
('TELEFONO_WHATSAPP', 'Teléfono y WhatsApp Corporativo', '+58 (212) 555-0199', '+58 (412) 555-0199', 'phone', 2),
('HORARIO', 'Horario de Atención', 'Lunes a Viernes: 8:00 AM - 5:00 PM', NULL, 'clock', 3),
('UBICACION', 'Ubicación y Cobertura en Venezuela', 'Caracas, Venezuela (Cobertura Nacional)', NULL, 'map-pin', 4);

SET FOREIGN_KEY_CHECKS = 1;