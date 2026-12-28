-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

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

use pesca_db;
set names utf8mb4;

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
limit 5;

-- -----------------------------------------------------------------------------
-- 1.2. Contar apariciones
-- ¿Cuántas palabras tiene el nombre de cada municipio?
-- Al quitar los espacios, la diferencia de longitud dice cuántos había.
-- char_length cuenta caracteres; length cuenta bytes y una tilde ocupa dos.
-- -----------------------------------------------------------------------------
select
    nombre,
    char_length(nombre) - char_length(replace(nombre, ' ', '')) + 1 as palabras
from municipios
order by palabras desc, nombre
limit 8;

-- -----------------------------------------------------------------------------
-- 1.3. Enmascarar
-- ¿Cómo publicar un listado sin revelar la matrícula completa?
-- rpad(texto, largo, relleno) completa por la derecha.
-- -----------------------------------------------------------------------------
select
    matricula,
    rpad(left(matricula, 2), char_length(matricula), '*') as matricula_oculta
from embarcaciones
order by matricula
limit 5;

-- -----------------------------------------------------------------------------
-- 1.4. Limpiar datos digitados
-- ¿A qué embarcación corresponde cada matrícula mal escrita?
-- Los pasos se aplican de adentro hacia afuera: trim quita los extremos,
-- regexp_replace convierte los espacios o guiones repetidos en un solo guion y
-- upper unifica las mayúsculas. En MariaDB reemplaza todas las apariciones.
-- -----------------------------------------------------------------------------
with digitadas as (
    select '  cart-002 ' as texto
    union all select 'nuq   003'
    union all select 'Mag--001'
    union all select 'xyz 999'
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
-- \1 representa lo capturado por el primer paréntesis; dentro del texto la barra
-- invertida se escribe doble.
-- -----------------------------------------------------------------------------
select
    nombre_cientifico,
    regexp_substr(nombre_cientifico, '^[A-Za-z]+')            as genero,
    regexp_replace(nombre_cientifico, '^(.)[a-z]+ +', '\\1. ') as abreviado
from especies
order by nombre_cientifico
limit 8;

-- -----------------------------------------------------------------------------
-- 1.6. Convertir un reporte de texto en datos
-- Llegan reportes como 'CART-002|01/04/2026 05:00|12.5 kg'. ¿Corresponden a
-- una faena registrada y coinciden los kg?
-- Combina extracción de texto y conversión a fecha y a número.
-- substring_index(texto, separador, n) devuelve lo que hay antes de la aparición
-- n del separador; con n negativo cuenta desde el final. str_to_date convierte
-- el texto en fecha según un formato.
-- -----------------------------------------------------------------------------
with reportes as (
    select 'CART-002|01/04/2026 05:00|12.5 kg' as linea
    union all select 'STA-002|15/04/2026 05:00|35 kg'
    union all select 'MAG-002|02/04/2026 05:30|10.3 kg'
),
datos as (
    select
        substring_index(linea, '|', 1) as matricula,
        str_to_date(substring_index(substring_index(linea, '|', 2), '|', -1),
                    '%d/%m/%Y %H:%i') as salida,
        cast(regexp_substr(substring_index(linea, '|', -1), '[0-9.]+') as decimal(8,2)) as kg_reportados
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
-- str_to_date indica con un formato cómo leer el texto. Sin él, '03/04/2026'
-- puede ser 3 de abril o 4 de marzo.
--      %d día, %m mes, %Y año, %H hora, %i minutos
-- -----------------------------------------------------------------------------
select
    str_to_date('03/04/2026', '%d/%m/%Y') as dia_mes,
    str_to_date('03/04/2026', '%m/%d/%Y') as mes_dia,
    str_to_date('15-04-2026 14:30', '%d-%m-%Y %H:%i') as fecha_hora;

-- -----------------------------------------------------------------------------
-- 2.2. Sumar meses y hallar el fin de mes
-- Un mes después del 31 de enero es el 28 de febrero: el día se ajusta al
-- último que existe. last_day devuelve el último día del mes.
-- -----------------------------------------------------------------------------
with fechas as (
    select date '2026-01-31' as d
    union all select date '2026-02-10'
    union all select date '2028-02-10'
)
select
    d as fecha,
    d + interval 1 month as un_mes_despues,
    last_day(d) as fin_de_mes
from fechas;

-- -----------------------------------------------------------------------------
-- 2.3. Diferencias en días y en meses
-- ¿Cuántos días dura cada veda y cuánto faltaba para su inicio el 1 de enero?
-- datediff da los días entre dos fechas; se suma 1 porque ambos extremos están
-- incluidos. MariaDB no tiene una función como age: se cuentan los meses
-- completos con timestampdiff y luego los días que sobran.
-- -----------------------------------------------------------------------------
select
    e.nombre_comun,
    v.fecha_inicio,
    v.fecha_fin,
    datediff(v.fecha_fin, v.fecha_inicio) + 1 as dias_de_veda,
    concat(
        timestampdiff(month, date '2026-01-01', v.fecha_inicio), ' meses y ',
        datediff(v.fecha_inicio,
                 date '2026-01-01' + interval timestampdiff(month, date '2026-01-01', v.fecha_inicio) month),
        ' días') as desde_el_1_de_enero
from vedas v
    join especies e on e.id = v.especie_id
where v.fecha_inicio >= date '2026-01-01'
order by v.fecha_inicio;

-- -----------------------------------------------------------------------------
-- 2.4. Rangos sin perder el último día
-- ¿Cuántas capturas hubo del 1 al 3 de abril?
-- '2026-04-03' como datetime es la medianoche con la que empieza el día, así
-- que between deja por fuera casi todo el 3 de abril. La forma segura es
-- "mayor o igual al primer día y menor que el día siguiente al último".
-- Una comparación vale 1 o 0, así que sum cuenta las filas que la cumplen.
-- -----------------------------------------------------------------------------
select
    sum(fecha_hora between '2026-04-01' and '2026-04-03') as con_between,
    sum(fecha_hora >= '2026-04-01' and fecha_hora < '2026-04-04') as rango_correcto
from capturas;

-- -----------------------------------------------------------------------------
-- 2.5. Días sin actividad
-- ¿Qué días entre el 1 de marzo y el 15 de abril no tienen capturas?
-- No se puede agrupar lo que no existe: primero se genera el calendario con una
-- CTE recursiva y luego se buscan los días sin coincidencias.
-- -----------------------------------------------------------------------------
with recursive calendario (dia) as (
    select date '2026-03-01'
    union all
    select dia + interval 1 day from calendario where dia < date '2026-04-15'
)
select c.dia
from calendario c
where not exists (
    select 1
    from capturas cap
    where cap.fecha_hora >= c.dia and cap.fecha_hora < c.dia + interval 1 day
)
order by c.dia;

-- -----------------------------------------------------------------------------
-- 2.6. Repartir un período entre meses
-- ¿Cuántos días de veda de cada especie caen en cada mes de 2026?
-- Una veda del 15 de septiembre al 15 de octubre aporta días a dos meses.
-- -----------------------------------------------------------------------------
with recursive calendario (dia) as (
    select date '2026-01-01'
    union all
    select dia + interval 1 day from calendario where dia < date '2026-12-31'
)
select
    e.nombre_comun,
    date_format(c.dia, '%m') as mes,
    count(*) as dias_de_veda
from vedas v
    join especies   e on e.id = v.especie_id
    join calendario c on c.dia between v.fecha_inicio and v.fecha_fin
group by e.nombre_comun, date_format(c.dia, '%m')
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
        when r.hoy < v.fecha_inicio then concat('Empieza en ', datediff(v.fecha_inicio, r.hoy), ' días')
        else concat('Vigente, quedan ', datediff(v.fecha_fin, r.hoy), ' días')
    end as estado
from vedas v
    join especies e on e.id = v.especie_id
    left join cuencas c on c.id = v.cuenca_id
    cross join (select date '2026-06-20' as hoy) r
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
    cast(min(c.fecha_hora) as date) as primera,
    cast(max(c.fecha_hora) as date) as ultima
from vedas v
    join especies e on e.id = v.especie_id
    join capturas c on c.especie_id = v.especie_id
                   and c.fecha_hora >= v.fecha_inicio - interval 30 day
                   and c.fecha_hora <  v.fecha_inicio
where v.cuenca_id is null or v.cuenca_id = f_cuenca_de_faena(c.faena_id)
group by v.id, e.nombre_comun, v.fecha_inicio
order by v.fecha_inicio;

-- -----------------------------------------------------------------------------
-- 2.9. Calendario de pesca de una especie
-- ¿Qué días se puede capturar bocachico en cada cuenca, del 28 de marzo al 3 de
-- abril? Reutiliza f_esta_en_veda y presenta el resultado como texto.
-- group_concat une los valores de varias filas en el orden indicado.
-- -----------------------------------------------------------------------------
with recursive calendario (dia) as (
    select date '2026-03-28'
    union all
    select dia + interval 1 day from calendario where dia < date '2026-04-03'
)
select
    cu.nombre as cuenca,
    group_concat(
        concat(date_format(c.dia, '%d/%m'), ':',
               case when f_esta_en_veda(e.id, cu.id, c.dia) then 'veda' else 'ok' end)
        order by c.dia separator '  ') as calendario
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas cu on cu.id = ec.cuenca_id
    cross join calendario c
where e.nombre_comun = 'Bocachico'
group by cu.nombre
order by cu.nombre;
