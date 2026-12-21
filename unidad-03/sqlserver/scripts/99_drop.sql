-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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
-- Nota: municipio_id queda como última columna de capturas, porque SQL Server
-- agrega las columnas al final. Los datos y las restricciones son los mismos
-- de la unidad 2; solo cambia la posición de la columna.
-- =============================================================================

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. Vistas
-- -----------------------------------------------------------------------------

drop view v_ranking_especies_cuenca;
go
drop view v_productividad_pescador;
go
drop view v_faenas_detalle;
go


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
    where fecha_salida >= '2026-04-01 00:00:00'
);
go

-- Verificación: deben quedar las 593 capturas y 3615.01 kg de la unidad 2
select count(*) as total_capturas, sum(cantidad_kg) as total_kg
from capturas;
go


-- -----------------------------------------------------------------------------
-- 3. Estructura de capturas de la unidad 2
-- -----------------------------------------------------------------------------

-- 3.1. Retirar la llave foránea compuesta y la restricción de unicidad.
-- Al eliminar la restricción unique, SQL Server elimina también el índice que
-- creó para respaldarla.
alter table capturas
    drop constraint captura_faena_pescador_fk;
go

alter table capturas
    drop constraint captura_faena_pescador_especie_metodo_cantidad_fecha_uk;
go

-- 3.2. Recuperar municipio_id: se agrega sin NOT NULL, se llena desde la faena
-- y luego se exige, igual que se hizo al refactorizar en 00_schema.sql.
alter table capturas add municipio_id int;
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Municipio donde ocurrió el evento de captura.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'TABLE',  @level1name = N'capturas',
    @level2type = N'COLUMN', @level2name = N'municipio_id';
go

update c
set c.municipio_id = f.municipio_id
from capturas c
    join faenas f on f.id = c.faena_id;
go

-- Verificar que todas las capturas tienen municipio_id antes de activar NOT NULL.
-- Si este SELECT devuelve un valor mayor que cero, detenerse y revisar.
select count(*) as capturas_sin_municipio
from capturas
where municipio_id is null;
go

alter table capturas alter column municipio_id int not null;
go

alter table capturas
    add constraint captura_municipio_fk foreign key (municipio_id) references municipios (id);
go

create index captura_municipio_ix on capturas (municipio_id);
go

-- 3.3. Recuperar la llave foránea simple sobre pescador_id.
-- El índice captura_pescador_ix de la unidad 2 nunca se eliminó.
alter table capturas
    add constraint captura_pescador_fk foreign key (pescador_id) references pescadores (id);
go

-- 3.4. Retirar faena_id. Ya no la usa ninguna restricción. Al retirar la
-- columna también desaparece su descripción (propiedad extendida).
alter table capturas drop column faena_id;
go


-- -----------------------------------------------------------------------------
-- 4. Tablas de la unidad 3, en orden inverso al de creación
-- -----------------------------------------------------------------------------

drop table faenas_pescadores;
go
drop table faenas;
go
drop table embarcaciones;
go
drop table tipos_embarcacion;
go


-- -----------------------------------------------------------------------------
-- 5. Contador de identidad de capturas (opcional)
-- Tras borrar las 23 capturas de abril, el contador sigue en el último valor
-- usado: la próxima captura recibiría un id más alto que el siguiente a la
-- última de la unidad 2 (594). Se ajusta al mayor id existente.
-- DBCC CHECKIDENT exige ser propietario de la tabla o miembro de db_owner o
-- db_ddladmin. Si pesca_usr no tiene ese rol, el comando falla con un error de
-- permisos: se ejecuta con un usuario administrador (por ejemplo, sa) o se
-- omite; solo cambian los identificadores de las capturas futuras.
-- -----------------------------------------------------------------------------

declare @ultimo_id int = (select max(id) from capturas);
dbcc checkident ('capturas', reseed, @ultimo_id);
go
