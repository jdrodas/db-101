-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 2: Fundamentos de SQL y operaciones básicas
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Conectarse a pesca_db con el usuario pesca_usr.

-- Propósito:
-- Zona de peligro: borra las tablas de la unidad 2 en orden inverso al de creación.
-- Debe ejecutarse antes que 99_drop.sql de la unidad 1.
-- =============================================================================

use pesca_db;
go

drop table capturas;
go
drop table pescadores;
go
drop table metodos_pesca;
go
