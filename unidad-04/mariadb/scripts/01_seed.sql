-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 4: Lógica almacenada
-- Archivo: 01_seed.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql de esta unidad. Ejecutar este script una sola vez y
-- antes de 03_triggers.sql.

-- Propósito:
-- Insertar las vedas y las faenas abiertas que usan las pruebas de la unidad.
-- Todos los datos tienen propósitos académicos: no representan la realidad de la
-- pesca artesanal ni de los períodos de veda en Colombia.
-- =============================================================================

use pesca_db;
set names utf8mb4;

-- -----------------------------------------------------------------------------
-- 1. Vedas
-- Las vedas vigentes en fechas con capturas no contradicen los datos de las
-- unidades anteriores.
-- -----------------------------------------------------------------------------

-- 1.1. Vedas por cuenca
insert into vedas (especie_id, cuenca_id, fecha_inicio, fecha_fin, descripcion)
select e.id, c.id, v.fecha_inicio, v.fecha_fin, v.descripcion
from (
    select 1 as orden, 'Bocachico' as nombre_especie, 'Sinú' as nombre_cuenca,
           date '2025-11-01' as fecha_inicio, date '2025-11-30' as fecha_fin,
           'Veda ya terminada, como referencia histórica.' as descripcion
    union all select 2, 'Bocachico',      'Magdalena', date '2026-04-01', date '2026-04-30', 'Reproducción del bocachico en el Magdalena.'
    union all select 3, 'Bagre rayado',   'Magdalena', date '2026-05-01', date '2026-05-30', 'Reproducción del bagre rayado, primer período.'
    union all select 4, 'Bagre rayado',   'Magdalena', date '2026-09-15', date '2026-10-15', 'Reproducción del bagre rayado, segundo período.'
    union all select 5, 'Pargo lunarejo', 'Pacífico',  date '2026-11-01', date '2026-11-30', 'Reproducción del pargo lunarejo.'
) as v
    join cuencas          c  on c.nombre = v.nombre_cuenca
    join especies_cuencas ec on ec.cuenca_id = c.id
    join especies         e  on e.id = ec.especie_id
                            and e.nombre_comun = v.nombre_especie
order by v.orden;

-- Un insert ... select reserva identificadores en bloques y puede dejar huecos;
-- esta sentencia hace que el siguiente continúe desde el mayor.
alter table vedas auto_increment = 1;

-- 1.2. Veda nacional (cuenca_id nulo)
-- La lisa está registrada en las cuencas Caribe y Sinú.
insert into vedas (especie_id, cuenca_id, fecha_inicio, fecha_fin, descripcion)
select id, null, date '2026-06-01', date '2026-06-30', 'Veda nacional de lisa.'
from especies
where nombre_comun = 'Lisa';


-- -----------------------------------------------------------------------------
-- 2. Faenas abiertas para las pruebas
-- STA-002 es una canoa (2 personas y 80 kg). CART-002 (Caribe) y LOR-002 (Sinú)
-- salen en junio, durante la veda nacional de lisa. La faena de MAG-001, abierta
-- desde la unidad 3, sirve para probar la veda de bocachico en el Magdalena.
-- -----------------------------------------------------------------------------

alter table vedas auto_increment = 1;

insert into faenas (embarcacion_id, municipio_id, fecha_salida)
select e.id, e.municipio_id, v.fecha_salida
from (
    select 'STA-002' as matricula, timestamp '2026-04-15 05:00:00' as fecha_salida
    union all select 'CART-002', timestamp '2026-06-10 05:00:00'
    union all select 'LOR-002',  timestamp '2026-06-10 05:30:00'
) as v
    join embarcaciones e on e.matricula = v.matricula
order by v.fecha_salida;

alter table faenas auto_increment = 1;

insert into faenas_pescadores (faena_id, pescador_id)
select f.id, v.pescador_id
from (
    select 'STA-002' as matricula, timestamp '2026-04-15 05:00:00' as fecha_salida, 54 as pescador_id
    union all select 'CART-002', timestamp '2026-06-10 05:00:00', 47
    union all select 'LOR-002',  timestamp '2026-06-10 05:30:00', 5
) as v
    join embarcaciones e on e.matricula = v.matricula
    join faenas        f on f.embarcacion_id = e.id
                        and f.fecha_salida = v.fecha_salida;

-- Una captura de bocachico en el Caribe en abril: es válida, porque la veda de
-- abril solo aplica en el Magdalena. Deja 50 kg disponibles en la canoa.
insert into capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora)
select f.id, 54, e.id, mp.id, 30.00, timestamp '2026-04-15 08:00:00'
from faenas f
    join embarcaciones    emb on emb.id = f.embarcacion_id
    join municipios       m   on m.id = f.municipio_id
    join especies_cuencas ec  on ec.cuenca_id = m.cuenca_id
    join especies         e   on e.id = ec.especie_id and e.nombre_comun = 'Bocachico'
    join metodos_pesca    mp  on mp.nombre = 'Atarraya'
where emb.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00';

alter table capturas auto_increment = 1;


-- -----------------------------------------------------------------------------
-- Consultas de verificación
-- -----------------------------------------------------------------------------

-- Totales esperados: 6 vedas, 556 faenas, 566 participaciones y 617 capturas
select
    (select count(*) from vedas)             as vedas,
    (select count(*) from faenas)            as faenas,
    (select count(*) from faenas_pescadores) as participaciones,
    (select count(*) from capturas)          as capturas;

-- Vedas registradas
select
    e.nombre_comun                 as especie,
    coalesce(c.nombre, 'Nacional') as alcance,
    v.fecha_inicio,
    v.fecha_fin
from vedas v
    join especies e on e.id = v.especie_id
    left join cuencas c on c.id = v.cuenca_id
order by v.fecha_inicio;

-- Capturas existentes que caen dentro de una veda. Resultado esperado: 0 filas.
select c.id, e.nombre_comun, c.fecha_hora
from capturas c
    join faenas     f on f.id = c.faena_id
    join municipios m on m.id = f.municipio_id
    join especies   e on e.id = c.especie_id
where exists (
    select 1
    from vedas v
    where v.especie_id = c.especie_id
      and (v.cuenca_id is null or v.cuenca_id = m.cuenca_id)
      and cast(c.fecha_hora as date) between v.fecha_inicio and v.fecha_fin
);
