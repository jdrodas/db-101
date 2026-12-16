-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 1: Fundamentos y diseño de bases de datos relacionales
-- Archivo: 99_drop.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Conectarse a pesca_db con el usuario pesca_usr.

-- Propósito:
-- Zona de peligro: borra las tablas de la unidad en orden inverso al de creación.
-- =============================================================================

use pesca_db;
go

drop table especies_cuencas;
go
drop table especies;
go
drop table municipios;
go
drop table departamentos;
go
drop table cuencas;
go
