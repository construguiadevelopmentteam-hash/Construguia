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