-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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
-- Las expresiones regulares usadas aquí son novedad de SQL Server 2025.
-- =============================================================================

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- =============================================================================
-- 1. Texto
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1.1. Reemplazar
-- ¿Cómo se ven las matrículas con un espacio en lugar del guion?
-- replace(texto, buscado, reemplazo) cambia todas las apariciones.
-- -----------------------------------------------------------------------------
select top (5) matricula, replace(matricula, '-', ' ') as matricula_hablada
from embarcaciones
order by matricula;
go

-- -----------------------------------------------------------------------------
-- 1.2. Contar apariciones
-- ¿Cuántas palabras tiene el nombre de cada municipio?
-- Al quitar los espacios, la diferencia de longitud dice cuántos había. len
-- cuenta caracteres e ignora los espacios finales.
-- -----------------------------------------------------------------------------
select top (8)
    nombre,
    len(nombre) - len(replace(nombre, N' ', N'')) + 1 as palabras
from municipios
order by palabras desc, nombre;
go

-- -----------------------------------------------------------------------------
-- 1.3. Enmascarar
-- ¿Cómo publicar un listado sin revelar la matrícula completa?
-- SQL Server no tiene rpad: replicate repite el relleno las veces que faltan.
-- -----------------------------------------------------------------------------
select top (5)
    matricula,
    concat(left(matricula, 2), replicate('*', len(matricula) - 2)) as matricula_oculta
from embarcaciones
order by matricula;
go

-- -----------------------------------------------------------------------------
-- 1.4. Limpiar datos digitados
-- ¿A qué embarcación corresponde cada matrícula mal escrita?
-- Los pasos se aplican de adentro hacia afuera: trim quita los extremos,
-- regexp_replace convierte los espacios o guiones repetidos en un solo guion y
-- upper unifica las mayúsculas. regexp_replace reemplaza todas las apariciones.
-- -----------------------------------------------------------------------------
with digitadas as (
    select v.texto
    from (values (N'  cart-002 '), (N'nuq   003'), (N'Mag--001'), (N'xyz 999')) as v (texto)
),
limpias as (
    select texto, upper(regexp_replace(trim(texto), '[ -]+', '-')) as matricula
    from digitadas
)
select l.texto, l.matricula, e.id as embarcacion_id
from limpias l
    left join embarcaciones e on e.matricula = l.matricula
order by l.matricula;
go

-- -----------------------------------------------------------------------------
-- 1.5. Extraer con expresiones regulares
-- ¿Cuál es el género de cada especie y cómo se abrevia su nombre científico?
-- regexp_substr devuelve el tramo que cumple el patrón. En regexp_replace,
-- \1 representa lo capturado por el primer paréntesis.
-- -----------------------------------------------------------------------------
select top (8)
    nombre_cientifico,
    regexp_substr(nombre_cientifico, '^[A-Za-z]+')            as genero,
    regexp_replace(nombre_cientifico, '^(.)[a-z]+ +', '\1. ') as abreviado
from especies
order by nombre_cientifico;
go

-- -----------------------------------------------------------------------------
-- 1.6. Convertir un reporte de texto en datos
-- Llegan reportes como 'CART-002|01/04/2026 05:00|12.5 kg'. ¿Corresponden a
-- una faena registrada y coinciden los kg?
-- El estilo 103 de convert lee la fecha como día/mes/año.
-- -----------------------------------------------------------------------------
with reportes as (
    select v.linea
    from (values (N'CART-002|01/04/2026 05:00|12.5 kg'),
                 (N'STA-002|15/04/2026 05:00|35 kg'),
                 (N'MAG-002|02/04/2026 05:30|10.3 kg')) as v (linea)
),
datos as (
    select
        regexp_substr(linea, '[^|]+', 1, 1) as matricula,
        convert(datetime2(0), regexp_substr(linea, '[^|]+', 1, 2), 103) as salida,
        cast(regexp_substr(regexp_substr(linea, '[^|]+', 1, 3), '[0-9.]+') as decimal(8,2)) as kg_reportados
    from reportes
)
select
    d.matricula,
    d.salida,
    d.kg_reportados,
    sum(c.cantidad_kg) as kg_registrados,
    case
        when f.id is null then N'Faena no encontrada'
        when d.kg_reportados = sum(c.cantidad_kg) then N'Coincide'
        else N'No coincide'
    end as resultado
from datos d
    left join embarcaciones e on e.matricula = d.matricula
    left join faenas        f on f.embarcacion_id = e.id and f.fecha_salida = d.salida
    left join capturas      c on c.faena_id = f.id
group by d.matricula, d.salida, d.kg_reportados, f.id
order by d.matricula;
go


-- =============================================================================
-- 2. Fechas
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Convertir texto en fecha
-- convert recibe un estilo que indica cómo leer el texto: 103 es día/mes/año,
-- 101 es mes/día/año y 105 es día-mes-año. Sin él, '03/04/2026' puede ser 3 de
-- abril o 4 de marzo.
-- -----------------------------------------------------------------------------
select
    convert(date, '03/04/2026', 103) as dia_mes,
    convert(date, '03/04/2026', 101) as mes_dia,
    convert(datetime2(0), '15-04-2026 14:30', 105) as fecha_hora;
go

-- -----------------------------------------------------------------------------
-- 2.2. Sumar meses y hallar el fin de mes
-- dateadd ajusta el día al último que existe: un mes después del 31 de enero es
-- el 28 de febrero. Un mes después del 28 de febrero es el 28 de marzo (en Oracle
-- add_months devuelve el 31). eomonth devuelve el fin de mes.
-- -----------------------------------------------------------------------------
select
    v.d as fecha,
    dateadd(month, 1, v.d) as un_mes_despues,
    eomonth(v.d) as fin_de_mes
from (values (cast('2026-01-31' as date)), (cast('2026-02-10' as date)),
             (cast('2026-02-28' as date)), (cast('2028-02-10' as date))) as v (d);
go

-- -----------------------------------------------------------------------------
-- 2.3. Diferencias en días y en meses
-- ¿Cuántos días dura cada veda y cuánto faltaba para su inicio el 1 de enero?
-- datediff cuenta los límites que se cruzan entre dos fechas. Se suma 1 porque
-- ambos extremos de la veda están incluidos. No existe age: como la fecha base es
-- un primero de mes, datediff(month, ...) da los meses completos, y con dateadd
-- se hallan los días que sobran.
-- -----------------------------------------------------------------------------
select
    e.nombre_comun,
    v.fecha_inicio,
    v.fecha_fin,
    datediff(day, v.fecha_inicio, v.fecha_fin) + 1 as dias_de_veda,
    datediff(month, '2026-01-01', v.fecha_inicio) as meses_desde_enero,
    datediff(day,
             dateadd(month, datediff(month, '2026-01-01', v.fecha_inicio), cast('2026-01-01' as date)),
             v.fecha_inicio) as dias_adicionales
from vedas v
    join especies e on e.id = v.especie_id
where v.fecha_inicio >= '2026-01-01'
order by v.fecha_inicio;
go

-- -----------------------------------------------------------------------------
-- 2.4. Rangos sin perder el último día
-- ¿Cuántas capturas hubo del 1 al 3 de abril?
-- Comparada con datetime2, '2026-04-03' es la medianoche con la que empieza el
-- día, así que between deja por fuera casi todo el 3 de abril. La forma segura es
-- "mayor o igual al primer día y menor que el día siguiente al último".
-- -----------------------------------------------------------------------------
select
    count(case when fecha_hora between '2026-04-01' and '2026-04-03' then 1 end) as con_between,
    count(case when fecha_hora >= '2026-04-01' and fecha_hora < '2026-04-04' then 1 end) as rango_correcto
from capturas;
go

-- -----------------------------------------------------------------------------
-- 2.5. Días sin actividad
-- ¿Qué días entre el 1 de marzo y el 15 de abril no tienen capturas?
-- No se puede agrupar lo que no existe: primero se genera el calendario con una
-- CTE recursiva (no lleva la palabra recursive) y luego se buscan los días sin
-- coincidencias.
-- -----------------------------------------------------------------------------
with calendario (dia) as (
    select cast('2026-03-01' as date)
    union all
    select dateadd(day, 1, dia) from calendario where dia < '2026-04-15'
)
select c.dia
from calendario c
where not exists (
    select 1
    from capturas cap
    where cap.fecha_hora >= c.dia and cap.fecha_hora < dateadd(day, 1, c.dia)
)
order by c.dia;
go

-- -----------------------------------------------------------------------------
-- 2.6. Repartir un período entre meses
-- ¿Cuántos días de veda de cada especie caen en cada mes de 2026?
-- Una veda del 15 de septiembre al 15 de octubre aporta días a dos meses.
-- Una CTE recursiva admite 100 niveles; option (maxrecursion 400) lo amplía para
-- recorrer el año completo.
-- -----------------------------------------------------------------------------
with calendario (dia) as (
    select cast('2026-01-01' as date)
    union all
    select dateadd(day, 1, dia) from calendario where dia < '2026-12-31'
)
select
    e.nombre_comun,
    right(concat('0', month(c.dia)), 2) as mes,
    count(*) as dias_de_veda
from vedas v
    join especies   e on e.id = v.especie_id
    join calendario c on c.dia between v.fecha_inicio and v.fecha_fin
group by e.nombre_comun, month(c.dia)
order by e.nombre_comun, mes
option (maxrecursion 400);
go

-- -----------------------------------------------------------------------------
-- 2.7. Estado de cada veda en una fecha de referencia
-- ¿Cuáles terminaron, cuáles están vigentes y cuántos días faltan?
-- -----------------------------------------------------------------------------
select
    e.nombre_comun,
    coalesce(c.nombre, N'Nacional') as alcance,
    case
        when r.hoy > v.fecha_fin then N'Terminada'
        when r.hoy < v.fecha_inicio then concat(N'Empieza en ', datediff(day, r.hoy, v.fecha_inicio), N' días')
        else concat(N'Vigente, quedan ', datediff(day, r.hoy, v.fecha_fin), N' días')
    end as estado
from vedas v
    join especies e on e.id = v.especie_id
    left join cuencas c on c.id = v.cuenca_id
    cross join (select cast('2026-06-20' as date) as hoy) r
order by v.fecha_inicio;
go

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
                   and c.fecha_hora >= dateadd(day, -30, v.fecha_inicio)
                   and c.fecha_hora <  v.fecha_inicio
where v.cuenca_id is null or v.cuenca_id = dbo.f_cuenca_de_faena(c.faena_id)
group by v.id, e.nombre_comun, v.fecha_inicio
order by v.fecha_inicio;
go

-- -----------------------------------------------------------------------------
-- 2.9. Calendario de pesca de una especie
-- ¿Qué días se puede capturar bocachico en cada cuenca, del 28 de marzo al 3 de
-- abril? Reutiliza dbo.f_esta_en_veda y presenta el resultado como texto.
-- convert con el estilo 103 y char(5) deja solo día y mes.
-- -----------------------------------------------------------------------------
with calendario (dia) as (
    select cast('2026-03-28' as date)
    union all
    select dateadd(day, 1, dia) from calendario where dia < '2026-04-03'
)
select
    cu.nombre as cuenca,
    string_agg(
        concat(convert(char(5), c.dia, 103), ':',
               case when dbo.f_esta_en_veda(e.id, cu.id, c.dia) = 1 then 'veda' else 'ok' end),
        '  ') within group (order by c.dia) as calendario
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas cu on cu.id = ec.cuenca_id
    cross join calendario c
where e.nombre_comun = N'Bocachico'
group by cu.nombre
order by cu.nombre;
go
