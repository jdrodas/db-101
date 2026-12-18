-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 2: Fundamentos de SQL y operaciones básicas
-- Archivo: 02_validaciones.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 2 antes de este script.

-- Propósito:
-- Comprobar que las restricciones rechazan datos inválidos y verificar las reglas
-- del dominio que el esquema todavía no puede garantizar.
-- =============================================================================

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. Validación de restricciones
-- Cada sentencia debe fallar con un error de integridad.
-- Ejecutar de forma independiente, no dentro de una transacción activa.
-- -----------------------------------------------------------------------------

-- Prueba 1: cantidad_kg = 0 debe violar captura_cantidad_kg_ck
-- Resultado esperado: Msg 547 - The INSERT statement conflicted with the CHECK constraint

insert into capturas (pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
values (1, 42, 8, 1, 0, sysdatetime());
go


-- Prueba 2: metodo_id inexistente debe violar captura_metodo_fk
-- Resultado esperado: Msg 547 - The INSERT statement conflicted with the FOREIGN KEY constraint

insert into capturas (pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
values (1, 42, 8, 9999, 5.00, sysdatetime());
go


-- Prueba 3: método de pesca duplicado debe violar metodo_pesca_nombre_uk
-- Resultado esperado: Msg 2627 - Violation of UNIQUE KEY constraint

insert into metodos_pesca (nombre)
values (N'Atarraya');
go


-- -----------------------------------------------------------------------------
-- 2. Reglas del dominio verificadas con consultas
-- Ambas consultas deben devolver cero filas.
-- -----------------------------------------------------------------------------

-- Regla 1: una especie solo se captura en municipios de las cuencas donde está
-- registrada.
-- El esquema no puede garantizarla con los conceptos vistos hasta esta unidad:
-- una llave foránea comprueba que un registro exista y un check no valida datos
-- de otras tablas. No existe un "check foráneo".

select c.id, e.nombre_comun, m.nombre as municipio, cu.nombre as cuenca
from capturas c
join especies   e  on e.id  = c.especie_id
join municipios m  on m.id  = c.municipio_id
join cuencas    cu on cu.id = m.cuenca_id
where not exists (
    select 1
    from especies_cuencas ec
    where ec.especie_id = c.especie_id
      and ec.cuenca_id  = m.cuenca_id
);
go


-- Regla 2: en cada municipio hay al menos un pescador.

select m.id, m.nombre as municipio
from municipios m
where not exists (
    select 1
    from pescadores p
    where p.municipio_id = m.id
);
go
