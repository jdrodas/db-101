-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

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

-- -----------------------------------------------------------------------------
-- 1. Lógica almacenada. Los triggers se quitan primero para que no impidan
-- borrar los datos.
-- -----------------------------------------------------------------------------

drop trigger if exists tr_captura_reglas     on capturas;
drop trigger if exists tr_captura_auditoria  on capturas;
drop trigger if exists tr_faena_reglas       on faenas;
drop trigger if exists tr_tripulacion_reglas on faenas_pescadores;

drop function if exists ft_captura_reglas();
drop function if exists ft_captura_auditoria();
drop function if exists ft_faena_reglas();
drop function if exists ft_tripulacion_reglas();

drop procedure if exists p_registra_faena;
drop procedure if exists p_registra_participante;
drop procedure if exists p_cierra_faena;
drop procedure if exists p_registra_captura;
drop procedure if exists p_actualiza_captura;
drop procedure if exists p_elimina_captura;

drop function if exists f_pescadores_disponibles_para_faena;
drop function if exists f_capturas_de_faena;
drop function if exists f_embarcacion_tiene_solape;
drop function if exists f_pescador_tiene_solape;
drop function if exists f_calcula_capacidad_disponible;
drop function if exists f_calcula_cupos_disponibles;
drop function if exists f_faena_cerrada;
drop function if exists f_esta_en_veda;
drop function if exists f_especie_en_cuenca;
drop function if exists f_cuenca_de_faena;


-- -----------------------------------------------------------------------------
-- 2. Datos agregados en la unidad 4
-- La última captura de la unidad 3 es del 11 de abril de 2026 a las 08:30 y su
-- última faena salió ese día a las 04:30.
-- -----------------------------------------------------------------------------

delete from capturas
where fecha_hora > timestamp '2026-04-11 08:30:00'
   or faena_id in (select id from faenas where fecha_salida > timestamp '2026-04-11 04:30:00');

delete from faenas_pescadores
where faena_id in (select id from faenas where fecha_salida > timestamp '2026-04-11 04:30:00');

delete from faenas
where fecha_salida > timestamp '2026-04-11 04:30:00';

update faenas f
set fecha_retorno = null
from embarcaciones e
where e.id = f.embarcacion_id
  and (e.matricula, f.fecha_salida) in (
        ('MAG-001', timestamp '2026-04-10 06:00:00'),
        ('NUQ-002', timestamp '2026-04-10 05:30:00'),
        ('BSO-001', timestamp '2026-04-11 04:30:00'));

-- Los contadores de id continúan desde el último registro
select setval(pg_get_serial_sequence('capturas', 'id'), (select max(id) from capturas));
select setval(pg_get_serial_sequence('faenas', 'id'), (select max(id) from faenas));


-- -----------------------------------------------------------------------------
-- 3. Tablas de la unidad 4
-- -----------------------------------------------------------------------------

drop table if exists auditoria_capturas;
drop table if exists vedas;


-- -----------------------------------------------------------------------------
-- Verificación: 553 faenas (3 en curso), 563 participaciones y 616 capturas
-- -----------------------------------------------------------------------------

select
    (select count(*) from faenas)                             as faenas,
    (select count(*) from faenas where fecha_retorno is null) as en_curso,
    (select count(*) from faenas_pescadores)                  as participaciones,
    (select count(*) from capturas)                           as capturas;
