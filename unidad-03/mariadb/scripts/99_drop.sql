-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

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
-- Nota: municipio_id queda como última columna de capturas, porque MariaDB
-- agrega las columnas al final. Los datos y las restricciones son los mismos
-- de la unidad 2; solo cambia la posición de la columna.
-- =============================================================================

use pesca_db;
set names utf8mb4;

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

-- 3.1. Retirar la llave foránea compuesta y la restricción de unicidad.
-- Primero la llave foránea: mientras exista, MariaDB no permite eliminar el
-- índice de la restricción de unicidad, porque es el que la respalda.
-- En MariaDB la restricción unique se elimina como un índice (DROP INDEX).
alter table capturas
    drop foreign key captura_faena_pescador_fk;

alter table capturas
    drop index captura_faena_pescador_especie_metodo_cantidad_fecha_uk;

-- 3.2. Recuperar municipio_id: se agrega sin NOT NULL, se llena desde la faena
-- y luego se exige, igual que se hizo al refactorizar en 00_schema.sql.
-- En MariaDB el UPDATE con otra tabla se escribe con JOIN antes del SET.
alter table capturas
    add column municipio_id int comment 'Municipio donde ocurrió el evento de captura.';

update capturas c
    join faenas f on f.id = c.faena_id
set c.municipio_id = f.municipio_id;

alter table capturas
    modify column municipio_id int not null comment 'Municipio donde ocurrió el evento de captura.';

alter table capturas
    add constraint captura_municipio_fk foreign key (municipio_id) references municipios (id);

create index captura_municipio_ix on capturas (municipio_id);

-- 3.3. Recuperar la llave foránea simple sobre pescador_id
alter table capturas
    add constraint captura_pescador_fk foreign key (pescador_id) references pescadores (id);

-- 3.4. Retirar faena_id
alter table capturas
    drop column faena_id;

-- 3.5. Reiniciar el contador de id para que la siguiente captura continúe
-- desde la última de la unidad 2. Con valor 1, MariaDB lo ajusta al mayor id
-- existente más uno.
alter table capturas auto_increment = 1;


-- -----------------------------------------------------------------------------
-- 4. Tablas de la unidad 3, en orden inverso al de creación
-- -----------------------------------------------------------------------------

drop table faenas_pescadores;
drop table faenas;
drop table embarcaciones;
drop table tipos_embarcacion;
