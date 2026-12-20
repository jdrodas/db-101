-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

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
-- Oracle no tiene split_part. regexp_substr(texto, patron, inicio, n) devuelve
-- la ocurrencia n del patrón; con el patrón '[^-]+' (uno o más caracteres que no sean
-- guion) la ocurrencia 1 es el prefijo y la 2 es el consecutivo.
-- length() cuenta los caracteres (la columna es varchar2(n char)).
-- -----------------------------------------------------------------------------

select
    matricula,
    regexp_substr(matricula, '[^-]+', 1, 1) as prefijo,
    regexp_substr(matricula, '[^-]+', 1, 2) as consecutivo,
    length(matricula) as longitud
from embarcaciones
order by matricula
fetch first 10 rows only;


-- -----------------------------------------------------------------------------
-- 1.2. Otra forma de extraer: posición del guion y subcadenas
--
-- Pregunta: ¿cómo obtener lo mismo sin usar regexp_substr?
--
-- instr(texto, subcadena) devuelve la posición del guion (0 si no existe).
-- substr(texto, inicio, largo) extrae un tramo; sin el largo llega hasta el
-- final. Oracle no tiene left(): se usa substr(texto, 1, n). Todas cuentan
-- desde la posición 1. to_number() convierte el texto a número.
-- -----------------------------------------------------------------------------

select
    matricula,
    instr(matricula, '-') as posicion_guion,
    substr(matricula, 1, instr(matricula, '-') - 1) as prefijo,
    substr(matricula, instr(matricula, '-') + 1) as consecutivo,
    to_number(substr(matricula, instr(matricula, '-') + 1)) as consecutivo_numerico
from embarcaciones
order by matricula
fetch first 10 rows only;


-- -----------------------------------------------------------------------------
-- 1.3. Agrupar por el prefijo de la matrícula
--
-- Pregunta: ¿cuántas embarcaciones tiene cada puerto base (prefijo)? ¿cuáles
-- tienen más de una?
--
-- El resultado de una función se puede usar en GROUP BY y HAVING, igual que una
-- columna. Se repite la expresión porque GROUP BY no admite el alias en Oracle.
-- listagg() reúne en una lista los valores de cada grupo; es el equivalente de
-- string_agg de PostgreSQL y group_concat de MariaDB.
-- -----------------------------------------------------------------------------

select
    regexp_substr(matricula, '[^-]+', 1, 1) as prefijo,
    count(*) as total_embarcaciones,
    listagg(matricula, ', ') within group (order by matricula) as matriculas
from embarcaciones
group by regexp_substr(matricula, '[^-]+', 1, 1)
having count(*) > 1
order by total_embarcaciones desc, prefijo;


-- -----------------------------------------------------------------------------
-- 1.4. Búsqueda por patrón: LIKE y mayúsculas
--
-- Pregunta: ¿cuáles embarcaciones tienen matrícula que empieza por 'NU' o cuyo
-- consecutivo es 002?
--
-- LIKE compara con un patrón: % reemplaza cualquier cantidad de caracteres y
-- _ reemplaza exactamente uno. En Oracle, LIKE distingue mayúsculas de
-- minúsculas (con la configuración por defecto). Oracle no tiene ILIKE; para
-- ignorar las mayúsculas se convierte el texto con lower().
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where matricula like 'NU%'
   or matricula like '%-002'
order by matricula;

-- Con lower() da el mismo resultado aunque el patrón esté en minúsculas
select matricula
from embarcaciones
where lower(matricula) like 'nu%'
order by matricula;

-- Con LIKE y minúsculas no encuentra nada, porque Oracle distingue mayúsculas y
-- las matrículas están en mayúsculas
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
-- concatena textos y trata NULL como texto vacío. concat() de Oracle solo
-- acepta dos argumentos, por eso se prefiere ||.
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
-- CART-002/F0540?
--
-- lpad(texto, largo, relleno) completa a la izquierda hasta el largo indicado;
-- to_char() convierte el número en texto. trim() quita espacios al inicio y al
-- final (útil para limpiar datos digitados). En Oracle toda consulta necesita
-- FROM; para una expresión sin tabla se usa la tabla dual.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula || '/F' || lpad(to_char(f.id), 4, '0') as codigo_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where emb.matricula = 'CART-002'
order by f.id;

select
    '[' || '   NUQ-002   ' || ']' as con_espacios,
    '[' || trim('   NUQ-002   ') || ']' as sin_espacios
from dual;


-- -----------------------------------------------------------------------------
-- 1.7. Verificar que las matrículas cumplen el formato
--
-- Pregunta: ¿hay matrículas que no sigan el formato letras-guion-tres dígitos?
--
-- regexp_like(texto, patron) evalúa una expresión regular; se niega con NOT.
-- ^ marca el inicio, $ el final, [A-Z]+ una o más letras mayúsculas y [0-9]{3}
-- exactamente tres dígitos.
-- Resultado esperado: 0 filas.
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where not regexp_like(matricula, '^[A-Z]+-[0-9]{3}$');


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
-- Restar dos timestamp devuelve un intervalo (interval day to second). Oracle
-- no tiene extract(epoch ...). Para obtener las horas se convierten los
-- timestamp a date con cast: la resta de dos date da los días (con fracción) y
-- multiplicada por 24 da las horas. Como los timestamp tienen precisión de
-- segundos, no se pierde información.
-- Las faenas en curso (fecha_retorno nula) producen NULL y se excluyen.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_retorno,
    f.fecha_retorno - f.fecha_salida as duracion,
    round((cast(f.fecha_retorno as date) - cast(f.fecha_salida as date)) * 24, 1) as duracion_horas
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_retorno is not null
order by duracion_horas desc, f.id
fetch first 10 rows only;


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
    round(avg((cast(f.fecha_retorno as date) - cast(f.fecha_salida as date)) * 24), 2) as horas_promedio,
    round(min((cast(f.fecha_retorno as date) - cast(f.fecha_salida as date)) * 24), 1) as horas_minimo,
    round(max((cast(f.fecha_retorno as date) - cast(f.fecha_salida as date)) * 24), 1) as horas_maximo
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
-- extract(parte from fecha) devuelve un número. Oracle no tiene isodow:
-- trunc(fecha, 'iw') lleva la fecha al lunes de su semana, y los días
-- transcurridos desde ese lunes, más 1, dan el día ISO (1 = lunes, 7 = domingo).
-- to_char(fecha, 'D') también da el día de la semana, pero su numeración
-- depende de la configuración regional (NLS_TERRITORY), por eso no se usa aquí.
-- -----------------------------------------------------------------------------

select
    id as captura_id,
    fecha_hora,
    extract(year  from fecha_hora) as anio,
    extract(month from fecha_hora) as mes,
    extract(day   from fecha_hora) as dia,
    extract(hour  from fecha_hora) as hora,
    trunc(fecha_hora) - trunc(fecha_hora, 'iw') + 1 as dia_semana_iso
from capturas
order by fecha_hora, id
fetch first 5 rows only;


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
-- 2.5. Truncar fechas: trunc
--
-- Pregunta: ¿cuántos kg se capturaron cada mes? ¿y cada semana?
--
-- trunc(fecha, 'mm') lleva la fecha al inicio de ese período, lo que permite
-- agrupar por mes, semana, día u hora ('mm', 'iw', 'dd', 'hh24') sin perder el
-- orden cronológico. 'iw' es la semana ISO, que empieza en lunes. El resultado
-- de trunc sobre un timestamp es un date.
-- -----------------------------------------------------------------------------

select
    trunc(fecha_hora, 'mm') as mes,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by trunc(fecha_hora, 'mm')
order by mes;

select
    trunc(fecha_hora, 'iw') as inicio_semana,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by trunc(fecha_hora, 'iw')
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
fetch first 5 rows only;


-- -----------------------------------------------------------------------------
-- 2.7. Sumar y restar intervalos
--
-- Pregunta: ¿qué faenas salieron en la última semana del período, y cuándo
-- habría sido su retorno previsto si cada una durara 8 horas?
--
-- A una fecha se le suma o resta un intervalo (interval '8' hour,
-- interval '7' day). Aquí se compara contra la última
-- fecha registrada en lugar de usar la fecha actual, para que el resultado sea
-- el mismo siempre que se ejecute el script.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_salida + interval '8' hour as retorno_previsto_8h,
    f.fecha_retorno
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_salida >= (select max(fecha_salida) from faenas) - interval '7' day
order by f.fecha_salida;


-- -----------------------------------------------------------------------------
-- 2.8. Edad de las faenas en curso
--
-- Pregunta: para las faenas en curso, ¿cuánto tiempo llevan en el agua a una
-- hora de referencia?
--
-- Para una consulta que sea repetible se usa una hora de referencia fija. En
-- una aplicación real se usaría la hora actual: current_timestamp (hora de la
-- sesión, con zona), localtimestamp (hora de la sesión, sin zona) o systimestamp
-- (hora del servidor de base de datos). Como el modelo guarda hora local sin
-- zona, la sesión debe estar en la zona de Colombia:
-- alter session set time_zone = '-05:00';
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
    current_date as fecha_actual,
    sessiontimezone as zona_sesion
from dual;
