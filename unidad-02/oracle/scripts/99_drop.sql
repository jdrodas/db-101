-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 2: Fundamentos de SQL y operaciones básicas
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Conectarse a FREEPDB1 con el usuario pesca_usr.

-- Propósito:
-- Zona de peligro: borra las tablas de la unidad 2 en orden inverso al de creación.
-- Debe ejecutarse antes que 99_drop.sql de la unidad 1.
-- =============================================================================

-- purge elimina la tabla sin enviarla a la papelera de reciclaje de Oracle
drop table capturas purge;
drop table pescadores purge;
drop table metodos_pesca purge;
