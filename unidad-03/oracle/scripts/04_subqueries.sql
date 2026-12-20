-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 3: SQL avanzado
-- Archivo: 04_subqueries.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Ejemplos de subconsultas en las cláusulas WHERE, SELECT y FROM, y de
-- subconsultas correlacionadas, con la pregunta de negocio que cada una responde.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Subconsultas en WHERE
--
-- Una subconsulta en WHERE filtra las filas del resultado principal según
-- una condición que involucra un conjunto de valores calculados por separado.
-- Se usa cuando el criterio de filtro no puede expresarse directamente
-- como una condición sobre columnas de las tablas del FROM principal.
-- -----------------------------------------------------------------------------

-- -----------------------------------------------------------------------------
-- 1.1. Capturas de especies que habitan la cuenca Pacífico
--
-- Pregunta: ¿qué capturas corresponden a especies propias del Pacífico?
--
-- La subconsulta produce el conjunto de especie_id que tienen distribución
-- en el Pacífico. El operador IN verifica si cada especie_id de la consulta
-- exterior pertenece a ese conjunto.
-- -----------------------------------------------------------------------------

select
    c.id as captura_id,
    c.fecha_hora,
    e.nombre_comun as especie,
    mt.nombre as metodo,
    c.cantidad_kg
from capturas c
    join especies e on e.id = c.especie_id
    join metodos_pesca mt on mt.id = c.metodo_id
where c.especie_id in (
    select ec.especie_id
    from especies_cuencas ec
        join cuencas cu on cu.id = ec.cuenca_id
    where cu.nombre = 'Pacífico'
)
order by c.fecha_hora;


-- -----------------------------------------------------------------------------
-- 1.2. Pescadores con más de diez faenas
--
-- Pregunta: ¿qué pescadores tienen experiencia en muchos viajes?
--
-- La subconsulta cuenta las faenas por pescador y retorna los pescador_id
-- que superan el umbral. El resultado principal muestra el detalle de
-- cada uno de esos pescadores.
-- Con los datos actuales los pescadores tienen entre 4 y 19 faenas; el umbral
-- de diez deja a 23 de los 56.
-- -----------------------------------------------------------------------------

select
    p.id as pescador_id,
    m.nombre as municipio_base,
    cu.nombre as cuenca_base
from pescadores p
    join municipios m on m.id = p.municipio_id
    join cuencas cu on cu.id = m.cuenca_id
where p.id in (
    select fp.pescador_id
    from faenas_pescadores fp
    group by fp.pescador_id
    having count(fp.faena_id) > 10
)
order by p.id;


-- -----------------------------------------------------------------------------
-- 1.3. Faenas cuya captura total supera el promedio general
--
-- Pregunta: ¿qué faenas produjeron más kg que el promedio de todas las faenas?
--
-- La subconsulta escalar calcula el promedio de kg por faena.
-- La consulta exterior compara cada faena contra ese valor.
--
-- Nota: una subconsulta escalar retorna exactamente un valor (una fila,
-- una columna). Si retorna más de una fila, Oracle lanza el error ORA-01427.
-- El uso de AVG sobre SUM garantiza que sea escalar.
-- Se muestran las 10 faenas con más kg.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    m.nombre as municipio,
    f.fecha_salida,
    round(sum(c.cantidad_kg), 2) as total_kg_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join municipios m on m.id = f.municipio_id
    join capturas c on c.faena_id = f.id
group by f.id, emb.matricula, m.nombre, f.fecha_salida
having sum(c.cantidad_kg) > (
    select avg(total_por_faena)
    from (
        select sum(c2.cantidad_kg) as total_por_faena
        from capturas c2
        group by c2.faena_id
    ) promedios
)
order by total_kg_faena desc
fetch first 10 rows only;


-- -----------------------------------------------------------------------------
-- 1.4. Embarcaciones sin ninguna faena
--
-- Pregunta: ¿qué embarcaciones registradas todavía no han hecho una faena?
--
-- NOT IN es la forma más directa de expresar "no pertenece al conjunto".
-- Se usa aquí como alternativa al LEFT JOIN con IS NULL de 03_joins.sql (2.1),
-- para mostrar que ambas formas producen el mismo resultado.
-- Con NOT IN la subconsulta no debe devolver NULL: un solo NULL en el conjunto
-- hace que la condición nunca sea verdadera. Aquí no ocurre porque
-- faenas.embarcacion_id es NOT NULL.
-- Resultado esperado: BSO-002 y NUQ-003.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    te.nombre as tipo_embarcacion,
    m.nombre as puerto_base
from embarcaciones emb
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = emb.municipio_id
where emb.id not in (
    select f.embarcacion_id
    from faenas f
)
order by emb.matricula;


-- =============================================================================
-- 2. Subconsultas en SELECT
--
-- Una subconsulta en SELECT es escalar: devuelve un solo valor para cada fila
-- del resultado, y se usa como una columna más. Cuando referencia la fila
-- exterior es una subconsulta correlacionada (sección 4).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Embarcaciones y faenas de cada tipo de embarcación
--
-- Pregunta: ¿cuántas embarcaciones y cuántas faenas tiene cada tipo?
--
-- Cada subconsulta calcula un valor para el tipo de la fila actual. COUNT
-- devuelve 0 cuando no hay filas, por eso la Piragua aparece con 0 sin
-- necesidad de un LEFT JOIN.
-- -----------------------------------------------------------------------------

select
    te.nombre as tipo,
    te.impulsion,
    (select count(*)
     from embarcaciones emb
     where emb.tipo_embarcacion_id = te.id) as total_embarcaciones,
    (select count(*)
     from faenas f
         join embarcaciones emb on emb.id = f.embarcacion_id
     where emb.tipo_embarcacion_id = te.id) as total_faenas
from tipos_embarcacion te
order by te.capacidad_personas;


-- =============================================================================
-- 3. Subconsultas en FROM (tablas derivadas)
--
-- Una subconsulta en FROM genera un conjunto de resultados temporal que
-- se trata como si fuera una tabla. Se le asigna un alias y se puede
-- referenciar en el SELECT y WHERE de la consulta exterior.
-- Se usa cuando la pregunta requiere dos pasos de agregación: primero
-- calcular un resumen, luego operar sobre ese resumen.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 3.1. Promedio de kg por faena, agrupado por cuenca
--
-- Pregunta: ¿en qué cuenca las faenas son más productivas en promedio?
--
-- No es posible responder esta pregunta con un solo GROUP BY porque
-- requiere dos niveles: primero sumar kg por faena, luego promediar
-- esas sumas por cuenca. La subconsulta en FROM resuelve el primer nivel.
-- -----------------------------------------------------------------------------

select
    resumen.cuenca,
    count(*) as total_faenas,
    round(avg(resumen.total_kg), 2) as promedio_kg_por_faena,
    round(sum(resumen.total_kg), 2) as total_kg_cuenca
from (
    select
        cu.nombre as cuenca,
        f.id as faena_id,
        sum(c.cantidad_kg) as total_kg
    from faenas f
        join municipios m on m.id = f.municipio_id
        join cuencas cu on cu.id = m.cuenca_id
        join capturas c on c.faena_id = f.id
    group by cu.nombre, f.id
) resumen
group by resumen.cuenca
order by promedio_kg_por_faena desc;


-- -----------------------------------------------------------------------------
-- 3.2. Ranking de pescadores por kg total capturado
--
-- Pregunta: ¿cuáles son los tres pescadores más productivos?
--
-- La subconsulta en FROM agrega primero el total de kg por pescador.
-- La consulta exterior ordena y limita el resultado.
-- Este patrón de dos niveles permite poner ORDER BY y FETCH FIRST sobre
-- un resultado ya agregado.
-- -----------------------------------------------------------------------------

select
    productividad.pescador_id,
    productividad.municipio_base,
    productividad.total_capturas,
    productividad.total_kg
from (
    select
        p.id as pescador_id,
        m.nombre as municipio_base,
        count(c.id) as total_capturas,
        round(sum(c.cantidad_kg), 2) as total_kg
    from pescadores p
        join municipios m on m.id = p.municipio_id
        join capturas c on c.pescador_id = p.id
    group by p.id, m.nombre
) productividad
order by productividad.total_kg desc
fetch first 3 rows only;


-- -----------------------------------------------------------------------------
-- 3.3. Métodos de pesca con captura por encima y por debajo del promedio
--
-- Pregunta: ¿qué métodos producen capturas por encima del promedio
-- general y cuáles quedan por debajo?
--
-- La subconsulta en FROM calcula el promedio de kg por método.
-- La consulta exterior agrega la comparación contra el promedio general.
--
-- CASE WHEN evalúa condiciones en orden y retorna el primer valor
-- cuya condición es verdadera. Es el equivalente SQL de un if/else.
-- -----------------------------------------------------------------------------

select
    por_metodo.metodo,
    por_metodo.total_capturas,
    por_metodo.promedio_kg,
    (select round(avg(c2.cantidad_kg), 2)
     from capturas c2) as promedio_general_kg,
    case
        when por_metodo.promedio_kg >
             (select avg(c2.cantidad_kg) from capturas c2)
        then 'por encima del promedio'
        else 'por debajo del promedio'
    end as comparacion
from (
    select
        mt.nombre as metodo,
        count(c.id) as total_capturas,
        round(avg(c.cantidad_kg), 2) as promedio_kg
    from capturas c
        join metodos_pesca mt on mt.id = c.metodo_id
    group by mt.id, mt.nombre
) por_metodo
order by por_metodo.promedio_kg desc;


-- =============================================================================
-- 4. Subconsultas correlacionadas
--
-- Una subconsulta correlacionada referencia una columna de la consulta
-- exterior. A diferencia de las subconsultas no correlacionadas (que se
-- ejecutan una sola vez), una subconsulta correlacionada se ejecuta una
-- vez por cada fila que procesa la consulta exterior.
--
-- Son más costosas en términos de rendimiento que los JOINs equivalentes,
-- pero expresan ciertos tipos de preguntas de forma más natural y directa.
-- Se usan cuando la pregunta requiere comparar cada fila contra un valor
-- calculado específicamente para esa fila.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 4.1. Captura máxima de cada pescador en cada faena
--
-- Pregunta: en las faenas donde un pescador hizo más de una captura, ¿cuál
-- fue la más grande de cada pescador?
--
-- Las subconsultas correlacionadas referencian c.pescador_id y c.faena_id
-- de la fila actual: la primera calcula el máximo solo dentro de esa
-- combinación pescador-faena, y la segunda cuenta cuántas capturas tiene.
-- Si dos capturas empataran en el máximo, aparecerían ambas.
-- -----------------------------------------------------------------------------

select
    c.id as captura_id,
    c.faena_id,
    c.pescador_id,
    e.nombre_comun as especie,
    c.cantidad_kg
from capturas c
    join especies e on e.id = c.especie_id
where c.cantidad_kg = (
    select max(c2.cantidad_kg)
    from capturas c2
    where c2.pescador_id = c.pescador_id    -- correlación: mismo pescador
      and c2.faena_id = c.faena_id          -- correlación: misma faena
)
  and (
    select count(*)
    from capturas c3
    where c3.pescador_id = c.pescador_id    -- correlación: mismo pescador
      and c3.faena_id = c.faena_id          -- correlación: misma faena
) > 1
order by c.faena_id, c.pescador_id;


-- -----------------------------------------------------------------------------
-- 4.2. Municipios cuya captura total supera el promedio de los demás
-- municipios de su mismo departamento
--
-- Pregunta: ¿qué municipios producen más que el promedio de los demás
-- municipios de su mismo departamento?
--
-- Se calcula el total de kg por municipio en una tabla derivada. La subconsulta
-- correlacionada vuelve a calcular ese total y promedia el de los otros
-- municipios del mismo departamento (excluyendo el municipio actual con
-- k2.municipio_id <> k.municipio_id). Esto es un cálculo relativo: el umbral
-- cambia para cada municipio según el departamento al que pertenece. Los
-- departamentos con un solo municipio no tienen "otros" con quien compararse,
-- el promedio es NULL y no aparecen.
--
-- Nota sobre Oracle: la correlación (k.departamento_id, k.municipio_id) se
-- escribe en el WHERE de la subconsulta. Oracle no permite referenciar la
-- consulta exterior desde dentro de una vista en línea (tabla derivada) anidada
-- (error ORA-00904), que es como podría escribirse para evitar repetir el
-- cálculo. Una CTE (tema de 05_ctes.sql) permite declarar el total por
-- municipio una sola vez y usarlo en los dos lados de la comparación.
-- -----------------------------------------------------------------------------

select
    k.municipio,
    k.departamento,
    round(k.total_kg, 2) as total_kg
from (
    select
        m.id as municipio_id,
        m.nombre as municipio,
        d.id as departamento_id,
        d.nombre as departamento,
        sum(c.cantidad_kg) as total_kg
    from municipios m
        join departamentos d on d.id = m.departamento_id
        join faenas f on f.municipio_id = m.id
        join capturas c on c.faena_id = f.id
    group by m.id, m.nombre, d.id, d.nombre
) k
where k.total_kg > (
    select avg(k2.total_kg)
    from (
        select
            m2.id as municipio_id,
            m2.departamento_id,
            sum(c2.cantidad_kg) as total_kg
        from municipios m2
            join faenas f2 on f2.municipio_id = m2.id
            join capturas c2 on c2.faena_id = f2.id
        group by m2.id, m2.departamento_id
    ) k2
    where k2.departamento_id = k.departamento_id    -- correlación: mismo departamento
      and k2.municipio_id <> k.municipio_id         -- excluye el municipio actual
)
order by k.departamento, total_kg desc;


-- -----------------------------------------------------------------------------
-- 4.3. Especies capturadas en TODAS las cuencas donde habitan
--
-- Pregunta: ¿hay alguna especie que tenga capturas registradas en todas
-- las cuencas donde su distribución está catalogada?
--
-- La subconsulta correlacionada cuenta cuántas cuencas tiene catalogadas
-- la especie (según especies_cuencas). La consulta exterior cuenta en cuántas
-- cuencas distintas esa especie tiene capturas reales. Cuando ambos números
-- coinciden, la especie tiene presencia completa en el dominio registrado.
-- Resultado esperado: las 18 especies que tienen capturas (Jurel aparece dos
-- veces, una por cada especie con ese nombre). Sierra y Pargo lunarejo no
-- tienen capturas y no aparecen.
-- -----------------------------------------------------------------------------

select
    e.nombre_comun as especie,
    e.nombre_cientifico,
    count(distinct m.cuenca_id) as cuencas_con_captura,
    (
        select count(*)
        from especies_cuencas ec2
        where ec2.especie_id = e.id         -- correlación: misma especie
    ) as cuencas_catalogadas
from especies e
    join capturas c on c.especie_id = e.id
    join faenas f on f.id = c.faena_id
    join municipios m on m.id = f.municipio_id
group by e.id, e.nombre_comun, e.nombre_cientifico
having count(distinct m.cuenca_id) = (
    select count(*)
    from especies_cuencas ec3
    where ec3.especie_id = e.id             -- correlación: misma especie
)
order by e.nombre_comun, e.nombre_cientifico;
