-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 3: SQL avanzado
-- Archivo: 07_views.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Encapsular como vistas (CREATE VIEW) tres consultas ya construidas y
-- validadas en los scripts anteriores.

-- Prerequisito de privilegios:
-- El usuario pesca_usr necesita el permiso create view. Se otorga desde un
-- usuario administrador (por ejemplo, sa) dentro de pesca_db:
--   grant create view to pesca_usr;
-- Es el mismo permiso que se agregó en el script de creación del esquema de
-- la unidad 1.
--
-- En SQL Server, create view debe ser la primera instrucción de su lote: por
-- eso cada vista va precedida por go.
--
-- Nota de alcance:
-- Estas son vistas simples. Las vistas materializadas, que sí almacenan
-- físicamente el resultado y requieren una estrategia de actualización
-- (REFRESH), se abordan en la Unidad 5 junto con las demás consideraciones de
-- rendimiento y producción del curso.
-- =============================================================================

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. v_faenas_detalle
--
-- Encapsula la consulta que muestra cada faena con su embarcación, tipo de
-- embarcación, municipio de salida, departamento y cuenca en una sola fila
-- (03_joins.sql, 1.2).
--
-- Uso típico: punto de partida para cualquier análisis que necesite el
-- contexto geográfico y operativo completo de una faena, sin repetir
-- la cadena de cinco JOINs en cada consulta nueva.
-- -----------------------------------------------------------------------------

create view v_faenas_detalle as
select
    f.id as faena_id,
    emb.matricula,
    te.nombre as tipo_embarcacion,
    te.impulsion,
    te.capacidad_personas,
    te.capacidad_carga_kg,
    m.nombre as municipio_salida,
    d.nombre as departamento,
    cu.nombre as cuenca,
    f.fecha_salida,
    f.fecha_retorno
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = f.municipio_id
    join departamentos d on d.id = m.departamento_id
    join cuencas cu on cu.id = m.cuenca_id;
go

-- SQL Server no tiene COMMENT ON: la descripción de una vista se guarda como
-- propiedad extendida (nivel VIEW), igual que la de las tablas.
exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Faenas con embarcación, tipo, municipio de salida, departamento y cuenca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'VIEW',   @level1name = N'v_faenas_detalle';
go


-- -----------------------------------------------------------------------------
-- 2. v_productividad_pescador
--
-- Encapsula la consulta de 04_subqueries.sql (3.2): total de capturas y kg
-- acumulados por pescador, con su municipio y cuenca base.
--
-- Uso típico: base para consultas de ranking, comparación entre pescadores
-- o análisis de productividad por municipio y cuenca.
-- -----------------------------------------------------------------------------

create view v_productividad_pescador as
select
    p.id as pescador_id,
    m.nombre as municipio_base,
    cu.nombre as cuenca_base,
    count(c.id) as total_capturas,
    round(sum(c.cantidad_kg), 2) as total_kg
from pescadores p
    join municipios m on m.id = p.municipio_id
    join cuencas cu on cu.id = m.cuenca_id
    join capturas c on c.pescador_id = p.id
group by p.id, m.nombre, cu.nombre;
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Total de capturas y kg acumulados por pescador.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'VIEW',   @level1name = N'v_productividad_pescador';
go


-- -----------------------------------------------------------------------------
-- 3. v_ranking_especies_cuenca
--
-- Encapsula la consulta de 06_window_functions.sql (1.3): posición de cada
-- especie dentro de su cuenca según el total de kg capturado, usando
-- RANK() particionado por cuenca.
--
-- Uso típico: identificar rápidamente la especie líder de cada cuenca
-- (posicion_en_cuenca = 1) o comparar el desempeño relativo de una
-- especie dentro de su cuenca sin recalcular el ranking cada vez.
-- -----------------------------------------------------------------------------

create view v_ranking_especies_cuenca as
select
    cu.nombre as cuenca,
    e.nombre_comun as especie,
    round(sum(c.cantidad_kg), 2) as total_kg,
    rank() over (
        partition by cu.id
        order by sum(c.cantidad_kg) desc
    ) as posicion_en_cuenca
from capturas c
    join especies e on e.id = c.especie_id
    join faenas f on f.id = c.faena_id
    join municipios m on m.id = f.municipio_id
    join cuencas cu on cu.id = m.cuenca_id
group by cu.id, cu.nombre, e.id, e.nombre_comun;
go

exec sys.sp_addextendedproperty @name = N'MS_Description',
    @value = N'Ranking de especies por kg capturado, particionado por cuenca.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'VIEW',   @level1name = N'v_ranking_especies_cuenca';
go


-- -----------------------------------------------------------------------------
-- Consultas de verificación
--
-- Estas consultas muestran el valor de las vistas: preguntas que antes
-- requerían repetir varios JOINs ahora se responden con un SELECT simple
-- sobre la vista, como si fuera una tabla más.
-- -----------------------------------------------------------------------------

-- Faenas en curso con su contexto completo, sin repetir JOINs
select *
from v_faenas_detalle
where fecha_retorno is null
order by fecha_salida;
go

-- Los 5 pescadores más productivos
select top (5) *
from v_productividad_pescador
order by total_kg desc;
go

-- La especie líder de cada cuenca
select cuenca, especie, total_kg
from v_ranking_especies_cuenca
where posicion_en_cuenca = 1
order by cuenca;
go

-- Combinar dos vistas: productividad de los pescadores que operan en la cuenca
-- cuya especie líder es la Corvina
select vp.*
from v_productividad_pescador vp
where vp.cuenca_base in (
    select cuenca
    from v_ranking_especies_cuenca
    where especie = N'Corvina'
      and posicion_en_cuenca = 1
)
order by vp.total_kg desc;
go
