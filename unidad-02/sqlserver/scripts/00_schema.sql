-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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

-- -----------------------------------------------------------------------------
-- Conexión (desde la terminal del equipo anfitrión)
-- Ejecutarlas solo si se hace desde consola. Todas tienen alternativas desde
--  las GUI del IDE o del Docker Desktop
-- Las líneas están comentadas porque no son instrucciones SQL.
-- -----------------------------------------------------------------------------

-- Iniciar el contenedor creado en la unidad 1
--   docker start mssql-pesca

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db

-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

-- -----------------------------------------------------------------------------
-- Creación de tablas nuevas en el modelo de datos (con el usuario pesca_usr)
-- -----------------------------------------------------------------------------

-- 1. metodos_pesca
create table metodos_pesca (
    id                          int identity(1,1)
                                                constraint metodos_pesca_pk primary key,
    nombre                      nvarchar(100)  not null,
    constraint metodo_pesca_nombre_uk unique (nombre)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Catálogo de métodos o artes de pesca utilizados en la actividad artesanal.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'metodos_pesca';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador del método de pesca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'metodos_pesca',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Nombre del método de pesca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'metodos_pesca',
    @level2type = N'COLUMN', @level2name = N'nombre';
go


-- 2. pescadores
create table pescadores (
    id                          int identity(1,1)
                                                constraint pescadores_pk primary key,
    municipio_id                int not null constraint pescador_municipio_fk references municipios (id)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Pescadores artesanales registrados en el dominio.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'pescadores';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador del pescador.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'pescadores',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Municipio donde opera habitualmente el pescador.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'pescadores',
    @level2type = N'COLUMN', @level2name = N'municipio_id';
go


-- 3. capturas
create table capturas (
    id                          int identity(1,1)
                                                constraint capturas_pk primary key,
    pescador_id                 int not null constraint captura_pescador_fk references pescadores (id),
    municipio_id                int not null constraint captura_municipio_fk references municipios (id),
    especie_id                  int not null constraint captura_especie_fk references especies (id),
    metodo_id                   int not null constraint captura_metodo_fk references metodos_pesca (id),
    cantidad_kg                 decimal(8,2)    not null,
    -- datetime2(0) no almacena zona horaria: guarda la fecha y la hora tal como se
    -- escriben, en este modelo la hora local de Colombia. En SQL Server el tipo
    -- timestamp no representa fechas.
    fecha_hora                  datetime2(0)    not null,
    observaciones               nvarchar(500),

    constraint captura_cantidad_kg_ck check (cantidad_kg > 0)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Tabla de hechos central. Registra cada evento de captura artesanal.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador de la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Pescador que realizó la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'pescador_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Municipio donde ocurrió el evento de captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'municipio_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Especie capturada.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'especie_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Método de pesca utilizado.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'metodo_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Cantidad capturada en kilogramos. Debe ser mayor que cero.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'cantidad_kg';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Fecha y hora local de Colombia (UTC-5) del evento de captura. No almacena la zona horaria.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'fecha_hora';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Notas opcionales sobre la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'observaciones';
go


-- -----------------------------------------------------------------------------
-- Índices de soporte para consultas frecuentes
-- Un índice acelera la búsqueda de filas, a cambio de espacio y de trabajo
-- adicional en cada inserción, actualización o eliminación.
-- SQL Server indexa las claves primarias y las restricciones unique, pero no las
-- claves foráneas.
-- -----------------------------------------------------------------------------

create index captura_especie_ix     on capturas (especie_id);
go
create index captura_municipio_ix   on capturas (municipio_id);
go
create index captura_pescador_ix    on capturas (pescador_id);
go
create index captura_fecha_hora_ix  on capturas (fecha_hora);
go
create index captura_metodo_ix      on capturas (metodo_id);
go
