-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULO DE FAVORITOS Y LISTAS DE SEGUIMIENTO (ÉPICA 4)
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- INTEGRACIÓN: Enlazado con actores_comerciales, planes_afiliacion,
--              productos_inventario y notificaciones_bandeja
-- DISEÑO: Isabela Durán - Principal DBA & Database Architect
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CONFIGURACIÓN GLOBAL DE REGLAS DE FAVORITOS (PARÁMETROS DE SISTEMA)  ESTE CRUD LO ACTUALIZA ADM DE APP
-- ----------------------------------------------------------------------------
CREATE TABLE favoritos_reglas_sistema (
    regla_id                    TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    max_listas_plan_gratis      SMALLINT UNSIGNED NOT NULL DEFAULT 3 COMMENT 'Límite de listas personalizadas en plan gratuito',
    max_listas_plan_pago        SMALLINT UNSIGNED NOT NULL DEFAULT 50 COMMENT 'Límite de listas en planes pagos',
    max_items_por_lista         INT UNSIGNED NOT NULL DEFAULT 200 COMMENT 'Máximo de productos/servicios por lista',
    porcentaje_min_bajada_precio DECIMAL(5, 2) NOT NULL DEFAULT 5.00 COMMENT '% mínimo de descuento para disparar notificación',
    dias_retencion_inactivos    SMALLINT UNSIGNED NOT NULL DEFAULT 365 COMMENT 'Días antes de archivar favoritos sin interacción',
    permitir_listas_compartidas BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Habilita compartir lista de materiales por enlace',
    estatus                     ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB COMMENT='Parámetros globales del comportamiento del módulo de favoritos';

-- ----------------------------------------------------------------------------
-- 2. CONFIGURACIÓN DE COMPORTAMIENTO POR ACTOR (PREFERENCIAS DE FAVORITOS) ESTE CRUD LO ACTUALIZA EL USUARIO
-- ----------------------------------------------------------------------------
CREATE TABLE favoritos_configuracion_actor (
    actor_id                    BIGINT UNSIGNED PRIMARY KEY,
    alertar_bajada_precio       BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Dispara MP_BAJADA_PRECIO_FAVORITO al bajar precio',
    porcentaje_descuento_alerta DECIMAL(5, 2) NOT NULL DEFAULT 5.00 COMMENT 'Umbral personalizado de descuento (%)',
    alertar_reposicion_stock    BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Avisar cuando un favorito AGOTADO vuelve a DISPONIBLE',
    alertar_pocas_unidades      BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Avisar cuando quedan <= stock_minimo_alerta',
    lista_defecto_privada       BOOLEAN NOT NULL DEFAULT TRUE,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT chk_fca_porcentaje CHECK (porcentaje_descuento_alerta >= 1.00 AND porcentaje_descuento_alerta <= 90.00),
    CONSTRAINT fk_fca_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Configuración personalizada de alertas y comportamiento de favoritos por actor';

-- ----------------------------------------------------------------------------
-- 3. LISTAS DE FAVORITOS / CARPETAS DE PROYECTO (ESTÁNDAR AMAZON / MELI) Este se crea automaticamente cuando se registra un usuario, todo usuario natural o juridico
debe tener su regostro en esta tabla... se ejecuta una unica vez solo cuando el regostro se completa
-- ----------------------------------------------------------------------------
CREATE TABLE favoritos_listas (
    lista_id                    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_id                    BIGINT UNSIGNED NOT NULL COMMENT 'Cliente Natural o Jurídico propietario',
    nombre_lista                VARCHAR(100) NOT NULL COMMENT 'Ej: Mis Favoritos, Obra Residencial Los Palos Grandes',
    descripcion_lista           VARCHAR(255) NULL,
    es_lista_default            BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'TRUE = Lista principal donde cae el clic rápido al corazón',
    visibilidad                 ENUM('PRIVADA', 'COMPARTIDA_ENLACE') NOT NULL DEFAULT 'PRIVADA',
    codigo_compartir            CHAR(36) NULL UNIQUE COMMENT 'UUID v4 para compartir presupuesto/lista de materiales',
    total_items_activos         INT UNSIGNED NOT NULL DEFAULT 0,
    estatus                     ENUM('ACTIVO', 'ARCHIVADO') NOT NULL DEFAULT 'ACTIVO',
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    UNIQUE KEY uk_fav_lista_nombre (actor_id, nombre_lista),
    CONSTRAINT fk_fl_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_fl_actor_estatus (actor_id, estatus, es_lista_default DESC)
) ENGINE=InnoDB COMMENT='Listas de favoritos y carpetas por proyecto de construcción';

-- ----------------------------------------------------------------------------
-- 4. ÍTEMS MARCADOS COMO FAVORITOS (CORAZÓN EN PRODUCTOS Y SERVICIOS) Esta lista se llena cada ves que el usuario presiona corazoncito en algun producto
-- ----------------------------------------------------------------------------
CREATE TABLE favoritos_items (
    favorito_id                 BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    lista_id                    BIGINT UNSIGNED NOT NULL,
    actor_id                    BIGINT UNSIGNED NOT NULL COMMENT 'Desnormalización controlada para validar unicidad global por actor',
    producto_id                 BIGINT UNSIGNED NOT NULL COMMENT 'Producto o Servicio de productos_inventario',
    
    -- Snapshot comercial al momento de marcar el corazón (Comparativa estilo Amazon/eBay)
    precio_guardado_dolar       DECIMAL(14, 4) NOT NULL COMMENT 'Precio vigente USD cuando el usuario presionó el corazón',
    cantidad_deseada            INT UNSIGNED NOT NULL DEFAULT 1 COMMENT 'Cantidad estimada para cálculo de presupuesto de obra',
    nota_personal               VARCHAR(250) NULL COMMENT 'Ej: Cotizar para etapa de plomería piso 2',
    prioridad                   ENUM('BAJA', 'MEDIA', 'ALTA') NOT NULL DEFAULT 'MEDIA',
    
    -- Control de Ciclo de Vida y Analítica (ISO 27000 - Sin borrado físico)
    estatus                     ENUM('ACTIVO', 'REMOVIDO') NOT NULL DEFAULT 'ACTIVO',
    veces_guardado              SMALLINT UNSIGNED NOT NULL DEFAULT 1 COMMENT 'Contador de reactivaciones del corazón',
    ultima_alerta_precio_en     DATETIME NULL COMMENT 'Evita spam de notificaciones repetidas por el mismo descuento',
    creado_en                   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_remocion              TIMESTAMP NULL,
    actualizado_en              TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Un actor no puede tener duplicado el mismo producto en la misma lista
    UNIQUE KEY uk_fav_lista_producto (lista_id, producto_id),
    -- Índice rápido para pintar el corazón rojo/activo al navegar el catálogo
    UNIQUE KEY uk_fav_actor_producto (actor_id, producto_id),

    CONSTRAINT chk_fav_cantidad CHECK (cantidad_deseada >= 1),

    -- Claves Foráneas
    CONSTRAINT fk_fi_lista FOREIGN KEY (lista_id)
        REFERENCES favoritos_listas (lista_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_fi_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_fi_producto FOREIGN KEY (producto_id)
        REFERENCES productos_inventario (producto_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices para disparadores de alertas de precio/stock y consulta de panel
    INDEX idx_fi_actor_activo (actor_id, estatus, creado_en DESC),
    INDEX idx_fi_producto_activo (producto_id, estatus, precio_guardado_dolar)
) ENGINE=InnoDB COMMENT='Registro de productos y servicios marcados como favoritos por los usuarios';

-- ----------------------------------------------------------------------------
-- 5. VISTA DE PANEL DE FAVORITOS (CON VARIACIÓN DE PRECIO Y DISPONIBILIDAD) y Esta es la vista que se esta detras del panel que aparece cuando el usuario presiona
el icono de favoritos... el icono debe estar inabilitado para usuarios de APP inacivo,
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_favoritos_panel_actor AS
SELECT 
    fi.favorito_id,
    fi.actor_id,
    fi.lista_id,
    fl.nombre_lista,
    fl.es_lista_default,
    fi.producto_id,
    pi.tipo_producto,
    pi.nombre_producto,
    pi.slug_producto,
    pi.marca,
    pi.estatus AS estatus_producto,
    pi.cantidad_disp,
    pi.estrellas,
    
    -- Comparativa de precios (Precio al guardar vs Precio actual)
    fi.precio_guardado_dolar,
    COALESCE(pi.precio_oferta_dolar, pi.precio_dolar) AS precio_actual_dolar,
    ROUND(
        ((fi.precio_guardado_dolar - COALESCE(pi.precio_oferta_dolar, pi.precio_dolar)) / fi.precio_guardado_dolar) * 100,
        2
    ) AS porcentaje_ahorro,
    
    -- Datos de la tienda vendedora
    mm.marketplace_id,
    mm.nombre_tienda,
    mm.slug_url AS slug_tienda,
    
    -- Imagen principal del producto
    (SELECT url_imagen 
       FROM productos_imagenes img 
      WHERE img.producto_id = pi.producto_id 
        AND img.estatus = 'ACTIVO' 
      ORDER BY img.es_principal DESC, img.orden_visualizacion ASC 
      LIMIT 1) AS url_imagen_principal,
      
    fi.cantidad_deseada,
    fi.nota_personal,
    fi.prioridad,
    fi.creado_en AS guardado_en
FROM favoritos_items fi
INNER JOIN favoritos_listas fl 
    ON fi.lista_id = fl.lista_id
INNER JOIN productos_inventario pi 
    ON fi.producto_id = pi.producto_id
INNER JOIN marketplace_master mm 
    ON pi.actor_id = mm.actor_id
WHERE fi.estatus = 'ACTIVO'
  AND fl.estatus = 'ACTIVO';

-- ----------------------------------------------------------------------------
-- 6. TRIGGERS DE INTEGRIDAD, CONTADORES Y CONEXIÓN CON NOTIFICACIONES
-- ----------------------------------------------------------------------------
DELIMITER $$

-- Trigger 1: Garantizar que lista_id pertenezca al mismo actor_id y mantener contador
CREATE TRIGGER trg_fi_before_insert
BEFORE INSERT ON favoritos_items
FOR EACH ROW
BEGIN
    DECLARE v_lista_actor BIGINT UNSIGNED;
    DECLARE v_precio_actual DECIMAL(14, 4);

    SELECT actor_id INTO v_lista_actor
      FROM favoritos_listas
     WHERE lista_id = NEW.lista_id;

    IF v_lista_actor IS NULL OR v_lista_actor <> NEW.actor_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ERROR DE INTEGRIDAD: La lista de favoritos no pertenece al actor indicado.';
    END IF;

    -- Captura automática del precio vigente si el backend envía 0 o NULL
    IF NEW.precio_guardado_dolar IS NULL OR NEW.precio_guardado_dolar <= 0 THEN
        SELECT COALESCE(precio_oferta_dolar, precio_dolar)
          INTO v_precio_actual
          FROM productos_inventario
         WHERE producto_id = NEW.producto_id;

        SET NEW.precio_guardado_dolar = v_precio_actual;
    END IF;
END$$

-- Trigger 2: Incrementar contador de ítems activos en favoritos_listas
CREATE TRIGGER trg_fi_after_insert
AFTER INSERT ON favoritos_items
FOR EACH ROW
BEGIN
    IF NEW.estatus = 'ACTIVO' THEN
        UPDATE favoritos_listas
           SET total_items_activos = total_items_activos + 1
         WHERE lista_id = NEW.lista_id;
    END IF;
END$$

-- Trigger 3: Actualizar contador al marcar/desmarcar el corazón (ACTIVO <-> REMOVIDO)
CREATE TRIGGER trg_fi_after_update
AFTER UPDATE ON favoritos_items
FOR EACH ROW
BEGIN
    IF OLD.estatus = 'ACTIVO' AND NEW.estatus = 'REMOVIDO' THEN
        UPDATE favoritos_listas
           SET total_items_activos = GREATEST(total_items_activos - 1, 0)
         WHERE lista_id = NEW.lista_id;
    ELSEIF OLD.estatus = 'REMOVIDO' AND NEW.estatus = 'ACTIVO' THEN
        UPDATE favoritos_listas
           SET total_items_activos = total_items_activos + 1
         WHERE lista_id = NEW.lista_id;
    END IF;
END$$

-- Trigger 4: Disparar Notificación automática (Épica 3) cuando baja el precio de un favorito
CREATE TRIGGER trg_prod_notificar_bajada_precio_favoritos
AFTER UPDATE ON productos_inventario
FOR EACH ROW
BEGIN
    DECLARE v_precio_anterior DECIMAL(14, 4);
    DECLARE v_precio_nuevo DECIMAL(14, 4);
    DECLARE v_tipo_evento_id SMALLINT UNSIGNED;
    DECLARE v_dias_vigencia SMALLINT UNSIGNED;

    SET v_precio_anterior = COALESCE(OLD.precio_oferta_dolar, OLD.precio_dolar);
    SET v_precio_nuevo    = COALESCE(NEW.precio_oferta_dolar, NEW.precio_dolar);

    -- Solo actuar si el producto está DISPONIBLE y el precio disminuyó
    IF NEW.estatus = 'DISPONIBLE' AND v_precio_nuevo < v_precio_anterior THEN
        SELECT tipo_evento_id, dias_vigencia_default
          INTO v_tipo_evento_id, v_dias_vigencia
          FROM notificaciones_tipos_evento
         WHERE codigo_evento = 'MP_BAJADA_PRECIO_FAVORITO'
           AND estatus = 'ACTIVO'
         LIMIT 1;

        IF v_tipo_evento_id IS NOT NULL THEN
            INSERT INTO notificaciones_bandeja (
                codigo_notificacion,
                tipo_evento_id,
                actor_receptor_id,
                actor_emisor_id,
                titulo,
                mensaje,
                entidad_origen_tipo,
                entidad_origen_id,
                url_accion_interna,
                metadata_json,
                fecha_inicio_vigencia,
                fecha_expiracion,
                estatus_bandeja
            )
            SELECT 
                UUID(),
                v_tipo_evento_id,
                fi.actor_id,
                NEW.actor_id,
                CONCAT('¡Bajó de precio ', LEFT(NEW.nombre_producto, 90), '!'),
                CONCAT('Uno de tus productos favoritos bajó de $', ROUND(v_precio_anterior, 2), ' a $', ROUND(v_precio_nuevo, 2), ' USD.'),
                'PRODUCTO',
                NEW.producto_id,
                CONCAT('/producto/', NEW.slug_producto),
                JSON_OBJECT(
                    'producto_id', NEW.producto_id,
                    'precio_anterior', v_precio_anterior,
                    'precio_nuevo', v_precio_nuevo
                ),
                NOW(),
                DATE_ADD(NOW(), INTERVAL v_dias_vigencia DAY),
                'ACTIVA'
            FROM favoritos_items fi
            LEFT JOIN favoritos_configuracion_actor fca 
                ON fi.actor_id = fca.actor_id
            WHERE fi.producto_id = NEW.producto_id
              AND fi.estatus = 'ACTIVO'
              AND COALESCE(fca.alertar_bajada_precio, TRUE) = TRUE
              AND (((v_precio_anterior - v_precio_nuevo) / v_precio_anterior) * 100) >= COALESCE(fca.porcentaje_descuento_alerta, 5.00)
              AND (fi.ultima_alerta_precio_en IS NULL OR fi.ultima_alerta_precio_en < DATE_SUB(NOW(), INTERVAL 24 HOUR));
        END IF;
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- 7. DATOS SEMILLA DE CONFIGURACIÓN GLOBAL DE FAVORITOS
-- ----------------------------------------------------------------------------
INSERT INTO favoritos_reglas_sistema (
    max_listas_plan_gratis,
    max_listas_plan_pago,
    max_items_por_lista,
    porcentaje_min_bajada_precio,
    dias_retencion_inactivos,
    permitir_listas_compartidas,
    estatus
) VALUES (3, 50, 200, 5.00, 365, TRUE, 'ACTIVO');

SET FOREIGN_KEY_CHECKS = 1;