-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO MARKETPLACE (ÉPICA 2)
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, clientes_juridicos,
--              categoria, subespecialidad y sucursales_jur (Sprint 1)
-- DISEÑO: 
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO TÉCNICO: UNIDADES DE MEDIDA (CONSTRUCCIÓN Y FERRETERÍA)
-- ----------------------------------------------------------------------------
CREATE TABLE unidades_medida (
    unidad_medida_id    INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_unidad       VARCHAR(15) NOT NULL UNIQUE COMMENT 'Ej: UND, SACO, M3, M2, TON, KG, GAL, ML',
    descripcion         CHAR(30) NOT NULL COMMENT 'Ej: Unidad, Saco 42.5kg, Metro Cúbico',
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB COMMENT='Catálogo normalizado de unidades de venta para construcción';

-- ----------------------------------------------------------------------------
-- 2. TABLA MAESTRA DE TIENDA: MARKETPLACE_MASTER (1:1 CON CLIENTE JURÍDICO)
-- ----------------------------------------------------------------------------
CREATE TABLE marketplace_master (
    marketplace_id          INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_id                BIGINT UNSIGNED NOT NULL COMMENT 'Solo acepta actores de tipo JURIDICO',
    nombre_tienda           VARCHAR(150) NOT NULL,
    slug_url                VARCHAR(160) NOT NULL UNIQUE COMMENT 'URL amigable ej: /tienda/ferreteria-el-roble',
    eslogan                 VARCHAR(180) NULL,
    politicas_devolucion    TEXT NULL,
    politicas_despacho      TEXT NULL,
    calificacion_promedio   DECIMAL(3, 2) NOT NULL DEFAULT 0.00 COMMENT 'Promedio ponderado 0.00 a 5.00',
    total_ventas_completadas INT UNSIGNED NOT NULL DEFAULT 0,
    total_calificaciones    INT UNSIGNED NOT NULL DEFAULT 0,
    nivel_reputacion        ENUM('NUEVO', 'BRONCE', 'PLATA', 'ORO', 'PLATINO_LIDER') NOT NULL DEFAULT 'NUEVO',
    estatus                 ENUM('ACTIVO', 'INACTIVO', 'EN_REVISION', 'SUSPENDIDO') NOT NULL DEFAULT 'EN_REVISION',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Regla de negocio: Un cliente jurídico puede tener UN SOLO marketplace
    UNIQUE KEY uk_mp_actor_unico (actor_id),

    -- FK directa a clientes_juridicos (garantiza que solo un actor jurídico tenga tienda)
    CONSTRAINT fk_mp_cliente_juridico FOREIGN KEY (actor_id)
        REFERENCES clientes_juridicos (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_mp_estatus_reputacion (estatus, nivel_reputacion, calificacion_promedio DESC)
) ENGINE=InnoDB COMMENT='Cabecera única de Marketplace por Actor Jurídico (ISO 27000 compliant)';

-- Enlace bidireccional con el campo anu_id_marketplace creado en el Sprint 1
ALTER TABLE clientes_juridicos
    ADD CONSTRAINT fk_cj_marketplace_master FOREIGN KEY (anu_id_marketplace)
        REFERENCES marketplace_master (marketplace_id) ON DELETE RESTRICT ON UPDATE CASCADE;

-- ----------------------------------------------------------------------------
-- 3. TABLA FUERTE: PRODUCTOS_INVENTARIO (CATÁLOGO E INVENTARIO DEL ACTOR)
-- ----------------------------------------------------------------------------
CREATE TABLE productos_inventario (
    producto_id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo_producto           ENUM('PRODUCTO', 'SERVICIO') NOT NULL DEFAULT 'PRODUCTO',
    actor_id                BIGINT UNSIGNED NOT NULL COMMENT 'Propietario Jurídico del inventario',
    categoria_id            INT(10) UNSIGNED NOT NULL,
    subespecialidad_id      INT(10) UNSIGNED NOT NULL,
    unidad_medida_id        INT(10) UNSIGNED NOT NULL,
    sku_interno             VARCHAR(60) NOT NULL COMMENT 'Código de inventario del proveedor',
    codigo_ean_upc          VARCHAR(30) NULL COMMENT 'Código de barras estándar internacional',
    nombre_producto         VARCHAR(180) NOT NULL,
    slug_producto           VARCHAR(200) NOT NULL UNIQUE,
    desc_producto           TEXT NOT NULL,
    marca                   VARCHAR(80) NULL,
    modelo_referencia       VARCHAR(80) NULL,
    condicion_producto      ENUM('NUEVO', 'REACONDICIONADO', 'USADO_CERTIFICADO') NOT NULL DEFAULT 'NUEVO',
    tipo_oferta             ENUM('PRODUCTO_FISICO', 'SERVICIO_TECNICO', 'ALQUILER_MAQUINARIA') NOT NULL DEFAULT 'PRODUCTO_FISICO',
    
    -- Precios, Impuestos e Inventario
    precio_dolar            DECIMAL(14, 4) NOT NULL COMMENT 'Precio unitario base en USD',
    precio_oferta_dolar     DECIMAL(14, 4) NULL COMMENT 'Precio promocional vigente en USD',
    aplica_iva              BOOLEAN NOT NULL DEFAULT TRUE,
    cantidad_disp           INT UNSIGNED NOT NULL DEFAULT 0,
    stock_minimo_alerta     INT UNSIGNED NOT NULL DEFAULT 5,
    pedido_minimo           INT UNSIGNED NOT NULL DEFAULT 1,
    
    -- Logística y Dimensiones (Cálculo de flete en obra)
    peso_kg                 DECIMAL(10, 3) NULL,
    requiere_flete_pesado   BOOLEAN NOT NULL DEFAULT FALSE,
    tiempo_despacho_horas   SMALLINT UNSIGNED NOT NULL DEFAULT 24,
    
    -- Métricas y Reputación del Producto
    estrellas               DECIMAL(3, 2) NOT NULL DEFAULT 0.00 COMMENT 'Promedio de 0.00 a 5.00',
    total_resenas           INT UNSIGNED NOT NULL DEFAULT 0,
    total_vendidos          INT UNSIGNED NOT NULL DEFAULT 0,
    
    -- Control de Estatus (ISO 27000 - Sin borrado físico)
    estatus                 ENUM('DISPONIBLE', 'AGOTADO', 'INACTIVO', 'PAUSADO_MODERACION') NOT NULL DEFAULT 'DISPONIBLE',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Restricciones de Integridad y Validación
    UNIQUE KEY uk_prod_actor_sku (actor_id, sku_interno),
    CONSTRAINT chk_prod_precio_positivo CHECK (precio_dolar > 0),
    CONSTRAINT chk_prod_oferta_valida CHECK (precio_oferta_dolar IS NULL OR (precio_oferta_dolar > 0 AND precio_oferta_dolar < precio_dolar)),
    CONSTRAINT chk_prod_estrellas_rango CHECK (estrellas >= 0.00 AND estrellas <= 5.00),

    -- Claves Foráneas
    CONSTRAINT fk_prod_actor_juridico FOREIGN KEY (actor_id)
        REFERENCES clientes_juridicos (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_prod_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_prod_subespecialidad FOREIGN KEY (subespecialidad_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_prod_unidad_medida FOREIGN KEY (unidad_medida_id)
        REFERENCES unidades_medida (unidad_medida_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices optimizados para buscador del Marketplace y filtros facetados
    INDEX idx_prod_busqueda_cat (categoria_id, subespecialidad_id, estatus, precio_dolar),
    INDEX idx_prod_actor_estatus (actor_id, estatus),
    INDEX idx_prod_ranking (estatus, estrellas DESC, total_vendidos DESC),
    FULLTEXT INDEX ft_prod_busqueda_texto (nombre_producto, marca, modelo_referencia)
) ENGINE=InnoDB COMMENT='Tabla fuerte de productos y servicios del inventario de actores jurídicos';

-- ----------------------------------------------------------------------------
-- 4. VITRINA / PUBLICACIÓN EN MARKETPLACE (VINCULA MARKETPLACE + ACTOR + PRODUCTO)
-- ----------------------------------------------------------------------------
CREATE TABLE marketplace_productos (
    marketplace_id          INT(10) UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL COMMENT 'Debe ser actor jurídico dueño del marketplace y producto',
    producto_id             BIGINT UNSIGNED NOT NULL,
    destacado_tienda        BOOLEAN NOT NULL DEFAULT FALSE,
    orden_vitrina           SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    estatus_publicacion     ENUM('PUBLICADO', 'OCULTO', 'REVISION_PENDIENTE') NOT NULL DEFAULT 'PUBLICADO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- PK Compuesta según especificación funcional
    PRIMARY KEY (marketplace_id, actor_id, producto_id),
    UNIQUE KEY uk_mp_prod_unico (producto_id) COMMENT 'Un producto de inventario se publica una sola vez en su tienda',

    -- Integridad Referencial
    CONSTRAINT fk_mpp_marketplace FOREIGN KEY (marketplace_id)
        REFERENCES marketplace_master (marketplace_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_mpp_actor_juridico FOREIGN KEY (actor_id)
        REFERENCES clientes_juridicos (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_mpp_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_mpp_vitrina (marketplace_id, estatus_publicacion, destacado_tienda, orden_vitrina)
) ENGINE=InnoDB COMMENT='Publicación activa de productos dentro del Marketplace del Actor Jurídico';

-- ----------------------------------------------------------------------------
-- 5. TABLA DÉBIL DE PRODUCTOS: COMENTARIOS Y RESEÑAS POR PRODUCTO
-- ----------------------------------------------------------------------------
CREATE TABLE productos_comentarios (
    comentario_id           BIGINT UNSIGNED AUTO_INCREMENT,
    producto_id             BIGINT UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL COMMENT 'Puede ser actor NATURAL o JURIDICO',
    categoria_id            INT(10) UNSIGNED NOT NULL,
    subespecialidad_id      INT(10) UNSIGNED NOT NULL,
    calificacion_estrellas  TINYINT UNSIGNED NOT NULL COMMENT 'Puntuación de 1 a 5 estrellas',
    titulo_comentario       VARCHAR(120) NULL,
    comentario              TEXT NOT NULL,
    compra_verificada       BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE si existe orden pagada en módulo Carrito/Pagos',
    votos_utiles            INT UNSIGNED NOT NULL DEFAULT 0,
    respuesta_vendedor      TEXT NULL,
    fecha_respuesta         TIMESTAMP NULL,
    estatus                 ENUM('VISIBLE', 'OCULTO_MODERACION', 'REPORTADO') NOT NULL DEFAULT 'VISIBLE',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- PK Compuesta (Entidad Débil de productos_inventario)
    PRIMARY KEY (producto_id, comentario_id),
    UNIQUE KEY uk_comentario_id (comentario_id),
    UNIQUE KEY uk_un_comentario_por_actor_prod (producto_id, actor_id) COMMENT 'Evita spam de múltiples reseñas del mismo cliente al mismo producto',

    CONSTRAINT chk_com_estrellas CHECK (calificacion_estrellas BETWEEN 1 AND 5),

    -- Claves Foráneas
    CONSTRAINT fk_com_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_com_actor_autor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_com_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_com_subespecialidad FOREIGN KEY (subespecialidad_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_com_prod_estatus (producto_id, estatus, creado_en DESC),
    INDEX idx_com_actor (actor_id)
) ENGINE=InnoDB COMMENT='Entidad débil de productos_inventario para reseñas y calificaciones';

-- ----------------------------------------------------------------------------
-- 6. TABLAS COMPLEMENTARIAS ESTÁNDAR DE MARKETPLACE (AMAZON / MERCADOLIBRE)
-- ----------------------------------------------------------------------------

-- 6.1 Galería Multimedia del Producto (Aislada de productos_inventario para optimizar I/O)
CREATE TABLE productos_imagenes (
    imagen_id               BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    producto_id             BIGINT UNSIGNED NOT NULL,
    url_imagen              VARCHAR(500) NOT NULL COMMENT 'Ruta en CDN/S3 o endpoint de media',
    es_principal            BOOLEAN NOT NULL DEFAULT FALSE,
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    texto_alt_seo           VARCHAR(150) NULL,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_img_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_img_prod_orden (producto_id, estatus, es_principal DESC, orden_visualizacion)
) ENGINE=InnoDB COMMENT='Galería de imágenes por producto';

-- 6.2 Especificaciones Técnicas Clave-Valor (Ficha técnica de ingeniería/construcción)
CREATE TABLE productos_atributos_tecnicos (
    atributo_id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    producto_id             BIGINT UNSIGNED NOT NULL,
    nombre_atributo         VARCHAR(80) NOT NULL COMMENT 'Ej: Resistencia Compresión, Calibre, Norma Técnica, Color',
    valor_atributo          VARCHAR(150) NOT NULL COMMENT 'Ej: 250 kg/cm2, 1/2 pulgada, COVENIN 1753',
    orden_visualizacion     TINYINT UNSIGNED NOT NULL DEFAULT 1,
    estatus                 ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',

    CONSTRAINT fk_attr_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_prod_atributo (producto_id, nombre_atributo)
) ENGINE=InnoDB COMMENT='Ficha técnica estructurada por producto';

-- 6.3 Inventario por Sucursal Física (Conecta con sucursales_jur del Sprint 1)
CREATE TABLE productos_stock_sucursal (
    producto_id             BIGINT UNSIGNED NOT NULL,
    tipo_identificacion     ENUM('RIF', 'RUC', 'NIT', 'RFC', 'CIF') NOT NULL,
    numero_identificacion   VARCHAR(30) NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL,
    sucursal_id             INT(10) UNSIGNED NOT NULL,
    cantidad_sucursal       INT UNSIGNED NOT NULL DEFAULT 0,
    disponible_retiro_tienda BOOLEAN NOT NULL DEFAULT TRUE,
    actualizado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (producto_id, tipo_identificacion, numero_identificacion, actor_id, sucursal_id),

    CONSTRAINT fk_pss_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pss_sucursal FOREIGN KEY (tipo_identificacion, numero_identificacion, actor_id, sucursal_id)
        REFERENCES sucursales_jur (tipo_identificacion, numero_identificacion, actor_id, sucursal_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Distribución de inventario por sucursal física del cliente jurídico';

-- 6.4 Preguntas y Respuestas Pre-Venta (Q&A estilo MercadoLibre)
CREATE TABLE productos_preguntas (
    pregunta_id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    producto_id             BIGINT UNSIGNED NOT NULL,
    actor_pregunta_id       BIGINT UNSIGNED NOT NULL COMMENT 'Cliente Natural o Jurídico que consulta',
    texto_pregunta          VARCHAR(500) NOT NULL,
    texto_respuesta         VARCHAR(1000) NULL,
    actor_responde_id       BIGINT UNSIGNED NULL COMMENT 'Representante o cuenta jurídica que responde',
    fecha_pregunta          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_respuesta         TIMESTAMP NULL,
    estatus                 ENUM('PENDIENTE', 'RESPONDIDA', 'OCULTA_MODERACION') NOT NULL DEFAULT 'PENDIENTE',

    CONSTRAINT fk_preg_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_preg_actor_pregunta FOREIGN KEY (actor_pregunta_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_preg_actor_responde FOREIGN KEY (actor_responde_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_preg_prod_fecha (producto_id, estatus, fecha_pregunta DESC)
) ENGINE=InnoDB COMMENT='Módulo de preguntas y respuestas públicas en fichas de producto';

-- ----------------------------------------------------------------------------
-- 7. TRIGGERS DE INTEGRIDAD DE NEGOCIO Y RECÁLCULO AUTOMÁTICO DE REPUTACIÓN
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Garantizar que solo un actor con tipo_actor = 'JURIDICO' cree Marketplace
CREATE TRIGGER trg_mp_validar_actor_juridico
BEFORE INSERT ON marketplace_master
FOR EACH ROW
BEGIN
    DECLARE v_tipo_actor VARCHAR(20);
    DECLARE v_estado VARCHAR(20);

    SELECT tipo_actor, estado_comercial
      INTO v_tipo_actor, v_estado
      FROM actores_comerciales
     WHERE actor_id = NEW.actor_id;

    IF v_tipo_actor IS NULL OR v_tipo_actor <> 'JURIDICO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: Solo un actor comercial de tipo JURIDICO puede poseer un Marketplace.';
    END IF;

    IF v_estado = 'SUSPENDIDO' OR v_estado = 'INACTIVO' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE NEGOCIO: El actor jurídico debe estar ACTIVO o EN_VERIFICACION para habilitar su tienda.';
    END IF;
END$$

-- Trigger 2: Validar coherencia de propiedad entre marketplace_master y productos_inventario
CREATE TRIGGER trg_mpp_validar_dueno_producto
BEFORE INSERT ON marketplace_productos
FOR EACH ROW
BEGIN
    DECLARE v_mp_actor BIGINT UNSIGNED;
    DECLARE v_prod_actor BIGINT UNSIGNED;

    SELECT actor_id INTO v_mp_actor FROM marketplace_master WHERE marketplace_id = NEW.marketplace_id;
    SELECT actor_id INTO v_prod_actor FROM productos_inventario WHERE producto_id = NEW.producto_id;

    IF v_mp_actor <> NEW.actor_id OR v_prod_actor <> NEW.actor_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: El producto y el marketplace deben pertenecer al mismo actor jurídico.';
    END IF;
END$$

-- Trigger 3: Actualizar automáticamente el promedio de estrellas en productos_inventario
CREATE TRIGGER trg_com_actualizar_estrellas_insert
AFTER INSERT ON productos_comentarios
FOR EACH ROW
BEGIN
    UPDATE productos_inventario
       SET estrellas = (
               SELECT COALESCE(ROUND(AVG(calificacion_estrellas), 2), 0.00)
                 FROM productos_comentarios
                WHERE producto_id = NEW.producto_id
                  AND estatus = 'VISIBLE'
           ),
           total_resenas = (
               SELECT COUNT(*)
                 FROM productos_comentarios
                WHERE producto_id = NEW.producto_id
                  AND estatus = 'VISIBLE'
           )
     WHERE producto_id = NEW.producto_id;
END$$

DELIMITER ;

SET FOREIGN_KEY_CHECKS = 1;