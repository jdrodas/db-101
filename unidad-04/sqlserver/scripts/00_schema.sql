-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 4: Lógica almacenada
-- Archivo: 00_schema.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Haber ejecutado 00_schema.sql y 01_seed.sql de las unidades 1, 2 y 3.

-- Propósito:
-- Crear las dos tablas nuevas de la unidad:
--      - vedas                 períodos de prohibición de captura
--      - auditoria_capturas    historial de cambios sobre las capturas
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Permisos para la lógica almacenada (con el usuario sa)
-- La unidad usa funciones, procedimientos y triggers. Ejecutar como sa:
--
--   use pesca_db;
--   go
--   grant create function, create procedure to pesca_usr;
--   grant execute on schema::dbo to pesca_usr;
--   go
--
-- Para crear triggers basta el permiso alter sobre el esquema, que pesca_usr ya
-- tiene desde la unidad 1.
-- -----------------------------------------------------------------------------

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- Creación de tablas nuevas en el modelo de datos (con el usuario pesca_usr)
-- -----------------------------------------------------------------------------

-- 1. vedas
create table vedas (
    id                  int identity(1,1)
                                    constraint vedas_pk primary key,
    especie_id          int             not null constraint veda_especie_fk references especies (id),
    cuenca_id           int             constraint veda_cuenca_fk references cuencas (id),
    fecha_inicio        date            not null,
    fecha_fin           date            not null,
    descripcion         nvarchar(300),
    constraint veda_fechas_ck check (fecha_fin >= fecha_inicio)
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Períodos de prohibición de captura por especie, por cuenca o en todo el país.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador de la veda.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Especie en veda.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas',
    @level2type = N'COLUMN', @level2name = N'especie_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Cuenca donde aplica la veda. NULL indica veda nacional.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas',
    @level2type = N'COLUMN', @level2name = N'cuenca_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Primer día de la veda.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas',
    @level2type = N'COLUMN', @level2name = N'fecha_inicio';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Último día de la veda (incluido).',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas',
    @level2type = N'COLUMN', @level2name = N'fecha_fin';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Motivo o contexto de la veda.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'vedas',
    @level2type = N'COLUMN', @level2name = N'descripcion';
go

create index veda_especie_ix on vedas (especie_id);
create index veda_cuenca_ix  on vedas (cuenca_id);
go


-- 2. auditoria_capturas
-- captura_id no es llave foránea: el historial debe conservarse cuando la
-- captura se borra.
--
-- Valores por defecto:
--   modificado_en  hora actual convertida a la zona de Colombia ('SA Pacific
--                  Standard Time', UTC-5), sin depender de la zona horaria del
--                  servidor.
--   usuario_bd     original_login() es quien abrió la sesión, también cuando el
--                  cambio lo hace un trigger.
create table auditoria_capturas (
    id                      int identity(1,1)
                                        constraint auditoria_capturas_pk primary key,
    captura_id              int             not null,
    operacion               nvarchar(10)    not null,
    faena_id                int             not null,
    pescador_id             int             not null,
    metodo_id               int             not null,
    fecha_hora              datetime2(0)    not null,
    observaciones           nvarchar(500),
    especie_id_anterior     int,
    especie_id_nueva        int,
    cantidad_kg_anterior    decimal(8,2),
    cantidad_kg_nueva       decimal(8,2),
    modificado_en           datetime2(0)    not null
        constraint auditoria_captura_modificado_df
        default cast(sysdatetimeoffset() at time zone 'SA Pacific Standard Time' as datetime2(0)),
    usuario_bd              nvarchar(128)   not null
        constraint auditoria_captura_usuario_df default original_login(),
    constraint auditoria_captura_operacion_ck check (operacion in (N'INSERT', N'UPDATE', N'DELETE'))
);
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Historial de inserciones, correcciones y borrados de capturas.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Identificador del evento de auditoría.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Captura afectada. Sin llave foránea para conservar el historial.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'captura_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Operación registrada: INSERT, UPDATE o DELETE.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'operacion';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Faena de la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'faena_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Pescador de la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'pescador_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Método de pesca de la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'metodo_id';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Fecha y hora de la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'fecha_hora';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Observaciones de la captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'observaciones';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Especie antes del cambio. NULL en INSERT.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'especie_id_anterior';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Especie después del cambio. NULL en DELETE.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'especie_id_nueva';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Kg antes del cambio. NULL en INSERT.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'cantidad_kg_anterior';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Kg después del cambio. NULL en DELETE.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'cantidad_kg_nueva';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Hora local de Colombia (UTC-5) del cambio.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'modificado_en';
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Usuario de la base de datos que hizo el cambio.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'auditoria_capturas',
    @level2type = N'COLUMN', @level2name = N'usuario_bd';
go

create index auditoria_captura_captura_ix on auditoria_capturas (captura_id);
create index auditoria_captura_fecha_ix   on auditoria_capturas (modificado_en);
go
