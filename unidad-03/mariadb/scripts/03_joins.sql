-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 3: SQL avanzado
-- Archivo: 03_joins.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Ejemplos de referencia de cada tipo de JOIN aplicados al dominio, con la
-- pregunta de negocio que cada uno responde.

-- Principio de lectura de cada consulta:
--   Cada bloque incluye la pregunta de negocio que responde, el tipo de JOIN
--   utilizado, la justificación de por qué ese tipo es el adecuado para esa
--   pregunta, y el resultado esperado en términos del dominio.
-- =============================================================================

use pesca_db;
set names utf8mb4;

-- -----------------------------------------------------------------------------
-- 1. INNER JOIN
--
-- Retorna únicamente las filas que tienen correspondencia en AMBAS tablas.
-- Es el JOIN más común: se usa cuando solo interesan los registros que
-- tienen relación confirmada en los dos lados.
-- -----------------------------------------------------------------------------

-- -----------------------------------------------------------------------------
-- 1.1. Capturas con nombre de especie y método
--
-- Pregunta: ¿qué se capturó, con qué método y cuánto pesó en cada evento?
--
-- Se usa INNER JOIN porque solo interesan las capturas que tienen especie y
-- método válidos registrados; el esquema ya garantiza que toda captura los
-- tiene (NOT NULL y llave foránea).
-- Resultado esperado: las 20 capturas más recientes.
-- -----------------------------------------------------------------------------

select
    c.id as captura_id,
    c.fecha_hora,
    e.nombre_comun as especie,
    e.nombre_cientifico,
    mt.nombre as metodo,
    c.cantidad_kg
from capturas c
    join especies e on e.id = c.especie_id
    join metodos_pesca mt on mt.id = c.metodo_id
order by c.fecha_hora desc
limit 20;


-- -----------------------------------------------------------------------------
-- 1.2. Faenas con embarcación y municipio de salida
--
-- Pregunta: ¿desde qué municipio salió cada faena y en qué embarcación?
--
-- Se usa INNER JOIN porque una faena siempre tiene embarcación y municipio
-- (NOT NULL en el esquema). No hay faenas huérfanas posibles.
-- Resultado esperado: 553 filas, una por faena, de la más antigua a la más reciente.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    te.nombre as tipo_embarcacion,
    te.impulsion,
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
    join cuencas cu on cu.id = m.cuenca_id
order by f.fecha_salida, f.id;


-- -----------------------------------------------------------------------------
-- 1.3. Pescadores y las faenas en las que participaron
--
-- Pregunta: ¿qué pescadores han salido a faena y cuántas veces?
--
-- Se usa INNER JOIN porque solo interesan los pescadores que tienen al menos
-- una faena registrada. Los que nunca han salido no aparecen, lo cual es
-- exactamente lo que la pregunta pide.
-- Resultado esperado: un pescador por municipio (56 filas), del que más
-- faenas tiene al que menos.
-- -----------------------------------------------------------------------------

select
    p.id as pescador_id,
    m.nombre as municipio_base,
    count(fp.faena_id) as total_faenas
from pescadores p
    join faenas_pescadores fp on fp.pescador_id = p.id
    join municipios m on m.id = p.municipio_id
group by p.id, m.nombre
order by total_faenas desc, p.id;


-- -----------------------------------------------------------------------------
-- 2. LEFT JOIN
--
-- Retorna TODAS las filas de la tabla izquierda, con los valores de la tabla
-- derecha cuando existe correspondencia, y NULL cuando no existe.
-- Se usa cuando interesa conservar todos los registros del lado izquierdo
-- independientemente de si tienen relación en el lado derecho.
-- -----------------------------------------------------------------------------

-- -----------------------------------------------------------------------------
-- 2.1. Embarcaciones sin faenas registradas
--
-- Pregunta: ¿qué embarcaciones registradas todavía no han hecho ninguna faena?
--
-- Se usa LEFT JOIN porque interesa partir de TODAS las embarcaciones, incluidas
-- las que no tienen faenas. Con INNER JOIN esas embarcaciones desaparecerían.
-- El filtro WHERE f.id IS NULL aísla las embarcaciones sin ninguna faena: es el
-- patrón habitual para buscar "los que no tienen".
-- Resultado esperado: BSO-002 y NUQ-003, registradas sin faenas.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    te.nombre as tipo_embarcacion,
    m.nombre as puerto_base
from embarcaciones emb
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = emb.municipio_id
    left join faenas f on f.embarcacion_id = emb.id
where f.id is null
order by emb.matricula;


-- -----------------------------------------------------------------------------
-- 2.2. Faenas con y sin capturas registradas
--
-- Pregunta: ¿hay faenas que no tienen ninguna captura registrada?
--
-- Se usa LEFT JOIN porque interesa conservar todas las faenas, incluso las que
-- no tienen capturas.
--
-- Se usa la función coalesce(expr, valor_alternativo), que retorna
-- valor_alternativo cuando expr es null. Se usa aquí porque sum sobre un
-- conjunto vacío retorna null y en el dominio "ninguna captura" equivale a
-- 0 kg, no a dato desconocido.
-- Resultado esperado: la faena en curso de NUQ-002 del 10 de abril aparece con
-- 0 capturas y 0 kg, al principio del resultado.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    m.nombre as municipio,
    f.fecha_salida,
    f.fecha_retorno,
    count(c.id) as total_capturas,
    coalesce(sum(c.cantidad_kg), 0) as total_kg
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join municipios m on m.id = f.municipio_id
    left join capturas c on c.faena_id = f.id
group by f.id, emb.matricula, m.nombre, f.fecha_salida, f.fecha_retorno
order by total_capturas, f.fecha_salida
limit 10;


-- -----------------------------------------------------------------------------
-- 2.3. Tipos de embarcación con y sin embarcaciones registradas
--
-- Pregunta: ¿hay algún tipo de embarcación que aún no tiene ninguna
-- embarcación asociada en el dominio?
--
-- Se usa LEFT JOIN desde el catálogo de tipos, y count(emb.id) en lugar de
-- count(*): contar una columna de la tabla derecha ignora los NULL, por lo que
-- un tipo sin embarcaciones muestra 0 y no 1.
-- Resultado esperado: Piragua con 0 embarcaciones.
-- -----------------------------------------------------------------------------

select
    te.nombre as tipo,
    te.impulsion,
    te.capacidad_personas,
    te.capacidad_carga_kg,
    count(emb.id) as total_embarcaciones
from tipos_embarcacion te
    left join embarcaciones emb on emb.tipo_embarcacion_id = te.id
group by
    te.nombre,
    te.impulsion,
    te.capacidad_personas,
    te.capacidad_carga_kg
order by total_embarcaciones, te.nombre;


-- =============================================================================
-- 3. RIGHT JOIN
--
-- Equivalente al LEFT JOIN pero conservando TODAS las filas de la tabla
-- derecha. En la práctica, todo RIGHT JOIN puede reescribirse como LEFT JOIN
-- invirtiendo el orden de las tablas. Se incluye aquí por completitud y para
-- mostrar que la elección entre LEFT y RIGHT es una decisión de legibilidad.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 3.1. Capturas asociadas a cada especie (desde la perspectiva de la especie)
--
-- Pregunta: ¿qué especies del catálogo no tienen ninguna captura registrada?
--
-- Se usa RIGHT JOIN para partir desde la tabla especies (lado derecho) y traer
-- las capturas (lado izquierdo) cuando existen.
-- El resultado es equivalente a hacer LEFT JOIN con las tablas invertidas.
-- Resultado esperado: Sierra y Pargo lunarejo aparecen con 0 capturas, al
-- principio del resultado.
-- -----------------------------------------------------------------------------

select
    e.nombre_comun as especie,
    e.nombre_cientifico,
    count(c.id) as total_capturas,
    coalesce(sum(c.cantidad_kg), 0) as total_kg
from capturas c
    right join especies e on e.id = c.especie_id
group by e.nombre_comun, e.nombre_cientifico
order by total_capturas, e.nombre_comun, e.nombre_cientifico;


-- -----------------------------------------------------------------------------
-- 3.2. La misma consulta reescrita con LEFT JOIN
--
-- Propósito pedagógico: mostrar que las consultas 3.1 y 3.2 producen
-- exactamente el mismo resultado.
--
-- La diferencia es solo el orden de las tablas en la cláusula FROM.
-- En equipos de trabajo es más común usar LEFT JOIN por convención de lectura
-- (la tabla de referencia siempre queda a la izquierda).
-- -----------------------------------------------------------------------------

select
    e.nombre_comun as especie,
    e.nombre_cientifico,
    count(c.id) as total_capturas,
    coalesce(sum(c.cantidad_kg), 0) as total_kg
from especies e
    left join capturas c on c.especie_id = e.id
group by e.nombre_comun, e.nombre_cientifico
order by total_capturas, e.nombre_comun, e.nombre_cientifico;


-- =============================================================================
-- 4. FULL JOIN
--
-- Combina LEFT JOIN y RIGHT JOIN: retorna TODAS las filas de ambas tablas,
-- con NULL donde no hay correspondencia en el otro lado.
-- Se usa cuando interesa ver el panorama completo de dos conjuntos,
-- incluyendo los elementos sin pareja en cualquiera de los dos lados.
--
-- MariaDB no tiene FULL JOIN. Se obtiene el mismo resultado uniendo con UNION
-- un LEFT JOIN y un RIGHT JOIN: el primero trae todas las filas de la tabla
-- izquierda, el segundo todas las de la derecha. UNION elimina las filas que
-- aparecen en ambos; UNION ALL las dejaría repetidas. Las consultas de esta
-- sección ilustran ambas variantes.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 4.1. Embarcaciones y faenas: elementos sin pareja
--
-- Pregunta: ¿existen embarcaciones sin faenas o faenas sin embarcación?
--
-- Cada SELECT conserva un lado y deja solo las filas sin pareja. Como los dos
-- grupos de filas son disjuntos (una fila no puede ser a la vez una
-- embarcación sin faena y una faena sin embarcación), basta con UNION ALL.
-- En el modelo actual las faenas siempre tienen embarcación (NOT NULL y llave
-- foránea), por lo que el segundo SELECT no puede producir filas: el ejemplo
-- ilustra el concepto, y solo aparecen las embarcaciones sin faenas.
-- MariaDB tampoco tiene NULLS LAST: se ordena primero por "es nulo".
-- Resultado esperado: BSO-002 y NUQ-003, con la faena en NULL.
-- -----------------------------------------------------------------------------

select
    emb.matricula as matricula_embarcacion,
    emb.municipio_id as municipio_base_embarcacion_id,
    f.id as faena_id,
    f.fecha_salida
from embarcaciones emb
    left join faenas f on f.embarcacion_id = emb.id
where f.id is null
union all
select
    emb.matricula,
    emb.municipio_id,
    f.id,
    f.fecha_salida
from embarcaciones emb
    right join faenas f on f.embarcacion_id = emb.id
where emb.id is null
order by matricula_embarcacion is null, matricula_embarcacion, fecha_salida;


-- -----------------------------------------------------------------------------
-- 4.2. Cuencas y especies: distribución completa
--
-- Pregunta: ¿qué cuencas no tienen especies asignadas y qué especies
-- no tienen cuenca asignada?
--
-- Se necesita ver ambos lados del vacío simultáneamente. Aquí no se filtran las
-- filas sin pareja: se quiere el panorama completo, y por eso se usa UNION
-- (sin ALL), que elimina las filas repetidas que producen los dos SELECT.
-- El primero parte de las cuencas y el segundo de las especies.
-- En el modelo actual ambos catálogos están completamente cruzados mediante
-- especies_cuencas; esta consulta lo verifica: no aparece ninguna fila con
-- cuenca o especie en NULL.
-- Resultado esperado: 28 filas, una por cada relación especie-cuenca.
-- -----------------------------------------------------------------------------

select
    cu.nombre as cuenca,
    e.nombre_comun as especie,
    ec.es_nativa
from cuencas cu
    left join especies_cuencas ec on ec.cuenca_id = cu.id
    left join especies e on e.id = ec.especie_id
union
select
    cu.nombre,
    e.nombre_comun,
    ec.es_nativa
from especies e
    left join especies_cuencas ec on ec.especie_id = e.id
    left join cuencas cu on cu.id = ec.cuenca_id
order by cuenca, especie;


-- =============================================================================
-- 5. CROSS JOIN
--
-- Produce el producto cartesiano: cada fila de la tabla izquierda se combina
-- con cada fila de la tabla derecha. Si la tabla A tiene M filas y la tabla B
-- tiene N filas, el resultado tiene M × N filas.
--
-- No se usa para consultas cotidianas de negocio; sus casos de uso típicos
-- son la generación de combinaciones para análisis de escenarios, pruebas
-- de carga o generación de datos.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 5.1. Todas las combinaciones posibles de cuenca y método de pesca
--
-- Pregunta: ¿cuántas combinaciones distintas de cuenca y método existen
-- en el catálogo? (sin importar si alguna combinación ocurrió realmente)
--
-- El CROSS JOIN produce todas las combinaciones posibles. La consulta
-- que sigue a este bloque (5.2) compara este total contra las combinaciones
-- que sí tienen capturas registradas.
-- Resultado esperado: 44 filas (4 cuencas × 11 métodos).
-- -----------------------------------------------------------------------------

select
    cu.nombre as cuenca,
    mt.nombre as metodo
from cuencas cu
    cross join metodos_pesca mt
order by cu.nombre, mt.nombre;


-- -----------------------------------------------------------------------------
-- 5.2. Combinaciones cuenca-método con y sin capturas registradas
--
-- Pregunta: ¿qué combinaciones de cuenca y método no tienen ninguna captura?
--
-- Se usa LEFT JOIN sobre el resultado del CROSS JOIN para identificar cuáles
-- combinaciones no tienen ninguna captura. La condición del método va dentro
-- del ON del último LEFT JOIN, no en el WHERE: en el WHERE descartaría las
-- combinaciones sin capturas y se perdería lo que se busca.
-- La cuenca de cada captura se obtiene por la cadena faena -> municipio.
-- Resultado esperado: las combinaciones sin capturas aparecen con 0 al principio.
-- -----------------------------------------------------------------------------

select
    cu.nombre as cuenca,
    mt.nombre as metodo,
    count(c.id) as total_capturas
from cuencas cu
    cross join metodos_pesca mt
    left join municipios m on m.cuenca_id = cu.id
    left join faenas f on f.municipio_id = m.id
    left join capturas c on c.faena_id = f.id
                        and c.metodo_id = mt.id
group by cu.nombre, mt.nombre
order by total_capturas, cu.nombre, mt.nombre;


-- =============================================================================
-- 6. JOINs encadenados (múltiples tablas)
--
-- Las consultas de negocio reales raramente involucran solo dos tablas.
-- Esta sección muestra cómo encadenar varios JOINs para responder preguntas
-- que atraviesan múltiples entidades del dominio.
--
-- Regla de escritura: se declara cada JOIN en una línea propia con su
-- condición ON inmediatamente después, en el mismo orden en que las tablas
-- se relacionan lógicamente. Esto hace el código legible y fácil de depurar.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 6.1. Cadena completa: captura -> faena -> embarcación -> tipo -> municipio -> cuenca
--
-- Pregunta: ¿cuántos kg totales capturó cada tipo de embarcación por cuenca?
-- Resultado esperado: una fila por cada combinación de tipo y cuenca con capturas.
-- -----------------------------------------------------------------------------

select
    te.nombre as tipo_embarcacion,
    cu.nombre as cuenca,
    count(c.id) as total_capturas,
    round(sum(c.cantidad_kg), 2) as total_kg,
    round(avg(c.cantidad_kg), 2) as promedio_kg
from capturas c
    join faenas f on f.id = c.faena_id
    join embarcaciones emb on emb.id = f.embarcacion_id
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = f.municipio_id
    join cuencas cu on cu.id = m.cuenca_id
group by te.nombre, cu.nombre
order by cu.nombre, total_kg desc;


-- -----------------------------------------------------------------------------
-- 6.2. Cadena completa: pescador -> faena_pescador -> faena -> captura -> especie
--
-- Pregunta: ¿qué especies ha capturado cada pescador, cuántas veces y cuántos kg?
--
-- La unión con capturas usa faena_id y pescador_id: la captura es de ese
-- pescador en esa faena. Con solo faena_id se repetirían las capturas de todos
-- los compañeros de la faena.
-- Se limita a 25 filas para facilitar la lectura. Elegir las tres especies más
-- capturadas de cada pescador requiere una función de ventana (06_window_functions.sql).
-- -----------------------------------------------------------------------------

select
    p.id as pescador_id,
    mp.nombre as municipio_base,
    e.nombre_comun as especie,
    count(c.id) as veces_capturada,
    round(sum(c.cantidad_kg), 2) as total_kg
from pescadores p
    join municipios mp on mp.id = p.municipio_id
    join faenas_pescadores fp on fp.pescador_id = p.id
    join faenas f on f.id = fp.faena_id
    join capturas c on c.faena_id = f.id
                   and c.pescador_id = p.id
    join especies e on e.id = c.especie_id
group by p.id, mp.nombre, e.id, e.nombre_comun
order by p.id, total_kg desc
limit 25;


-- -----------------------------------------------------------------------------
-- 6.3. Faenas en curso con detalle de participantes y capturas parciales
--
-- Pregunta: ¿cuál es el estado actual de las faenas en curso: quiénes
-- participan y qué han capturado hasta ahora?
--
-- Se usa LEFT JOIN desde la tripulación hacia las capturas para incluir a los
-- pescadores que aún no han capturado nada, como toda la faena en curso de
-- NUQ-002, que no tiene capturas.
-- Resultado esperado: las tres faenas en curso, con una fila por cada pescador
-- y captura; los que no han capturado muestran NULL en especie y kg.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    te.nombre as tipo_embarcacion,
    m.nombre as municipio_salida,
    f.fecha_salida,
    f.fecha_retorno,
    p.id as pescador_id,
    mp.nombre as municipio_pescador,
    e.nombre_comun as especie_capturada,
    c.cantidad_kg,
    c.fecha_hora as hora_captura
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = f.municipio_id
    join faenas_pescadores fp on fp.faena_id = f.id
    join pescadores p on p.id = fp.pescador_id
    join municipios mp on mp.id = p.municipio_id
    left join capturas c on c.faena_id = f.id
                        and c.pescador_id = p.id
    left join especies e on e.id = c.especie_id
where f.fecha_retorno is null
order by f.id, p.id, c.fecha_hora;
