-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO BLOG PÚBLICO Y COMUNIDAD TÉCNICA
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, clientes_naturales,
--              clientes_juridicos, categoria, subespecialidad,
--              productos_inventario y notificaciones_bandeja
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO DE ETIQUETAS / TAGS DEL BLOG (TAXONOMÍA TEMÁTICA)
-- ----------------------------------------------------------------------------
CREATE TABLE blog_etiquetas (
    etiqueta_id             INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nombre_etiqueta         VARCHAR(60) NOT NULL,
    slug_etiqueta           VARCHAR(80) NOT NULL UNIQUE COMMENT 'Ej: calculo-estructural, impermeabilizacion',
    total_articulos_uso     INT UNSIGNED NOT NULL DEFAULT 0,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE KEY uk_be_nombre (nombre_etiqueta),
    INDEX idx_be_estatus_uso (estatus, total_articulos_uso DESC)
) ENGINE=InnoDB COMMENT='Etiquetas temáticas creadas o seleccionadas para artículos del Blog';

-- ----------------------------------------------------------------------------
-- 2. TABLA MAESTRA: BLOG_ARTICULOS (PUBLICACIONES DE ACTORES REGISTRADOS)
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos (
    articulo_id                 BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_articulo             VARCHAR(25) NOT NULL UNIQUE COMMENT 'Código público ej: BLG-2026-000315',
    actor_autor_id              BIGINT UNSIGNED NOT NULL COMMENT 'Actor registrado (NATURAL o JURIDICO) que publica',
    
    -- Clasificación Sectorial (Integrada con Catálogos Maestros de ConstruGuía)
    categoria_id                INT(10) UNSIGNED NOT NULL,
    subespecialidad_id          INT(10) UNSIGNED NOT NULL,
    producto_relacionado_id     BIGINT UNSIGNED NULL COMMENT 'Opcional: FK a productos_inventario si cita un material/servicio',
    
    -- Formato y Contenido Editorial
    tipo_articulo               ENUM(
                                    'ARTICULO_TECNICO',
                                    'CASO_DE_EXITO',
                                    'TUTORIAL_OBRA',
                                    'OPINION_SECTOR',
                                    'RESENA_MATERIAL'
                                ) NOT NULL DEFAULT 'ARTICULO_TECNICO',
    titulo                      VARCHAR(200) NOT NULL,
    subtitulo                   VARCHAR(300) NULL,
    slug_url                    VARCHAR(220) NOT NULL UNIQUE COMMENT 'URL SEO ej: /blog/guia-concreto-armado-2026',
    resumen_extracto            VARCHAR(500) NOT NULL COMMENT 'Extracto mostrado en tarjetas públicas del Blog',
    contenido_html              LONGTEXT NOT NULL COMMENT 'Cuerpo enriquecido sanitizado del artículo',
    
    -- Multimedia Principal
    imagen_portada_url          VARCHAR(500) NOT NULL,
    imagen_portada_alt          VARCHAR(160) NULL,
    video_embebido_url          VARCHAR(500) NULL COMMENT 'Opcional: Video técnico complementario (YouTube/Vimeo)',
    
    -- Configuración de Interacción y SEO
    permite_comentarios         BOOLEAN NOT NULL DEFAULT TRUE,
    es_destacado_comunidad      BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Curaduría de artículos sobresalientes',
    tiempo_lectura_min          SMALLINT UNSIGNED NOT NULL DEFAULT 3,
    meta_descripcion_seo        VARCHAR(300) NULL,
    
    -- Métricas de Engagement (Desnormalización controlada para lectura rápida)
    total_vistas                BIGINT UNSIGNED NOT NULL DEFAULT 0,
    total_likes                 INT UNSIGNED NOT NULL DEFAULT 0,
    total_comentarios           INT UNSIGNED NOT NULL DEFAULT 0,
    total_compartidos           INT UNSIGNED NOT NULL DEFAULT 0,
    total_guardados             INT UNSIGNED NOT NULL DEFAULT 0,
    
    -- Control de Ciclo de Vida y Moderación (ISO 27000 - Sin borrado físico)
    estatus                     ENUM(
                                    'BORRADOR',
                                    'EN_REVISION',
                                    'PUBLICADO',
                                    'OCULTO_MODERACION',
                                    'ARCHIVADO'
                                ) NOT NULL DEFAULT 'BORRADOR',
    motivo_moderacion           VARCHAR(255) NULL,
    fecha_publicacion           DATETIME NULL,
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Claves Foráneas
    CONSTRAINT fk_ba_actor_autor FOREIGN KEY (actor_autor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ba_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ba_subespecialidad FOREIGN KEY (subespecialidad_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ba_producto_rel FOREIGN KEY (producto_relacionado_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices optimizados para Feed Público, Búsqueda y Perfil del Autor
    INDEX idx_ba_feed_publico (estatus, fecha_publicacion DESC, es_destacado_comunidad DESC),
    INDEX idx_ba_categoria_pub (categoria_id, subespecialidad_id, estatus, fecha_publicacion DESC),
    INDEX idx_ba_autor (actor_autor_id, estatus, creado_en DESC),
    INDEX idx_ba_tendencias (estatus, total_likes DESC, total_comentarios DESC, fecha_publicacion DESC),
    FULLTEXT INDEX ft_ba_busqueda_blog (titulo, subtitulo, resumen_extracto, contenido_html)
) ENGINE=InnoDB COMMENT='Artículos técnicos y publicaciones de usuarios registrados en el Blog público';

-- ----------------------------------------------------------------------------
-- 3. GALERÍA MULTIMEDIA COMPLEMENTARIA DEL ARTÍCULO
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos_media (
    media_id                BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    articulo_id             BIGINT UNSIGNED NOT NULL,
    tipo_media              ENUM('IMAGEN', 'PLANO_DIAGRAMA', 'DOCUMENTO_PDF') NOT NULL DEFAULT 'IMAGEN',
    url_recurso             VARCHAR(500) NOT NULL,
    descripcion_pie         VARCHAR(200) NULL,
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_bam_articulo FOREIGN KEY (articulo_id)
        REFERENCES blog_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_bam_articulo_orden (articulo_id, estatus, orden_visualizacion ASC)
) ENGINE=InnoDB COMMENT='Imágenes, diagramas y anexos técnicos de cada artículo del Blog';

-- ----------------------------------------------------------------------------
-- 4. RELACIÓN N:M ENTRE ARTÍCULOS Y ETIQUETAS
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos_etiquetas (
    articulo_id             BIGINT UNSIGNED NOT NULL,
    etiqueta_id             INT(10) UNSIGNED NOT NULL,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (articulo_id, etiqueta_id),

    CONSTRAINT fk_bae_articulo FOREIGN KEY (articulo_id)
        REFERENCES blog_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_bae_etiqueta FOREIGN KEY (etiqueta_id)
        REFERENCES blog_etiquetas (etiqueta_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_bae_etiqueta (etiqueta_id, articulo_id)
) ENGINE=InnoDB COMMENT='Relación muchos a muchos entre artículos del Blog y etiquetas temáticas';

-- ----------------------------------------------------------------------------
-- 5. ENTIDAD DÉBIL: COMENTARIOS Y RÉPLICAS ANIDADAS EN ARTÍCULOS
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos_comentarios (
    comentario_id               BIGINT UNSIGNED AUTO_INCREMENT,
    articulo_id                 BIGINT UNSIGNED NOT NULL,
    comentario_padre_id         BIGINT UNSIGNED NULL COMMENT 'NULL = Comentario raíz; NOT NULL = Respuesta a otro comentario',
    actor_comentarista_id       BIGINT UNSIGNED NOT NULL COMMENT 'Actor registrado (NATURAL o JURIDICO) que comenta',
    
    contenido_comentario        TEXT NOT NULL,
    es_comentario_autor         BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE si responde el propio autor del artículo',
    total_likes                 INT UNSIGNED NOT NULL DEFAULT 0,
    editado                     BOOLEAN NOT NULL DEFAULT FALSE,
    
    -- Trazabilidad con Notificaciones (Épica 3)
    notificacion_generada_id    BIGINT UNSIGNED NULL COMMENT 'FK a notificaciones_bandeja enviada al autor/padre',
    
    -- Moderación y Ciclo de Vida (ISO 27000)
    estatus                     ENUM('VISIBLE', 'OCULTO_AUTOR', 'OCULTO_MODERACION', 'REPORTADO') NOT NULL DEFAULT 'VISIBLE',
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- PK Compuesta (Entidad Débil de blog_articulos)
    PRIMARY KEY (articulo_id, comentario_id),
    UNIQUE KEY uk_bac_comentario_id (comentario_id),

    CONSTRAINT fk_bac_articulo FOREIGN KEY (articulo_id)
        REFERENCES blog_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_bac_padre FOREIGN KEY (comentario_padre_id)
        REFERENCES blog_articulos_comentarios (comentario_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_bac_actor FOREIGN KEY (actor_comentarista_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_bac_notificacion FOREIGN KEY (notificacion_generada_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_bac_articulo_hilo (articulo_id, estatus, comentario_padre_id, creado_en ASC),
    INDEX idx_bac_actor (actor_comentarista_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Entidad débil de blog_articulos para comentarios y respuestas de usuarios registrados';

-- ----------------------------------------------------------------------------
-- 6. REACCIONES / LIKES EN ARTÍCULOS (1 VOTO POR ACTOR REGISTRADO)
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos_reacciones (
    articulo_id             BIGINT UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL COMMENT 'Actor registrado que da Me Gusta / Recomendar',
    tipo_reaccion           ENUM('ME_GUSTA', 'UTIL_TECNICO', 'APLAUSO') NOT NULL DEFAULT 'ME_GUSTA',
    estatus                 ENUM('ACTIVO', 'REMOVIDO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (articulo_id, actor_id),

    CONSTRAINT fk_bar_articulo FOREIGN KEY (articulo_id)
        REFERENCES blog_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_bar_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Control de recomendaciones/likes de usuarios registrados por artículo';

-- ----------------------------------------------------------------------------
-- 7. REGISTRO DE COMPARTIDOS (INTERNO A OTROS ACTORES Y REDES EXTERNAS)
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos_compartidos (
    compartido_id               BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    articulo_id                 BIGINT UNSIGNED NOT NULL,
    actor_comparte_id           BIGINT UNSIGNED NULL COMMENT 'NULL si comparte un visitante público; NOT NULL si es actor registrado',
    actor_destinatario_id       BIGINT UNSIGNED NULL COMMENT 'Si se comparte internamente a otro miembro de ConstruGuía',
    canal_compartido            ENUM(
                                    'INTERNO_COMUNIDAD',
                                    'WHATSAPP',
                                    'LINKEDIN',
                                    'FACEBOOK',
                                    'X_TWITTER',
                                    'CORREO_ELECTRONICO',
                                    'COPIAR_ENLACE'
                                ) NOT NULL,
    mensaje_recomendacion       VARCHAR(250) NULL,
    notificacion_destino_id     BIGINT UNSIGNED NULL COMMENT 'FK a notificaciones_bandeja si fue compartido internamente',
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_baco_articulo FOREIGN KEY (articulo_id)
        REFERENCES blog_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_baco_actor_comparte FOREIGN KEY (actor_comparte_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_baco_actor_destino FOREIGN KEY (actor_destinatario_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_baco_notificacion FOREIGN KEY (notificacion_destino_id)
        REFERENCES notificaciones_bandeja (notificacion_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_baco_articulo (articulo_id, canal_compartido, creado_en DESC),
    INDEX idx_baco_actor (actor_comparte_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Trazabilidad de artículos compartidos dentro y fuera de ConstruGuía';

-- ----------------------------------------------------------------------------
-- 8. MARCADORES / LECTURA GUARDADA DEL BLOG POR ACTOR REGISTRADO
-- ----------------------------------------------------------------------------
CREATE TABLE blog_articulos_guardados (
    actor_id                BIGINT UNSIGNED NOT NULL,
    articulo_id             BIGINT UNSIGNED NOT NULL,
    estatus                 ENUM('GUARDADO', 'REMOVIDO') NOT NULL DEFAULT 'GUARDADO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (actor_id, articulo_id),

    CONSTRAINT fk_bag_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_bag_articulo FOREIGN KEY (articulo_id)
        REFERENCES blog_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_bag_actor_estatus (actor_id, estatus, creado_en DESC)
) ENGINE=InnoDB COMMENT='Artículos del Blog guardados en biblioteca personal del usuario registrado';

-- ----------------------------------------------------------------------------
-- 9. TRIGGERS DE SEGURIDAD, CONTADORES Y NOTIFICACIONES IN-APP
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Validar autor registrado activo, generar código y calcular tiempo de lectura
CREATE TRIGGER trg_ba_before_insert
BEFORE INSERT ON blog_articulos
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_estado_actor VARCHAR(20);

    SELECT tipo_actor, estado_comercial
      INTO v_tipo_actor, v_estado_actor
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_autor_id;

    IF v_tipo_actor IS NULL OR v_tipo_actor NOT IN ('NATURAL', 'JURIDICO') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Solo usuarios NATURALES o JURÍDICOS registrados pueden publicar en el Blog.';
    END IF;

    IF v_estado_actor <> 'ACTIVO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: La cuenta del autor debe estar ACTIVA para publicar artículos en el Blog.';
    END IF;

    IF NEW.codigo_articulo IS NULL OR NEW.codigo_articulo = '' THEN
        SET NEW.codigo_articulo = CONCAT('BLG-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;

    IF NEW.estatus = 'PUBLICADO' AND NEW.fecha_publicacion IS NULL THEN
        SET NEW.fecha_publicacion = NOW();
    END IF;

    SET NEW.tiempo_lectura_min = GREATEST(1, CEIL(CHAR_LENGTH(NEW.contenido_html) / 1000));
END$$

-- Trigger 2: Asignar fecha de publicación y recalcular lectura al editar
CREATE TRIGGER trg_ba_before_update
BEFORE UPDATE ON blog_articulos
FOR EACH ROW
BEGIN
    IF OLD.estatus <> 'PUBLICADO' AND NEW.estatus = 'PUBLICADO' AND NEW.fecha_publicacion IS NULL THEN
        SET NEW.fecha_publicacion = NOW();
    END IF;

    IF NEW.contenido_html <> OLD.contenido_html THEN
        SET NEW.tiempo_lectura_min = GREATEST(1, CEIL(CHAR_LENGTH(NEW.contenido_html) / 1000));
    END IF;
END$$

-- Trigger 3: Validar comentarista registrado y marcar si responde el autor
CREATE TRIGGER trg_bac_before_insert
BEFORE INSERT ON blog_articulos_comentarios
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_estado_actor VARCHAR(20);
    DECLARE v_autor_articulo BIGINT UNSIGNED;
    DECLARE v_permite_com BOOLEAN;

    SELECT tipo_actor, estado_comercial
      INTO v_tipo_actor, v_estado_actor
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_comentarista_id;

    IF v_tipo_actor IS NULL OR v_tipo_actor NOT IN ('NATURAL', 'JURIDICO') OR v_estado_actor <> 'ACTIVO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE SEGURIDAD: Solo usuarios registrados ACTIVOS pueden comentar artículos del Blog.';
    END IF;

    SELECT actor_autor_id, permite_comentarios
      INTO v_autor_articulo, v_permite_com
      FROM blog_articulos
     WHERE articulo_id = NEW.articulo_id;

    IF v_permite_com = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: Este artículo tiene los comentarios deshabilitados.';
    END IF;

    IF NEW.actor_comentarista_id = v_autor_articulo THEN
        SET NEW.es_comentario_autor = TRUE;
    END IF;
END$$

-- Trigger 4: Incrementar contador de comentarios y notificar al autor del artículo (Épica 3)
CREATE TRIGGER trg_bac_after_insert
AFTER INSERT ON blog_articulos_comentarios
FOR EACH ROW
BEGIN
    DECLARE v_autor_articulo BIGINT UNSIGNED;
    DECLARE v_titulo_articulo VARCHAR(200);
    DECLARE v_slug_articulo VARCHAR(220);
    DECLARE v_tipo_evento_id SMALLINT UNSIGNED;
    DECLARE v_dias_vigencia SMALLINT UNSIGNED DEFAULT 15;

    IF NEW.estatus = 'VISIBLE' THEN
        UPDATE blog_articulos
           SET total_comentarios = total_comentarios + 1
         WHERE articulo_id = NEW.articulo_id;

        SELECT actor_autor_id, titulo, slug_url
          INTO v_autor_articulo, v_titulo_articulo, v_slug_articulo
          FROM blog_articulos
         WHERE articulo_id = NEW.articulo_id;

        -- Notificar al autor si el comentario lo hizo otro usuario
        IF v_autor_articulo <> NEW.actor_comentarista_id THEN
            SELECT tipo_evento_id, dias_vigencia_default
              INTO v_tipo_evento_id, v_dias_vigencia
              FROM notificaciones_tipos_evento
             WHERE codigo_evento = 'BLOG_NUEVO_COMENTARIO'
               AND estatus = 'ACTIVO'
             LIMIT 1;

            IF v_tipo_evento_id IS NOT NULL THEN
                INSERT INTO notificaciones_bandeja (
                    codigo_notificacion, tipo_evento_id, actor_receptor_id, actor_emisor_id,
                    titulo, mensaje, entidad_origen_tipo, entidad_origen_id,
                    url_accion_interna, fecha_inicio_vigencia, fecha_expiracion, estatus_bandeja
                ) VALUES (
                    UUID(),
                    v_tipo_evento_id,
                    v_autor_articulo,
                    NEW.actor_comentarista_id,
                    'Nuevo comentario en tu artículo del Blog',
                    CONCAT('Han comentado tu publicación "', LEFT(v_titulo_articulo, 100), '".'),
                    'BLOG_NOTICIA',
                    NEW.articulo_id,
                    CONCAT('/blog/', v_slug_articulo, '#comentario-', NEW.comentario_id),
                    NOW(),
                    DATE_ADD(NOW(), INTERVAL v_dias_vigencia DAY),
                    'ACTIVA'
                );
            END IF;
        END IF;
    END IF;
END$$

-- Trigger 5: Mantener contador de likes en blog_articulos
CREATE TRIGGER trg_bar_after_insert
AFTER INSERT ON blog_articulos_reacciones
FOR EACH ROW
BEGIN
    IF NEW.estatus = 'ACTIVO' THEN
        UPDATE blog_articulos
           SET total_likes = total_likes + 1
         WHERE articulo_id = NEW.articulo_id;
    END IF;
END$$

CREATE TRIGGER trg_bar_after_update
AFTER UPDATE ON blog_articulos_reacciones
FOR EACH ROW
BEGIN
    IF OLD.estatus = 'ACTIVO' AND NEW.estatus = 'REMOVIDO' THEN
        UPDATE blog_articulos
           SET total_likes = GREATEST(total_likes - 1, 0)
         WHERE articulo_id = NEW.articulo_id;
    ELSEIF OLD.estatus = 'REMOVIDO' AND NEW.estatus = 'ACTIVO' THEN
        UPDATE blog_articulos
           SET total_likes = total_likes + 1
         WHERE articulo_id = NEW.articulo_id;
    END IF;
END$$

-- Trigger 6: Incrementar contador de compartidos
CREATE TRIGGER trg_baco_after_insert
AFTER INSERT ON blog_articulos_compartidos
FOR EACH ROW
BEGIN
    UPDATE blog_articulos
       SET total_compartidos = total_compartidos + 1
     WHERE articulo_id = NEW.articulo_id;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 10. VISTAS SQL PARA EL PANEL PÚBLICO DEL BLOG Y HILO DE COMENTARIOS
-- ----------------------------------------------------------------------------

-- Vista 1: Feed Público del Blog (Resuelve Autor Natural/Jurídico, Categoría y Producto)
CREATE OR REPLACE VIEW vw_blog_panel_publico AS
SELECT 
    ba.articulo_id,
    ba.codigo_articulo,
    ba.tipo_articulo,
    ba.titulo,
    ba.subtitulo,
    ba.slug_url,
    ba.resumen_extracto,
    ba.imagen_portada_url,
    ba.imagen_portada_alt,
    ba.video_embebido_url,
    ba.permite_comentarios,
    ba.es_destacado_comunidad,
    ba.tiempo_lectura_min,
    ba.total_vistas,
    ba.total_likes,
    ba.total_comentarios,
    ba.total_compartidos,
    ba.fecha_publicacion,
    
    -- Categoría y Subespecialidad del Sector Construcción
    ba.categoria_id,
    c.descripcion AS categoria_nombre,
    ba.subespecialidad_id,
    s.descripcion AS subespecialidad_nombre,
    
    -- Producto/Servicio vinculado (Opcional)
    ba.producto_relacionado_id,
    pi.nombre_producto AS producto_relacionado_nombre,
    pi.slug_producto AS producto_relacionado_slug,
    
    -- Perfil Público del Autor (Resuelto 3FN desde clientes_naturales o clientes_juridicos)
    ba.actor_autor_id,
    ac.codigo_publico AS autor_codigo_publico,
    ac.tipo_actor AS autor_tipo,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial
    ) AS autor_nombre_mostrar,
    COALESCE(cn.profesion_oficio, cj.sector_construccion) AS autor_titular_profesional,
    COALESCE(cj.verificado_kyb, 0) AS autor_verificado,
    
    -- Etiquetas concatenadas
    (SELECT GROUP_CONCAT(be.nombre_etiqueta ORDER BY be.nombre_etiqueta SEPARATOR ', ')
       FROM blog_articulos_etiquetas bae
       INNER JOIN blog_etiquetas be ON bae.etiqueta_id = be.etiqueta_id
      WHERE bae.articulo_id = ba.articulo_id
        AND be.estatus = 'ACTIVO') AS etiquetas_lista
FROM blog_articulos ba
INNER JOIN actores_comerciales ac 
    ON ba.actor_autor_id = ac.actor_id
INNER JOIN categoria c 
    ON ba.categoria_id = c.categoria_id
INNER JOIN subespecialidad s 
    ON ba.subespecialidad_id = s.subespecialidad_id
LEFT JOIN productos_inventario pi 
    ON ba.producto_relacionado_id = pi.producto_id
LEFT JOIN clientes_naturales cn 
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj 
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
WHERE ba.estatus = 'PUBLICADO'
  AND ac.estado_comercial = 'ACTIVO';

-- Vista 2: Hilo de Comentarios Visibles con Identidad del Comentarista
CREATE OR REPLACE VIEW vw_blog_comentarios_visibles AS
SELECT 
    bc.comentario_id,
    bc.articulo_id,
    bc.comentario_padre_id,
    bc.contenido_comentario,
    bc.es_comentario_autor,
    bc.total_likes,
    bc.editado,
    bc.creado_en,
    
    -- Datos del Comentarista Registrado
    bc.actor_comentarista_id,
    ac.codigo_publico AS comentarista_codigo_publico,
    ac.tipo_actor AS comentarista_tipo,
    COALESCE(
        CONCAT(cn.nombres, ' ', cn.apellidos),
        cj.nombre_comercial
    ) AS comentarista_nombre,
    COALESCE(cn.profesion_oficio, cj.sector_construccion) AS comentarista_perfil,
    COALESCE(cj.verificado_kyb, 0) AS comentarista_verificado
FROM blog_articulos_comentarios bc
INNER JOIN actores_comerciales ac 
    ON bc.actor_comentarista_id = ac.actor_id
LEFT JOIN clientes_naturales cn 
    ON ac.actor_id = cn.actor_id AND ac.tipo_actor = 'NATURAL'
LEFT JOIN clientes_juridicos cj 
    ON ac.actor_id = cj.actor_id AND ac.tipo_actor = 'JURIDICO'
WHERE bc.estatus = 'VISIBLE'
  AND ac.estado_comercial = 'ACTIVO';

-- ----------------------------------------------------------------------------
-- 11. REGISTRO DE EVENTOS DE BLOG EN CATÁLOGO DE NOTIFICACIONES (ÉPICA 3)
-- ----------------------------------------------------------------------------
INSERT IGNORE INTO notificaciones_tipos_evento 
(codigo_evento, categoria_evento, nombre_evento, titulo_template, cuerpo_template, icono_ui, nivel_prioridad, dias_vigencia_default, permite_respuesta_directa, es_obligatoria)
VALUES
('BLOG_NUEVO_COMENTARIO', 'REPUTACION_RESENAS', 'Nuevo Comentario en Artículo del Blog', 'Nuevo comentario en tu artículo del Blog', '{emisor_nombre} comentó en tu publicación "{titulo_articulo}".', 'message-square', 'NORMAL', 15, TRUE, FALSE),
('BLOG_ARTICULO_COMPARTIDO', 'REPUTACION_RESENAS', 'Artículo del Blog Compartido Contigo', '{emisor_nombre} te recomendó un artículo', 'Te compartieron el artículo "{titulo_articulo}" en el Blog de ConstruGuía.', 'share-2', 'BAJA', 10, TRUE, FALSE);

SET FOREIGN_KEY_CHECKS = 1;