-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 4: Lógica almacenada
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Conectarse a pesca_db con el usuario pesca_usr.

-- Propósito:
-- Zona de peligro: revierte la unidad 4 y deja la base de datos como al terminar
-- la unidad 3. Debe ejecutarse antes que 99_drop.sql de la unidad 3.
--
-- Qué hace:
--   1. Elimina triggers, procedimientos y funciones.
--   2. Elimina las faenas y capturas agregadas desde 01_seed.sql de esta unidad
--      y las que se hayan registrado al practicar, y vuelve a abrir las tres
--      faenas que la unidad 3 dejó en curso.
--   3. Elimina las tablas auditoria_capturas y vedas.
--
-- No se revierten las correcciones de peso o especie, las capturas agregadas con
-- fecha anterior a la última de la unidad 3, ni los pescadores que se
-- hayan agregado a las faenas de la unidad 3.
--
-- "if exists" permite ejecutarlo aunque la unidad esté instalada a medias.
-- =============================================================================

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. Lógica almacenada. Los triggers se quitan primero para que no impidan
-- borrar los datos.
-- -----------------------------------------------------------------------------

drop trigger if exists dbo.tr_captura_reglas;
drop trigger if exists dbo.tr_captura_auditoria;
drop trigger if exists dbo.tr_faena_reglas;
drop trigger if exists dbo.tr_tripulacion_reglas;
go

drop procedure if exists dbo.p_registra_faena;
drop procedure if exists dbo.p_registra_participante;
drop procedure if exists dbo.p_cierra_faena;
drop procedure if exists dbo.p_registra_captura;
drop procedure if exists dbo.p_actualiza_captura;
drop procedure if exists dbo.p_elimina_captura;
go

drop function if exists dbo.f_describe_faena;
drop function if exists dbo.f_describe_pescador;
drop function if exists dbo.f_nombre_especie;
drop function if exists dbo.f_matricula;
drop function if exists dbo.f_pescadores_disponibles_para_faena;
drop function if exists dbo.f_capturas_de_faena;
drop function if exists dbo.f_embarcacion_tiene_solape;
drop function if exists dbo.f_pescador_tiene_solape;
drop function if exists dbo.f_calcula_capacidad_disponible;
drop function if exists dbo.f_calcula_cupos_disponibles;
drop function if exists dbo.f_faena_cerrada;
drop function if exists dbo.f_esta_en_veda;
drop function if exists dbo.f_especie_en_cuenca;
drop function if exists dbo.f_cuenca_de_faena;
go


-- -----------------------------------------------------------------------------
-- 2. Datos agregados en la unidad 4
-- La última captura de la unidad 3 es del 11 de abril de 2026 a las 08:30 y su
-- última faena salió ese día a las 04:30.
-- -----------------------------------------------------------------------------

delete from capturas
where fecha_hora > '2026-04-11T08:30:00'
   or faena_id in (select id from faenas where fecha_salida > '2026-04-11T04:30:00');

delete from faenas_pescadores
where faena_id in (select id from faenas where fecha_salida > '2026-04-11T04:30:00');

delete from faenas
where fecha_salida > '2026-04-11T04:30:00';

update f
set f.fecha_retorno = null
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    join (values
        (N'MAG-001', cast('2026-04-10T06:00:00' as datetime2(0))),
        (N'NUQ-002', cast('2026-04-10T05:30:00' as datetime2(0))),
        (N'BSO-001', cast('2026-04-11T04:30:00' as datetime2(0)))
    ) as v (matricula, fecha_salida)
        on v.matricula = e.matricula and v.fecha_salida = f.fecha_salida;
go


-- -----------------------------------------------------------------------------
-- 3. Tablas de la unidad 4
-- -----------------------------------------------------------------------------

drop table if exists auditoria_capturas;
drop table if exists vedas;
go


-- -----------------------------------------------------------------------------
-- 4. Contadores de identidad (opcional)
-- Ajusta los contadores de capturas y faenas al mayor id existente.
-- dbcc checkident exige ser propietario de la tabla o miembro de db_owner o
-- db_ddladmin. Si pesca_usr no tiene ese rol, se ejecuta con sa o se omite; solo
-- cambian los identificadores de los registros futuros.
-- -----------------------------------------------------------------------------

declare @ultima_captura int = (select max(id) from capturas);
dbcc checkident ('capturas', reseed, @ultima_captura);

declare @ultima_faena int = (select max(id) from faenas);
dbcc checkident ('faenas', reseed, @ultima_faena);
go


-- -----------------------------------------------------------------------------
-- Verificación: 553 faenas (3 en curso), 563 participaciones y 616 capturas
-- -----------------------------------------------------------------------------

select
    (select count(*) from faenas)                             as faenas,
    (select count(*) from faenas where fecha_retorno is null) as en_curso,
    (select count(*) from faenas_pescadores)                  as participaciones,
    (select count(*) from capturas)                           as capturas;
go
