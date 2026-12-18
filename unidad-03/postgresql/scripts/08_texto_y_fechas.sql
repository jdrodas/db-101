-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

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
-- split_part(texto, separador, n) devuelve la parte n del texto separado por
-- el delimitador (empieza en 1). length() cuenta los caracteres.
-- -----------------------------------------------------------------------------

select
    matricula,
    split_part(matricula, '-', 1) as prefijo,
    split_part(matricula, '-', 2) as consecutivo,
    length(matricula) as longitud
from embarcaciones
order by matricula
limit 10;


-- -----------------------------------------------------------------------------
-- 1.2. Otra forma de extraer: posición del guion y subcadenas
--
-- Pregunta: ¿cómo obtener lo mismo sin usar split_part?
--
-- position(subcadena in texto) devuelve la posición del guion (0 si no existe).
-- substring(texto from inicio for largo) extrae un tramo. left(texto, n) toma
-- los primeros n caracteres. Todas cuentan desde la posición 1.
-- -----------------------------------------------------------------------------

select
    matricula,
    position('-' in matricula) as posicion_guion,
    left(matricula, position('-' in matricula) - 1) as prefijo,
    substring(matricula from position('-' in matricula) + 1) as consecutivo,
    cast(substring(matricula from position('-' in matricula) + 1) as integer) as consecutivo_numerico
from embarcaciones
order by matricula
limit 10;


-- -----------------------------------------------------------------------------
-- 1.3. Agrupar por el prefijo de la matrícula
--
-- Pregunta: ¿cuántas embarcaciones tiene cada puerto base (prefijo)? ¿cuáles
-- tienen más de una?
--
-- El resultado de una función se puede usar en GROUP BY y HAVING, igual que una
-- columna. Se repite la expresión porque GROUP BY no siempre admite el alias.
-- -----------------------------------------------------------------------------

select
    split_part(matricula, '-', 1) as prefijo,
    count(*) as total_embarcaciones,
    string_agg(matricula, ', ' order by matricula) as matriculas
from embarcaciones
group by split_part(matricula, '-', 1)
having count(*) > 1
order by total_embarcaciones desc, prefijo;


-- -----------------------------------------------------------------------------
-- 1.4. Búsqueda por patrón: LIKE e ILIKE
--
-- Pregunta: ¿cuáles embarcaciones tienen matrícula que empieza por 'NU' o cuyo
-- consecutivo es 002?
--
-- LIKE compara con un patrón: % reemplaza cualquier cantidad de caracteres y
-- _ reemplaza exactamente uno. LIKE distingue mayúsculas de minúsculas; ILIKE
-- (propio de PostgreSQL) no las distingue.
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where matricula like 'NU%'
   or matricula like '%-002'
order by matricula;

-- Con ILIKE da el mismo resultado aunque el patrón esté en minúsculas
select matricula
from embarcaciones
where matricula ilike 'nu%'
order by matricula;

-- Con LIKE y minúsculas no encuentra nada, porque las matrículas están en mayúsculas
select matricula
from embarcaciones
where matricula like 'nu%'
order by matricula;


-- -----------------------------------------------------------------------------
-- 1.5. Mayúsculas, minúsculas y concatenación
--
-- Pregunta: ¿cómo mostrar cada embarcación en una sola frase legible, con su
-- tipo y su municipio de salida?
--
-- lower() / upper() / initcap() cambian la capitalización. El operador ||
-- concatena textos; concat() hace lo mismo y trata NULL como texto vacío.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    lower(emb.matricula) as matricula_minuscula,
    upper(te.nombre) as tipo_mayuscula,
    emb.matricula || ' - ' || te.nombre || ' (' || m.nombre || ')' as descripcion
from embarcaciones emb
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
    join municipios m on m.id = emb.municipio_id
where emb.matricula like '%-002'
order by emb.matricula;


-- -----------------------------------------------------------------------------
-- 1.6. Relleno y limpieza
--
-- Pregunta: ¿cómo generar un código de faena de ancho fijo, como
-- CART-002/F0540 que combine la matrícula y el ID de faena?
--
-- lpad(texto, largo, relleno) completa a la izquierda hasta el largo indicado.
-- trim() quita espacios al inicio y al final (útil para limpiar datos digitados).
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula || '/F' || lpad(cast(f.id as varchar), 4, '0') as codigo_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where emb.matricula = 'CART-002'
order by f.id;

select
    '[' || '   NUQ-002   ' || ']' as con_espacios,
    '[' || trim('   NUQ-002   ') || ']' as sin_espacios;


-- -----------------------------------------------------------------------------
-- 1.7. Verificar que las matrículas cumplen el formato
--
-- Pregunta: ¿hay matrículas que no sigan el formato letras-guion-tres dígitos?
--
-- El operador ~ evalúa una expresión regular. ^ marca el inicio, $ el final,
-- [A-Z]+ una o más letras mayúsculas y [0-9]{3} exactamente tres dígitos.
-- Resultado esperado: 0 filas.
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where matricula !~ '^[A-Z]+-[0-9]{3}$';


-- =============================================================================
-- 2. Fechas y horas
--
-- Todas las fechas del modelo son timestamp sin zona y guardan la hora local de
-- Colombia (UTC-5). Por eso no hay conversiones de zona horaria: lo que se
-- almacena es lo que ocurrió en el reloj de la costa o del río.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 2.1. Duración de las faenas
--
-- Pregunta: ¿cuánto duró cada faena terminada?
--
-- Restar dos timestamp devuelve un interval. extract(epoch from interval)
-- convierte el intervalo a segundos; dividido entre 3600 da las horas.
-- Las faenas en curso (fecha_retorno nula) producen NULL y se excluyen.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_retorno,
    f.fecha_retorno - f.fecha_salida as duracion,
    round(extract(epoch from (f.fecha_retorno - f.fecha_salida)) / 3600.0, 1) as duracion_horas
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_retorno is not null
order by duracion_horas desc, f.id
limit 10;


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
    round(avg(extract(epoch from (f.fecha_retorno - f.fecha_salida)) / 3600.0), 2) as horas_promedio,
    round(min(extract(epoch from (f.fecha_retorno - f.fecha_salida)) / 3600.0), 1) as horas_minimo,
    round(max(extract(epoch from (f.fecha_retorno - f.fecha_salida)) / 3600.0), 1) as horas_maximo
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
    join tipos_embarcacion te on te.id = emb.tipo_embarcacion_id
where f.fecha_retorno is not null
group by te.nombre
order by horas_promedio desc;


-- -----------------------------------------------------------------------------
-- 2.3. Extraer partes de una fecha
--
-- Pregunta: ¿en qué año, mes, día, hora y día de la semana ocurrieron las
-- primeras capturas?
--
-- extract(parte from fecha) devuelve un número. En PostgreSQL, dow va de
-- 0 (domingo) a 6 (sábado) e isodow de 1 (lunes) a 7 (domingo).
-- -----------------------------------------------------------------------------

select
    id as captura_id,
    fecha_hora,
    extract(year  from fecha_hora) as anio,
    extract(month from fecha_hora) as mes,
    extract(day   from fecha_hora) as dia,
    extract(hour  from fecha_hora) as hora,
    extract(isodow from fecha_hora) as dia_semana_iso
from capturas
order by fecha_hora, id
limit 5;


-- -----------------------------------------------------------------------------
-- 2.4. Capturas por franja horaria
--
-- Pregunta: ¿a qué horas del día se captura más pescado?
--
-- Se agrupa por la hora extraída. El resultado muestra cuándo se concentra la
-- actividad a lo largo de la jornada.
-- -----------------------------------------------------------------------------

select
    extract(hour from fecha_hora) as hora,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by extract(hour from fecha_hora)
order by hora;


-- -----------------------------------------------------------------------------
-- 2.5. Truncar fechas: date_trunc
--
-- Pregunta: ¿cuántos kg se capturaron cada mes? ¿y cada semana?
--
-- date_trunc('month', fecha) lleva la fecha al inicio de ese período, lo que
-- permite agrupar por mes, semana, día u hora sin perder el orden cronológico.
-- Las semanas empiezan en lunes.
-- -----------------------------------------------------------------------------

select
    date_trunc('month', fecha_hora)::date as mes,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by date_trunc('month', fecha_hora)
order by mes;

select
    date_trunc('week', fecha_hora)::date as inicio_semana,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by date_trunc('week', fecha_hora)
order by inicio_semana;


-- -----------------------------------------------------------------------------
-- 2.6. Dar formato a una fecha: to_char
--
-- Pregunta: ¿cómo mostrar la fecha de salida de las faenas con un formato legible?
--
-- to_char(fecha, formato) convierte la fecha a texto con el patrón indicado.
-- DD es el día, MM el mes, YYYY el año, HH24 la hora en formato de 24 horas y
-- MI los minutos. Si la fecha es nula (faena en curso), to_char devuelve NULL.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    to_char(f.fecha_salida, 'DD/MM/YYYY') as fecha,
    to_char(f.fecha_salida, 'HH24:MI') as hora_salida,
    to_char(f.fecha_retorno, 'HH24:MI') as hora_retorno
from faenas f
order by f.fecha_salida desc
limit 5;


-- -----------------------------------------------------------------------------
-- 2.7. Sumar y restar intervalos
--
-- Pregunta: ¿qué faenas salieron en la última semana del período, y cuándo
-- habría sido su retorno previsto si cada una durara 8 horas?
--
-- A una fecha se le suma o resta un interval. Aquí se compara contra la última
-- fecha registrada en lugar de usar la fecha actual, para que el resultado sea
-- el mismo siempre que se ejecute el script.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_salida + interval '8 hours' as retorno_previsto_8h,
    f.fecha_retorno
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_salida >= (select max(fecha_salida) from faenas) - interval '7 days'
order by f.fecha_salida;


-- -----------------------------------------------------------------------------
-- 2.8. Edad de las faenas en curso
--
-- Pregunta: para las faenas en curso, ¿cuánto tiempo llevan en el agua a una
-- hora de referencia?
--
-- Para una consulta que sea repetible se usa una hora de referencia fija. En
-- una aplicación real se usaría la hora actual: current_timestamp o now() en
-- PostgreSQL. Esas funciones devuelven la hora con zona horaria de la sesión;
-- como el modelo guarda hora local sin zona, la sesión debe estar en la zona
-- de Colombia (set time zone 'America/Bogota') o convertirse con
-- localtimestamp.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    timestamp '2026-04-15 12:00:00' - f.fecha_salida as tiempo_en_agua
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_retorno is null
order by f.fecha_salida;

-- Hora actual de la sesión, para comparar
select
    current_timestamp as con_zona,
    localtimestamp as sin_zona,
    current_date as fecha_actual;
