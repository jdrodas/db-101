-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Oracle AI Database 26ai Free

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
--      - Una función de tabla en línea (pipelined) entrega filas una a una y se
--        consulta en el from con table(). Necesita dos tipos: el de una fila
--        (object) y el de la colección de filas (table of).
--
-- Cada bloque PL/SQL y cada tipo termina con una línea que contiene solo "/".
-- Si algo no compila, Oracle crea el objeto como inválido: la última consulta
-- del script muestra los errores.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Funciones escalares
-- -----------------------------------------------------------------------------

-- 1.1. Cuenca donde ocurre una faena. Retorna NULL si la faena no existe.
-- max() garantiza una fila: sin él, un select into sin resultados lanza la
-- excepción no_data_found.
create or replace function f_cuenca_de_faena(p_faena_id number)
return number
is
    v_cuenca_id number;
begin
    select max(m.cuenca_id) into v_cuenca_id
    from faenas f
        join municipios m on m.id = f.municipio_id
    where f.id = p_faena_id;

    return v_cuenca_id;
end;
/


-- 1.2. Especie por cuenca: ¿la especie está registrada en la cuenca?
create or replace function f_especie_en_cuenca(p_especie_id number, p_cuenca_id number)
return boolean
is
    v_total number;
begin
    select count(*) into v_total
    from especies_cuencas
    where especie_id = p_especie_id
      and cuenca_id = p_cuenca_id;

    return v_total > 0;
end;
/


-- 1.3. Veda vigente: ¿la especie está en veda en esa cuenca y en esa fecha?
-- Aplican las vedas de la cuenca y las nacionales (cuenca_id nulo).
-- En Oracle un date incluye la hora: trunc la retira antes de comparar.
create or replace function f_esta_en_veda(p_especie_id number, p_cuenca_id number, p_fecha date)
return boolean
is
    v_total number;
begin
    select count(*) into v_total
    from vedas
    where especie_id = p_especie_id
      and (cuenca_id is null or cuenca_id = p_cuenca_id)
      and trunc(p_fecha) between fecha_inicio and fecha_fin;

    return v_total > 0;
end;
/


-- 1.4. Faena cerrada: ¿la faena tiene fecha de retorno? NULL si no existe.
create or replace function f_faena_cerrada(p_faena_id number)
return boolean
is
    v_cerrada number;
begin
    select max(case when fecha_retorno is null then 0 else 1 end) into v_cerrada
    from faenas
    where id = p_faena_id;

    return v_cerrada = 1;
end;
/


-- 1.5. Capacidad de personas: cuántas todavía caben en la embarcación.
-- Un valor negativo indica que la capacidad se superó.
--
-- raise_application_error lanza un error definido por el programador, con un
-- código entre -20999 y -20000.
create or replace function f_calcula_cupos_disponibles(p_faena_id number)
return number
is
    v_capacidad number;
    v_ocupados  number;
begin
    select max(te.capacidad_personas) into v_capacidad
    from faenas f
        join embarcaciones     e  on e.id = f.embarcacion_id
        join tipos_embarcacion te on te.id = e.tipo_embarcacion_id
    where f.id = p_faena_id;

    if v_capacidad is null then
        raise_application_error(-20001, 'La faena ' || nvl(to_char(p_faena_id), 'NULL') || ' no existe.');
    end if;

    select count(*) into v_ocupados
    from faenas_pescadores
    where faena_id = p_faena_id;

    return v_capacidad - v_ocupados;
end;
/


-- 1.6. Capacidad de carga: kg que todavía puede cargar la embarcación.
-- Un valor negativo indica que la capacidad se superó.
create or replace function f_calcula_capacidad_disponible(p_faena_id number)
return number
is
    v_capacidad number;
    v_cargado   number;
begin
    select max(te.capacidad_carga_kg) into v_capacidad
    from faenas f
        join embarcaciones     e  on e.id = f.embarcacion_id
        join tipos_embarcacion te on te.id = e.tipo_embarcacion_id
    where f.id = p_faena_id;

    if v_capacidad is null then
        raise_application_error(-20001, 'La faena ' || nvl(to_char(p_faena_id), 'NULL') || ' no existe.');
    end if;

    select nvl(sum(cantidad_kg), 0) into v_cargado
    from capturas
    where faena_id = p_faena_id;

    return v_capacidad - v_cargado;
end;
/


-- 1.7. Pescador ocupado: ¿está en otra faena que se solapa con el período?
-- Dos períodos se solapan cuando cada uno empieza antes de que termine el otro.
-- Oracle no tiene 'infinity': una faena abierta (fecha_retorno nula) termina en
-- una fecha lejana. p_faena_excluida evita comparar una faena consigo misma.
create or replace function f_pescador_tiene_solape(
    p_pescador_id     number,
    p_fecha_salida    timestamp,
    p_fecha_retorno   timestamp,
    p_faena_excluida  number
)
return boolean
is
    v_total number;
begin
    select count(*) into v_total
    from faenas_pescadores fp
        join faenas f on f.id = fp.faena_id
    where fp.pescador_id = p_pescador_id
      and (p_faena_excluida is null or f.id <> p_faena_excluida)
      and f.fecha_salida < coalesce(p_fecha_retorno, timestamp '9999-12-31 00:00:00')
      and p_fecha_salida < coalesce(f.fecha_retorno, timestamp '9999-12-31 00:00:00');

    return v_total > 0;
end;
/


-- 1.8. Embarcación ocupada: ¿está en otra faena que se solapa con el período?
create or replace function f_embarcacion_tiene_solape(
    p_embarcacion_id  number,
    p_fecha_salida    timestamp,
    p_fecha_retorno   timestamp,
    p_faena_excluida  number
)
return boolean
is
    v_total number;
begin
    select count(*) into v_total
    from faenas
    where embarcacion_id = p_embarcacion_id
      and (p_faena_excluida is null or id <> p_faena_excluida)
      and fecha_salida < coalesce(p_fecha_retorno, timestamp '9999-12-31 00:00:00')
      and p_fecha_salida < coalesce(fecha_retorno, timestamp '9999-12-31 00:00:00');

    return v_total > 0;
end;
/


-- -----------------------------------------------------------------------------
-- 2. Funciones de tabla
-- "force" permite volver a crear un tipo que otro tipo ya está usando.
-- -----------------------------------------------------------------------------

-- 2.1. Detalle de las capturas de una faena
create or replace type t_captura_faena force as object (
    captura_id      number(10),
    pescador_id     number(10),
    especie         varchar2(150 char),
    metodo          varchar2(100 char),
    cantidad_kg     number(8,2),
    fecha_hora      timestamp(0)
);
/

create or replace type t_captura_faena_tab force as table of t_captura_faena;
/

create or replace function f_capturas_de_faena(p_faena_id number)
return t_captura_faena_tab pipelined
is
begin
    for r in (
        select c.id, c.pescador_id, e.nombre_comun, mp.nombre, c.cantidad_kg, c.fecha_hora
        from capturas c
            join especies      e  on e.id = c.especie_id
            join metodos_pesca mp on mp.id = c.metodo_id
        where c.faena_id = p_faena_id
        order by c.fecha_hora, c.id
    ) loop
        pipe row (t_captura_faena(r.id, r.pescador_id, r.nombre_comun, r.nombre,
                                  r.cantidad_kg, r.fecha_hora));
    end loop;

    return;
end;
/


-- 2.2. Pescadores que pueden sumarse a una faena
-- Retorna vacío si la faena está cerrada o no tiene cupos. Excluye a quienes ya
-- participan y a quienes están en otra faena en el mismo período.
create or replace type t_pescador_disponible force as object (
    pescador_id     number(10),
    municipio_base  varchar2(150 char)
);
/

create or replace type t_pescador_disponible_tab force as table of t_pescador_disponible;
/

create or replace function f_pescadores_disponibles_para_faena(p_faena_id number)
return t_pescador_disponible_tab pipelined
is
    v_salida    faenas.fecha_salida%type;
    v_retorno   faenas.fecha_retorno%type;
begin
    select max(fecha_salida), max(fecha_retorno) into v_salida, v_retorno
    from faenas
    where id = p_faena_id;

    if v_salida is null then
        raise_application_error(-20001, 'La faena ' || nvl(to_char(p_faena_id), 'NULL') || ' no existe.');
    end if;

    if v_retorno is not null or f_calcula_cupos_disponibles(p_faena_id) <= 0 then
        return;
    end if;

    for r in (
        select p.id, m.nombre
        from pescadores p
            join municipios m on m.id = p.municipio_id
        where not exists (
                select 1
                from faenas_pescadores fp
                where fp.faena_id = p_faena_id
                  and fp.pescador_id = p.id
              )
          and not f_pescador_tiene_solape(p.id, v_salida, v_retorno, p_faena_id)
        order by p.id
    ) loop
        pipe row (t_pescador_disponible(r.id, r.nombre));
    end loop;

    return;
end;
/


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
    f_pescador_tiene_solape(20, timestamp '2026-05-01 05:00:00', timestamp '2026-05-01 12:00:00', null) as en_mayo,
    f_pescador_tiene_solape(20, timestamp '2025-03-01 05:00:00', timestamp '2025-03-01 12:00:00', null) as en_2025
from dual;

-- Detalle de las capturas de la canoa. Esperado: 1 fila, bocachico, 30.00 kg
select d.*
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross apply table(f_capturas_de_faena(f.id)) d
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00';

-- Pescadores que podrían sumarse a la canoa (hay 1 cupo)
select d.*
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross apply table(f_pescadores_disponibles_para_faena(f.id)) d
where e.matricula = 'STA-002'
  and f.fecha_salida = timestamp '2026-04-15 05:00:00'
order by d.pescador_id
fetch first 10 rows only;

-- Errores de compilación. Resultado esperado: 0 filas
select name, type, line, position, text
from user_errors
order by name, type, sequence;
