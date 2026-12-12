-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE NOTICIAS Y NOVEDADES (CMS EDITORIAL)
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- ARQUITECTURA: Módulo autónomo desacoplado (Sin FK a actores ni tablas comerciales)
-- ACCESO: Lectura pública irrestricta (Conectados y No Conectados) / Gestión Admin
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATEGORÍAS EDITORIALES DE NOTICIAS Y NOVEDADES
-- ----------------------------------------------------------------------------
CREATE TABLE noticias_categorias (
    categoria_noticia_id    INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nombre_categoria        VARCHAR(80) NOT NULL,
    slug_categoria          VARCHAR(100) NOT NULL UNIQUE COMMENT 'URL amigable ej: /noticias/innovacion-materiales',
    descripcion             VARCHAR(255) NULL,
    color_badge_hex         VARCHAR(7) NOT NULL DEFAULT '#1E3A8A' COMMENT 'Color de etiqueta visual en UI',
    icono_ui                VARCHAR(40) NULL,
    orden_visualizacion     SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY uk_nc_nombre (nombre_categoria),
    INDEX idx_nc_estatus_orden (estatus, orden_visualizacion ASC)
) ENGINE=InnoDB COMMENT='Secciones editoriales del portal de Noticias y Novedades';

-- ----------------------------------------------------------------------------
-- 2. AUTORES Y REDACTORES EDITORIALES (DESACOPLADO DE ACTORES COMERCIALES)
-- ----------------------------------------------------------------------------
CREATE TABLE noticias_autores_editoriales (
    autor_editorial_id      INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nombre_completo         VARCHAR(120) NOT NULL COMMENT 'Ej: Redacción ConstruGuía, Arq. Carlos Méndez',
    cargo_editorial         VARCHAR(100) NOT NULL DEFAULT 'Redacción Editorial' COMMENT 'Ej: Editor Jefe, Columnista Invitado',
    biografia_corta         VARCHAR(300) NULL,
    avatar_url              VARCHAR(500) NULL,
    email_editorial         VARCHAR(180) NULL,
    red_linkedin_url        VARCHAR(255) NULL,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_nae_estatus (estatus)
) ENGINE=InnoDB COMMENT='Perfiles de redactores y columnistas del módulo de noticias';

-- ----------------------------------------------------------------------------
-- 3. CATÁLOGO DE ETIQUETAS / TAGS (TAXONOMÍA DE TEMAS)
-- ----------------------------------------------------------------------------
CREATE TABLE noticias_etiquetas (
    etiqueta_id             INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nombre_etiqueta         VARCHAR(60) NOT NULL,
    slug_etiqueta           VARCHAR(80) NOT NULL UNIQUE COMMENT 'Ej: cemento-verde, arquitectura-sostenible',
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    UNIQUE KEY uk_ne_nombre (nombre_etiqueta)
) ENGINE=InnoDB COMMENT='Etiquetas temáticas para filtrado y artículos relacionados';

-- ----------------------------------------------------------------------------
-- 4. TABLA MAESTRA: NOTICIAS_ARTICULOS (REPORTAJES, VIDEOS Y NOVEDADES)
-- ----------------------------------------------------------------------------
CREATE TABLE noticias_articulos (
    articulo_id                 BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_articulo             VARCHAR(25) NOT NULL UNIQUE COMMENT 'Código interno ej: ART-2026-000105',
    categoria_noticia_id        INT(10) UNSIGNED NOT NULL,
    autor_editorial_id          INT(10) UNSIGNED NOT NULL,
    
    -- Formato Editorial y Clasificación del Contenido
    tipo_contenido              ENUM(
                                    'NOTICIA',
                                    'REPORTAJE',
                                    'VIDEO_REPORTAJE',
                                    'ENTREVISTA',
                                    'NOVEDAD_PORTAL',
                                    'GUIA_TECNICA'
                                ) NOT NULL DEFAULT 'NOTICIA',
    
    -- Titulares, Resumen y Cuerpo Enriquecido
    titulo                      VARCHAR(200) NOT NULL,
    subtitulo_bajada            VARCHAR(320) NULL COMMENT 'Lead o bajada periodística bajo el titular',
    slug_url                    VARCHAR(220) NOT NULL UNIQUE COMMENT 'URL SEO ej: /noticias/tendencias-construccion-2026',
    resumen_extracto            VARCHAR(500) NOT NULL COMMENT 'Texto mostrado en las tarjetas del panel de noticias',
    contenido_html              LONGTEXT NOT NULL COMMENT 'Cuerpo completo del artículo en HTML sanitizado / Markdown',
    
    -- Multimedia Principal (Imagen de Portada y Video Principal)
    imagen_portada_url          VARCHAR(500) NOT NULL COMMENT 'Imagen principal de la tarjeta y cabecera',
    imagen_portada_alt          VARCHAR(160) NULL,
    pie_foto_portada            VARCHAR(200) NULL,
    video_principal_url         VARCHAR(500) NULL COMMENT 'URL de YouTube/Vimeo/MP4 si es video o reportaje multimedia',
    video_plataforma            ENUM('NINGUNO', 'YOUTUBE', 'VIMEO', 'MP4_CDN') NOT NULL DEFAULT 'NINGUNO',
    video_duracion_segundos     INT UNSIGNED NULL COMMENT 'Duración para mostrar badge ej: 04:35 en la tarjeta',
    
    -- Curaduría del Panel del Landing Page y Destacados
    es_destacado_portada        BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE = Aparece en el Hero/Slider principal del panel',
    orden_destacado             TINYINT UNSIGNED NOT NULL DEFAULT 99 COMMENT '1 = Noticia principal de portada',
    es_ultima_hora              BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE = Muestra cinta/badge de Última Hora',
    permite_compartir           BOOLEAN NOT NULL DEFAULT TRUE,
    
    -- Métricas de Lectura e Interacción Pública (Sin requerir login)
    tiempo_lectura_min          SMALLINT UNSIGNED NOT NULL DEFAULT 3 COMMENT 'Calculado automáticamente según palabras',
    total_vistas                BIGINT UNSIGNED NOT NULL DEFAULT 0,
    total_compartidos           INT UNSIGNED NOT NULL DEFAULT 0,
    
    -- Optimización SEO y Redes Sociales (OpenGraph)
    meta_titulo_seo             VARCHAR(160) NULL,
    meta_descripcion_seo        VARCHAR(300) NULL,
    fuente_externa_nombre       VARCHAR(120) NULL COMMENT 'Crédito si proviene de agencia o medio aliado',
    fuente_externa_url          VARCHAR(500) NULL,
    
    -- Control de Publicación y Ciclo de Vida (ISO 27000 - Sin borrado físico)
    estatus                     ENUM('BORRADOR', 'EN_REVISION', 'PROGRAMADO', 'PUBLICADO', 'ARCHIVADO') NOT NULL DEFAULT 'BORRADOR',
    fecha_publicacion           DATETIME NULL COMMENT 'Fecha y hora visible de publicación al público',
    admin_creador_identificador VARCHAR(100) NOT NULL COMMENT 'Identificador de auditoría del administrador que creó la nota',
    admin_editor_identificador  VARCHAR(100) NULL COMMENT 'Identificador del último administrador que editó la nota',
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Restricciones de Integridad
    CONSTRAINT chk_na_video_coherencia CHECK (
        (video_plataforma = 'NINGUNO' AND video_principal_url IS NULL)
        OR
        (video_plataforma <> 'NINGUNO' AND video_principal_url IS NOT NULL)
    ),

    -- Claves Foráneas (Solo hacia entidades internas del módulo de Noticias)
    CONSTRAINT fk_na_categoria FOREIGN KEY (categoria_noticia_id)
        REFERENCES noticias_categorias (categoria_noticia_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_na_autor FOREIGN KEY (autor_editorial_id)
        REFERENCES noticias_autores_editoriales (autor_editorial_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices optimizados para consultas públicas del Panel de Noticias
    INDEX idx_na_panel_publicado (estatus, fecha_publicacion DESC, es_destacado_portada DESC, orden_destacado ASC),
    INDEX idx_na_categoria_pub (categoria_noticia_id, estatus, fecha_publicacion DESC),
    INDEX idx_na_tipo_pub (tipo_contenido, estatus, fecha_publicacion DESC),
    INDEX idx_na_mas_leidas (estatus, total_vistas DESC, fecha_publicacion DESC),
    FULLTEXT INDEX ft_na_buscador_noticias (titulo, subtitulo_bajada, resumen_extracto, contenido_html)
) ENGINE=InnoDB COMMENT='Artículos, reportajes, videos y novedades del portal ConstruGuía';

-- ----------------------------------------------------------------------------
-- 5. GALERÍA MULTIMEDIA Y ADJUNTOS DEL ARTÍCULO (FOTOS, VIDEOS EXTRA, PDFs)
-- ----------------------------------------------------------------------------
CREATE TABLE noticias_articulos_media (
    media_id                BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    articulo_id             BIGINT UNSIGNED NOT NULL,
    tipo_media              ENUM('IMAGEN_GALERIA', 'VIDEO_EMBEBIDO', 'DOCUMENTO_PDF', 'INFOGRAFIA') NOT NULL DEFAULT 'IMAGEN_GALERIA',
    url_recurso             VARCHAR(500) NOT NULL,
    titulo_recurso          VARCHAR(150) NULL,
    descripcion_pie         VARCHAR(255) NULL,
    orden_visualizacion     SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_nam_articulo FOREIGN KEY (articulo_id)
        REFERENCES noticias_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_nam_articulo_orden (articulo_id, estatus, orden_visualizacion ASC)
) ENGINE=InnoDB COMMENT='Galería de imágenes, videos secundarios y documentos técnicos adjuntos a la noticia';

-- ----------------------------------------------------------------------------
-- 6. RELACIÓN N:M ENTRE ARTÍCULOS Y ETIQUETAS (TAGS)
-- ----------------------------------------------------------------------------
CREATE TABLE noticias_articulos_etiquetas (
    articulo_id             BIGINT UNSIGNED NOT NULL,
    etiqueta_id             INT(10) UNSIGNED NOT NULL,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (articulo_id, etiqueta_id),

    CONSTRAINT fk_nae_articulo FOREIGN KEY (articulo_id)
        REFERENCES noticias_articulos (articulo_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_nae_etiqueta FOREIGN KEY (etiqueta_id)
        REFERENCES noticias_etiquetas (etiqueta_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_nae_etiqueta_art (etiqueta_id, articulo_id)
) ENGINE=InnoDB COMMENT='Relación muchos a muchos entre artículos de noticias y etiquetas temáticas';

-- ----------------------------------------------------------------------------
-- 7. TRIGGERS DE AUTOMATIZACIÓN EDITORIAL Y TIEMPO DE LECTURA
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE TRIGGER trg_na_before_insert
BEFORE INSERT ON noticias_articulos
FOR EACH ROW
BEGIN
    DECLARE v_longitud_texto INT UNSIGNED;

    -- Generar código único de artículo si no se suministra
    IF NEW.codigo_articulo IS NULL OR NEW.codigo_articulo = '' THEN
        SET NEW.codigo_articulo = CONCAT('ART-', YEAR(NOW()), '-', UPPER(LEFT(UUID(), 8)));
    END IF;

    -- Si se crea directamente como PUBLICADO sin fecha, asignar NOW()
    IF NEW.estatus = 'PUBLICADO' AND NEW.fecha_publicacion IS NULL THEN
        SET NEW.fecha_publicacion = NOW();
    END IF;

    -- Estimar tiempo de lectura automáticamente (~1000 caracteres/minuto en español)
    SET v_longitud_texto = CHAR_LENGTH(NEW.contenido_html);
    SET NEW.tiempo_lectura_min = GREATEST(1, CEIL(v_longitud_texto / 1000));
END$$

CREATE TRIGGER trg_na_before_update
BEFORE UPDATE ON noticias_articulos
FOR EACH ROW
BEGIN
    DECLARE v_longitud_texto INT UNSIGNED;

    -- Asignar fecha de publicación automática al pasar a PUBLICADO por primera vez
    IF OLD.estatus <> 'PUBLICADO' AND NEW.estatus = 'PUBLICADO' AND NEW.fecha_publicacion IS NULL THEN
        SET NEW.fecha_publicacion = NOW();
    END IF;

    -- Recalcular tiempo de lectura si cambia el contenido
    IF NEW.contenido_html <> OLD.contenido_html THEN
        SET v_longitud_texto = CHAR_LENGTH(NEW.contenido_html);
        SET NEW.tiempo_lectura_min = GREATEST(1, CEIL(v_longitud_texto / 1000));
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 8. VISTAS SQL PARA EL PANEL DE NOTICIAS DESDE EL LANDING PAGE
-- ----------------------------------------------------------------------------

-- Vista 1: Panel Principal de Noticias y Novedades (Feed completo público)
CREATE OR REPLACE VIEW vw_noticias_panel_principal AS
SELECT 
    a.articulo_id,
    a.codigo_articulo,
    a.tipo_contenido,
    a.titulo,
    a.subtitulo_bajada,
    a.slug_url,
    a.resumen_extracto,
    a.imagen_portada_url,
    a.imagen_portada_alt,
    a.video_principal_url,
    a.video_plataforma,
    a.video_duracion_segundos,
    a.es_destacado_portada,
    a.orden_destacado,
    a.es_ultima_hora,
    a.tiempo_lectura_min,
    a.total_vistas,
    a.total_compartidos,
    a.fecha_publicacion,
    
    -- Datos de la Categoría Editorial
    c.categoria_noticia_id,
    c.nombre_categoria,
    c.slug_categoria,
    c.color_badge_hex,
    c.icono_ui AS categoria_icono,
    
    -- Datos del Autor Editorial
    au.autor_editorial_id,
    au.nombre_completo AS autor_nombre,
    au.cargo_editorial AS autor_cargo,
    au.avatar_url AS autor_avatar_url,
    
    -- Etiquetas concatenadas para renderizado rápido en tarjetas
    (SELECT GROUP_CONCAT(e.nombre_etiqueta ORDER BY e.nombre_etiqueta SEPARATOR ', ')
       FROM noticias_articulos_etiquetas ae
       INNER JOIN noticias_etiquetas e ON ae.etiqueta_id = e.etiqueta_id
      WHERE ae.articulo_id = a.articulo_id
        AND e.estatus = 'ACTIVO') AS etiquetas_lista
FROM noticias_articulos a
INNER JOIN noticias_categorias c 
    ON a.categoria_noticia_id = c.categoria_noticia_id
INNER JOIN noticias_autores_editoriales au 
    ON a.autor_editorial_id = au.autor_editorial_id
WHERE a.estatus = 'PUBLICADO'
  AND c.estatus = 'ACTIVO'
  AND (a.fecha_publicacion IS NULL OR a.fecha_publicacion <= NOW());

-- Vista 2: Bloque Destacado / Hero Banner al abrir el botón Noticias del Landing Page
CREATE OR REPLACE VIEW vw_noticias_destacadas_landing AS
SELECT 
    articulo_id,
    codigo_articulo,
    tipo_contenido,
    titulo,
    subtitulo_bajada,
    slug_url,
    resumen_extracto,
    imagen_portada_url,
    imagen_portada_alt,
    video_principal_url,
    video_plataforma,
    video_duracion_segundos,
    es_ultima_hora,
    orden_destacado,
    tiempo_lectura_min,
    total_vistas,
    fecha_publicacion,
    categoria_noticia_id,
    nombre_categoria,
    slug_categoria,
    color_badge_hex,
    autor_nombre,
    autor_avatar_url
FROM vw_noticias_panel_principal
WHERE es_destacado_portada = TRUE
ORDER BY orden_destacado ASC, fecha_publicacion DESC
LIMIT 6;

-- Vista 3: Menú de Categorías con Contador de Artículos Publicados (Barra de Filtros)
CREATE OR REPLACE VIEW vw_noticias_categorias_conteo AS
SELECT 
    c.categoria_noticia_id,
    c.nombre_categoria,
    c.slug_categoria,
    c.descripcion,
    c.color_badge_hex,
    c.icono_ui,
    c.orden_visualizacion,
    COUNT(a.articulo_id) AS total_articulos_publicados
FROM noticias_categorias c
LEFT JOIN noticias_articulos a 
    ON c.categoria_noticia_id = a.categoria_noticia_id
   AND a.estatus = 'PUBLICADO'
   AND (a.fecha_publicacion IS NULL OR a.fecha_publicacion <= NOW())
WHERE c.estatus = 'ACTIVO'
GROUP BY 
    c.categoria_noticia_id,
    c.nombre_categoria,
    c.slug_categoria,
    c.descripcion,
    c.color_badge_hex,
    c.icono_ui,
    c.orden_visualizacion
ORDER BY c.orden_visualizacion ASC;

-- Vista 4: Ranking de Noticias Más Leídas / Tendencias (Sidebar del Panel)
CREATE OR REPLACE VIEW vw_noticias_mas_leidas AS
SELECT 
    articulo_id,
    tipo_contenido,
    titulo,
    slug_url,
    imagen_portada_url,
    video_plataforma,
    tiempo_lectura_min,
    total_vistas,
    fecha_publicacion,
    nombre_categoria,
    slug_categoria,
    color_badge_hex
FROM vw_noticias_panel_principal
ORDER BY total_vistas DESC, fecha_publicacion DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- 9. EVENTO PROGRAMADO: PUBLICACIÓN AUTOMÁTICA DE NOTICIAS PROGRAMADAS
-- ----------------------------------------------------------------------------
DELIMITER $$

CREATE EVENT IF NOT EXISTS evt_publicar_noticias_programadas
ON SCHEDULE EVERY 5 MINUTE
STARTS CURRENT_TIMESTAMP
DO
BEGIN
    UPDATE noticias_articulos
       SET estatus = 'PUBLICADO'
     WHERE estatus = 'PROGRAMADO'
       AND fecha_publicacion <= NOW();
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 10. DATOS SEMILLA INICIALES (CATEGORÍAS Y AUTOR EDITORIAL BASE)
-- ----------------------------------------------------------------------------
INSERT INTO noticias_categorias 
(nombre_categoria, slug_categoria, descripcion, color_badge_hex, icono_ui, orden_visualizacion)
VALUES
('Sector Construcción', 'sector-construccion', 'Análisis del mercado inmobiliario, obras civiles e infraestructura', '#1E3A8A', 'building-2', 1),
('Innovación y Materiales', 'innovacion-materiales', 'Nuevas tecnologías constructivas, materiales sostenibles y maquinaria', '#047857', 'cpu', 2),
('Normativas y Legal', 'normativas-legal', 'Regulaciones técnicas, permisos municipales y normas COVENIN / ISO', '#B45309', 'scale', 3),
('Arquitectura y Diseño', 'arquitectura-diseno', 'Tendencias arquitectónicas, urbanismo e interiorismo comercial', '#6D28D9', 'compass', 4),
('Novedades ConstruGuía', 'novedades-construguia', 'Nuevas funcionalidades, alianzas y eventos oficiales del portal', '#DC2626', 'megaphone', 5);

INSERT INTO noticias_autores_editoriales 
(nombre_completo, cargo_editorial, biografia_corta, estatus)
VALUES
('Redacción ConstruGuía', 'Equipo Editorial Oficial', 'División de contenidos técnicos, reportajes y actualidad del sector construcción e ingeniería.', 'ACTIVO');

SET FOREIGN_KEY_CHECKS = 1;