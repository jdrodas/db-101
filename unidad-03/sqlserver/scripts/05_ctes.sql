-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 3: SQL avanzado
-- Archivo: 05_ctes.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Ejemplos de CTEs simples, encadenadas y recursivas, con la pregunta de
-- negocio que cada una responde.
--
-- Una CTE (Common Table Expression) se define con WITH nombre AS (consulta)
-- y existe únicamente durante la ejecución de la consulta que la contiene.
-- A diferencia de una subconsulta en FROM, una CTE se declara antes del
-- SELECT principal y puede reutilizarse varias veces dentro de la misma
-- consulta, lo que mejora la legibilidad de consultas con varios pasos.
-- =============================================================================

-- =============================================================================
-- 1. CTEs simples
--
-- Una CTE simple reemplaza una subconsulta en FROM con una sintaxis más
-- legible: el paso intermedio se nombra y se declara antes de usarse,
-- en lugar de anidarse dentro de la consulta principal.
-- =============================================================================

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1.1. Kg totales por faena, reescrito con CTE
--
-- Pregunta: ¿cuánto pesó en total cada faena?
--
-- Es la misma agregación de 04_subqueries.sql (1.3), con el paso intermedio
-- nombrado. Se muestran las 10 faenas con más kg.
-- -----------------------------------------------------------------------------

with totales_faena as (
    select
        f.id as faena_id,
        emb.matricula,
        m.nombre as municipio,
        sum(c.cantidad_kg) as total_kg
    from faenas f
        join embarcaciones emb on emb.id = f.embarcacion_id
        join municipios m on m.id = f.municipio_id
        join capturas c on c.faena_id = f.id
    group by f.id, emb.matricula, m.nombre
)
select top (10)
    faena_id,
    matricula,
    municipio,
    round(total_kg, 2) as total_kg
from totales_faena
order by total_kg desc;
go


-- -----------------------------------------------------------------------------
-- 1.2. Faenas con más pescadores que el promedio
--
-- Pregunta: ¿qué faenas tuvieron una tripulación más numerosa que el
-- promedio de tripulación de todas las faenas?
--
-- La CTE participacion_por_faena se usa dos veces en la consulta: en el
-- FROM principal y en dos subconsultas escalares. Una subconsulta en FROM
-- tendría que escribirse completa en cada uso.
-- Resultado esperado: las 6 faenas con más de un pescador, porque el promedio
-- es de poco más de un pescador por faena.
-- -----------------------------------------------------------------------------

with participacion_por_faena as (
    select
        fp.faena_id,
        count(fp.pescador_id) as total_pescadores
    from faenas_pescadores fp
    group by fp.faena_id
)
select
    ppf.faena_id,
    emb.matricula,
    m.nombre as municipio,
    ppf.total_pescadores,
    (select round(avg(cast(total_pescadores as decimal(10,2))), 2)
     from participacion_por_faena) as promedio_general_pescadores
from participacion_por_faena ppf
    join faenas f on f.id = ppf.faena_id
    join embarcaciones emb on emb.id = f.embarcacion_id
    join municipios m on m.id = f.municipio_id
where ppf.total_pescadores > (
    select avg(cast(total_pescadores as decimal(10,2))) from participacion_por_faena
)
order by ppf.total_pescadores desc, ppf.faena_id;
go


-- =============================================================================
-- 2. CTEs múltiples encadenadas
--
-- Es posible declarar varias CTEs en una misma sentencia WITH, separadas
-- por comas. Cada CTE puede referenciar a las declaradas antes que ella.
-- Este patrón permite construir análisis de varios pasos donde cada paso
-- tiene un nombre claro, facilitando la lectura y el mantenimiento.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Comparación de productividad de pescadores contra el promedio de su cuenca
--
-- Pregunta: ¿qué pescadores capturan más que el promedio de los pescadores
-- de su misma cuenca?
--
-- Paso 1 (kg_por_pescador): total de kg capturado por cada pescador, con la
--   cuenca de su municipio base.
-- Paso 2 (promedio_por_cuenca): promedio de esos totales, agrupado por cuenca.
-- Paso final: compara cada pescador contra el promedio de su propia cuenca.
-- -----------------------------------------------------------------------------

with kg_por_pescador as (
    select
        p.id as pescador_id,
        m.cuenca_id,
        sum(c.cantidad_kg) as total_kg
    from pescadores p
        join municipios m on m.id = p.municipio_id
        join capturas c on c.pescador_id = p.id
    group by p.id, m.cuenca_id
),
promedio_por_cuenca as (
    select
        cuenca_id,
        round(avg(total_kg), 2) as promedio_kg_cuenca
    from kg_por_pescador
    group by cuenca_id
)
select
    kpp.pescador_id,
    cu.nombre as cuenca,
    round(kpp.total_kg, 2) as total_kg_pescador,
    ppc.promedio_kg_cuenca
from kg_por_pescador kpp
    join promedio_por_cuenca ppc on ppc.cuenca_id = kpp.cuenca_id
    join cuencas cu on cu.id = kpp.cuenca_id
where kpp.total_kg > ppc.promedio_kg_cuenca
order by cu.nombre, kpp.total_kg desc;
go


-- -----------------------------------------------------------------------------
-- 2.2. Ranking de municipios por productividad, con clasificación
--
-- Pregunta: ¿cómo se clasifican los municipios según su productividad
-- pesquera total: alta, media o baja?
--
-- Paso 1 (kg_por_municipio): total de kg por municipio de salida de la faena.
-- Paso 2 (estadisticas_generales): promedio del conjunto.
-- Paso final: clasifica cada municipio comparándolo contra el promedio
-- general, usando CASE WHEN sobre el valor calculado en el paso anterior.
-- El umbral de clasificación se define como un porcentaje del promedio:
-- por encima del 120% del promedio es 'alta', por debajo del 80% es 'baja',
-- el resto es 'media'. Este criterio es una simplificación pedagógica;
-- en la práctica profesional los umbrales de clasificación suelen surgir
-- de análisis estadístico o reglas de negocio específicas del dominio.
-- -----------------------------------------------------------------------------

with kg_por_municipio as (
    select
        m.id as municipio_id,
        m.nombre as municipio,
        sum(c.cantidad_kg) as total_kg
    from municipios m
        join faenas f on f.municipio_id = m.id
        join capturas c on c.faena_id = f.id
    group by m.id, m.nombre
),
estadisticas_generales as (
    select
        round(avg(total_kg), 2) as promedio_general
    from kg_por_municipio
)
select
    kpm.municipio,
    round(kpm.total_kg, 2) as total_kg,
    eg.promedio_general,
    case
        when kpm.total_kg > eg.promedio_general * 1.2
            then N'alta'
        when kpm.total_kg < eg.promedio_general * 0.8
            then N'baja'
        else N'media'
    end as clasificacion_productividad
from kg_por_municipio kpm
    cross join estadisticas_generales eg
order by kpm.total_kg desc, kpm.municipio;
go


-- =============================================================================
-- 3. CTE recursiva
--
-- Una CTE recursiva se declara con WITH y consta de dos partes unidas por
-- UNION ALL. En SQL Server no se escribe la palabra RECURSIVE (el motor la
-- reconoce porque la CTE se referencia a sí misma). La lista de columnas de la
-- CTE es opcional; aquí se declara (dia, ultimo_dia) para que se vea cuáles son:
--   1. Consulta ancla (caso base): produce las filas iniciales.
--   2. Consulta recursiva: referencia a la CTE misma y produce nuevas filas
--      a partir de las anteriores, hasta que no se generan filas nuevas.
--
-- Se usa para recorrer estructuras jerárquicas o secuenciales que no
-- tienen una profundidad fija conocida de antemano.
--
-- El dominio de pesca artesanal no tiene una jerarquía natural evidente
-- (no hay categorías anidadas ni árboles organizacionales). Para ilustrar
-- el concepto de forma honesta, se construye una CTE recursiva sobre una
-- secuencia temporal: generar la serie de fechas del período de faenas
-- registradas, útil para detectar días sin actividad pesquera.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 3.1. Serie de fechas del período de faenas y su actividad diaria
--
-- Pregunta: para cada día del período en que hay faenas registradas,
-- ¿cuántas faenas zarparon y cuántos kg se capturaron ese día?
--
-- Caso base: el primer día es la fecha mínima de fecha_salida en faenas.
-- Caso recursivo: cada fila siguiente suma un día a la anterior, hasta
-- alcanzar la fecha máxima de fecha_salida en faenas.
--
-- Este patrón (generar una serie de fechas) es uno de los usos más
-- comunes de CTE recursiva en la práctica profesional, porque permite
-- identificar huecos (días sin actividad) que un GROUP BY simple no
-- puede mostrar, ya que un GROUP BY solo agrupa filas que existen.
--
-- Los kg de una faena de varios días se suman al día en que zarpó.
-- El último día se calcula una sola vez en el caso base y se arrastra como una
-- columna más de la CTE (ultimo_dia). Así la parte recursiva no necesita una
-- subconsulta con función de agregación, que SQL Server no permite en esa parte.
-- SQL Server limita la recursión a 100 niveles por defecto; esta serie tiene
-- 97 días, así que cabe, pero se agrega OPTION (MAXRECURSION 200) para que no
-- dependa de ese límite (0 significa sin límite).
-- dateadd(day, 1, fecha) suma un día.
-- Resultado esperado: 97 filas, una por día del 5 de enero al 11 de abril. Los
-- 28 días sin faenas (24 fines de semana, el 30 y 31 de marzo y el 6 y 7 de
-- abril) aparecen como 'Sin actividad'.
-- -----------------------------------------------------------------------------

with serie_dias (dia, ultimo_dia) as (
    -- caso base: el primer día del período, y el último para saber dónde parar
    select min(cast(fecha_salida as date)), max(cast(fecha_salida as date))
    from faenas
    union all
    -- caso recursivo: cada día siguiente, hasta llegar al último
    select dateadd(day, 1, sd.dia), sd.ultimo_dia
    from serie_dias sd
    where sd.dia < sd.ultimo_dia
),
actividad_por_dia as (
    select
        cast(f.fecha_salida as date) as dia,
        count(distinct f.id) as faenas_zarpadas,
        coalesce(sum(c.cantidad_kg), 0) as total_kg
    from faenas f
        left join capturas c on c.faena_id = f.id
    group by cast(f.fecha_salida as date)
)
select
    sd.dia,
    coalesce(ap.faenas_zarpadas, 0) as faenas_zarpadas,
    coalesce(ap.total_kg, 0) as total_kg,
    case
        when ap.faenas_zarpadas is null then N'Sin actividad'
        else N'Con actividad'
    end as estado_dia
from serie_dias sd
    left join actividad_por_dia ap on ap.dia = sd.dia
order by sd.dia
option (maxrecursion 200);
go
