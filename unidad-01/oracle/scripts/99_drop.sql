-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 1: Fundamentos y diseño de bases de datos relacionales
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Conectarse a FREEPDB1 con el usuario pesca_usr.

-- Propósito:
-- Zona de peligro: borra las tablas de la unidad en orden inverso al de creación.
-- =============================================================================

-- purge elimina la tabla sin enviarla a la papelera de reciclaje de Oracle
drop table especies_cuencas purge;
drop table especies purge;
drop table municipios purge;
drop table departamentos purge;
drop table cuencas purge;
