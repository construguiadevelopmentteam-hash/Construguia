-- ============================================================================
-- PROYECTO: CONSTRUGUIA - MÓDULOS DE SEGURIDAD, RBAC, PLANES Y AUTENTICACIÓN
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- DISEÑO: 
-- ============================================================================

CREATE DATABASE IF NOT EXISTS construguia_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. NÚCLEO DE IDENTIDAD Y SUJETOS COMERCIALES (PATRÓN SUPERTIPO / SUBTIPO)
-- ----------------------------------------------------------------------------

-- Supertipo que unifica a cualquier entidad con capacidad comercial en el portal.
-- Permite que futuros módulos (Marketplace, Carrito, Pagos) apunten a actor_id.


-- AQUI RELACIONAR CON PEESONA JURIDICA Y SU FK
-- VER SI LAS TABLAS QUE LLAMAN LOS FK EXISTEN SI NO CREARLAS

CREATE TABLE actores_comerciales (
    actor_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo_actor          ENUM('NATURAL', 'JURIDICO', 'USUARIO_APP') NOT NULL,
    codigo_publico      CHAR(36) NOT NULL UNIQUE COMMENT 'UUID v4 expuesto en URLs/APIs',
    estado_comercial    ENUM('ACTIVO', 'SUSPENDIDO', 'EN_VERIFICACION', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_actores_tipo_estado (tipo_actor, estado_comercial)
) ENGINE=InnoDB COMMENT='Supertipo comercial para normalizar relaciones con Marketplace y Pagos';

-- Subtipo: Clientes Personas Naturales

-- Tablas foraneas

-- ============================================================================
-- PROYECTO: CONSTRUGUIA - CATÁLOGOS FORÁNEOS Y CLIENTES NATURALES
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- DISEÑO:  
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. ENTIDAD PRINCIPAL: CATEGORIA
-- ----------------------------------------------------------------------------
CREATE TABLE categoria (
    categoria_id        INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uk_categoria_desc (descripcion)
) ENGINE=InnoDB COMMENT='Entidad principal de categorías del sector construcción';

-- ----------------------------------------------------------------------------
-- 2. ENTIDAD DÉBIL DE CATEGORIA: SUBESPECIALIDAD
-- ----------------------------------------------------------------------------
CREATE TABLE subespecialidad (
    subespecialidad_id  INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    categoria_id        INT(10) UNSIGNED NOT NULL,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_subesp_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_subesp_cat_desc (categoria_id, descripcion)
) ENGINE=InnoDB COMMENT='Entidad débil dependiente de CATEGORIA';

-- ----------------------------------------------------------------------------
-- 3. ENTIDAD PRINCIPAL: PAIS (195 países del mundo en ENUM + descripcion CHAR(30))
-- ----------------------------------------------------------------------------
CREATE TABLE pais (
    pais_id             INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    nombre_pais         ENUM(
        'Afganistán','Albania','Alemania','Andorra','Angola','Antigua y Barbuda','Arabia Saudita',
        'Argelia','Argentina','Armenia','Australia','Austria','Azerbaiyán','Bahamas','Bangladés',
        'Barbados','Baréin','Bélgica','Belice','Benín','Bielorrusia','Birmania','Bolivia',
        'Bosnia y Herzegovina','Botsuana','Brasil','Brunéi','Bulgaria','Burkina Faso','Burundi',
        'Bután','Cabo Verde','Camboya','Camerún','Canadá','Catar','Chad','Chile','China','Chipre',
        'Ciudad del Vaticano','Colombia','Comoras','Corea del Norte','Corea del Sur','Costa de Marfil',
        'Costa Rica','Croacia','Cuba','Dinamarca','Dominica','Ecuador','Egipto','El Salvador',
        'Emiratos Árabes Unidos','Eritrea','Eslovaquia','Eslovenia','España','Estados Unidos','Estonia',
        'Esuatini','Etiopía','Filipinas','Finlandia','Fiyi','Francia','Gabón','Gambia','Georgia',
        'Ghana','Granada','Grecia','Guatemala','Guinea','Guinea-Bisáu','Guinea Ecuatorial','Guyana',
        'Haití','Honduras','Hungría','India','Indonesia','Irak','Irán','Irlanda','Islandia',
        'Islas Marshall','Islas Salomón','Israel','Italia','Jamaica','Japón','Jordania','Kazajistán',
        'Kenia','Kirguistán','Kiribati','Kuwait','Laos','Lesoto','Letonia','Líbano','Liberia','Libia',
        'Liechtenstein','Lituania','Luxemburgo','Macedonia del Norte','Madagascar','Malasia','Malaui',
        'Maldivas','Malí','Malta','Marruecos','Mauricio','Mauritania','México','Micronesia','Moldavia',
        'Mónaco','Mongolia','Montenegro','Mozambique','Namibia','Nauru','Nepal','Nicaragua','Níger',
        'Nigeria','Noruega','Nueva Zelanda','Omán','Países Bajos','Pakistán','Palaos','Palestina',
        'Panamá','Papúa Nueva Guinea','Paraguay','Perú','Polonia','Portugal','Reino Unido',
        'República Centroafricana','República Checa','República del Congo','República Democrática del Congo',
        'República Dominicana','Ruanda','Rumania','Rusia','Samoa','San Cristóbal y Nieves','San Marino',
        'San Vicente y las Granadinas','Santa Lucía','Santo Tomé y Príncipe','Senegal','Serbia',
        'Seychelles','Sierra Leona','Singapur','Siria','Somalia','Sri Lanka','Sudáfrica','Sudán',
        'Sudán del Sur','Suecia','Suiza','Surinam','Tailandia','Tanzania','Tayikistán','Timor Oriental',
        'Togo','Tonga','Trinidad y Tobago','Túnez','Turkmenistán','Turquía','Tuvalu','Ucrania',
        'Uganda','Uruguay','Uzbekistán','Vanuatu','Venezuela','Vietnam','Yemen','Yibuti','Zambia','Zimbabue'
    ) NOT NULL,
    descripcion         CHAR(30) NOT NULL COMMENT 'Nombre corto o código ISO descriptivo',
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uk_pais_nombre (nombre_pais)
) ENGINE=InnoDB COMMENT='Entidad principal de países del mundo';

-- ----------------------------------------------------------------------------
-- 4. ENTIDAD DÉBIL DE PAIS: ESTADO
-- ----------------------------------------------------------------------------
CREATE TABLE estado (
    estado_id           INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    pais_id             INT(10) UNSIGNED NOT NULL,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_estado_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_estado_pais_desc (pais_id, descripcion)
) ENGINE=InnoDB COMMENT='Entidad débil dependiente de PAIS';

-- ----------------------------------------------------------------------------
-- 5. ENTIDAD DÉBIL DE ESTADO: MUNICIPIO
-- ----------------------------------------------------------------------------
CREATE TABLE municipio (
    municipio_id        INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    estado_id           INT(10) UNSIGNED NOT NULL,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_municipio_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_municipio_est_desc (estado_id, descripcion)
) ENGINE=InnoDB COMMENT='Entidad débil dependiente de ESTADO';

-- ----------------------------------------------------------------------------
-- 6. CATÁLOGO: ZONAS_COBERTURA
-- ----------------------------------------------------------------------------
CREATE TABLE zonas_cobertura (
    zona_cobertura_id   INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uk_zona_desc (descripcion)
) ENGINE=InnoDB COMMENT='Catálogo de alcance geográfico o zonas de cobertura';

-- ----------------------------------------------------------------------------
-- 7. CATÁLOGO: MODALIDAD_SERVICIOS
-- ----------------------------------------------------------------------------
CREATE TABLE modalidad_servicios (
    modalidad_id        INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uk_modalidad_desc (descripcion)
) ENGINE=InnoDB COMMENT='Catálogo de modalidades de prestación de servicios (Presencial, Remoto, Obra, etc.)';


-- ----------------------------------------------------------------------------
-- 8. TABLA MAESTRA REGENERADA: CLIENTES_NATURALES (CON INTEGRIDAD REFERENCIAL)
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS clientes_naturales;

CREATE TABLE clientes_naturales ( 
    tipo_documento          ENUM('CEDULA', 'PASAPORTE', 'DNI', 'RUC_NATURAL') NOT NULL,
    numero_documento        INT(10) UNSIGNED NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL,
    tipo_perfil             ENUM('PROFESIONAL', 'TECNICO') NOT NULL DEFAULT 'PROFESIONAL',
    numero_documento        VARCHAR(30) NOT NULL,  -- Numero de colegio de arquitecto o ingeniro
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
    experiencia_a           TINYINT UNSIGNED NOT NULL DEFAULT 0,  -- anos de experiencia en su carrera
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
    img_publicidad_crud             MEDIUMBLOB NULL -- Este campo almacena la publicidad (video o imagen) que se muestra en el CRUD de este usuario, si es NULL se muestra una publicidad de cosntruguia
    img_publicidad_directorio             MEDIUMBLOB NULL -- Este campo almacena la publicidad (video o imagen) que se muestra en el CRUD de este usuario, si es NULL se muestra una publicidad de cosntruguia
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

SET FOREIGN_KEY_CHECKS = 1;

-- Subtipo: Clientes Personas Jurídicas (Empresas constructoras, ferreterías, etc.)

DROP TABLE IF EXISTS clientes_juridicos;

CREATE TABLE clientes_juridicos (
    tipo_identificacion     ENUM('RIF', 'RUC', 'NIT', 'RFC', 'CIF') NOT NULL,
    numero_identificacion   VARCHAR(30) NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL,
    password_hash           VARCHAR(255) NULL COMMENT 'Opcional: la autenticación principal reside en tabla usuarios',
    razon_social            VARCHAR(180) NOT NULL,
    nombre_comercial        VARCHAR(180) NOT NULL,
    telefono_corporativo    VARCHAR(25) NOT NULL,
    
    -- Clave Foránea hacia TIPO_COMERCIO (INT(10) UNSIGNED)
    tipo_comercio_id        INT(10) UNSIGNED NOT NULL,
    
    logotipo                MEDIUMBLOB NULL,
    resena_corp             VARCHAR(255) NULL,
    
    -- Claves Foráneas hacia Catálogos de Especialidad (Ya creados)
    categoria_id            INT(10) UNSIGNED NOT NULL,
    subespecialidad1_id     INT(10) UNSIGNED NOT NULL,
    subespecialidad2_id     INT(10) UNSIGNED NULL,
    subespecialidad3_id     INT(10) UNSIGNED NULL,
    
    -- Tags SEO con validación de prefijo '#'
    tag_seo1                VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    tag_seo2                VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    tag_seo3                VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    
    -- Claves Foráneas hacia Jerarquía Geográfica y Cobertura (Ya creados)
    pais_id                 INT(10) UNSIGNED NOT NULL,
    estado_id               INT(10) UNSIGNED NOT NULL,
    municipio_id            INT(10) UNSIGNED NOT NULL,
    zona_cobertura_id       INT(10) UNSIGNED NULL,
    
    direccion_oficina       VARCHAR(150) NOT NULL,
    termino_privacidad      BOOLEAN NOT NULL DEFAULT TRUE,
    
    -- Redes Sociales Corporativas
    id_ig                   VARCHAR(40) NULL,
    id_tiktok               VARCHAR(40) NULL,
    id_youtube              VARCHAR(40) NULL,
    img_publicidad_crud             MEDIUMBLOB NULL -- Este campo almacena la publicidad (video o imagen) que se muestra en el CRUD de este usuario, si es NULL se muestra una publicidad de cosntruguia
    img_publicidad_directorio             MEDIUMBLOB NULL -- Este campo almacena la publicidad (video o imagen) que se muestra en el CRUD de este usuario, si es NULL se muestra una publicidad de cosntruguia
    id_linkedin             VARCHAR(40) NULL,
    
    -- Perfil Anunciante / Tienda Oficial
    anunciante              BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Si es TRUE, exige completar los campos anu_*',
    anu_banner              MEDIUMBLOB NULL,
    anu_tipo_emp_id         INT(10) UNSIGNED NULL,
    anu_ano_fund            SMALLINT UNSIGNED NULL COMMENT 'Año de fundación (ej. 1998)',
    anu_ano_func            SMALLINT UNSIGNED NULL COMMENT 'Años de funcionamiento o año inicio operaciones',
    anu_certificaciones     VARCHAR(150) NULL,
    anu_id_marketplace      INT(10) UNSIGNED NULL COMMENT 'Enlace futuro hacia market_place_master',
    anu_modalidad_aten      ENUM(
                                'Venta al mayor / Venta al detal',
                                'Despacho / Entrega a domicilio o en obra',
                                'Retiro en tienda / almacén',
                                'Cotizaciones a medida / Licitaciones o proyectos corporativos',
                                'Alquiler / Servicio técnico / Instalación'
                            ) NULL,
    anu_persona_contacto    VARCHAR(60) NULL,
    anu_hora_aten_desde     TIME NULL,
    anu_hora_aten_hasta     TIME NULL,
    anu_notificaciones      BOOLEAN NOT NULL DEFAULT FALSE,
    
    sitio_web               VARCHAR(255) NULL,
    correo_e                VARCHAR(15) NOT NULL,
    sector_construccion     VARCHAR(100) NULL COMMENT 'Ej: Materiales, Maquinaria, Consultoría',
    verificado_kyb          TINYINT(1) NOT NULL DEFAULT 0 COMMENT 'Know Your Business validado',

    -- Clave Primaria Compuesta y Claves Únicas
    PRIMARY KEY (tipo_identificacion, numero_identificacion, actor_id),
    UNIQUE KEY uk_cj_identificacion (tipo_identificacion, numero_identificacion),
    UNIQUE KEY uk_cj_actor (actor_id),
    UNIQUE KEY uk_cj_tag_seo1 (tag_seo1),
    UNIQUE KEY uk_cj_tag_seo2 (tag_seo2),
    UNIQUE KEY uk_cj_tag_seo3 (tag_seo3),

    -- Reglas de Validación (CHECK Constraints)
    CONSTRAINT chk_cj_tag1_prefijo CHECK (tag_seo1 LIKE '#%'),
    CONSTRAINT chk_cj_tag2_prefijo CHECK (tag_seo2 IS NULL OR tag_seo2 LIKE '#%'),
    CONSTRAINT chk_cj_tag3_prefijo CHECK (tag_seo3 IS NULL OR tag_seo3 LIKE '#%'),
    CONSTRAINT chk_cj_datos_anunciante CHECK (
        anunciante = FALSE OR (
            anu_tipo_emp_id IS NOT NULL AND
            anu_ano_fund IS NOT NULL AND
            anu_ano_func IS NOT NULL AND
            anu_certificaciones IS NOT NULL AND
            anu_modalidad_aten IS NOT NULL AND
            anu_persona_contacto IS NOT NULL AND
            anu_hora_aten_desde IS NOT NULL AND
            anu_hora_aten_hasta IS NOT NULL
        )
    ),

    -- Claves Foráneas (Integridad Referencial)
    CONSTRAINT fk_cj_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_tipo_comercio FOREIGN KEY (tipo_comercio_id)
        REFERENCES tipo_comercio (tipo_comercio_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_anu_tipo_emp FOREIGN KEY (anu_tipo_emp_id)
        REFERENCES tipo_empresa_anunciante (anu_tipo_emp_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_categoria FOREIGN KEY (categoria_id)
        REFERENCES categoria (categoria_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_subesp1 FOREIGN KEY (subespecialidad1_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_subesp2 FOREIGN KEY (subespecialidad2_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_subesp3 FOREIGN KEY (subespecialidad3_id)
        REFERENCES subespecialidad (subespecialidad_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cj_zona_cobertura FOREIGN KEY (zona_cobertura_id)
        REFERENCES zonas_cobertura (zona_cobertura_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Índices para búsquedas en Directorio y Marketplace
    INDEX idx_cj_ubicacion (pais_id, estado_id, municipio_id, anunciante),
    INDEX idx_cj_especialidad (categoria_id, subespecialidad1_id, verificado_kyb),
    INDEX idx_cj_marketplace (anu_id_marketplace)
    PRIMARY KEY (tipo_identificacion, numero_identificacion, actor_id)
) ENGINE=InnoDB COMMENT='Detalle de clientes persona jurídica y perfil de anunciante';


-- ============================================================================
-- PROYECTO: CONSTRUGUIA - CLIENTES JURÍDICOS, CATÁLOGOS Y SUCURSALES
-- MOTOR: MySQL 8.0+ (InnoDB / utf8mb4_0900_ai_ci)
-- DISEÑO:  
-- ============================================================================

USE construguia_db;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------------------------------------------------------
-- 1. CATÁLOGO FORÁNEO: TIPO_COMERCIO
-- ----------------------------------------------------------------------------
CREATE TABLE tipo_comercio (
    tipo_comercio_id    INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uk_tipo_comercio_desc (descripcion)
) ENGINE=InnoDB COMMENT='Catálogo de tipos de comercio para clientes jurídicos';

-- ----------------------------------------------------------------------------
-- 2. CATÁLOGO FORÁNEO: TIPO_EMPRESA_ANUNCIANTE (Soporte para anu_tipo_emp_id)
-- ----------------------------------------------------------------------------
CREATE TABLE tipo_empresa_anunciante (
    anu_tipo_emp_id     INT(10) UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    descripcion         CHAR(30) NOT NULL,
    status              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uk_tipo_emp_anu_desc (descripcion)
) ENGINE=InnoDB COMMENT='Catálogo de clasificación de empresas anunciantes en Marketplace';


-- ----------------------------------------------------------------------------
-- 4. ENTIDAD DÉBIL DE CLIENTES_JURIDICOS: SUCURSALES_JUR
-- ----------------------------------------------------------------------------
CREATE TABLE sucursales_jur (
    tipo_identificacion     ENUM('RIF', 'RUC', 'NIT', 'RFC', 'CIF') NOT NULL,
    numero_identificacion   VARCHAR(30) NOT NULL,
    actor_id                BIGINT UNSIGNED NOT NULL,
    sucursal_id             INT(10) UNSIGNED NOT NULL COMMENT 'Identificador correlativo de sucursal por empresa',
    descripcion             CHAR(30) NOT NULL COMMENT 'Nombre corto de la sucursal (ej. Sede Principal, Galpón Norte)',
    pais_id                 INT(10) UNSIGNED NOT NULL,
    estado_id               INT(10) UNSIGNED NOT NULL,
    municipio_id            INT(10) UNSIGNED NOT NULL,
    direccion_sucursal      VARCHAR(150) NOT NULL,
    telefono_sucursal       VARCHAR(25) NOT NULL,
    status                  BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en               TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Clave Primaria Compuesta de 4 columnas (Identidad Jurídica + sucursal_id)
    PRIMARY KEY (tipo_identificacion, numero_identificacion, actor_id, sucursal_id),

    -- Clave Foránea Compuesta hacia CLIENTES_JURIDICOS
    CONSTRAINT fk_suc_cliente_juridico FOREIGN KEY (tipo_identificacion, numero_identificacion, actor_id)
        REFERENCES clientes_juridicos (tipo_identificacion, numero_identificacion, actor_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,

    -- Claves Foráneas Geográficas de la Sucursal
    CONSTRAINT fk_suc_pais FOREIGN KEY (pais_id)
        REFERENCES pais (pais_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_suc_estado FOREIGN KEY (estado_id)
        REFERENCES estado (estado_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_suc_municipio FOREIGN KEY (municipio_id)
        REFERENCES municipio (municipio_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    INDEX idx_suc_ubicacion (pais_id, estado_id, municipio_id, status)
) ENGINE=InnoDB COMMENT='Sucursales físicas asociadas a un cliente jurídico';

SET FOREIGN_KEY_CHECKS = 1;

-- ----------------------------------------------------------------------------
-- 2. USUARIOS DE APLICACIÓN Y RELACIÓN CON CLIENTES JURÍDICOS    LOS USUARIOS DE APP DEBEN REGISTRARSE ANTES EN TABLA ACTORES Y DE ALLI LLENAN ESTA TABLA
      LOS USUARIOS QUE SE GENEREN EN ESTA TABLA DEBEN OBLIGATORIAMENTE ESTAR CREADOS EN LA TABLA DE ACTORES COMO "USUARIOS_APP"
-- ----------------------------------------------------------------------------

-- Representa las cuentas de acceso al sistema (Clientes y Administradores Internos)
CREATE TABLE usuarios (
    usuario_id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,  --- AQUI SE USA LA CEDULA
    actor_id            BIGINT UNSIGNED NULL COMMENT 'NULL para usuarios internos de la app (Admins)',
    tipo_usuario        ENUM('ADMINISTRADOR', 'OPERADOR', 'ADM_REPORTES') NOT NULL,  -- sugiero crear una tabla llamad TIPO_USUARIO
    email               VARCHAR(180) NOT NULL,
    password_hash       VARCHAR(255) NOT NULL COMMENT 'Argon2id o Bcrypt',
    nombre_mostrar      VARCHAR(120) NOT NULL,
    email_verificado    TINYINT(1) NOT NULL DEFAULT 0,
    requiere_mfa_otp    TINYINT(1) NOT NULL DEFAULT 1 COMMENT 'Obliga verificación OTP al iniciar sesión',
    estado_cuenta       ENUM('ACTIVO', 'PENDIENTE_ACTIVACION', 'BLOQUEADO', 'INACTIVO') NOT NULL DEFAULT 'PENDIENTE_ACTIVACION',
    intentos_fallidos   TINYINT UNSIGNED NOT NULL DEFAULT 0,
    bloqueado_hasta     TIMESTAMP NULL,
    ultimo_acceso_en    TIMESTAMP NULL,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_usr_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_usuarios_email (email),
    INDEX idx_usuarios_tipo_estado (tipo_usuario, estado_cuenta)
) ENGINE=InnoDB COMMENT='Credenciales de acceso para clientes y administradores del portal';


--- CREAR TABLA TIPO DE USUARIO DEBIL DE PERSONAL y HACERLE EL crud  MOSCA CON EL MENU DE MI PERFIL DEBE APARECER

-- Relación N:M entre Clientes Jurídicos y Personas Naturales (Representantes / Operadores)

--------- un cliente juridico puede tener varias personas naturales. ******

CREATE TABLE juridicos_personas_naturales (
    relacion_id         BIGINT UNSIGNED AUTO_INCREMENT,
    juridico_actor_id   BIGINT UNSIGNED NOT NULL,
    natural_actor_id    BIGINT UNSIGNED NOT NULL,
    cargo_empresa       VARCHAR(100) NOT NULL COMMENT 'Ej: Representante Legal, Gerente de Compras, Vendedor',
    es_representante_legal TINYINT(1) NOT NULL DEFAULT 0,
    puede_gestionar_marketplace TINYINT(1) NOT NULL DEFAULT 1,
    estado_vinculo      ENUM('ACTIVO', 'REVOCADO', 'PENDIENTE') NOT NULL DEFAULT 'ACTIVO',
    fecha_inicio        DATE NOT NULL,
    fecha_fin           DATE NULL,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_jpn_juridico FOREIGN KEY (juridico_actor_id)
        REFERENCES clientes_juridicos (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_jpn_natural FOREIGN KEY (natural_actor_id)
        REFERENCES clientes_naturales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_jpn_vinculo_activo (juridico_actor_id, natural_actor_id, estado_vinculo)
    PRIMARY KEY (relacion_id, juridico_actor_id, natural_actor_id),
) ENGINE=InnoDB COMMENT='Vincula personas naturales que operan o representan a clientes jurídicos';

-- ----------------------------------------------------------------------------
-- 3. ROLES, PERFILES, PERMISOS (RBAC) Y PLANES DE AFILIACIÓN
-- ----------------------------------------------------------------------------

OJO TODA TABLA MAESTRA DEBE TENER UN CAMPO DE ESTATUS. PORQUE LA ISO 27000 PROHIBE BORRAR REGISTROS

-- Catálogo de módulos del sistema (Seguridad, Marketplace, Blog, Noticias, Sala Interactiva, Pagos)
CREATE TABLE modulos_sistema (
    modulo_id           SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_modulo       VARCHAR(50) NOT NULL UNIQUE COMMENT 'Ej: MARKETPLACE, BLOG, NOTICIAS, SALA_INTERACTIVA, ADMIN_SEGURIDAD',
    nombre              VARCHAR(100) NOT NULL,
    descripcion         VARCHAR(255) NULL,
    activo              ENUM('ACTIVO', 'INACTIVO', 'EN REVISION', 'SUSPENDIDO') NOT NULL,
) ENGINE=InnoDB COMMENT='Módulos funcionales de Construguía';

-- Catálogo granular de permisos (qué se puede o no hacer)
CREATE TABLE permisos (
    permiso_id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    modulo_id           SMALLINT UNSIGNED NOT NULL,
    codigo_permiso      VARCHAR(80) NOT NULL UNIQUE COMMENT 'Ej: MARKETPLACE_PUBLICAR, BLOG_COMENTAR, SALA_OFERTAR, PUBLICO_VER_CATALOGO',
    nombre              VARCHAR(120) NOT NULL,
    descripcion         VARCHAR(255) NULL,
    activo              ENUM('ACTIVO', 'INACTIVO', 'EN REVISION', 'SUSPENDIDO') NOT NULL,
    CONSTRAINT fk_perm_modulo FOREIGN KEY (modulo_id)
        REFERENCES modulos_sistema (modulo_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Acciones atómicas autorizables en la aplicación';

-- Perfiles / Roles aplicables a: INVITADO (No autenticado), CLIENTE_NATURAL, CLIENTE_JURIDICO, USUARIO_APP
CREATE TABLE roles_perfiles (
    rol_id              SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_rol          VARCHAR(50) NOT NULL UNIQUE COMMENT 'Ej: ROL_INVITADO, PERFIL_NAT_BASICO, PERFIL_JUR_PRO, ADMIN_SUPER, ADMIN_CONTENIDO',
    nombre              VARCHAR(100) NOT NULL,
    ambito_aplicacion   ENUM('NO_AUTENTICADO', 'CLIENTE_NATURAL', 'CLIENTE_JURIDICO', 'USUARIO_APP') NOT NULL,
    es_rol_sistema      TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1 = No eliminable (ej. ROL_INVITADO, ADMIN_SUPER)',
    descripcion         VARCHAR(255) NULL,
    activo              ENUM('ACTIVO', 'INACTIVO', 'EN REVISION', 'SUSPENDIDO') NOT NULL,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB COMMENT='Perfiles operativos de clientes, administradores y rol de navegación pública';

-- Matriz N:M de Permisos por Rol/Perfil
CREATE TABLE roles_permisos (
    rol_id              SMALLINT UNSIGNED NOT NULL,
    permiso_id          INT UNSIGNED NOT NULL,
    permitido           TINYINT(1) NOT NULL DEFAULT 1 COMMENT '1=Permitir, 0=Denegar explícitamente',
    PRIMARY KEY (rol_id, permiso_id),
    CONSTRAINT fk_rp_rol FOREIGN KEY (rol_id)
        REFERENCES roles_perfiles (rol_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_rp_permiso FOREIGN KEY (permiso_id)
        REFERENCES permisos (permiso_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Define qué puede o no hacer cada perfil en la aplicación';

-- Planes de afiliación ofrecidos en el registro o mediante upgrade posterior
CREATE TABLE planes_afiliacion (
    plan_id             SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo_plan         VARCHAR(50) NOT NULL UNIQUE COMMENT 'Ej: PLAN_FREE_NAT, PLAN_PRO_NAT, PLAN_EMP_GOLD',
    nombre              VARCHAR(100) NOT NULL,
    tipo_cliente_destino ENUM('NATURAL', 'JURIDICO', 'AMBOS') NOT NULL,
    rol_base_id         SMALLINT UNSIGNED NOT NULL COMMENT 'Perfil funcional otorgado al suscribirse',
    precio_mensual      DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    precio_anual        DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    max_publicaciones_mp INT UNSIGNED NOT NULL DEFAULT 5 COMMENT 'Límite de productos/servicios en Marketplace',
    permite_sala_interactiva TINYINT(1) NOT NULL DEFAULT 1,
    fecha_desde          DATE NOT NULL,
    fecha_hasta           DATE NOT NULL,  
    destacado_busquedas TINYINT(1) NOT NULL DEFAULT 0,
    activo              ENUM('ACTIVO', 'INACTIVO', 'EN REVISION', 'SUSPENDIDO') NOT NULL,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    opcion_nombre       BOOLEAN NOT NULL DEFAULT TRUE, (Este campo es obligatorio para todos los planes, no puede ser editado)
    opcion_tipo_emp     BOOLEAN NOT NULL DEFAULT TRUE, (Este campo es obligatorio para todos los planes, no puede ser editado)
    opcion_logotipo     BOOLEAN NOT NULL DEFAULT TRUE, (Este campo es obligatorio para todos los planes, expeto para plan gratis que es OPCIONAL)
    opcion_banner       BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_id_fiscal    BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_ano_fun INT UNSIGNED NOT NULL
    opcion_ano_mer INT UNSIGNED NOT NULL
    opcion_res_cor VARCHAR(100) NOT NULL,
    opcion_certifi INT UNSIGNED NOT NULL 
    opcion_catego  INT UNSIGNED NOT NULL,
    opcion_subcat  INT UNSIGNED NOT NULL,
    opcion_tag    INT UNSIGNED NOT NULL,
    opcion_catal   INT UNSIGNED NOT NULL,
    opcion_modate  VARCHAR(100) NOT NULL,
    opcion_pro_tec INT UNSIGNED NOT NULL,
    opcion_gest_vin BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_pais_est BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_dir_fis VARCHAR(100) NOT NULL,
    opcion_geoloc  BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_sedes  INT UNSIGNED NOT NULL,
    opcion_hor_ate BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_telefon VARCHAR(100) NOT NULL,
    opcion_correo BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_web VARCHAR(100) NOT NULL,
    opcion_redes INT UNSIGNED NOT NULL,
    opcion_per_cont BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_tag_add INT UNSIGNED NOT NULL,
    opcion_notifica BOOLEAN NOT NULL DEFAULT TRUE,
    opcion_term_prov BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_plan_rol FOREIGN KEY (rol_base_id)
        REFERENCES roles_perfiles (rol_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Catálogo de planes de suscripción para clientes naturales y jurídicos';

-- Suscripciones de los clientes a los planes (Histórico y Vigente)
CREATE TABLE suscripciones_clientes (
    suscripcion_id      BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_id            BIGINT UNSIGNED NOT NULL,
    plan_id             SMALLINT UNSIGNED NOT NULL,
    ciclo_facturacion   ENUM('GRATUITO', 'MENSUAL', 'ANUAL') NOT NULL,
    fecha_inicio        DATETIME NOT NULL,
    fecha_fin           DATETIME NULL COMMENT 'NULL si es plan gratuito vitalicio',
    estado_suscripcion  ENUM('ACTIVA', 'PENDIENTE_PAGO', 'VENCIDA', 'CANCELADA') NOT NULL DEFAULT 'PENDIENTE_PAGO',
    renovacion_auto     TINYINT(1) NOT NULL DEFAULT 1,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_sc_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_sc_plan FOREIGN KEY (plan_id)
        REFERENCES planes_afiliacion (plan_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_sc_actor_estado (actor_id, estado_suscripcion, fecha_fin)
) ENGINE=InnoDB COMMENT='Planes asociados a los clientes';

-- Perfiles asociados directamente a los Clientes (Derivados del plan o asignados por excepción)
CREATE TABLE clientes_perfiles (
    cliente_perfil_id   BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_id            BIGINT UNSIGNED NOT NULL,
    rol_id              SMALLINT UNSIGNED NOT NULL,
    origen_asignacion   ENUM('PLAN_SUSCRIPCION', 'ASIGNACION_MANUAL') NOT NULL DEFAULT 'PLAN_SUSCRIPCION',
    suscripcion_id      BIGINT UNSIGNED NULL,
    activo              TINYINT(1) NOT NULL DEFAULT 1,
    asignado_en         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cp_actor FOREIGN KEY (actor_id)
        REFERENCES actores_comerciales (actor_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cp_rol FOREIGN KEY (rol_id)
        REFERENCES roles_perfiles (rol_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cp_suscripcion FOREIGN KEY (suscripcion_id)
        REFERENCES suscripciones_clientes (suscripcion_id) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE KEY uk_cp_actor_rol (actor_id, rol_id)
) ENGINE=InnoDB COMMENT='Perfiles operativos asociados a clientes naturales y jurídicos';

-- Roles y Perfiles asociados a Usuarios Internos de la Aplicación (Administradores/Moderadores)
CREATE TABLE usuarios_app_roles (
    usuario_id          BIGINT UNSIGNED NOT NULL,
    rol_id              SMALLINT UNSIGNED NOT NULL,
    asignado_por        BIGINT UNSIGNED NULL,
    asignado_en         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    activo              TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (usuario_id, rol_id),
    CONSTRAINT fk_uar_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuarios (usuario_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_uar_rol FOREIGN KEY (rol_id)
        REFERENCES roles_perfiles (rol_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_uar_asignador FOREIGN KEY (asignado_por)
        REFERENCES usuarios (usuario_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Roles administrativos asociados a los usuarios de la aplicación';

-- ----------------------------------------------------------------------------
-- 4. MÓDULO DE AUTENTICACIÓN, OTP, RECUPERACIÓN Y CUMPLIMIENTO LEGAL
-- ----------------------------------------------------------------------------

-- Gestión de códigos OTP (Login 2FA, Verificación de Email, Olvido de Password/Usuario)
CREATE TABLE autenticacion_tokens_otp (
    token_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    usuario_id          BIGINT UNSIGNED NOT NULL,
    proposito           ENUM('LOGIN_OTP', 'VERIFICACION_EMAIL', 'RECUPERACION_PASSWORD', 'RECUPERACION_USUARIO') NOT NULL,
    codigo_otp_hash     CHAR(64) NOT NULL COMMENT 'SHA-256 del código OTP o token de enlace',
    canal_envio         ENUM('EMAIL', 'SMS') NOT NULL DEFAULT 'EMAIL',
    intentos_validacion TINYINT UNSIGNED NOT NULL DEFAULT 0,
    expira_en           DATETIME NOT NULL,
    consumido_en        DATETIME NULL,
    ip_solicitud        VARCHAR(45) NOT NULL,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_otp_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuarios (usuario_id) ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_otp_busqueda (usuario_id, proposito, consumido_en, expira_en)
) ENGINE=InnoDB COMMENT='Tokens OTP y enlaces temporales para acceso, olvido de clave y usuario';

-- Historial de contraseñas para evitar reutilización en cambios de password
CREATE TABLE historial_passwords (
    historial_id        BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    usuario_id          BIGINT UNSIGNED NOT NULL,
    password_hash       VARCHAR(255) NOT NULL,
    ip_cambio           VARCHAR(45) NOT NULL,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fech_ult_act        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_hp_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuarios (usuario_id) ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_hp_usuario_fecha (usuario_id, creado_en DESC)
) ENGINE=InnoDB COMMENT='Auditoría y política de no-reutilización en cambio de password';

-- Sesiones activas y Refresh Tokens
CREATE TABLE sesiones_usuarios (
    sesion_id           CHAR(36) PRIMARY KEY COMMENT 'UUID v4 de sesión',
    usuario_id          BIGINT UNSIGNED NOT NULL,
    refresh_token_hash  CHAR(64) NOT NULL,
    user_agent          VARCHAR(255) NULL,
    ip_conexion         VARCHAR(45) NOT NULL,
    expira_en           DATETIME NOT NULL,
    revocada            TINYINT(1) NOT NULL DEFAULT 0,
    creado_en           TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ses_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuarios (usuario_id) ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_ses_usuario_activa (usuario_id, revocada, expira_en)
) ENGINE=InnoDB COMMENT='Control de sesiones autenticadas';

-- Repositorio versionado de Políticas de Privacidad y Acuerdos de Confidencialidad
CREATE TABLE documentos_legales (
    documento_id        SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tipo_documento      ENUM('POLITICA_PRIVACIDAD', 'ACUERDO_CONFIDENCIALIDAD', 'TERMINOS_CONDICIONES') NOT NULL,
    version             VARCHAR(20) NOT NULL COMMENT 'Ej: v1.0, v2.1',
    titulo              VARCHAR(150) NOT NULL,
    url_documento       VARCHAR(500) NOT NULL COMMENT 'Link público accesible en el registro',
    hash_contenido_sha256 CHAR(64) NOT NULL COMMENT 'Garantiza inmutabilidad del texto firmado',
    obligatorio_registro TINYINT(1) NOT NULL DEFAULT 1,
    vigente             TINYINT(1) NOT NULL DEFAULT 1,
    publicado_en        DATETIME NOT NULL,
    UNIQUE KEY uk_doc_tipo_version (tipo_documento, version)
) ENGINE=InnoDB COMMENT='Enlaces y versiones de políticas de privacidad y acuerdos de confidencialidad';

-- Registro de firma electrónica / aceptación legal al momento del registro
CREATE TABLE firmas_documentos_usuarios (
    firma_id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    usuario_id          BIGINT UNSIGNED NOT NULL,
    documento_id        SMALLINT UNSIGNED NOT NULL,
    firmado_digitalmente TINYINT(1) NOT NULL DEFAULT 1,
    firma_hash_evidencia CHAR(64) NOT NULL COMMENT 'SHA-256(usuario_id + documento_id + hash_contenido + timestamp + ip)',
    ip_firma            VARCHAR(45) NOT NULL,
    user_agent_firma    VARCHAR(255) NULL,
    firmado_en          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_fdu_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuarios (usuario_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_fdu_documento FOREIGN KEY (documento_id)
        REFERENCES documentos_legales (documento_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_fdu_usuario_doc (usuario_id, documento_id)
) ENGINE=InnoDB COMMENT='Evidencia legal de firma del acuerdo de confidencialidad y políticas al registrarse';

-- ----------------------------------------------------------------------------
-- 5. DATOS SEMILLA INICIALES (ROL NO AUTENTICADO Y DOCUMENTOS LEGALES BASE)
-- ----------------------------------------------------------------------------
INSERT INTO roles_perfiles (codigo_rol, nombre, ambito_aplicacion, es_rol_sistema, descripcion)
VALUES 
('ROL_INVITADO', 'Visitante No Autenticado', 'NO_AUTENTICADO', 1, 'Acceso libre para navegar catálogo público, blog y noticias sin registro'),
('ADMIN_SUPER', 'Super Administrador de Plataforma', 'USUARIO_APP', 1, 'Control total sobre seguridad, usuarios, planes y configuración');

SET FOREIGN_KEY_CHECKS = 1;