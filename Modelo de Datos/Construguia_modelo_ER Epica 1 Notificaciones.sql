-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE NOTIFICACIONES Y CENTRO DE MENSAJES (ÉPICA 3)
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, clientes_naturales,
--              clientes_juridicos, suscripciones_clientes y productos_inventario
-- DISEÑO:  
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO MAESTRO DE EVENTOS Y PLANTILLAS (CONFIGURACIÓN GLOBAL)  Esta CRUD lo actualiza solo un usuasrio admin del portal
-- ----------------------------------------------------------------------------
CREATE TABLE notificaciones_tipos_evento (
    tipo_evento_id          SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_evento           VARCHAR(60) NOT NULL UNIQUE COMMENT 'Ej: SYS_MANTENIMIENTO, SUB_POR_VENCER, SALA_RESPUESTA_PROV',
    categoria_evento        ENUM(
                                'SISTEMA_SEGURIDAD',
                                'SUSCRIPCION_PLANES',
                                'SALA_INTERACTIVA',
                                'MARKETPLACE_PREVENTA',
                                'ORDENES_LOGISTICA',
                                'REPUTACION_RESENAS',
                                'PROMOCIONES_ALERTAS'
                            ) NOT NULL,
    nombre_evento           VARCHAR(120) NOT NULL,
    descripcion             VARCHAR(255) NULL,
    
    -- Plantillas con placeholders dinámicos (ej: "El proveedor {emisor_nombre} respondió tu solicitud #{ref_id}")
    titulo_template         VARCHAR(150) NOT NULL,
    cuerpo_template         VARCHAR(500) NOT NULL,
    icono_ui                VARCHAR(50) NOT NULL DEFAULT 'bell' COMMENT 'Identificador de icono en panel vertical',
    nivel_prioridad         ENUM('BAJA', 'NORMAL', 'ALTA', 'CRITICA') NOT NULL DEFAULT 'NORMAL',
    
    -- Comportamiento de Vigencia y Contacto Directo
    dias_vigencia_default   SMALLINT UNSIGNED NOT NULL DEFAULT 15 COMMENT 'Días activos antes de desaparecer de bandeja',
    permite_respuesta_directa BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Habilita botones de redes/correo en panel vertical',
    es_obligatoria          BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE = El usuario no puede silenciarla (ej. Seguridad/Pagos)',
    
    -- Control de Estatus ISO 27000
    estatus                 ENUM('ACTIVO', 'INACTIVO', 'EN_REVISION') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_nte_categoria_estatus (categoria_evento, estatus)
) ENGINE=InnoDB COMMENT='Catálogo maestro de tipos de notificaciones y reglas de comportamiento';

-- ----------------------------------------------------------------------------
-- 2. CONFIGURACIÓN DE COMPORTAMIENTO POR ACTOR (PREFERENCIAS DEL USUARIO) Este CRUD lo configura el cliente natural y juridico
-- ----------------------------------------------------------------------------
CREATE TABLE notificaciones_preferencias_actor (
    preferencia_id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_id                BIGINT UNSIGNED NOT NULL,
    tipo_evento_id          SMALLINT UNSIGNED NOT NULL,
    
    -- Canales habilitados por el usuario
    canal_in_app            BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Mostrar en panel vertical del botón notificaciones',
    canal_email             BOOLEAN NOT NULL DEFAULT TRUE,
    canal_whatsapp          BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Reglas de horario silencioso (No molestar)
    silenciar_desde         TIME NULL COMMENT 'Ej: 22:00:00',
    silenciar_hasta         TIME NULL COMMENT 'Ej: 07:00:00',
    
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY uk_pref_actor_evento (actor_id, tipo_evento_id),
    CONSTRAINT fk_pref_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pref_tipo_evento FOREIGN KEY (tipo_evento_id)
        REFERENCES notificaciones_tipos_evento (tipo_evento_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Preferencias personalizadas de notificación por actor comercial';

-- ----------------------------------------------------------------------------
-- 3. BANDEJA PRINCIPAL DE NOTIFICACIONES (PANEL VERTICAL DEL USUARIO) Este es la tabla que alimenta lo que se mostrrara cuando el uusario presione el boton NOtificaciones, cada vez que se genere una notificacion se registra aqui, las notificaciones como evento se iran desarrollando a medida que el back se desarrolle
-- ----------------------------------------------------------------------------
CREATE TABLE notificaciones_bandeja (
    notificacion_id         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_notificacion     CHAR(36) NOT NULL UNIQUE COMMENT 'UUID v4 expuesto al frontend',
    tipo_evento_id          SMALLINT UNSIGNED NOT NULL,
    
    -- Sujetos involucrados (Receptor obligatorio, Emisor opcional si es evento de sistema)
    actor_receptor_id       BIGINT UNSIGNED NOT NULL COMMENT 'Usuario conectado que recibe la notificación',
    actor_emisor_id         BIGINT UNSIGNED NULL COMMENT 'Proveedor o solicitante con quien se interactúa',
    
    -- Contenido Renderizado
    titulo                  VARCHAR(160) NOT NULL,
    mensaje                 TEXT NOT NULL,
    
    -- Enlace Polimórfico Controlado hacia Entidad Origen (Deep Linking en la App)  -- OJO Aqui es que se controla de donde se genera la notificacion
    entidad_origen_tipo     ENUM(
                                'SISTEMA',
                                'SUSCRIPCION',
                                'SALA_SOLICITUD',
                                'SALA_OFERTA',
                                'PRODUCTO',
                                'PREGUNTA_PRODUCTO',
                                'COMENTARIO_PRODUCTO',
                                'ORDEN_COMPRA',
                                'BLOG_NOTICIA'
                            ) NOT NULL DEFAULT 'SISTEMA',
    entidad_origen_id       BIGINT UNSIGNED NULL COMMENT 'ID de la solicitud, producto, suscripción u orden',
    url_accion_interna      VARCHAR(300) NULL COMMENT 'Ruta interna ej: /sala-interactiva/solicitud/458',
    metadata_json           JSON NULL COMMENT 'Datos extra estructurados (ej. precio cotizado, días restantes plan)',
    
    -- Control de Lectura y Vigencia Temporal
    leida                   BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_lectura           TIMESTAMP NULL,
    fecha_inicio_vigencia   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_expiracion        DATETIME NOT NULL COMMENT 'Al cumplirse esta fecha desaparece del panel vertical',
    
    -- Estado en Bandeja (ISO 27000 - Sin borrado físico)
    estatus_bandeja         ENUM('ACTIVA', 'EXPIRADA', 'ARCHIVADA_USUARIO', 'OCULTA_MODERACION') NOT NULL DEFAULT 'ACTIVA',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT chk_notif_vigencia CHECK (fecha_expiracion > fecha_inicio_vigencia),

    -- Claves Foráneas
    CONSTRAINT fk_notif_tipo_evento FOREIGN KEY (tipo_evento_id)
        REFERENCES notificaciones_tipos_evento (tipo_evento_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_notif_actor_receptor FOREIGN KEY (actor_receptor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_notif_actor_emisor FOREIGN KEY (actor_emisor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índice crítico para el botón vertical (Contador de no leídas y listado vigente)
    INDEX idx_notif_panel_vertical (actor_receptor_id, estatus_bandeja, fecha_expiracion, leida, creado_en DESC),
    INDEX idx_notif_expiracion_batch (estatus_bandeja, fecha_expiracion)
) ENGINE=InnoDB COMMENT='Notificaciones activas e históricas mostradas en el panel vertical';

-- ----------------------------------------------------------------------------
-- 4. AUDITORÍA DE RESPUESTAS Y CONTACTO DIRECTO DESDE EL PANEL VERTICAL Esta tabla se actualiza autimatucamente no tiene CRUD
-- ----------------------------------------------------------------------------
CREATE TABLE notificaciones_interacciones_contacto (
    interaccion_id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    notificacion_id         BIGINT UNSIGNED NOT NULL,
    actor_responde_id       BIGINT UNSIGNED NOT NULL COMMENT 'Usuario que presiona responder en el panel',
    actor_destino_id        BIGINT UNSIGNED NOT NULL COMMENT 'Solicitante o proveedor contactado',
    canal_utilizado         ENUM(
                                'MENSAJE_INTERNO_APP',
                                'WHATSAPP',
                                'CORREO_ELECTRONICO',
                                'LLAMADA_TELEFONICA',
                                'INSTAGRAM',
                                'TIKTOK',
                                'YOUTUBE',
                                'LINKEDIN'
                            ) NOT NULL,
    mensaje_respuesta       TEXT NULL COMMENT 'Contenido si respondió vía formulario/mensaje interno',
    destino_contacto_usado  VARCHAR(180) NULL COMMENT 'Email, teléfono o handle de red social accionado',
    ip_origen               VARCHAR(45) NOT NULL,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_nic_notificacion FOREIGN KEY (notificacion_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_nic_actor_responde FOREIGN KEY (actor_responde_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_nic_actor_destino FOREIGN KEY (actor_destino_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_nic_notif (notificacion_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Trazabilidad de respuestas y contactos directos realizados desde el panel';

-- ----------------------------------------------------------------------------
-- 5. VISTA OPTIMIZADA PARA EL PANEL VERTICAL (RESUELVE CONTACTOS Y REDES 3FN) Esta es la vista que se usa para mostrar la informacion del panel cuando el usuarurio presioba el boton notificaciones
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_notificaciones_panel_vertical AS
SELECT 
    n.notificacion_id,
    n.codigo_notificacion,
    n.actor_receptor_id,
    te.categoria_evento,
    te.codigo_evento,
    te.icono_ui,
    te.nivel_prioridad,
    te.permite_respuesta_directa,
    n.titulo,
    n.mensaje,
    n.entidad_origen_tipo,
    n.entidad_origen_id,
    n.url_accion_interna,
    n.metadata_json,
    n.leida,
    n.fecha_expiracion,
    n.creado_en,
    
    -- Datos normalizados del Emisor (Natural o Jurídico) para responder al instante
    n.actor_emisor_id,
    ac_em.tipo_actor AS emisor_tipo,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial,
        'Sistema Construguía'
    ) AS emisor_nombre_mostrar,
    COALESCE(cn.correo_e, cj.correo_e) AS emisor_correo,
    COALESCE(cn.telefono_movil, cj.telefono_corporativo) AS emisor_telefono,
    COALESCE(cn.contacto_preferencia, 'WHATSAPP') AS emisor_contacto_preferido,
    COALESCE(cn.id_ig, cj.id_ig) AS emisor_instagram,
    COALESCE(cn.id_tiktok, cj.id_tiktok) AS emisor_tiktok,
    COALESCE(cn.id_youtube, cj.id_youtube) AS emisor_youtube,
    COALESCE(cn.id_linkedin, cj.id_linkedin) AS emisor_linkedin
FROM notificaciones_bandeja n
INNER JOIN notificaciones_tipos_evento te 
    ON n.tipo_evento_id = te.tipo_evento_id
LEFT JOIN actores_comerciales ac_em 
    ON n.actor_emisor_id = ac_em.actor_id
LEFT JOIN clientes_naturales cn 
    ON ac_em.actor_id = cn.actor_id AND ac_em.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj 
    ON ac_em.actor_id = cj.actor_id AND ac_em.tipo_actor = 'JURIDICO'
WHERE n.estatus_bandeja = 'ACTIVA'
  AND n.fecha_expiracion > NOW();

-- ----------------------------------------------------------------------------
-- 6. EVENTO PROGRAMADO PARA EXPIRACIÓN AUTOMÁTICA (SIN BORRADO FÍSICO)
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE EVENT IF NOT EXISTS evt_expirar_notificaciones_vencidas
ON SCHEDULE EVERY 15 MINUTE
STARTS CURRENT_TIMESTAMP
DO
BEGIN
    UPDATE notificaciones_bandeja
       SET estatus_bandeja = 'EXPIRADA'
     WHERE estatus_bandeja = 'ACTIVA'
       AND fecha_expiracion <= NOW();
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 7. DATOS SEMILLA: CATÁLOGO DE EVENTOS (CONSTRUGUIA + AMAZON/MELI/EBAY)
-- ----------------------------------------------------------------------------
INSERT INTO notificaciones_tipos_evento 
(codigo_evento, categoria_evento, nombre_evento, titulo_template, cuerpo_template, icono_ui, nivel_prioridad, dias_vigencia_default, permite_respuesta_directa, es_obligatoria)
VALUES
-- 1. Eventos del Sistema y Seguridad
('SYS_MANTENIMIENTO', 'SISTEMA_SEGURIDAD', 'Mantenimiento Programado', 'Ventana de Mantenimiento Construguía', 'El portal tendrá mantenimiento técnico el {fecha} de {hora_inicio} a {hora_fin}.', 'wrench', 'ALTA', 7, FALSE, TRUE),
('SYS_NUEVO_INICIO_SESION', 'SISTEMA_SEGURIDAD', 'Alerta de Seguridad de Acceso', 'Nuevo inicio de sesión detectado', 'Se detectó un acceso a tu cuenta desde IP {ip} ({dispositivo}). Si no fuiste tú, cambia tu clave.', 'shield-alert', 'CRITICA', 15, FALSE, TRUE),
('SYS_KYB_APROBADO', 'SISTEMA_SEGURIDAD', 'Verificación Empresarial Aprobada', '¡Tu empresa ha sido verificada!', 'La validación KYB de {empresa} fue aprobada. Ya puedes operar con sello verificado.', 'badge-check', 'ALTA', 30, FALSE, TRUE),

-- 2. Recordatorios de Renovación de Suscripción
('SUB_POR_VENCER_7D', 'SUSCRIPCION_PLANES', 'Recordatorio Vencimiento Plan (7 días)', 'Tu plan {nombre_plan} vence en 7 días', 'Renueva tu suscripción antes del {fecha_fin} para mantener tus publicaciones activas en Marketplace.', 'calendar-clock', 'ALTA', 7, FALSE, TRUE),
('SUB_POR_VENCER_24H', 'SUSCRIPCION_PLANES', 'Alerta Urgente Vencimiento Plan (24h)', '¡Último día de vigencia de tu plan {nombre_plan}!', 'Tu suscripción vence mañana. Evita la pausa automática de tu tienda oficial.', 'alert-triangle', 'CRITICA', 3, FALSE, TRUE),
('SUB_RENOVADA_EXITOSA', 'SUSCRIPCION_PLANES', 'Suscripción Renovada', 'Renovación exitosa del plan {nombre_plan}', 'Tu suscripción ha sido renovada hasta el {nueva_fecha_fin}.', 'check-circle', 'NORMAL', 15, FALSE, FALSE),

-- 3. Pantalla Interactiva (Solicitudes y Respuestas de Proveedores)
('SALA_RESPUESTA_PROVEEDOR', 'SALA_INTERACTIVA', 'Respuesta de Proveedor a Solicitud', '{emisor_nombre} respondió tu solicitud', 'El proveedor ha respondido a tu requerimiento "{titulo_solicitud}" en la Sala Interactiva.', 'message-square-reply', 'ALTA', 15, TRUE, FALSE),
('SALA_PROVEEDOR_SELECCIONADO', 'SALA_INTERACTIVA', 'Proveedor Seleccionado para Atención', '¡Un cliente requiere tus productos/servicios!', '{emisor_nombre} te ha seleccionado para atender su solicitud "{titulo_solicitud}". Contáctalo ahora.', 'handshake', 'CRITICA', 10, TRUE, TRUE),
('SALA_NUEVA_SOLICITUD_RUBRO', 'SALA_INTERACTIVA', 'Nueva Oportunidad en tu Especialidad', 'Nueva solicitud en {categoria}', '{emisor_nombre} publicó una solicitud de compra/servicio en tu área de cobertura.', 'megaphone', 'NORMAL', 5, TRUE, FALSE),

-- 4. Estándares Amazon / Mercado Libre / eBay (Marketplace, Pre-venta y Post-venta)
('MP_PREGUNTA_RECIBIDA', 'MARKETPLACE_PREVENTA', 'Nueva Pregunta en Producto', 'Nueva consulta sobre {nombre_producto}', '{emisor_nombre} preguntó: "{extracto_pregunta}". Responde rápido para mejorar tu reputación.', 'help-circle', 'ALTA', 15, TRUE, FALSE),
('MP_PREGUNTA_RESPONDIDA', 'MARKETPLACE_PREVENTA', 'Vendedor Respondió tu Pregunta', 'Respuesta sobre {nombre_producto}', '{emisor_nombre} respondió tu consulta en el Marketplace.', 'message-circle', 'NORMAL', 15, TRUE, FALSE),
('MP_STOCK_MINIMO', 'MARKETPLACE_PREVENTA', 'Alerta de Inventario Bajo', 'Stock mínimo alcanzado: {nombre_producto}', 'Te quedan {cantidad_disp} unidades (SKU: {sku}). Reabastece tu inventario para no perder ventas.', 'package-minus', 'ALTA', 10, FALSE, TRUE),
('MP_BAJADA_PRECIO_FAVORITO', 'PROMOCIONES_ALERTAS', 'Bajada de Precio en Producto Seguido', '¡Bajó de precio {nombre_producto}!', 'El producto que sigues ahora cuesta ${precio_oferta} USD.', 'tag', 'NORMAL', 7, FALSE, FALSE),
('ORD_NUEVA_VENTA', 'ORDENES_LOGISTICA', 'Nueva Orden de Compra Recibida', '¡Vendiste {nombre_producto}!', 'Tienes una nueva orden #{orden_id} de {emisor_nombre}. Prepara el despacho.', 'shopping-bag', 'CRITICA', 30, TRUE, TRUE),
('ORD_CAMBIO_ESTADO_ENVIO', 'ORDENES_LOGISTICA', 'Actualización de Despacho en Obra', 'Tu pedido #{orden_id} está {estado_envio}', 'Actualización logística de tu compra con {emisor_nombre}.', 'truck', 'ALTA', 20, TRUE, TRUE),
('REP_NUEVA_RESENA', 'REPUTACION_RESENAS', 'Nueva Calificación Recibida', 'Recibiste {estrellas} estrellas en {nombre_producto}', '{emisor_nombre} dejó una reseña sobre su compra.', 'star', 'NORMAL', 20, TRUE, FALSE);

SET FOREIGN_KEY_CHECKS = 1;