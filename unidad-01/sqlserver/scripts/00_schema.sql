-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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

-- =============================================================================
-- 1. Abastecimiento del contenedor (desde la terminal del equipo anfitrión)
-- Las líneas están comentadas porque no son instrucciones SQL:
-- cópialas y ejecútalas en la terminal.
-- =============================================================================

-- Descargar la imagen
--   docker pull mcr.microsoft.com/mssql/server:2025-latest

-- Crear el contenedor (ACCEPT_EULA=Y acepta la licencia de SQL Server)
--   docker run --name mssql-pesca -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD=unaClav3 -d -p 1433:1433 mcr.microsoft.com/mssql/server:2025-latest

-- Ingresar a sqlcmd con el usuario sa.
--   LANG=C.UTF-8  indica que la terminal usa UTF-8 (tildes y eñes)
--   -C            confía en el certificado autofirmado del contenedor
--   -W            quita los espacios sobrantes en los resultados
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U sa -P unaClav3

-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

-- =============================================================================
-- 2. Creación de la base de datos y del usuario (con el usuario sa)
-- =============================================================================

-- Crear la base de datos.
-- La intercalación CS_AS distingue mayúsculas y tildes al comparar textos,
-- igual que PostgreSQL.
create database pesca_db
    collate Latin1_General_100_CS_AS_SC;
go

-- En SQL Server el inicio de sesión (login) es del servidor
-- y el usuario (user) es de cada base de datos.
create login pesca_usr with password = 'unaClav3', default_database = pesca_db;
go

use pesca_db;
go

create user pesca_usr for login pesca_usr;
go

-- Privilegios para crear objetos en el esquema dbo y trabajar con ellos
grant create table, create view to pesca_usr;
grant alter, select, insert, update, delete, references on schema::dbo to pesca_usr;
go

-- Privilegios para crear funciones y procedimientos almacenados, y ejecutarlos
grant create function, create procedure to pesca_usr;
grant execute on schema::dbo to pesca_usr;
go

-- Salir de sqlcmd e ingresar con el nuevo usuario
--   exit
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db

-- =============================================================================
-- 3. Creación del modelo de datos (con el usuario pesca_usr)
-- =============================================================================

use pesca_db;
go

-- 1. cuencas
create table cuencas (
    id                          int identity(1,1)
                                                constraint cuencas_pk primary key,
    nombre                      nvarchar(100)    not null,
    descripcion                 nvarchar(500),
    constraint cuenca_nombre_uk unique (nombre)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'cuencas hidrográficas donde se registra actividad de pesca artesanal.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'cuencas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'identificador de la cuenca',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'cuencas',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'nombre de la cuenca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'cuencas',
    @level2type = N'COLUMN', @level2name = N'nombre';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'descripción opcional de la cuenca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'cuencas',
    @level2type = N'COLUMN', @level2name = N'descripcion';
go

-- 2. departamentos
create table departamentos (
    id                          int identity(1,1)
                                                constraint departamentos_pk primary key,
    nombre                      nvarchar(100)  not null,
    constraint departamento_nombre_uk unique (nombre)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'departamentos de Colombia con presencia en el dominio pesquero.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'departamentos';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'identificador del departamento',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'departamentos',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'nombre del departamento.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'departamentos',
    @level2type = N'COLUMN', @level2name = N'nombre';
go


-- 3. municipios
create table municipios (
    id                          int identity(1,1)
                                                constraint municipios_pk primary key,
    nombre                      nvarchar(150)  not null,
    departamento_id             int       not null constraint municipio_departamento_fk references departamentos (id),
    cuenca_id                   int       not null constraint municipio_cuenca_fk references cuencas (id),
    constraint municipio_nombre_departamento_uk unique (nombre, departamento_id)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'municipios con actividad de pesca artesanal registrada.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'municipios';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'identificador del municipio',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'municipios',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'nombre del municipio.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'municipios',
    @level2type = N'COLUMN', @level2name = N'nombre';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'departamento al que pertenece el municipio.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'municipios',
    @level2type = N'COLUMN', @level2name = N'departamento_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'cuenca principal asociada al municipio.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'municipios',
    @level2type = N'COLUMN', @level2name = N'cuenca_id';
go

-- 4. especies
create table especies (
    id                          int identity(1,1)
                                                constraint especies_pk primary key,
    nombre_comun                nvarchar(150)  not null,
    nombre_cientifico           nvarchar(200)  not null,
    constraint especie_nombre_cientifico_uk unique (nombre_cientifico)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'especies de peces presentes en la actividad pesquera artesanal.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'identificador de la especie.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'nombre común de la especie en Colombia.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies',
    @level2type = N'COLUMN', @level2name = N'nombre_comun';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'nombre científico en notación binomial. debe ser único.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies',
    @level2type = N'COLUMN', @level2name = N'nombre_cientifico';
go


-- 5. especies_cuencas
create table especies_cuencas (
    especie_id    int    not null constraint especies_cuencas_especie_fk references especies (id),
    cuenca_id     int    not null constraint especies_cuencas_cuenca_fk references cuencas (id),
    es_nativa     bit    not null default 1,
    constraint especies_cuencas_pk primary key (especie_id, cuenca_id)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'distribución de especies por cuenca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies_cuencas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'referencia a la especie.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies_cuencas',
    @level2type = N'COLUMN', @level2name = N'especie_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'referencia a la cuenca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies_cuencas',
    @level2type = N'COLUMN', @level2name = N'cuenca_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'indica si la especie es nativa de esa cuenca (1) o introducida (0).',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'especies_cuencas',
    @level2type = N'COLUMN', @level2name = N'es_nativa';
go
