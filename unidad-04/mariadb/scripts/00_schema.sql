-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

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
-- Permisos para la lógica almacenada (con el usuario root)
-- La unidad usa funciones, procedimientos y triggers. Si el script de la unidad 1
-- que ejecutaste no otorgó estos permisos, ejecuta esta sentencia como root:
--
--   grant create routine, alter routine, execute, trigger
--      on pesca_db.* to 'pesca_usr'@'%';
--
-- Después cierra la sesión de pesca_usr y vuelve a ingresar.
-- -----------------------------------------------------------------------------

use pesca_db;
set names utf8mb4;

-- -----------------------------------------------------------------------------
-- Creación de tablas nuevas en el modelo de datos (con el usuario pesca_usr)
-- -----------------------------------------------------------------------------

-- 1. vedas
create table vedas (
    id                  int             not null auto_increment comment 'Identificador de la veda.',
    especie_id          int             not null comment 'Especie en veda.',
    cuenca_id           int             comment 'Cuenca donde aplica la veda. NULL indica veda nacional.',
    fecha_inicio        date            not null comment 'Primer día de la veda.',
    fecha_fin           date            not null comment 'Último día de la veda (incluido).',
    descripcion         varchar(300)    comment 'Motivo o contexto de la veda.',
    primary key (id),
    index veda_especie_ix (especie_id),
    index veda_cuenca_ix (cuenca_id),
    constraint veda_especie_fk foreign key (especie_id) references especies (id),
    constraint veda_cuenca_fk foreign key (cuenca_id) references cuencas (id),
    constraint veda_fechas_ck check (fecha_fin >= fecha_inicio)
) comment = 'Períodos de prohibición de captura por especie, por cuenca o en todo el país.';


-- 2. auditoria_capturas
-- captura_id no es llave foránea: el historial debe conservarse cuando la
-- captura se borra.
--
-- Valores por defecto:
--   modificado_en  utc_timestamp() menos 5 horas es la hora de Colombia, sin
--                  depender de la zona horaria del servidor.
--   usuario_bd     session_user() es quien abrió la sesión. No se usa
--                  current_user: dentro de un trigger devuelve a quien lo definió.
create table auditoria_capturas (
    id                      int             not null auto_increment comment 'Identificador del evento de auditoría.',
    captura_id              int             not null comment 'Captura afectada. Sin llave foránea para conservar el historial.',
    operacion               varchar(10)     not null comment 'Operación registrada: INSERT, UPDATE o DELETE.',
    faena_id                int             not null comment 'Faena de la captura.',
    pescador_id             int             not null comment 'Pescador de la captura.',
    metodo_id               int             not null comment 'Método de pesca de la captura.',
    fecha_hora              datetime        not null comment 'Fecha y hora de la captura.',
    observaciones           varchar(500)    comment 'Observaciones de la captura.',
    especie_id_anterior     int             comment 'Especie antes del cambio. NULL en INSERT.',
    especie_id_nueva        int             comment 'Especie después del cambio. NULL en DELETE.',
    cantidad_kg_anterior    decimal(8,2)    comment 'Kg antes del cambio. NULL en INSERT.',
    cantidad_kg_nueva       decimal(8,2)    comment 'Kg después del cambio. NULL en DELETE.',
    modificado_en           datetime        not null default (utc_timestamp() - interval 5 hour)
                                            comment 'Hora local de Colombia (UTC-5) del cambio.',
    usuario_bd              varchar(128)    not null default (session_user())
                                            comment 'Usuario de la base de datos que hizo el cambio.',
    primary key (id),
    index auditoria_captura_captura_ix (captura_id),
    index auditoria_captura_fecha_ix (modificado_en),
    constraint auditoria_captura_operacion_ck check (operacion in ('INSERT', 'UPDATE', 'DELETE'))
) comment = 'Historial de inserciones, correcciones y borrados de capturas.';
