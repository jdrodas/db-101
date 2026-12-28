-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: MariaDB 13.1

-- Unidad 4: Lógica almacenada
-- Archivo: 02_functions.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar 00_schema.sql y 01_seed.sql de esta unidad.

-- Propósito:
-- Crear las funciones que expresan las reglas del negocio y que reutilizan los
-- triggers (03) y los procedimientos (04).
--      - Una función escalar retorna un único valor.
--      - MariaDB no tiene funciones de tabla. Las dos consultas parametrizadas
--        que retornan filas se escriben como procedimientos (sección 2).
--
-- reads sql data indica que la rutina lee datos y no los modifica.
--
-- delimiter cambia el fin de sentencia del cliente, para que los ; del cuerpo de
-- la rutina no la corten antes de tiempo.
-- =============================================================================

use pesca_db;
set names utf8mb4;

delimiter $$

-- -----------------------------------------------------------------------------
-- 1. Funciones escalares
-- -----------------------------------------------------------------------------

-- 1.1. Cuenca donde ocurre una faena. Retorna NULL si la faena no existe.
create or replace function f_cuenca_de_faena(p_faena_id int)
returns int
reads sql data
comment 'Cuenca del municipio de salida de una faena.'
begin
    return (
        select m.cuenca_id
        from faenas f
            join municipios m on m.id = f.municipio_id
        where f.id = p_faena_id
    );
end$$


-- 1.2. Especie por cuenca: ¿la especie está registrada en la cuenca?
create or replace function f_especie_en_cuenca(p_especie_id int, p_cuenca_id int)
returns boolean
reads sql data
comment 'Indica si la especie está registrada en la cuenca.'
begin
    return exists (
        select 1
        from especies_cuencas
        where especie_id = p_especie_id
          and cuenca_id = p_cuenca_id
    );
end$$


-- 1.3. Veda vigente: ¿la especie está en veda en esa cuenca y en esa fecha?
-- Aplican las vedas de la cuenca y las nacionales (cuenca_id nulo).
create or replace function f_esta_en_veda(p_especie_id int, p_cuenca_id int, p_fecha date)
returns boolean
reads sql data
comment 'Indica si la especie está en veda en la cuenca y la fecha.'
begin
    return exists (
        select 1
        from vedas
        where especie_id = p_especie_id
          and (cuenca_id is null or cuenca_id = p_cuenca_id)
          and p_fecha between fecha_inicio and fecha_fin
    );
end$$


-- 1.4. Faena cerrada: ¿la faena tiene fecha de retorno? NULL si no existe.
create or replace function f_faena_cerrada(p_faena_id int)
returns boolean
reads sql data
comment 'Indica si la faena tiene fecha de retorno.'
begin
    return (
        select fecha_retorno is not null
        from faenas
        where id = p_faena_id
    );
end$$


-- 1.5. Capacidad de personas: cuántas todavía caben en la embarcación.
-- Un valor negativo indica que la capacidad se superó.
--
-- signal sqlstate '45000' lanza un error definido por el programador.
create or replace function f_calcula_cupos_disponibles(p_faena_id int)
returns int
reads sql data
comment 'Personas que todavía caben en la embarcación de la faena.'
begin
    declare v_capacidad int;
    declare v_ocupados  int;
    declare v_mensaje   varchar(200);

    set v_capacidad = (
        select te.capacidad_personas
        from faenas f
            join embarcaciones     e  on e.id = f.embarcacion_id
            join tipos_embarcacion te on te.id = e.tipo_embarcacion_id
        where f.id = p_faena_id
    );

    if v_capacidad is null then
        set v_mensaje = concat('La faena ', coalesce(p_faena_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    set v_ocupados = (select count(*) from faenas_pescadores where faena_id = p_faena_id);

    return v_capacidad - v_ocupados;
end$$


-- 1.6. Capacidad de carga: kg que todavía puede cargar la embarcación.
-- Un valor negativo indica que la capacidad se superó.
create or replace function f_calcula_capacidad_disponible(p_faena_id int)
returns decimal(10,2)
reads sql data
comment 'Kg que todavía puede cargar la embarcación de la faena.'
begin
    declare v_capacidad decimal(8,2);
    declare v_cargado   decimal(10,2);
    declare v_mensaje   varchar(200);

    set v_capacidad = (
        select te.capacidad_carga_kg
        from faenas f
            join embarcaciones     e  on e.id = f.embarcacion_id
            join tipos_embarcacion te on te.id = e.tipo_embarcacion_id
        where f.id = p_faena_id
    );

    if v_capacidad is null then
        set v_mensaje = concat('La faena ', coalesce(p_faena_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    set v_cargado = (select coalesce(sum(cantidad_kg), 0) from capturas where faena_id = p_faena_id);

    return v_capacidad - v_cargado;
end$$


-- 1.7. Pescador ocupado: ¿está en otra faena que se solapa con el período?
-- Dos períodos se solapan cuando cada uno empieza antes de que termine el otro.
-- MariaDB no tiene 'infinity': una faena abierta (fecha_retorno nula) termina en
-- una fecha lejana. p_faena_excluida evita comparar una faena consigo misma;
-- <=> compara incluyendo los NULL.
create or replace function f_pescador_tiene_solape(
    p_pescador_id     int,
    p_fecha_salida    datetime,
    p_fecha_retorno   datetime,
    p_faena_excluida  int
)
returns boolean
reads sql data
comment 'Indica si el pescador está en otra faena que se solapa con el período.'
begin
    return exists (
        select 1
        from faenas_pescadores fp
            join faenas f on f.id = fp.faena_id
        where fp.pescador_id = p_pescador_id
          and not (f.id <=> p_faena_excluida)
          and f.fecha_salida < coalesce(p_fecha_retorno, '9999-12-31')
          and p_fecha_salida < coalesce(f.fecha_retorno, '9999-12-31')
    );
end$$


-- 1.8. Embarcación ocupada: ¿está en otra faena que se solapa con el período?
create or replace function f_embarcacion_tiene_solape(
    p_embarcacion_id  int,
    p_fecha_salida    datetime,
    p_fecha_retorno   datetime,
    p_faena_excluida  int
)
returns boolean
reads sql data
comment 'Indica si la embarcación está en otra faena que se solapa con el período.'
begin
    return exists (
        select 1
        from faenas f
        where f.embarcacion_id = p_embarcacion_id
          and not (f.id <=> p_faena_excluida)
          and f.fecha_salida < coalesce(p_fecha_retorno, '9999-12-31')
          and p_fecha_salida < coalesce(f.fecha_retorno, '9999-12-31')
    );
end$$


-- -----------------------------------------------------------------------------
-- 2. Procedimientos que reemplazan a las funciones de tabla
--
-- En otros motores se consultan con select ... from funcion(parametro). En
-- MariaDB se invocan con call y devuelven un resultado, que no se puede unir ni
-- filtrar desde otra consulta.
-- -----------------------------------------------------------------------------

-- 2.1. Detalle de las capturas de una faena
create or replace procedure p_capturas_de_faena(in p_faena_id int)
reads sql data
comment 'Detalle de las capturas de una faena.'
begin
    select c.id as captura_id, c.pescador_id, e.nombre_comun as especie,
           mp.nombre as metodo, c.cantidad_kg, c.fecha_hora
    from capturas c
        join especies      e  on e.id = c.especie_id
        join metodos_pesca mp on mp.id = c.metodo_id
    where c.faena_id = p_faena_id
    order by c.fecha_hora, c.id;
end$$


-- 2.2. Pescadores que pueden sumarse a una faena
-- Retorna vacío si la faena está cerrada o no tiene cupos. Excluye a quienes ya
-- participan y a quienes están en otra faena en el mismo período.
create or replace procedure p_pescadores_disponibles_para_faena(in p_faena_id int)
reads sql data
comment 'Pescadores que pueden sumarse a una faena abierta.'
begin
    declare v_salida   datetime;
    declare v_retorno  datetime;
    declare v_hay_cupo boolean;
    declare v_mensaje  varchar(200);

    set v_salida = (select fecha_salida from faenas where id = p_faena_id);

    if v_salida is null then
        set v_mensaje = concat('La faena ', coalesce(p_faena_id, 'NULL'), ' no existe.');
        signal sqlstate '45000' set message_text = v_mensaje;
    end if;

    set v_retorno = (select fecha_retorno from faenas where id = p_faena_id);
    set v_hay_cupo = v_retorno is null and f_calcula_cupos_disponibles(p_faena_id) > 0;

    select p.id as pescador_id, m.nombre as municipio_base
    from pescadores p
        join municipios m on m.id = p.municipio_id
    where v_hay_cupo
      and not exists (
            select 1
            from faenas_pescadores fp
            where fp.faena_id = p_faena_id
              and fp.pescador_id = p.id
          )
      and not f_pescador_tiene_solape(p.id, v_salida, v_retorno, p_faena_id)
    order by p.id;
end$$

delimiter ;

-- -----------------------------------------------------------------------------
-- Consultas de verificación
-- El resultado esperado aparece en el nombre de cada columna.
-- -----------------------------------------------------------------------------

-- Veda por cuenca: el bocachico en abril está vedado en el Magdalena y no en el
-- Caribe. Los dos límites de la veda están incluidos.
select
    c.nombre as cuenca,
    f_esta_en_veda(e.id, c.id, date '2026-04-15') as magdalena_true_demas_false,
    f_esta_en_veda(e.id, c.id, date '2026-04-30') as ultimo_dia,
    f_esta_en_veda(e.id, c.id, date '2026-05-01') as dia_siguiente_false
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas c on c.id = ec.cuenca_id
where e.nombre_comun = 'Bocachico'
order by c.nombre;

-- Veda nacional: la lisa en junio está vedada en todas sus cuencas
select
    c.nombre as cuenca,
    f_esta_en_veda(e.id, c.id, date '2026-06-15') as en_junio_true,
    f_esta_en_veda(e.id, c.id, date '2026-05-31') as antes_false
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas c on c.id = ec.cuenca_id
where e.nombre_comun = 'Lisa'
order by c.nombre;

-- Capacidad, cupos y estado de la canoa STA-002. Esperado: 50.00 kg, 1 cupo, abierta
select
    f.id as faena_id,
    f_calcula_capacidad_disponible(f.id) as kg_disponibles,
    f_calcula_cupos_disponibles(f.id)    as cupos,
    f_faena_cerrada(f.id)                as cerrada
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Solape: el pescador 20 está en la faena abierta de MAG-001 desde el 10 de abril.
-- Esperado: true en mayo y false en marzo de 2025
select
    f_pescador_tiene_solape(20, timestamp '2026-05-01 05:00', timestamp '2026-05-01 12:00', null) as en_mayo,
    f_pescador_tiene_solape(20, timestamp '2025-03-01 05:00', timestamp '2025-03-01 12:00', null) as en_2025;

-- Procedimientos que reemplazan a las funciones de tabla. Se guarda en una
-- variable el identificador de la faena de la canoa.
set @faena = (
    select f.id
    from faenas f
        join embarcaciones e on e.id = f.embarcacion_id
    where e.matricula = 'STA-002'
      and f.fecha_salida = timestamp '2026-04-15 05:00:00'
);

-- Detalle de las capturas. Esperado: 1 fila, bocachico, 30.00 kg
call p_capturas_de_faena(@faena);

-- Pescadores que podrían sumarse a la canoa (hay 1 cupo)
call p_pescadores_disponibles_para_faena(@faena);
