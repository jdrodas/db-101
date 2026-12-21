-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 3: SQL avanzado
-- Archivo: 08_texto_y_fechas.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 3 antes de este script.

-- Propósito:
-- Ejemplos de funciones de texto aplicadas a las matrículas de las embarcaciones
-- y de funciones de fecha y hora aplicadas a las faenas y las capturas.
-- Son las funciones donde más difieren los motores; DIFERENCIAS_MOTORES.md
-- las compara.
-- =============================================================================

use pesca_db;
go

-- =============================================================================
-- 1. Análisis de texto sobre las matrículas
--
-- La matrícula tiene la forma PREFIJO-NNN (por ejemplo, CART-002): un prefijo
-- de letras que identifica el puerto base, un guion y un consecutivo de tres
-- dígitos. Las funciones de texto permiten separar y analizar esas partes.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1.1. Separar la matrícula en prefijo y consecutivo
--
-- Pregunta: ¿cómo se descompone cada matrícula en sus partes?
--
-- SQL Server no tiene split_part. charindex(subcadena, texto) devuelve la
-- posición del guion (0 si no existe). left(texto, n) toma los primeros n
-- caracteres y substring(texto, inicio, largo) extrae un tramo. Todas cuentan
-- desde la posición 1. len() cuenta los caracteres sin los espacios finales.
-- -----------------------------------------------------------------------------

select top (10)
    matricula,
    left(matricula, charindex(N'-', matricula) - 1) as prefijo,
    substring(matricula, charindex(N'-', matricula) + 1, len(matricula)) as consecutivo,
    len(matricula) as longitud
from embarcaciones
order by matricula;
go


-- -----------------------------------------------------------------------------
-- 1.2. Otra forma de extraer: posición del guion y right()
--
-- Pregunta: ¿cómo obtener lo mismo contando desde el final del texto?
--
-- right(texto, n) toma los últimos n caracteres: aquí, todos los que siguen al
-- guion. cast(... as int) convierte el texto a número, de modo que '002' se
-- vuelve 2.
-- -----------------------------------------------------------------------------

select top (10)
    matricula,
    charindex(N'-', matricula) as posicion_guion,
    left(matricula, charindex(N'-', matricula) - 1) as prefijo,
    right(matricula, len(matricula) - charindex(N'-', matricula)) as consecutivo,
    cast(right(matricula, len(matricula) - charindex(N'-', matricula)) as int) as consecutivo_numerico
from embarcaciones
order by matricula;
go


-- -----------------------------------------------------------------------------
-- 1.3. Agrupar por el prefijo de la matrícula
--
-- Pregunta: ¿cuántas embarcaciones tiene cada puerto base (prefijo)? ¿cuáles
-- tienen más de una?
--
-- El resultado de una función se puede usar en GROUP BY y HAVING, igual que una
-- columna. Se repite la expresión porque GROUP BY no admite el alias en SQL
-- Server. string_agg() reúne en una lista los valores de cada grupo; es el
-- equivalente de group_concat de MariaDB y de listagg de Oracle.
-- -----------------------------------------------------------------------------

select
    left(matricula, charindex(N'-', matricula) - 1) as prefijo,
    count(*) as total_embarcaciones,
    string_agg(matricula, N', ') within group (order by matricula) as matriculas
from embarcaciones
group by left(matricula, charindex(N'-', matricula) - 1)
having count(*) > 1
order by total_embarcaciones desc, prefijo;
go


-- -----------------------------------------------------------------------------
-- 1.4. Búsqueda por patrón: LIKE y mayúsculas
--
-- Pregunta: ¿cuáles embarcaciones tienen matrícula que empieza por 'NU' o cuyo
-- consecutivo es 002?
--
-- LIKE compara con un patrón: % reemplaza cualquier cantidad de caracteres y
-- _ reemplaza exactamente uno. Si LIKE distingue o no las mayúsculas depende de
-- la intercalación (collation). La base pesca_db usa Latin1_General_100_CS_AS_SC,
-- que distingue mayúsculas y tildes (CS = case sensitive, AS = accent
-- sensitive). SQL Server no tiene ILIKE; para ignorar las mayúsculas se
-- convierte el texto con lower().
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where matricula like N'NU%'
   or matricula like N'%-002'
order by matricula;
go

-- Con lower() da el mismo resultado aunque el patrón esté en minúsculas
select matricula
from embarcaciones
where lower(matricula) like N'nu%'
order by matricula;
go

-- Con LIKE y minúsculas no encuentra nada, porque la intercalación de la base
-- distingue mayúsculas y las matrículas están en mayúsculas
select matricula
from embarcaciones
where matricula like N'nu%'
order by matricula;
go


-- -----------------------------------------------------------------------------
-- 1.5. Mayúsculas, minúsculas y concatenación
--
-- Pregunta: ¿cómo mostrar cada embarcación en una sola frase legible, con su
-- tipo y su municipio de salida?
--
-- lower() / upper() cambian la capitalización (SQL Server no tiene initcap).
-- El operador + concatena textos, pero si algún valor es NULL el resultado es
-- NULL. concat() acepta varios argumentos y trata NULL como texto vacío; es la
-- opción segura cuando una columna puede ser nula. Aquí ninguna lo es.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    lower(emb.matricula) as matricula_minuscula,
    upper(te.nombre) as tipo_mayuscula,
    emb.matricula + N' - ' + te.nombre + N' (' + m.nombre + N')' as descripcion
from embarcaciones emb
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = emb.municipio_id
where emb.matricula like N'%-002'
order by emb.matricula;
go


-- -----------------------------------------------------------------------------
-- 1.6. Relleno y limpieza
--
-- Pregunta: ¿cómo generar un código de faena de ancho fijo, como
-- CART-002/F0540?
--
-- SQL Server no tiene lpad. Se antepone una cadena de ceros y se toman los
-- últimos cuatro caracteres con right(): right(N'0000' + id, 4). Si el id
-- tuviera más de cuatro dígitos, el código lo cortaría. format(f.id, '0000')
-- da el mismo resultado, pero es más lento. trim() quita espacios al inicio y
-- al final (útil para limpiar datos digitados).
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula + N'/F' + right(N'0000' + cast(f.id as nvarchar(10)), 4) as codigo_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where emb.matricula = N'CART-002'
order by f.id;
go

select
    N'[' + N'   NUQ-002   ' + N']' as con_espacios,
    N'[' + trim(N'   NUQ-002   ') + N']' as sin_espacios;
go


-- -----------------------------------------------------------------------------
-- 1.7. Verificar que las matrículas cumplen el formato
--
-- Pregunta: ¿hay matrículas que no sigan el formato letras-guion-tres dígitos?
--
-- regexp_like(texto, patron, banderas) evalúa una expresión regular; se niega
-- con NOT. ^ marca el inicio, $ el final, [A-Z]+ una o más letras mayúsculas y
-- [0-9]{3} exactamente tres dígitos. La bandera 'c' hace la comparación
-- sensible a mayúsculas.
-- Las funciones de expresiones regulares son una novedad de SQL Server 2025:
-- requieren que la base tenga el nivel de compatibilidad 170 (el de las bases
-- nuevas en esa versión). Con versiones anteriores se usa LIKE, que no tiene
-- cuantificadores como {3}: la segunda consulta valida solo el consecutivo.
-- Resultado esperado: 0 filas en las dos consultas.
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where not regexp_like(matricula, N'^[A-Z]+-[0-9]{3}$', 'c');
go

-- Alternativa con LIKE: comprueba que termine en guion y tres dígitos
select matricula
from embarcaciones
where matricula not like N'%-[0-9][0-9][0-9]';
go


-- =============================================================================
-- 2. Fechas y horas
--
-- Todas las fechas del modelo son datetime2 sin zona y guardan la hora local de
-- Colombia (UTC-5). Por eso no hay conversiones de zona horaria: lo que se
-- almacena es lo que ocurrió en el reloj de la costa o del río.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Duración de las faenas
--
-- Pregunta: ¿cuánto duró cada faena terminada?
--
-- SQL Server no permite restar dos datetime2 con el operador -. La diferencia
-- se calcula con datediff(unidad, inicio, fin). Ojo: datediff cuenta cuántos
-- límites de la unidad se cruzan, no períodos completos; con la unidad hour,
-- 5:59 y 6:01 dan 1 hora. Por eso las horas se calculan desde los segundos:
-- datediff(second, ...) / 3600.0. El divisor lleva decimal para que el
-- resultado no se trunque a un entero.
-- Las faenas en curso (fecha_retorno nula) producen NULL y se excluyen.
-- -----------------------------------------------------------------------------

select top (10)
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_retorno,
    datediff(minute, f.fecha_salida, f.fecha_retorno) as duracion_minutos,
    round(datediff(second, f.fecha_salida, f.fecha_retorno) / 3600.0, 1) as duracion_horas
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_retorno is not null
order by duracion_horas desc, f.id;
go


-- -----------------------------------------------------------------------------
-- 2.2. Duración promedio, mínima y máxima por tipo de embarcación
--
-- Pregunta: ¿cuánto duran, en horas, las faenas de cada tipo de embarcación?
--
-- Las funciones de agregación se aplican a la duración ya convertida en horas.
-- -----------------------------------------------------------------------------

select
    te.nombre as tipo_embarcacion,
    count(*) as faenas_terminadas,
    round(avg(datediff(second, f.fecha_salida, f.fecha_retorno) / 3600.0), 2) as horas_promedio,
    round(min(datediff(second, f.fecha_salida, f.fecha_retorno) / 3600.0), 1) as horas_minimo,
    round(max(datediff(second, f.fecha_salida, f.fecha_retorno) / 3600.0), 1) as horas_maximo
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
where f.fecha_retorno is not null
group by te.nombre
order by horas_promedio desc;
go


-- -----------------------------------------------------------------------------
-- 2.3. Extraer partes de una fecha
--
-- Pregunta: ¿en qué año, mes, día, hora y día de la semana ocurrieron las
-- primeras capturas?
--
-- year(), month() y day() devuelven esas partes; datepart(parte, fecha)
-- devuelve cualquier otra, como hour. SQL Server no tiene extract ni isodow.
-- datepart(weekday, fecha) depende de la configuración @@datefirst (qué día
-- cuenta como primero de la semana), así que se corrige con la fórmula
-- (datepart(weekday, fecha) + @@datefirst - 2) % 7 + 1, que da el día ISO
-- (1 = lunes, 7 = domingo) con cualquier configuración.
-- -----------------------------------------------------------------------------

select top (5)
    id as captura_id,
    fecha_hora,
    year(fecha_hora) as anio,
    month(fecha_hora) as mes,
    day(fecha_hora) as dia,
    datepart(hour, fecha_hora) as hora,
    (datepart(weekday, fecha_hora) + @@datefirst - 2) % 7 + 1 as dia_semana_iso
from capturas
order by fecha_hora, id;
go


-- -----------------------------------------------------------------------------
-- 2.4. Capturas por franja horaria
--
-- Pregunta: ¿a qué horas del día se captura más pescado?
--
-- Se agrupa por la hora extraída. El resultado muestra cuándo se concentra la
-- actividad a lo largo de la jornada.
-- -----------------------------------------------------------------------------

select
    datepart(hour, fecha_hora) as hora,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by datepart(hour, fecha_hora)
order by hora;
go


-- -----------------------------------------------------------------------------
-- 2.5. Truncar fechas: datetrunc
--
-- Pregunta: ¿cuántos kg se capturaron cada mes? ¿y cada semana?
--
-- datetrunc(parte, fecha) lleva la fecha al inicio de ese período, lo que
-- permite agrupar por mes, semana, día u hora (month, iso_week, day, hour) sin
-- perder el orden cronológico. iso_week es la semana ISO, que empieza en lunes;
-- week depende de @@datefirst. datetrunc existe desde SQL Server 2022. El
-- resultado sigue siendo datetime2; cast(... as date) deja solo la fecha.
-- -----------------------------------------------------------------------------

select
    cast(datetrunc(month, fecha_hora) as date) as mes,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by cast(datetrunc(month, fecha_hora) as date)
order by mes;
go

select
    cast(datetrunc(iso_week, fecha_hora) as date) as inicio_semana,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by cast(datetrunc(iso_week, fecha_hora) as date)
order by inicio_semana;
go


-- -----------------------------------------------------------------------------
-- 2.6. Dar formato a una fecha: convert
--
-- Pregunta: ¿cómo mostrar la fecha de salida de las faenas con un formato legible?
--
-- convert(tipo, fecha, estilo) convierte la fecha a texto con un estilo
-- numérico: 103 es dd/mm/aaaa y 108 es hh:mi:ss, que se recorta a hh:mi con
-- varchar(5). Si la fecha es nula (faena en curso), convert devuelve NULL.
-- format(fecha, 'dd/MM/yyyy') hace lo mismo con patrones como los de otros
-- motores, pero es más lento y depende de la cultura de la sesión.
-- -----------------------------------------------------------------------------

select top (5)
    f.id as faena_id,
    convert(varchar(10), f.fecha_salida, 103) as fecha,
    convert(varchar(5), f.fecha_salida, 108) as hora_salida,
    convert(varchar(5), f.fecha_retorno, 108) as hora_retorno
from faenas f
order by f.fecha_salida desc;
go


-- -----------------------------------------------------------------------------
-- 2.7. Sumar y restar tiempo
--
-- Pregunta: ¿qué faenas salieron en la última semana del período, y cuándo
-- habría sido su retorno previsto si cada una durara 8 horas?
--
-- dateadd(unidad, cantidad, fecha) suma (o resta, si la cantidad es negativa)
-- tiempo a una fecha. Aquí se compara contra la última fecha registrada en
-- lugar de usar la fecha actual, para que el resultado sea el mismo siempre
-- que se ejecute el script.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    dateadd(hour, 8, f.fecha_salida) as retorno_previsto_8h,
    f.fecha_retorno
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_salida >= dateadd(day, -7, (select max(fecha_salida) from faenas))
order by f.fecha_salida;
go


-- -----------------------------------------------------------------------------
-- 2.8. Edad de las faenas en curso
--
-- Pregunta: para las faenas en curso, ¿cuánto tiempo llevan en el agua a una
-- hora de referencia?
--
-- Para una consulta que sea repetible se usa una hora de referencia fija. En
-- una aplicación real se usaría la hora actual: sysdatetime() (hora del
-- servidor, sin zona) o sysdatetimeoffset() (con desplazamiento). SQL Server
-- no tiene una zona horaria por sesión: usa la del sistema operativo del
-- servidor, que en un contenedor suele ser UTC. Como el modelo guarda hora
-- local de Colombia, la hora actual se convierte con
-- at time zone 'SA Pacific Standard Time' (el nombre de la zona de Bogotá).
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    datediff(minute, f.fecha_salida, cast('2026-04-15 12:00:00' as datetime2(0))) as minutos_en_agua,
    round(datediff(minute, f.fecha_salida, cast('2026-04-15 12:00:00' as datetime2(0))) / 60.0, 1) as horas_en_agua
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_retorno is null
order by f.fecha_salida;
go

-- Hora actual del servidor y su equivalente en Colombia, para comparar
select
    sysdatetime() as hora_servidor,
    sysdatetimeoffset() as hora_servidor_con_zona,
    sysdatetimeoffset() at time zone 'SA Pacific Standard Time' as hora_colombia,
    cast(sysdatetimeoffset() at time zone 'SA Pacific Standard Time' as datetime2(0)) as hora_colombia_sin_zona;
go
