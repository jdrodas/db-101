-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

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
set names utf8mb4;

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
-- MariaDB no tiene split_part. substring_index(texto, separador, n) devuelve
-- el texto que hay antes de la aparición n del separador; con n negativo cuenta
-- desde el final, por lo que -1 devuelve lo que hay después del último guion.
-- char_length() cuenta los caracteres (length() en MariaDB cuenta bytes).
-- -----------------------------------------------------------------------------

select
    matricula,
    substring_index(matricula, '-', 1) as prefijo,
    substring_index(matricula, '-', -1) as consecutivo,
    char_length(matricula) as longitud
from embarcaciones
order by matricula
limit 10;


-- -----------------------------------------------------------------------------
-- 1.2. Otra forma de extraer: posición del guion y subcadenas
--
-- Pregunta: ¿cómo obtener lo mismo sin usar substring_index?
--
-- position(subcadena in texto) devuelve la posición del guion (0 si no existe).
-- substring(texto from inicio for largo) extrae un tramo. left(texto, n) toma
-- los primeros n caracteres. Todas cuentan desde la posición 1. cast(... as signed)
-- convierte el texto a entero.
-- -----------------------------------------------------------------------------

select
    matricula,
    position('-' in matricula) as posicion_guion,
    left(matricula, position('-' in matricula) - 1) as prefijo,
    substring(matricula from position('-' in matricula) + 1) as consecutivo,
    cast(substring(matricula from position('-' in matricula) + 1) as signed) as consecutivo_numerico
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
-- group_concat() reúne en una lista los valores de cada grupo; es el equivalente
-- de string_agg de PostgreSQL.
-- -----------------------------------------------------------------------------

select
    substring_index(matricula, '-', 1) as prefijo,
    count(*) as total_embarcaciones,
    group_concat(matricula order by matricula separator ', ') as matriculas
from embarcaciones
group by substring_index(matricula, '-', 1)
having count(*) > 1
order by total_embarcaciones desc, prefijo;


-- -----------------------------------------------------------------------------
-- 1.4. Búsqueda por patrón: LIKE y mayúsculas
--
-- Pregunta: ¿cuáles embarcaciones tienen matrícula que empieza por 'NU' o cuyo
-- consecutivo es 002?
--
-- LIKE compara con un patrón: % reemplaza cualquier cantidad de caracteres y
-- _ reemplaza exactamente uno. En MariaDB, LIKE sigue la intercalación de la
-- columna: la base de datos usa utf8mb4_uca1400_as_cs, que distingue mayúsculas,
-- minúsculas y tildes. MariaDB no tiene ILIKE; para ignorar las mayúsculas se
-- convierte el texto con lower().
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

-- Con LIKE y minúsculas no encuentra nada, porque la intercalación distingue
-- mayúsculas y las matrículas están en mayúsculas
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
-- lower() / upper() cambian la capitalización. concat() une textos. En MariaDB
-- el operador || es el OR lógico, no la concatenación (salvo que el modo SQL
-- PIPES_AS_CONCAT esté activo), por eso se usa siempre concat(). Si algún
-- argumento es NULL, concat() devuelve NULL.
-- -----------------------------------------------------------------------------

select
    emb.matricula,
    lower(emb.matricula) as matricula_minuscula,
    upper(te.nombre) as tipo_mayuscula,
    concat(emb.matricula, ' - ', te.nombre, ' (', m.nombre, ')') as descripcion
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
-- acepta un número directamente. trim() quita espacios al inicio y al final
-- (útil para limpiar datos digitados).
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    concat(emb.matricula, '/F', lpad(f.id, 4, '0')) as codigo_faena
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where emb.matricula = 'CART-002'
order by f.id;

select
    concat('[', '   NUQ-002   ', ']') as con_espacios,
    concat('[', trim('   NUQ-002   '), ']') as sin_espacios;


-- -----------------------------------------------------------------------------
-- 1.7. Verificar que las matrículas cumplen el formato
--
-- Pregunta: ¿hay matrículas que no sigan el formato letras-guion-tres dígitos?
--
-- REGEXP evalúa una expresión regular (NOT REGEXP, la negación). ^ marca el
-- inicio, $ el final, [A-Z]+ una o más letras mayúsculas y [0-9]{3} exactamente
-- tres dígitos. Como la intercalación distingue mayúsculas, [A-Z] no acepta
-- minúsculas.
-- Resultado esperado: 0 filas.
-- -----------------------------------------------------------------------------

select matricula
from embarcaciones
where matricula not regexp '^[A-Z]+-[0-9]{3}$';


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
-- timediff(fin, inicio) devuelve la diferencia como una hora en formato
-- HH:MM:SS (las horas pueden pasar de 24; el máximo es 838). timestampdiff(unidad,
-- inicio, fin) devuelve la diferencia en la unidad indicada: en segundos,
-- dividido entre 3600, da las horas. En MariaDB no se pueden restar dos datetime
-- con el operador -. Las faenas en curso (fecha_retorno nula) producen NULL y se
-- excluyen.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_retorno,
    timediff(f.fecha_retorno, f.fecha_salida) as duracion,
    round(timestampdiff(second, f.fecha_salida, f.fecha_retorno) / 3600.0, 1) as duracion_horas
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
    round(avg(timestampdiff(second, f.fecha_salida, f.fecha_retorno) / 3600.0), 2) as horas_promedio,
    round(min(timestampdiff(second, f.fecha_salida, f.fecha_retorno) / 3600.0), 1) as horas_minimo,
    round(max(timestampdiff(second, f.fecha_salida, f.fecha_retorno) / 3600.0), 1) as horas_maximo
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
-- extract(parte from fecha) devuelve un número. MariaDB no tiene isodow:
-- weekday(fecha) devuelve 0 para el lunes y 6 para el domingo, por lo que se
-- le suma 1 para obtener el día ISO (1 = lunes, 7 = domingo). dayofweek(fecha)
-- usa otra convención: 1 = domingo, 7 = sábado.
-- -----------------------------------------------------------------------------

select
    id as captura_id,
    fecha_hora,
    extract(year  from fecha_hora) as anio,
    extract(month from fecha_hora) as mes,
    extract(day   from fecha_hora) as dia,
    extract(hour  from fecha_hora) as hora,
    weekday(fecha_hora) + 1 as dia_semana_iso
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
-- 2.5. Agrupar por período: mes y semana
--
-- Pregunta: ¿cuántos kg se capturaron cada mes? ¿y cada semana?
--
-- MariaDB no tiene date_trunc. Para llevar la fecha al inicio de su período:
-- el mes se obtiene con date_format(fecha, '%Y-%m-01') y la semana restando a la
-- fecha los días transcurridos desde el lunes (weekday). Las semanas empiezan
-- en lunes. Así se puede agrupar por mes o semana sin perder el orden cronológico.
-- -----------------------------------------------------------------------------

select
    cast(date_format(fecha_hora, '%Y-%m-01') as date) as mes,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by cast(date_format(fecha_hora, '%Y-%m-01') as date)
order by mes;

select
    date(fecha_hora) - interval weekday(fecha_hora) day as inicio_semana,
    count(*) as total_capturas,
    round(sum(cantidad_kg), 2) as total_kg
from capturas
group by date(fecha_hora) - interval weekday(fecha_hora) day
order by inicio_semana;


-- -----------------------------------------------------------------------------
-- 2.6. Dar formato a una fecha: date_format
--
-- Pregunta: ¿cómo mostrar la fecha de salida de las faenas con un formato legible?
--
-- date_format(fecha, formato) convierte la fecha a texto con el patrón indicado
-- (el equivalente de to_char en PostgreSQL y Oracle).
-- %d es el día, %m el mes, %Y el año con cuatro dígitos, %H la hora en formato
-- de 24 horas y %i los minutos. Si la fecha es nula (faena en curso),
-- date_format devuelve NULL.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    date_format(f.fecha_salida, '%d/%m/%Y') as fecha,
    date_format(f.fecha_salida, '%H:%i') as hora_salida,
    date_format(f.fecha_retorno, '%H:%i') as hora_retorno
from faenas f
order by f.fecha_salida desc
limit 5;


-- -----------------------------------------------------------------------------
-- 2.7. Sumar y restar intervalos
--
-- Pregunta: ¿qué faenas salieron en la última semana del período, y cuándo
-- habría sido su retorno previsto si cada una durara 8 horas?
--
-- A una fecha se le suma o resta un intervalo (interval 8 hour, interval 7 day). Aquí se compara contra la última
-- fecha registrada en lugar de usar la fecha actual, para que el resultado sea
-- el mismo siempre que se ejecute el script.
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    f.fecha_salida + interval 8 hour as retorno_previsto_8h,
    f.fecha_retorno
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_salida >= (select max(fecha_salida) from faenas) - interval 7 day
order by f.fecha_salida;


-- -----------------------------------------------------------------------------
-- 2.8. Edad de las faenas en curso
--
-- Pregunta: para las faenas en curso, ¿cuánto tiempo llevan en el agua a una
-- hora de referencia?
--
-- Para una consulta que sea repetible se usa una hora de referencia fija. En
-- una aplicación real se usaría la hora actual: now() o current_timestamp.
-- En MariaDB devuelven la hora del reloj del servidor expresada en la zona
-- horaria de la sesión (la variable time_zone). Como el modelo guarda hora
-- local sin zona, la sesión debe estar en la zona de Colombia:
-- set time_zone = '-05:00' (siempre disponible) o 'America/Bogota' (requiere
-- que las tablas de zonas horarias del servidor estén cargadas).
-- -----------------------------------------------------------------------------

select
    f.id as faena_id,
    emb.matricula,
    f.fecha_salida,
    timediff(timestamp '2026-04-15 12:00:00', f.fecha_salida) as tiempo_en_agua
from faenas f
    join embarcaciones emb on emb.id = f.embarcacion_id
where f.fecha_retorno is null
order by f.fecha_salida;

-- Hora actual de la sesión, para comparar con la hora UTC
select
    now() as hora_sesion,
    utc_timestamp() as hora_utc,
    @@session.time_zone as zona_sesion,
    current_date as fecha_actual;
