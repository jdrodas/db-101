-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

-- Unidad 2: Fundamentos de SQL y operaciones básicas
-- Archivo: 03_consultas.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de la unidad 2 antes de este script.

-- Propósito:
-- Practicar consultas básicas, operaciones de manipulación de datos con
-- transacciones y consultas de agrupamiento sobre el dominio.
-- =============================================================================

-- =============================================================================
-- Sección 1 - Consultas básicas: filtrado, ordenamiento, funciones de cadena y joins
-- =============================================================================

-- 1.1. WHERE: capturas de más de 12 kg
select id, especie_id, cantidad_kg, fecha_hora
from capturas
where cantidad_kg > 12;


-- 1.2. WHERE con BETWEEN y AND: capturas de febrero entre 5 y 10 kg
select id, cantidad_kg, fecha_hora
from capturas
where fecha_hora >= timestamp '2026-02-01 00:00:00'
  and fecha_hora <  timestamp '2026-03-01 00:00:00'
  and cantidad_kg between 5 and 10;


-- 1.3. ORDER BY con varios criterios: municipios por cuenca y nombre
select cuenca_id, nombre
from municipios
order by cuenca_id asc, nombre asc;


-- 1.4. ORDER BY y FETCH FIRST: las 10 capturas de mayor peso
select id, especie_id, municipio_id, cantidad_kg, fecha_hora
from capturas
order by cantidad_kg desc, fecha_hora
fetch first 10 rows only;


-- 1.5. LIKE y LOWER: búsqueda por patrón
-- LIKE distingue mayúsculas y tildes. Para no distinguir mayúsculas se
-- convierte el texto con LOWER.
select nombre_comun, nombre_cientifico
from especies
where nombre_comun like 'Pargo%';

select nombre
from municipios
where lower(nombre) like '%san%'
order by nombre;


-- 1.6. UPPER, LOWER, LENGTH y concatenación
select upper(nombre_comun)                          as especie,
       lower(nombre_cientifico)                     as cientifico,
       length(nombre_cientifico)                    as longitud,
       nombre_comun || ' (' || nombre_cientifico || ')' as etiqueta
from especies
order by nombre_comun, nombre_cientifico;


-- 1.7. SUBSTR e INSTR: separar el género del nombre científico
select nombre_cientifico,
       substr(nombre_cientifico, 1, instr(nombre_cientifico, ' ') - 1) as genero
from especies
order by genero, nombre_cientifico;


-- =============================================================================
-- JOIN: consultar información de varias tablas
-- Las tablas guardan identificadores; un join permite ver los datos a los que
-- hacen referencia. La cláusula ON indica cómo se relacionan las filas,
-- normalmente una clave foránea con la clave primaria de la otra tabla.
-- JOIN equivale a INNER JOIN: solo aparecen las filas que tienen correspondencia
-- en ambas tablas.
-- =============================================================================

-- 1.8. JOIN entre dos tablas: cada municipio con su departamento
select m.nombre as municipio,
       d.nombre as departamento
from municipios m
join departamentos d on d.id = m.departamento_id
order by d.nombre, m.nombre;


-- 1.9. JOIN entre varias tablas: las capturas de la consulta 1.4 con nombres
--      en lugar de identificadores
select c.id,
       e.nombre_comun as especie,
       m.nombre       as municipio,
       mt.nombre      as metodo,
       c.cantidad_kg,
       c.fecha_hora
from capturas c
join especies      e  on e.id  = c.especie_id
join municipios    m  on m.id  = c.municipio_id
join metodos_pesca mt on mt.id = c.metodo_id
order by c.cantidad_kg desc, c.fecha_hora
fetch first 10 rows only;


-- 1.10. JOIN a través de una tabla puente: especies registradas en la cuenca
--       del Sinú (relación muchos a muchos)
select e.nombre_comun,
       e.nombre_cientifico,
       ec.es_nativa
from especies_cuencas ec
join especies e  on e.id  = ec.especie_id
join cuencas  cu on cu.id = ec.cuenca_id
where cu.nombre = 'Sinú'
order by e.nombre_comun;

-- =============================================================================
-- Sección 2 - Operaciones DML con transacciones básicas
-- Ejecutar los escenarios en orden.
-- En Oracle no se usa begin para abrir una transacción: inicia con la primera
-- instrucción que modifica datos y termina con commit o rollback.
-- =============================================================================

-- =============================================================================
-- 2.1. INSERT: registrar una nueva captura
-- Escenario: un inspector registra una captura de bocachico en Ayapel
-- con atarraya el 28 de marzo de 2026 a las 7:15 AM.
-- La transacción inicia con el insert y el commit confirma los cambios.
-- =============================================================================

insert into capturas (pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select p.id,
       m.id,
       (select id from especies      where nombre_comun = 'Bocachico'),
       (select id from metodos_pesca where nombre = 'Atarraya'),
       8.50,
       timestamp '2026-03-28 07:15:00',
       'Registro de prueba: captura matutina en ciénaga de Ayapel'
from municipios m
join pescadores p on p.municipio_id = m.id
where m.nombre = 'Ayapel'
fetch first 1 rows only;

commit;

select * from capturas where fecha_hora = timestamp '2026-03-28 07:15:00';


-- =============================================================================
-- 2.2. UPDATE: corregir cantidad por error de pesaje
-- Escenario: el inspector reporta que la báscula del puerto tenía un
-- descalibrado de +2 kg. Se corrige la captura recién insertada.
-- =============================================================================

update capturas
set    cantidad_kg   = 6.50,
       observaciones = 'Corregido: báscula descalibrada +2 kg. Valor original: 8.50 kg'
where  fecha_hora    = timestamp '2026-03-28 07:15:00'
  and  municipio_id  = (select id from municipios where nombre = 'Ayapel')
  and  especie_id    = (select id from especies   where nombre_comun = 'Bocachico');

commit;

select * from capturas where fecha_hora = timestamp '2026-03-28 07:15:00';


-- =============================================================================
-- 2.3. UPDATE: corregir especie mal registrada
-- Escenario: la captura de "Nicuro" más reciente en San Marcos corresponde en
-- realidad a "Capaz", especie visualmente similar. Ambas especies están
-- registradas en la cuenca del Magdalena.
-- =============================================================================

update capturas
set    especie_id    = (select id from especies where nombre_comun = 'Capaz'),
       observaciones = observaciones ||
                       case when observaciones is not null then ' | ' end ||
                       'Corrección taxonómica: especie reclasificada de Nicuro a Capaz'
where  id = (
    select id
    from (
        select c.id
        from   capturas c
        join   municipios m on m.id = c.municipio_id
        join   especies   e on e.id = c.especie_id
        where  m.nombre       = 'San Marcos'
          and  e.nombre_comun = 'Nicuro'
        order  by c.fecha_hora desc
        fetch  first 1 rows only
    )
);

commit;

select c.id, e.nombre_comun, c.fecha_hora, c.observaciones
from capturas c
join especies   e on e.id = c.especie_id
join municipios m on m.id = c.municipio_id
where m.nombre = 'San Marcos'
  and c.observaciones like '%Capaz';


-- =============================================================================
-- 2.4. DELETE: eliminar una captura duplicada
-- Escenario: por un error del sistema, la captura de los pasos 2.1 y 2.2 se
-- registra dos veces. Se elimina el duplicado y se conserva el registro
-- original (el de menor id).
-- =============================================================================

-- Simular el error: insertar una copia de la captura
insert into capturas (pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
select pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones
from capturas
where fecha_hora = timestamp '2026-03-28 07:15:00';

commit;

-- Se observan dos registros iguales, con distinto id
select * from capturas where fecha_hora = timestamp '2026-03-28 07:15:00' order by id;

delete from capturas
where id = (
    select max(c.id)
    from   capturas c
    where  c.fecha_hora   = timestamp '2026-03-28 07:15:00'
      and  c.municipio_id = (select id from municipios where nombre = 'Ayapel')
      and  c.especie_id   = (select id from especies   where nombre_comun = 'Bocachico')
);

commit;

-- Queda un solo registro
select * from capturas where fecha_hora = timestamp '2026-03-28 07:15:00' order by id;


-- =============================================================================
-- 2.5. Transacción con ROLLBACK: todo o nada
-- Escenario: se registran dos capturas en Lorica dentro de la misma transacción.
-- La primera es válida; la segunda tiene cantidad_kg = 0 y viola la
-- restricción CHECK. Al revertir, ninguna de las dos queda almacenada.
-- Ejecutar las instrucciones una por una.
-- =============================================================================

-- Captura válida
insert into capturas (pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select p.id,
       m.id,
       (select id from especies      where nombre_comun = 'Lisa'),
       (select id from metodos_pesca where nombre = 'Red'),
       4.20,
       timestamp '2026-03-29 08:00:00'
from municipios m
join pescadores p on p.municipio_id = m.id
where m.nombre = 'Lorica'
fetch first 1 rows only;

-- Dentro de la transacción la captura válida ya es visible
select * from capturas where fecha_hora = timestamp '2026-03-29 08:00:00';

-- Captura inválida. Resultado esperado: ORA-02290: check constraint violated
insert into capturas (pescador_id, municipio_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select p.id,
       m.id,
       (select id from especies      where nombre_comun = 'Lisa'),
       (select id from metodos_pesca where nombre = 'Red'),
       0,   -- viola CHECK (cantidad_kg > 0)
       timestamp '2026-03-29 08:00:00'
from municipios m
join pescadores p on p.municipio_id = m.id
where m.nombre = 'Lorica'
fetch first 1 rows only;

-- En Oracle el error revierte solo la instrucción que falló: la transacción
-- sigue activa y con commit se guardaría la captura válida. El rollback es la
-- decisión que garantiza el todo o nada.
rollback;

-- Resultado esperado: cero filas. La captura válida también se revirtió
select * from capturas where fecha_hora = timestamp '2026-03-29 08:00:00';


-- =============================================================================
-- Sección 3 - Consultas con GROUP BY, HAVING y funciones de fecha
-- =============================================================================

-- =============================================================================
-- 3.1. Kg totales capturados por especie
-- Pregunta de negocio: ¿cuáles son las especies más capturadas en el período?
-- =============================================================================

select
    e.nombre_comun                       as especie,
    e.nombre_cientifico,
    count(*)                             as total_capturas,
    round(sum(c.cantidad_kg), 2)         as total_kg,
    round(avg(c.cantidad_kg), 2)         as promedio_kg,
    round(max(c.cantidad_kg), 2)         as max_kg
from capturas c
join especies e on e.id = c.especie_id
group by e.nombre_comun, e.nombre_cientifico
order by total_kg desc;

-- =============================================================================
-- 3.2. Kg totales por cuenca
-- Pregunta de negocio: ¿qué cuenca concentra mayor volumen de captura?
-- =============================================================================

select
    cu.nombre                            as cuenca,
    count(*)                             as total_capturas,
    round(sum(c.cantidad_kg), 2)         as total_kg,
    round(avg(c.cantidad_kg), 2)         as promedio_por_captura_kg
from capturas c
join municipios m on m.id = c.municipio_id
join cuencas   cu on cu.id   = m.cuenca_id
group by cu.nombre
order by total_kg desc;


-- =============================================================================
-- 3.3. Promedio diario de captura por municipio
-- Pregunta de negocio: ¿qué municipios tienen mayor actividad pesquera
-- promedio por día de operación?
-- =============================================================================

select
    d.nombre                             as departamento,
    m.nombre                             as municipio,
    count(distinct trunc(c.fecha_hora))  as dias_con_captura,
    round(sum(c.cantidad_kg), 2)         as total_kg,
    round(
        sum(c.cantidad_kg) /
        nullif(count(distinct trunc(c.fecha_hora)), 0),
    2)                                   as promedio_kg_dia
from capturas c
join municipios    m on m.id    = c.municipio_id
join departamentos d on d.id = m.departamento_id
group by d.nombre, m.nombre
order by promedio_kg_dia desc;

-- =============================================================================
-- 3.4. Métodos más usados por cuenca
-- Pregunta de negocio: ¿qué artes de pesca predominan en cada cuenca?
-- =============================================================================

select
    cu.nombre                            as cuenca,
    mt.nombre                            as metodo,
    count(*)                             as total_capturas,
    round(sum(c.cantidad_kg), 2)         as total_kg
from capturas c
join municipios    m  on m.id  = c.municipio_id
join cuencas       cu on cu.id    = m.cuenca_id
join metodos_pesca mt on mt.id    = c.metodo_id
group by cu.nombre, mt.nombre
order by cu.nombre, total_capturas desc;

-- =============================================================================
-- 3.5. Municipios con más de 50 kg capturados en el período
-- Pregunta de negocio: ¿qué municipios superan el umbral de 50 kg?
-- Introduce HAVING como filtro post-agrupamiento.
-- =============================================================================

select
    cu.nombre                            as cuenca,
    d.nombre                             as departamento,
    m.nombre                             as municipio,
    count(*)                             as total_capturas,
    round(sum(c.cantidad_kg), 2)         as total_kg
from capturas c
join municipios    m  on m.id    = c.municipio_id
join departamentos d  on d.id = m.departamento_id
join cuencas       cu on cu.id      = m.cuenca_id
group by cu.nombre, d.nombre, m.nombre
having sum(c.cantidad_kg) > 50
order by total_kg desc;


-- =============================================================================
-- 3.6. Capturas por mes
-- Pregunta de negocio: ¿cómo evoluciona el volumen de captura mes a mes?
-- Introduce TRUNC para agrupar por período temporal.
-- =============================================================================

select
    trunc(c.fecha_hora, 'mm')            as mes,
    to_char(trunc(c.fecha_hora, 'mm'), 'fmmonth yyyy',
            'nls_date_language=english') as mes_nombre,
    count(*)                             as total_capturas,
    round(sum(c.cantidad_kg), 2)         as total_kg,
    round(avg(c.cantidad_kg), 2)         as promedio_kg
from capturas c
group by trunc(c.fecha_hora, 'mm')
order by mes;


-- =============================================================================
-- 3.7. Capturas por hora del día
-- Pregunta de negocio: ¿en qué franja horaria se concentra la actividad?
-- Introduce EXTRACT para descomponer el timestamp.
-- =============================================================================

select
    extract(hour from c.fecha_hora)      as hora_del_dia,
    count(*)                             as total_capturas,
    round(sum(c.cantidad_kg), 2)         as total_kg,
    round(avg(c.cantidad_kg), 2)         as promedio_kg
from capturas c
group by extract(hour from c.fecha_hora)
order by hora_del_dia;
