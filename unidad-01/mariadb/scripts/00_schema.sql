-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 1: Fundamentos y diseño de bases de datos relacionales
-- Archivo: 00_schema.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Tener Docker instalado y en ejecución.

-- Propósito:
-- Preparar el contenedor, crear la base de datos y el usuario, y crear el modelo.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Abastecimiento del contenedor (desde la terminal del equipo anfitrión)
-- Las líneas están comentadas porque no son instrucciones SQL:
-- cópialas y ejecútalas en la terminal.
-- -----------------------------------------------------------------------------

-- Descargar la imagen
--   docker pull mariadb:13.1

-- Crear el contenedor
--   docker run --name mariadb-pesca -e MARIADB_ROOT_PASSWORD=unaClav3 -d -p 3306:3306 mariadb:13.1

-- Ingresar a la consola de MariaDB con el usuario root (pide la contraseña)
--   docker exec -it mariadb-pesca mariadb --default-character-set=utf8mb4 -u root -p


-- -----------------------------------------------------------------------------
-- 2. Creación de la base de datos y del usuario (con el usuario root)
-- -----------------------------------------------------------------------------

set names utf8mb4;

-- Crear la base de datos.
-- En MariaDB, base de datos (database) y esquema (schema) son lo mismo.
-- La colación (collation) as_cs distingue tildes y mayúsculas al comparar textos,
-- igual que PostgreSQL.
create database pesca_db
    character set utf8mb4
    collate utf8mb4_uca1400_as_cs;

-- Crear el usuario con el que se implementará el modelo
create user 'pesca_usr'@'%' identified by 'unaClav3';

-- Privilegios sobre la base de datos.
-- En MariaDB el usuario que crea una tabla no se convierte en su propietario:
-- cada operación debe estar autorizada de forma explícita.
grant create, drop, alter, index, references,
      select, insert, update, delete
   on pesca_db.* to 'pesca_usr'@'%';

-- Privilegios para la creación de vistas
grant create view, show view on pesca_db.* to 'pesca_usr'@'%';   

-- Privilegios para la creación de rutinas y triggers
grant create routine, alter routine, execute, trigger
   on pesca_db.* to 'pesca_usr'@'%';

-- Salir de la consola e ingresar con el nuevo usuario
--   exit
--   docker exec -it mariadb-pesca mariadb --default-character-set=utf8mb4 -u pesca_usr -p pesca_db


-- -----------------------------------------------------------------------------
-- 3. Creación del modelo de datos (con el usuario pesca_usr)
-- -----------------------------------------------------------------------------

use pesca_db;
set names utf8mb4;

-- En MariaDB los comentarios hacen parte de la definición de la tabla
-- y de cada columna. La clave primaria siempre se llama PRIMARY.

-- 1. cuencas
create table cuencas (
    id              int             not null auto_increment comment 'identificador de la cuenca',
    nombre          varchar(100)    not null comment 'nombre de la cuenca.',
    descripcion     varchar(500)    comment 'descripción opcional de la cuenca.',
    primary key (id),
    constraint cuenca_nombre_uk unique (nombre)
) comment = 'cuencas hidrográficas donde se registra actividad de pesca artesanal.';

-- 2. departamentos
create table departamentos (
    id              int             not null auto_increment comment 'identificador del departamento',
    nombre          varchar(100)    not null comment 'nombre del departamento.',
    primary key (id),
    constraint departamento_nombre_uk unique (nombre)
) comment = 'departamentos de Colombia con presencia en el dominio pesquero.';

-- 3. municipios
create table municipios (
    id              int             not null auto_increment comment 'identificador del municipio',
    nombre          varchar(150)    not null comment 'nombre del municipio.',
    departamento_id int             not null comment 'departamento al que pertenece el municipio.',
    cuenca_id       int             not null comment 'cuenca principal asociada al municipio.',
    primary key (id),
    constraint municipio_departamento_fk foreign key (departamento_id) references departamentos (id),
    constraint municipio_cuenca_fk foreign key (cuenca_id) references cuencas (id),
    constraint municipio_nombre_departamento_uk unique (nombre, departamento_id)
) comment = 'municipios con actividad de pesca artesanal registrada.';

-- 4. especies
create table especies (
    id                int           not null auto_increment comment 'identificador de la especie.',
    nombre_comun      varchar(150)  not null comment 'nombre común de la especie en Colombia.',
    nombre_cientifico varchar(200)  not null comment 'nombre científico en notación binomial. debe ser único.',
    primary key (id),
    constraint especie_nombre_cientifico_uk unique (nombre_cientifico)
) comment = 'especies de peces presentes en la actividad pesquera artesanal.';

-- 5. especies_cuencas
create table especies_cuencas (
    especie_id      int             not null comment 'referencia a la especie.',
    cuenca_id       int             not null comment 'referencia a la cuenca.',
    es_nativa       boolean         not null default true
                                    comment 'indica si la especie es nativa de esa cuenca (true) o introducida (false).',
    primary key (especie_id, cuenca_id),
    constraint especies_cuencas_especie_fk foreign key (especie_id) references especies (id),
    constraint especies_cuencas_cuenca_fk foreign key (cuenca_id) references cuencas (id)
) comment = 'distribución de especies por cuenca.';
