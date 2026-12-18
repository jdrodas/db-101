-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 3: SQL avanzado
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Conectarse a pesca_db con el usuario pesca_usr.

-- Propósito:
-- Zona de peligro: revierte la unidad 3 y deja la base de datos como al
-- terminar la unidad 2. Debe ejecutarse antes que 99_drop.sql de la unidad 2.
--
-- Qué hace:
--   1. Elimina las vistas de la unidad 3.
--   2. Elimina las capturas insertadas por 01_seed.sql de la unidad 3
--      (faenas con salida desde el 1 de abril de 2026). Las 593 capturas
--      originales de la unidad 2 se conservan.
--   3. Devuelve la tabla capturas a su estructura de la unidad 2: recupera
--      municipio_id (a partir del municipio de la faena) y la llave foránea
--      simple sobre pescador_id, y elimina faena_id.
--   4. Elimina las tablas nuevas, en orden inverso al de creación.
--
-- Nota: municipio_id queda como última columna de capturas, porque PostgreSQL
-- agrega las columnas al final. Los datos y las restricciones son los mismos
-- de la unidad 2; solo cambia la posición de la columna.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Vistas
-- -----------------------------------------------------------------------------

drop view v_ranking_especies_cuenca;
drop view v_productividad_pescador;
drop view v_faenas_detalle;


-- -----------------------------------------------------------------------------
-- 2. Capturas de la unidad 3
--
-- Las capturas de abril pertenecen a faenas creadas en 01_seed.sql. Se
-- eliminan antes de quitar la relación con faenas; de lo contrario quedarían
-- en la tabla sin forma de recuperar su municipio.
-- -----------------------------------------------------------------------------

delete from capturas
where faena_id in (
    select id
    from faenas
    where fecha_salida >= timestamp '2026-04-01 00:00:00'
);

-- Verificación: deben quedar las 593 capturas y 3615.01 kg de la unidad 2
select count(*) as total_capturas, sum(cantidad_kg) as total_kg
from capturas;


-- -----------------------------------------------------------------------------
-- 3. Estructura de capturas de la unidad 2
-- -----------------------------------------------------------------------------

-- 3.1. Retirar las restricciones y el índice de la unidad 3
alter table capturas
    drop constraint captura_faena_pescador_especie_metodo_cantidad_fecha_uk;

alter table capturas
    drop constraint captura_faena_pescador_fk;

drop index captura_faena_ix;

-- 3.2. Recuperar municipio_id: se agrega sin NOT NULL, se llena desde la faena
-- y luego se exige, igual que se hizo al refactorizar en 00_schema.sql
alter table capturas
    add column municipio_id integer;

update capturas c
set municipio_id = f.municipio_id
from faenas f
where f.id = c.faena_id;

alter table capturas
    alter column municipio_id set not null;

alter table capturas
    add constraint captura_municipio_fk foreign key (municipio_id) references municipios (id);

create index captura_municipio_ix on capturas (municipio_id);

comment on column capturas.municipio_id is 'Municipio donde ocurrió el evento de captura.';

-- 3.3. Recuperar la llave foránea simple sobre pescador_id
alter table capturas
    add constraint captura_pescador_fk foreign key (pescador_id) references pescadores (id);

-- 3.4. Retirar faena_id
alter table capturas
    drop column faena_id;

-- 3.5. Reiniciar el contador de id para que la siguiente captura continúe
-- desde la última de la unidad 2
select setval(
    pg_get_serial_sequence('capturas', 'id'),
    (select max(id) from capturas)
);


-- -----------------------------------------------------------------------------
-- 4. Tablas de la unidad 3, en orden inverso al de creación
-- -----------------------------------------------------------------------------

drop table faenas_pescadores;
drop table faenas;
drop table embarcaciones;
drop table tipos_embarcacion;
