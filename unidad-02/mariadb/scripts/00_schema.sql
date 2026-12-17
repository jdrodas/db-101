-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 2: Fundamentos de SQL y operaciones básicas
-- Archivo: 00_schema.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Haber ejecutado 00_schema.sql y 01_seed.sql de la unidad 1.

-- Propósito:
-- Extender el modelo de la unidad 1 con tres tablas nuevas:
--      - metodos_pesca     catálogo de artes de pesca
--      - pescadores        actores que realizan capturas
--      - capturas          tabla de hechos central del dominio
-- y crear los índices de soporte para las consultas más frecuentes.
-- =============================================================================

use pesca_db;
set names utf8mb4;

-- -----------------------------------------------------------------------------
-- Conexión (desde la terminal del equipo anfitrión)
-- Ejecutarlas solo si se hace desde consola. Todas tienen alternativas desde
--  las GUI del IDE o del Docker Desktop
-- Las líneas están comentadas porque no son instrucciones SQL.
-- -----------------------------------------------------------------------------

-- Iniciar el contenedor creado en la unidad 1
--   docker start mariadb-pesca

-- Ingresar a la base de datos con el usuario del modelo (pide la contraseña)
--   docker exec -it mariadb-pesca mariadb --default-character-set=utf8mb4 -u pesca_usr -p pesca_db


-- -----------------------------------------------------------------------------
-- Creación de tablas nuevas en el modelo de datos (con el usuario pesca_usr)
-- -----------------------------------------------------------------------------

-- 1. metodos_pesca
create table metodos_pesca (
    id              int             not null auto_increment comment 'Identificador del método de pesca.',
    nombre          varchar(100)    not null comment 'Nombre del método de pesca.',
    primary key (id),
    constraint metodo_pesca_nombre_uk unique (nombre)
) comment = 'Catálogo de métodos o artes de pesca utilizados en la actividad artesanal.';


-- 2. pescadores
create table pescadores (
    id              int             not null auto_increment comment 'Identificador del pescador.',
    municipio_id    int             not null comment 'Municipio donde opera habitualmente el pescador.',
    primary key (id),
    constraint pescador_municipio_fk foreign key (municipio_id) references municipios (id)
) comment = 'Pescadores artesanales registrados en el dominio.';


-- 3. capturas
    -- datetime guarda la fecha y la hora tal como se escriben, en este modelo la
    -- hora local de Colombia. En MariaDB el tipo timestamp no sirve para esto:
    -- convierte los valores a UTC según la zona horaria de la sesión.
create table capturas (
    id              int             not null auto_increment comment 'Identificador de la captura.',
    pescador_id     int             not null comment 'Pescador que realizó la captura.',
    municipio_id    int             not null comment 'Municipio donde ocurrió el evento de captura.',
    especie_id      int             not null comment 'Especie capturada.',
    metodo_id       int             not null comment 'Método de pesca utilizado.',
    cantidad_kg     decimal(8,2)    not null comment 'Cantidad capturada en kilogramos. Debe ser mayor que cero.',
    fecha_hora      datetime        not null comment 'Fecha y hora local de Colombia (UTC-5) del evento de captura. No almacena la zona horaria.',
    observaciones   varchar(500)    comment 'Notas opcionales sobre la captura.',
    primary key (id),
    constraint captura_pescador_fk foreign key (pescador_id) references pescadores (id),
    constraint captura_municipio_fk foreign key (municipio_id) references municipios (id),
    constraint captura_especie_fk foreign key (especie_id) references especies (id),
    constraint captura_metodo_fk foreign key (metodo_id) references metodos_pesca (id),
    constraint captura_cantidad_kg_ck check (cantidad_kg > 0)
) comment = 'Tabla de hechos central. Registra cada evento de captura artesanal.';

-- -----------------------------------------------------------------------------
-- Índices de soporte para consultas frecuentes
-- Un índice acelera la búsqueda de filas, a cambio de espacio y de trabajo
-- adicional en cada inserción, actualización o eliminación.
-- MariaDB indexa las claves primarias, las restricciones unique y también las
-- claves foráneas. Al crear un índice propio sobre una clave foránea, este
-- reemplaza al que se había generado automáticamente.
-- -----------------------------------------------------------------------------

create index captura_especie_ix     on capturas (especie_id);
create index captura_municipio_ix   on capturas (municipio_id);
create index captura_pescador_ix    on capturas (pescador_id);
create index captura_fecha_hora_ix  on capturas (fecha_hora);
create index captura_metodo_ix      on capturas (metodo_id);
