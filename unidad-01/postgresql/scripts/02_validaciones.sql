-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 1: Fundamentos y diseño de bases de datos relacionales
-- Archivo: 02_validaciones.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql antes de este script.

-- Propósito:
-- Comprobar que las restricciones del esquema rechazan datos inválidos.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Validación de restricciones

-- Los siguientes bloques verifican que las restricciones del esquema funcionan
-- correctamente. Cada sentencia debe fallar con un error de integridad.
-- Ejecutar de forma independiente, no dentro de una transacción activa.
-- -----------------------------------------------------------------------------

-- Prueba 1: nombre_cientifico duplicado debe violar especie_nombre_cientifico_uk
-- Resultado esperado: ERROR - duplicate key value violates unique constraint

insert into especies (nombre_comun, nombre_cientifico)
values ('Bocachico de río', 'Prochilodus magdalenae');


-- Prueba 2: municipio con departamento inexistente debe violar municipio_departamento_fk
-- Resultado esperado: ERROR - insert or update on table violates foreign key constraint

insert into municipios (nombre, departamento_id, cuenca_id)
values ('Municipio Ficticio', 9999, 1);


-- Prueba 3: especie_cuenca duplicada debe violar especies_cuencas_pk
-- Resultado esperado: ERROR - duplicate key value violates unique constraint

insert into especies_cuencas (especie_id, cuenca_id)
select especie_id, cuenca_id
from especies_cuencas
limit 1;

-- Prueba 4: municipio con nombre duplicado en el mismo departamento
--           debe violar municipio_nombre_departamento_uk
-- Resultado esperado: ERROR - duplicate key value violates unique constraint

insert into municipios (nombre, departamento_id, cuenca_id)
select nombre, departamento_id, cuenca_id
from municipios
where nombre = 'Turbo';
