CREATE TABLE clientes_naturales ( 
    tipo_documento          ENUM('CEDULA', 'PASAPORTE', 'DNI', 'RUC_NATURAL') NOT NULL,
    numero_documento        INT(10) UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL,
    tipo_perfil             ENUM('PROFESIONAL', 'TECNICO') NOT NULL DEFAULT 'PROFESIONAL',
    numero_documento        VARCHAR(30) NOT NULL,
    password_hash           VARCHAR(255) NOT NULL COMMENT 'Argon2id o Bcrypt',
    nombres                 VARCHAR(100) NOT NULL,
    apellidos               VARCHAR(100) NOT NULL,
    fecha_nacimiento        DATE NULL,
    telefono_movil          VARCHAR(25) NOT NULL,
    telefono_fijo           VARCHAR(25) NOT NULL,
    biografia               VARCHAR(250) NOT NULL,
    foto_perfil             MEDIUMBLOB NULL,
    foto_mime               VARCHAR(50) NULL,
    
    -- Claves Foráneas hacia Catálogos de Especialidad (INT(10) UNSIGNED)
    categoria_id            INT(10) UNSIGNED NOT NULL,
    subespecialidad1_id     INT(10) UNSIGNED NOT NULL,
    subespecialidad2_id     INT(10) UNSIGNED NULL,
    subespecialidad3_id     INT(10) UNSIGNED NULL,
    
    disponibilidad          BOOLEAN NOT NULL DEFAULT TRUE,
    vinculacion             ENUM('INDEPENDIENTE', 'EMPRESA', 'AMBOS') NOT NULL DEFAULT 'INDEPENDIENTE',
    profesion_oficio        VARCHAR(120) NULL COMMENT 'Ej: Ingeniero Civil, Maestro de Obra, Arquitecto',
    
    -- Claves Foráneas hacia Jerarquía Geográfica y Cobertura (INT(10) UNSIGNED)
    pais_id                 INT(10) UNSIGNED NOT NULL,
    estado_id               INT(10) UNSIGNED NOT NULL,
    municipio_id            INT(10) UNSIGNED NOT NULL,
    zona_cobertura_id       INT(10) UNSIGNED NULL,
    
    termino_privacidad      BOOLEAN NOT NULL DEFAULT TRUE,
    experiencia_a           TINYINT UNSIGNED NOT NULL DEFAULT 0,
    id_colegio              VARCHAR(25) NOT NULL,
    
    -- Clave Foránea hacia Modalidad de Servicios (Corregida: sin doble PK)
    modalidad_id            INT(10) UNSIGNED NOT NULL,
    
    empresa_job             VARCHAR(60) NOT NULL,
    cargo_job               VARCHAR(60) NOT NULL,
    
    -- Portafolio de Proyectos (Nombres y Evidencias Antes/Después)
    portafolio_pry1         VARCHAR(60) NULL,
    portafolio_pry2         VARCHAR(60) NULL,
    portafolio_pry3         VARCHAR(60) NULL,
    portafolio_pry1_fa      MEDIUMBLOB NULL,
    portafolio_pry2_fa      MEDIUMBLOB NULL,
    portafolio_pry3_fa      MEDIUMBLOB NULL,
    portafolio_pry1_fd      MEDIUMBLOB NULL,
    portafolio_pry2_fd      MEDIUMBLOB NULL,
    portafolio_pry3_fd      MEDIUMBLOB NULL,
    
    direccion_oficina       VARCHAR(150) NOT NULL,
    correo_e                VARCHAR(254) NOT NULL,
    id_ig                   VARCHAR(40) NULL,
    id_tiktok               VARCHAR(40) NULL,
    id_youtube              VARCHAR(40) NULL,
    id_linkedin             VARCHAR(40) NULL,
    contacto_preferencia    ENUM('LLAMADA', 'WHATSAPP', 'CORREO', 'FORMULARIO') NOT NULL DEFAULT 'WHATSAPP',
    
    -- Tags SEO con validación de prefijo '#'
    tag_seo1                VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    tag_seo2                VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    tag_seo3                VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,

    -- Restricciones de Unicidad y Validación
    UNIQUE KEY uk_cn_documento (tipo_documento, numero_documento),
    UNIQUE KEY uk_cn_correo (correo_e),
    UNIQUE KEY uk_cn_tag_seo1 (tag_seo1),
    UNIQUE KEY uk_cn_tag_seo2 (tag_seo2),
    UNIQUE KEY uk_cn_tag_seo3 (tag_seo3),
    CONSTRAINT chk_tag1_prefijo CHECK (tag_seo1 LIKE '#%'),
    CONSTRAINT chk_tag2_prefijo CHECK (tag_seo2 IS NULL OR tag_seo2 LIKE '#%'),
    CONSTRAINT chk_tag3_prefijo CHECK (tag_seo3 IS NULL OR tag_seo3 LIKE '#%'),

    -- Definición de Claves Foráneas (Integridad Referencial Estricta)
    CONSTRAINT fk_cn_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_subesp1 FOREIGN KEY (subespecialidad1_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_subesp2 FOREIGN KEY (subespecialidad2_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_subesp3 FOREIGN KEY (subespecialidad3_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_zona_cobertura FOREIGN KEY (zona_cobertura_id)
        REFERENCES zonas_cobertura (zona_cobertura_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cn_modalidad FOREIGN KEY (modalidad_id)
        REFERENCES modalidad_servicios (modalidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices compuestos para búsquedas filtradas del Marketplace/Directorio
    INDEX idx_cn_ubicacion (pais_id, estado_id, municipio_id, disponibilidad),
    INDEX idx_cn_especialidad (categoria_id, subespecialidad1_id, tipo_perfil)
    PRIMARY KEY (tipo_documento, numero_documento, actor_id)
) ENGINE=InnoDB COMMENT='Detalle de clientes persona natural con catálogos normalizados';