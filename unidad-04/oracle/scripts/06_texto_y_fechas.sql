-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 4: Lógica almacenada
-- Archivo: 06_texto_y_fechas.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar los scripts 00 a 02 de esta unidad.

-- Propósito:
-- Ampliar la manipulación de texto y de fechas más allá de la unidad 3, de menor
-- a mayor dificultad. Las consultas solo leen datos.
--
-- Las fechas de referencia son fijas para que el resultado sea siempre el mismo.
-- =============================================================================

-- Formato con el que la sesión muestra las fechas. En Oracle, date también
-- guarda la hora, y el formato por defecto depende del cliente.
alter session set nls_date_format = 'YYYY-MM-DD';
alter session set nls_timestamp_format = 'YYYY-MM-DD HH24:MI';

-- =============================================================================
-- 1. Texto
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1.1. Reemplazar
-- ¿Cómo se ven las matrículas con un espacio en lugar del guion?
-- replace(texto, buscado, reemplazo) cambia todas las apariciones.
-- -----------------------------------------------------------------------------
select matricula, replace(matricula, '-', ' ') as matricula_hablada
from embarcaciones
order by matricula
fetch first 5 rows only;

-- -----------------------------------------------------------------------------
-- 1.2. Contar apariciones
-- ¿Cuántas palabras tiene el nombre de cada municipio?
-- Al quitar los espacios, la diferencia de longitud dice cuántos había.
-- -----------------------------------------------------------------------------
select
    nombre,
    length(nombre) - length(replace(nombre, ' ', '')) + 1 as palabras
from municipios
order by palabras desc, nombre
fetch first 8 rows only;

-- -----------------------------------------------------------------------------
-- 1.3. Enmascarar
-- ¿Cómo publicar un listado sin revelar la matrícula completa?
-- rpad(texto, largo, relleno) completa por la derecha.
-- -----------------------------------------------------------------------------
select
    matricula,
    rpad(substr(matricula, 1, 2), length(matricula), '*') as matricula_oculta
from embarcaciones
order by matricula
fetch first 5 rows only;

-- -----------------------------------------------------------------------------
-- 1.4. Limpiar datos digitados
-- ¿A qué embarcación corresponde cada matrícula mal escrita?
-- Los pasos se aplican de adentro hacia afuera: trim quita los extremos,
-- regexp_replace convierte los espacios o guiones repetidos en un solo guion y
-- upper unifica las mayúsculas. regexp_replace reemplaza todas las apariciones.
-- -----------------------------------------------------------------------------
with digitadas (texto) as (
    select '  cart-002 ' from dual
    union all select 'nuq   003' from dual
    union all select 'Mag--001' from dual
    union all select 'xyz 999' from dual
),
limpias as (
    select texto, upper(regexp_replace(trim(texto), '[ -]+', '-')) as matricula
    from digitadas
)
select l.texto, l.matricula, e.id as embarcacion_id
from limpias l
    left join embarcaciones e on e.matricula = l.matricula
order by l.matricula;

-- -----------------------------------------------------------------------------
-- 1.5. Extraer con expresiones regulares
-- ¿Cuál es el género de cada especie y cómo se abrevia su nombre científico?
-- regexp_substr devuelve el tramo que cumple el patrón. En regexp_replace,
-- \1 representa lo capturado por el primer paréntesis.
-- -----------------------------------------------------------------------------
select
    nombre_cientifico,
    regexp_substr(nombre_cientifico, '^[A-Za-z]+')            as genero,
    regexp_replace(nombre_cientifico, '^(.)[a-z]+ +', '\1. ') as abreviado
from especies
order by nombre_cientifico
fetch first 8 rows only;

-- -----------------------------------------------------------------------------
-- 1.6. Convertir un reporte de texto en datos
-- Llegan reportes como 'CART-002|01/04/2026 05:00|12.5 kg'. ¿Corresponden a
-- una faena registrada y coinciden los kg?
-- Combina extracción de texto y conversión a fecha y a número.
-- -----------------------------------------------------------------------------
with reportes (linea) as (
    select 'CART-002|01/04/2026 05:00|12.5 kg' from dual
    union all select 'STA-002|15/04/2026 05:00|35 kg' from dual
    union all select 'MAG-002|02/04/2026 05:30|10.3 kg' from dual
),
datos as (
    select
        regexp_substr(linea, '[^|]+', 1, 1) as matricula,
        to_timestamp(regexp_substr(linea, '[^|]+', 1, 2), 'DD/MM/YYYY HH24:MI') as salida,
        to_number(regexp_substr(regexp_substr(linea, '[^|]+', 1, 3), '[0-9.]+'),
                  '999999D99', 'NLS_NUMERIC_CHARACTERS = ''.,''') as kg_reportados
    from reportes
)
select
    d.matricula,
    d.salida,
    d.kg_reportados,
    sum(c.cantidad_kg) as kg_registrados,
    case
        when f.id is null then 'Faena no encontrada'
        when d.kg_reportados = sum(c.cantidad_kg) then 'Coincide'
        else 'No coincide'
    end as resultado
from datos d
    left join embarcaciones e on e.matricula = d.matricula
    left join faenas        f on f.embarcacion_id = e.id and f.fecha_salida = d.salida
    left join capturas      c on c.faena_id = f.id
group by d.matricula, d.salida, d.kg_reportados, f.id
order by d.matricula;


-- =============================================================================
-- 2. Fechas
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Convertir texto en fecha
-- to_date y to_timestamp indican con un formato cómo leer el texto. Sin él,
-- '03/04/2026' puede ser 3 de abril o 4 de marzo.
-- -----------------------------------------------------------------------------
select
    to_date('03/04/2026', 'DD/MM/YYYY') as dia_mes,
    to_date('03/04/2026', 'MM/DD/YYYY') as mes_dia,
    to_timestamp('15-04-2026 14:30', 'DD-MM-YYYY HH24:MI') as fecha_hora
from dual;

-- -----------------------------------------------------------------------------
-- 2.2. Sumar meses y hallar el fin de mes
-- add_months ajusta el día al último que existe: un mes después del 31 de enero
-- es el 28 de febrero. Además, si la fecha es fin de mes, devuelve fin de mes:
-- un mes después del 28 de febrero de 2026 es el 31 de marzo (en PostgreSQL y
-- MariaDB es el 28). Sumar interval '1' month al 31 de enero produce un error,
-- porque el 31 de febrero no existe. last_day devuelve el fin de mes.
-- -----------------------------------------------------------------------------
with fechas (d) as (
    select date '2026-01-31' from dual
    union all select date '2026-02-10' from dual
    union all select date '2026-02-28' from dual
    union all select date '2028-02-10' from dual
)
select
    d as fecha,
    add_months(d, 1) as un_mes_despues,
    last_day(d) as fin_de_mes
from fechas;

-- -----------------------------------------------------------------------------
-- 2.3. Diferencias en días y en meses
-- ¿Cuántos días dura cada veda y cuánto faltaba para su inicio el 1 de enero?
-- La resta de dos date da días; se suma 1 porque ambos extremos están
-- incluidos. No existe age: months_between cuenta los meses y add_months permite
-- hallar los días que sobran.
-- -----------------------------------------------------------------------------
select
    e.nombre_comun,
    v.fecha_inicio,
    v.fecha_fin,
    v.fecha_fin - v.fecha_inicio + 1 as dias_de_veda,
    trunc(months_between(v.fecha_inicio, date '2026-01-01')) as meses_desde_enero,
    v.fecha_inicio
        - add_months(date '2026-01-01', trunc(months_between(v.fecha_inicio, date '2026-01-01')))
        as dias_adicionales
from vedas v
    join especies e on e.id = v.especie_id
where v.fecha_inicio >= date '2026-01-01'
order by v.fecha_inicio;

-- -----------------------------------------------------------------------------
-- 2.4. Rangos sin perder el último día
-- ¿Cuántas capturas hubo del 1 al 3 de abril?
-- date '2026-04-03' es la medianoche con la que empieza el día, así
-- que between deja por fuera casi todo el 3 de abril. La forma segura es
-- "mayor o igual al primer día y menor que el día siguiente al último".
-- -----------------------------------------------------------------------------
select
    count(case when fecha_hora between date '2026-04-01' and date '2026-04-03' then 1 end) as con_between,
    count(case when fecha_hora >= date '2026-04-01' and fecha_hora < date '2026-04-04' then 1 end) as rango_correcto
from capturas;

-- -----------------------------------------------------------------------------
-- 2.5. Días sin actividad
-- ¿Qué días entre el 1 de marzo y el 15 de abril no tienen capturas?
-- No se puede agrupar lo que no existe: primero se genera el calendario con una
-- CTE recursiva (en Oracle no lleva la palabra recursive) y luego se buscan los
-- días sin coincidencias.
-- -----------------------------------------------------------------------------
with calendario (dia) as (
    select to_date('2026-03-01', 'YYYY-MM-DD') from dual
    union all
    select dia + 1 from calendario where dia < date '2026-04-15'
)
select c.dia
from calendario c
where not exists (
    select 1
    from capturas cap
    where cap.fecha_hora >= c.dia and cap.fecha_hora < c.dia + 1
)
order by c.dia;

-- -----------------------------------------------------------------------------
-- 2.6. Repartir un período entre meses
-- ¿Cuántos días de veda de cada especie caen en cada mes de 2026?
-- Una veda del 15 de septiembre al 15 de octubre aporta días a dos meses.
-- -----------------------------------------------------------------------------
with calendario (dia) as (
    select to_date('2026-01-01', 'YYYY-MM-DD') from dual
    union all
    select dia + 1 from calendario where dia < date '2026-12-31'
)
select
    e.nombre_comun,
    to_char(c.dia, 'MM') as mes,
    count(*) as dias_de_veda
from vedas v
    join especies   e on e.id = v.especie_id
    join calendario c on c.dia between v.fecha_inicio and v.fecha_fin
group by e.nombre_comun, to_char(c.dia, 'MM')
order by e.nombre_comun, mes;

-- -----------------------------------------------------------------------------
-- 2.7. Estado de cada veda en una fecha de referencia
-- ¿Cuáles terminaron, cuáles están vigentes y cuántos días faltan?
-- -----------------------------------------------------------------------------
select
    e.nombre_comun,
    coalesce(c.nombre, 'Nacional') as alcance,
    case
        when r.hoy > v.fecha_fin then 'Terminada'
        when r.hoy < v.fecha_inicio then 'Empieza en ' || (v.fecha_inicio - r.hoy) || ' días'
        else 'Vigente, quedan ' || (v.fecha_fin - r.hoy) || ' días'
    end as estado
from vedas v
    join especies e on e.id = v.especie_id
    left join cuencas c on c.id = v.cuenca_id
    cross join (select date '2026-06-20' as hoy from dual) r
order by v.fecha_inicio;

-- -----------------------------------------------------------------------------
-- 2.8. Actividad en los días previos a una veda
-- ¿Cuánto se capturó de cada especie en los 30 días anteriores a su veda, en la
-- zona donde aplica?
-- Cruza fechas, vedas y la cuenca de cada faena.
-- -----------------------------------------------------------------------------
select
    e.nombre_comun,
    v.fecha_inicio,
    count(c.id) as capturas,
    sum(c.cantidad_kg) as kg,
    to_char(min(c.fecha_hora), 'YYYY-MM-DD') as primera,
    to_char(max(c.fecha_hora), 'YYYY-MM-DD') as ultima
from vedas v
    join especies e on e.id = v.especie_id
    join capturas c on c.especie_id = v.especie_id
                   and c.fecha_hora >= v.fecha_inicio - 30
                   and c.fecha_hora <  v.fecha_inicio
where v.cuenca_id is null or v.cuenca_id = f_cuenca_de_faena(c.faena_id)
group by v.id, e.nombre_comun, v.fecha_inicio
order by v.fecha_inicio;

-- -----------------------------------------------------------------------------
-- 2.9. Calendario de pesca de una especie
-- ¿Qué días se puede capturar bocachico en cada cuenca, del 28 de marzo al 3 de
-- abril? Reutiliza f_esta_en_veda y presenta el resultado como texto.
-- -----------------------------------------------------------------------------
with calendario (dia) as (
    select to_date('2026-03-28', 'YYYY-MM-DD') from dual
    union all
    select dia + 1 from calendario where dia < date '2026-04-03'
)
select
    cu.nombre as cuenca,
    listagg(
        to_char(c.dia, 'DD/MM') || ':' ||
        case when f_esta_en_veda(e.id, cu.id, c.dia) then 'veda' else 'ok' end,
        '  ') within group (order by c.dia) as calendario
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas cu on cu.id = ec.cuenca_id
    cross join calendario c
where e.nombre_comun = 'Bocachico'
group by cu.nombre
order by cu.nombre;
