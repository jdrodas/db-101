-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 3: SQL avanzado
-- Archivo: 06_window_functions.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Ejemplos de funciones de ventana: ranking, numeración, acumulados y
-- comparación con filas vecinas, con la pregunta de negocio que cada una responde.
--
-- Una función de ventana realiza un cálculo sobre un conjunto de filas
-- relacionadas con la fila actual, SIN colapsar el resultado en una sola
-- fila por grupo (a diferencia de GROUP BY con funciones agregadas).
-- Cada fila conserva su identidad individual, y el cálculo de ventana
-- se agrega como una columna adicional.
-- =============================================================================

-- =============================================================================
-- 1. Ranking
--
-- RANK(), DENSE_RANK() y ROW_NUMBER() asignan una posición a cada fila
-- dentro de su partición, según el ORDER BY especificado. Difieren en
-- cómo tratan los empates:
--   ROW_NUMBER()  asigna números consecutivos únicos, incluso con empates.
--   RANK()        asigna el mismo número a los empates y salta posiciones
--                 después de un empate (1, 2, 2, 4).
--   DENSE_RANK()  asigna el mismo número a los empates sin saltar
--                 posiciones (1, 2, 2, 3).
-- =============================================================================

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1.1. Ranking de pescadores por kg total capturado
--
-- Pregunta: ¿en qué posición queda cada pescador según su producción total?
--
-- Se usa RANK() porque interesa que los empates compartan posición y que
-- la siguiente posición refleje cuántos pescadores quedaron por encima.
-- La función de ventana se evalúa después de GROUP BY, por eso puede usar
-- el agregado sum(c.cantidad_kg) en su ORDER BY.
-- -----------------------------------------------------------------------------

select
    p.id as pescador_id,
    m.nombre as municipio_base,
    round(sum(c.cantidad_kg), 2) as total_kg,
    rank() over (order by sum(c.cantidad_kg) desc) as posicion_ranking
from pescadores p
    join municipios m on m.id = p.municipio_id
    join capturas c on c.pescador_id = p.id
group by p.id, m.nombre
order by posicion_ranking, p.id;
go


-- -----------------------------------------------------------------------------
-- 1.2. Comparación de ROW_NUMBER, RANK y DENSE_RANK sobre el mismo conjunto
--
-- Pregunta pedagógica: ¿cómo difieren las tres funciones cuando hay empates?
--
-- Se ordenan las especies por número de capturas, un valor entero en el que
-- sí hay empates, y se comparan las tres funciones en el mismo resultado.
-- Con los kg totales los empates son improbables y las tres columnas
-- serían iguales.
-- ROW_NUMBER siempre asigna números únicos; para que el orden entre empatadas
-- sea predecible se agrega el nombre común como criterio de desempate.
-- Resultado esperado: en las filas con el mismo total_capturas (por ejemplo,
-- Bagre rayado y Bocachico con 54), row_number sigue contando, rank repite la
-- posición y la siguiente salta, y dense_rank repite la posición sin saltar.
-- -----------------------------------------------------------------------------

select
    e.nombre_comun as especie,
    e.nombre_cientifico,
    count(c.id) as total_capturas,
    row_number() over (order by count(c.id) desc, e.nombre_comun) as posicion_row_number,
    rank()       over (order by count(c.id) desc) as posicion_rank,
    dense_rank() over (order by count(c.id) desc) as posicion_dense_rank
from capturas c
    join especies e on e.id = c.especie_id
group by e.id, e.nombre_comun, e.nombre_cientifico
order by total_capturas desc, e.nombre_comun, e.nombre_cientifico;
go


-- -----------------------------------------------------------------------------
-- 1.3. Ranking de especies por cuenca (particionado)
--
-- Pregunta: dentro de cada cuenca, ¿cuál es la especie más capturada?
--
-- PARTITION BY cu.id reinicia el ranking en cada cuenca. Sin la
-- partición, el ranking sería global y no permitiría comparar posiciones
-- dentro de cada cuenca por separado.
-- La cuenca de cada captura se obtiene por la cadena faena -> municipio.
-- -----------------------------------------------------------------------------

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
group by cu.id, cu.nombre, e.id, e.nombre_comun
order by cu.nombre, posicion_en_cuenca, e.nombre_comun;
go


-- =============================================================================
-- 2. Numeración de filas dentro de particiones
--
-- ROW_NUMBER() particionado permite enumerar las filas de cada grupo por
-- separado, útil para identificar "el primero", "el segundo", etc. dentro
-- de cada categoría, o para filtrar un número fijo de filas por grupo.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Las dos capturas más grandes de cada faena
--
-- Pregunta: ¿cuáles fueron las dos capturas de mayor peso en cada faena con
-- tres o más capturas?
--
-- Se numeran las capturas dentro de cada faena ordenadas por cantidad_kg
-- descendente, y se filtra a las dos primeras de cada partición mediante
-- una subconsulta en FROM (las funciones de ventana no pueden usarse
-- directamente en WHERE porque se calculan después de ese filtro).
-- count(*) over (partition by faena_id) agrega a cada fila el total de capturas
-- de su faena, sin colapsarla, y permite descartar las faenas con pocas capturas.
-- -----------------------------------------------------------------------------

select
    faena_id,
    pescador_id,
    especie,
    cantidad_kg,
    posicion_en_faena,
    capturas_en_faena
from (
    select
        c.faena_id,
        c.pescador_id,
        e.nombre_comun as especie,
        c.cantidad_kg,
        row_number() over (
            partition by c.faena_id
            order by c.cantidad_kg desc, c.id
        ) as posicion_en_faena,
        count(*) over (partition by c.faena_id) as capturas_en_faena
    from capturas c
        join especies e on e.id = c.especie_id
) capturas_numeradas
where posicion_en_faena <= 2
  and capturas_en_faena >= 3
order by faena_id, posicion_en_faena;
go


-- -----------------------------------------------------------------------------
-- 2.2. Orden cronológico de las faenas de cada embarcación
--
-- Pregunta: ¿cuál fue la primera, segunda, tercera... faena de cada
-- embarcación, en orden de fecha de salida?
--
-- ROW_NUMBER() es la herramienta natural para este tipo de numeración
-- secuencial. Se muestran tres embarcaciones de abril para que el resultado
-- sea corto.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    f.id as faena_id,
    f.fecha_salida,
    row_number() over (
        partition by f.embarcacion_id
        order by f.fecha_salida
    ) as numero_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where emb.matricula in (N'CART-002', N'STA-003', N'NUQ-002')
order by emb.matricula, numero_faena;
go


-- =============================================================================
-- 3. Cálculos acumulativos (running totals)
--
-- Una función agregada usada como función de ventana (SUM, AVG, COUNT)
-- con ORDER BY en la cláusula OVER calcula el acumulado progresivo hasta
-- la fila actual, en lugar del total del grupo completo.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 3.1. Acumulado progresivo de kg capturados por fecha
--
-- Pregunta: día a día, ¿cuál ha sido el total acumulado de kg capturados
-- desde el inicio del período?
--
-- SUM() OVER (ORDER BY dia) sin PARTITION BY calcula el acumulado sobre
-- todo el conjunto ordenado por fecha. Cada fila muestra la suma de todas
-- las filas anteriores más la propia, hasta llegar al total general en
-- la última fila.
--
-- La función de ventana envuelve a SUM(c.cantidad_kg), que ya es un
-- agregado del GROUP BY. Esto es válido en SQL Server: primero se
-- calcula el agregado por grupo (GROUP BY), y luego la función de
-- ventana opera sobre esos resultados ya agregados.
-- Los kg de una faena de varios días se suman al día en que zarpó.
-- -----------------------------------------------------------------------------

select
    cast(f.fecha_salida as date) as dia,
    round(sum(c.cantidad_kg), 2) as total_kg_dia,
    round(
        sum(sum(c.cantidad_kg)) over (order by cast(f.fecha_salida as date)),
    2) as acumulado_kg
from faenas f
    join capturas c on c.faena_id = f.id
group by cast(f.fecha_salida as date)
order by dia;
go


-- -----------------------------------------------------------------------------
-- 3.2. Porcentaje que representa cada faena sobre el total de su embarcación
--
-- Pregunta: ¿qué porcentaje del total capturado por cada embarcación
-- corresponde a cada una de sus faenas?
--
-- SUM() OVER (PARTITION BY embarcacion_id) sin ORDER BY calcula el total
-- de la partición completa (no un acumulado progresivo), porque no hay
-- ORDER BY dentro de OVER. Se usa para calcular la proporción de cada
-- fila respecto al total de su grupo, sin colapsar las filas individuales.
-- Se muestran tres embarcaciones de abril para que el resultado sea corto.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    f.id as faena_id,
    f.fecha_salida,
    round(sum(c.cantidad_kg), 2) as total_kg_faena,
    round(
        sum(sum(c.cantidad_kg)) over (partition by emb.id),
    2) as total_kg_embarcacion,
    round(
        100.0 * sum(c.cantidad_kg) /
        sum(sum(c.cantidad_kg)) over (partition by emb.id),
    2) as porcentaje_del_total
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join capturas c on c.faena_id = f.id
where emb.matricula in (N'CART-002', N'STA-003', N'NUQ-002')
group by emb.id, emb.matricula, f.id, f.fecha_salida
order by emb.matricula, f.fecha_salida;
go


-- =============================================================================
-- 4. Comparación con filas vecinas y cálculos móviles (LAG, LEAD, ventana móvil)
--
-- LAG() accede al valor de una fila anterior dentro de la partición.
-- LEAD() accede al valor de una fila posterior.
-- Ambas requieren ORDER BY dentro de OVER para definir qué fila es
-- "anterior" o "posterior". Se usan para comparar cada fila contra su
-- vecina inmediata, típicamente para calcular variaciones o diferencias.
--
-- Una función agregada con un marco (ROWS BETWEEN ...) calcula sobre una
-- ventana móvil de filas vecinas, por ejemplo un promedio de las últimas tres.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 4.1. Variación de kg capturados entre faenas consecutivas de una embarcación
--
-- Pregunta: para una embarcación, ¿cuánto varió la producción respecto
-- a su faena inmediatamente anterior?
--
-- LAG(total_kg_faena) OVER (PARTITION BY ... ORDER BY fecha_salida) trae
-- el total de la faena anterior a la fila actual. La primera faena de
-- cada embarcación no tiene faena previa, por lo que LAG retorna NULL.
-- Se muestra la embarcación MAG-001, que tiene varias faenas.
-- -----------------------------------------------------------------------------

select
    matricula,
    faena_id,
    fecha_salida,
    total_kg_faena,
    lag(total_kg_faena) over (
        partition by embarcacion_id
        order by fecha_salida
    ) as kg_faena_anterior,
    round(
        total_kg_faena -
        lag(total_kg_faena) over (
            partition by embarcacion_id
            order by fecha_salida
        ),
    2) as variacion_kg
from (
    select
        emb.id as embarcacion_id,
        emb.matricula,
        f.id as faena_id,
        f.fecha_salida,
        round(sum(c.cantidad_kg), 2) as total_kg_faena
    from faenas f
        join embarcaciones emb on emb.id = f.embarcacion_id
        join capturas c on c.faena_id = f.id
    where emb.matricula = N'MAG-001'
    group by emb.id, emb.matricula, f.id, f.fecha_salida
) totales_por_faena
order by matricula, fecha_salida;
go


-- -----------------------------------------------------------------------------
-- 4.2. Días hasta la siguiente faena de la misma embarcación
--
-- Pregunta: ¿cuántos días pasaron entre una faena y la siguiente de la
-- misma embarcación?
--
-- LEAD(fecha) trae la fecha de la faena siguiente. Los días se cuentan con
-- datediff(day, inicio, fin), que en SQL Server cuenta cuántas medianoches
-- se cruzan entre las dos fechas (no períodos completos de 24 horas). Por eso
-- se comparan solo las fechas, sin la hora, con cast(... as date): así el
-- resultado es la diferencia de días del calendario. SQL Server no permite
-- restar fechas con el operador -. La última faena de la embarcación no
-- tiene siguiente y retorna NULL.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    f.id as faena_id,
    f.fecha_salida,
    lead(f.fecha_salida) over (
        partition by f.embarcacion_id
        order by f.fecha_salida
    ) as fecha_siguiente_faena,
    datediff(
        day,
        cast(f.fecha_salida as date),
        lead(cast(f.fecha_salida as date)) over (
            partition by f.embarcacion_id
            order by f.fecha_salida
        )
    ) as dias_hasta_siguiente_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where emb.matricula = N'MAG-001'
order by emb.matricula, f.fecha_salida;
go


-- -----------------------------------------------------------------------------
-- 4.3. Promedio móvil de kg de las últimas tres faenas
--
-- Pregunta: ¿cómo evoluciona la producción de una embarcación suavizando las
-- variaciones entre faenas?
--
-- ROWS BETWEEN 2 PRECEDING AND CURRENT ROW define un marco de tres filas: la
-- actual y las dos anteriores. En las dos primeras faenas el marco tiene
-- menos filas y el promedio usa solo las disponibles.
-- -----------------------------------------------------------------------------

select
    matricula,
    faena_id,
    fecha_salida,
    total_kg_faena,
    round(
        avg(total_kg_faena) over (
            partition by embarcacion_id
            order by fecha_salida
            rows between 2 preceding and current row
        ),
    2) as promedio_movil_3_faenas
from (
    select
        emb.id as embarcacion_id,
        emb.matricula,
        f.id as faena_id,
        f.fecha_salida,
        round(sum(c.cantidad_kg), 2) as total_kg_faena
    from faenas f
        join embarcaciones emb on emb.id = f.embarcacion_id
        join capturas c on c.faena_id = f.id
    where emb.matricula = N'MAG-001'
    group by emb.id, emb.matricula, f.id, f.fecha_salida
) totales_por_faena
order by matricula, fecha_salida;
go
