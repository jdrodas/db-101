-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: PostgreSQL 19

-- Unidad 5: Transacciones, concurrencia y pruebas
-- Archivo: 03_triggers.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.
-- El estudiante debe ejecutar cada grupo de instrucciones según la necesidad.

-- Prerequisito:
-- Ejecutar 00_schema.sql, 01_seed.sql y 02_functions.sql de esta unidad.

-- Propósito:
-- Hacer cumplir las cuotas sin importar si el cambio llega por un procedimiento
-- o por una sentencia directa. Se suman a los triggers de la unidad 4, que
-- siguen activos.
--
-- Todos son triggers AFTER por fila: si la regla no se cumple, raise exception
-- cancela la sentencia completa, con la captura y los saldos.
--
-- Orden de los bloqueos. Todas las operaciones bloquean en el mismo orden, para
-- no esperarse entre sí:
--      1. la faena
--      2. la especie
--      3. las cuotas, por id ascendente
-- La fila de la especie coordina el registro de cuotas con las capturas: las
-- capturas la bloquean en modo compartido (for share) y no se estorban; el
-- registro de una cuota la bloquea en modo exclusivo (for no key update), así
-- que no entra ninguna captura mientras calcula el saldo inicial.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Validaciones sobre las cuotas
--      - Los datos de una cuota no se modifican
--      - Una cuota de cuenca solo es de una especie registrada en esa cuenca
--      - No hay dos cuotas de la misma especie y alcance que se crucen
--      - El saldo inicial descuenta las capturas que ya existen
-- -----------------------------------------------------------------------------

create or replace function ft_cuota_reglas()
returns trigger
language plpgsql
as $$
declare
    v_capturado     numeric;
begin
    -- En una actualización solo puede cambiar el saldo
    if tg_op = 'UPDATE' then
        if (new.id, new.especie_id, new.cuenca_id, new.periodo_inicio, new.periodo_fin, new.kg_autorizado)
           is distinct from
           (old.id, old.especie_id, old.cuenca_id, old.periodo_inicio, old.periodo_fin, old.kg_autorizado)
        then
            raise exception 'Cuota fija: la especie, la cuenca, el período y el tope de la cuota % no se modifican.',
                old.id;
        end if;

        return null;
    end if;

    perform 1 from especies where id = new.especie_id for no key update;

    -- Especie por cuenca: sin esto la cuota nunca se aplicaría
    if new.cuenca_id is not null and not f_especie_en_cuenca(new.especie_id, new.cuenca_id) then
        raise exception 'Especie por cuenca: la especie % no está registrada en la cuenca %.',
            new.especie_id, new.cuenca_id;
    end if;

    -- Cuotas que se cruzan. Una nacional y una de cuenca sí pueden coincidir.
    if exists (
        select 1
        from cuotas_especies
        where id <> new.id
          and especie_id = new.especie_id
          and cuenca_id is not distinct from new.cuenca_id
          and periodo_inicio <= new.periodo_fin
          and periodo_fin >= new.periodo_inicio
    ) then
        raise exception 'Cuotas cruzadas: la especie % ya tiene una cuota del mismo alcance en esas fechas.',
            new.especie_id;
    end if;

    -- Saldo inicial
    v_capturado := f_kg_capturados(new.especie_id, new.cuenca_id, new.periodo_inicio, new.periodo_fin);

    if v_capturado > new.kg_autorizado then
        raise exception 'Cuota insuficiente: ya se capturaron % kg en el período y el tope es % kg.',
            v_capturado, new.kg_autorizado;
    end if;

    update cuotas_especies
    set kg_restante = new.kg_autorizado - v_capturado
    where id = new.id;

    return null;
end;
$$;

create or replace trigger tr_cuota_reglas
    after insert or update on cuotas_especies
    for each row
    execute function ft_cuota_reglas();


-- -----------------------------------------------------------------------------
-- 2. Saldo de las cuotas al cambiar las capturas
-- A cada cuota se le descuenta la diferencia entre lo que la captura le aporta
-- después del cambio y lo que le aportaba antes:
--      INSERT   después = peso        antes = 0
--      UPDATE   después = peso nuevo  antes = peso anterior
--      DELETE   después = 0           antes = peso
-- Una diferencia negativa devuelve saldo.
-- -----------------------------------------------------------------------------

create or replace function ft_captura_cuota()
returns trigger
language plpgsql
as $$
declare
    v_especie_antes     integer;
    v_cuenca_antes      integer;
    v_fecha_antes       date;
    v_kg_antes          numeric := 0;
    v_especie_despues   integer;
    v_cuenca_despues    integer;
    v_fecha_despues     date;
    v_kg_despues        numeric := 0;
    v_cuota             cuotas_especies%rowtype;
    v_diferencia        numeric;
begin
    if tg_op = 'UPDATE' then
        if (new.faena_id, new.especie_id, new.fecha_hora, new.cantidad_kg)
           is not distinct from
           (old.faena_id, old.especie_id, old.fecha_hora, old.cantidad_kg)
        then
            return null;
        end if;
    end if;

    if tg_op in ('UPDATE', 'DELETE') then
        perform 1 from faenas where id = old.faena_id for no key update;

        v_especie_antes := old.especie_id;
        v_cuenca_antes  := f_cuenca_de_faena(old.faena_id);
        v_fecha_antes   := cast(old.fecha_hora as date);
        v_kg_antes      := old.cantidad_kg;
    end if;

    if tg_op in ('INSERT', 'UPDATE') then
        perform 1 from faenas where id = new.faena_id for no key update;

        v_especie_despues := new.especie_id;
        v_cuenca_despues  := f_cuenca_de_faena(new.faena_id);
        v_fecha_despues   := cast(new.fecha_hora as date);
        v_kg_despues      := new.cantidad_kg;
    end if;

    perform 1 from especies
    where id in (v_especie_antes, v_especie_despues)
    order by id
    for share;

    for v_cuota in
        select *
        from cuotas_especies
        where (especie_id = v_especie_antes
               and (cuenca_id is null or cuenca_id = v_cuenca_antes)
               and v_fecha_antes between periodo_inicio and periodo_fin)
           or (especie_id = v_especie_despues
               and (cuenca_id is null or cuenca_id = v_cuenca_despues)
               and v_fecha_despues between periodo_inicio and periodo_fin)
        order by id
        for update
    loop
        v_diferencia := 0;

        if v_cuota.especie_id = v_especie_despues
           and (v_cuota.cuenca_id is null or v_cuota.cuenca_id = v_cuenca_despues)
           and v_fecha_despues between v_cuota.periodo_inicio and v_cuota.periodo_fin
        then
            v_diferencia := v_kg_despues;
        end if;

        if v_cuota.especie_id = v_especie_antes
           and (v_cuota.cuenca_id is null or v_cuota.cuenca_id = v_cuenca_antes)
           and v_fecha_antes between v_cuota.periodo_inicio and v_cuota.periodo_fin
        then
            v_diferencia := v_diferencia - v_kg_antes;
        end if;

        if v_diferencia > v_cuota.kg_restante then
            raise exception 'Cuota insuficiente: la cuota % de la especie % necesita % kg y tiene % kg.',
                case when v_cuota.cuenca_id is null then 'nacional' else 'de la cuenca' end,
                v_cuota.especie_id, v_diferencia, v_cuota.kg_restante;
        end if;

        update cuotas_especies
        set kg_restante = kg_restante - v_diferencia
        where id = v_cuota.id;
    end loop;

    return null;
end;
$$;

create or replace trigger tr_captura_cuota
    after insert or update or delete on capturas
    for each row
    execute function ft_captura_cuota();


-- -----------------------------------------------------------------------------
-- 3. Saldo de las cuotas al cambiar la cuenca de una faena
-- Las capturas pasan de las cuotas de la cuenca anterior a las de la nueva. Las
-- cuotas nacionales no cambian.
-- -----------------------------------------------------------------------------

create or replace function ft_faena_cuota()
returns trigger
language plpgsql
as $$
declare
    v_cuenca_antes      integer;
    v_cuenca_despues    integer;
    v_cuota             cuotas_especies%rowtype;
    v_kg                numeric;
    v_diferencia        numeric;
begin
    select cuenca_id into v_cuenca_antes   from municipios where id = old.municipio_id;
    select cuenca_id into v_cuenca_despues from municipios where id = new.municipio_id;

    if v_cuenca_antes = v_cuenca_despues then
        return null;
    end if;

    perform 1 from especies
    where id in (select especie_id from capturas where faena_id = new.id)
    order by id
    for share;

    for v_cuota in
        select *
        from cuotas_especies
        where cuenca_id in (v_cuenca_antes, v_cuenca_despues)
          and especie_id in (select especie_id from capturas where faena_id = new.id)
        order by id
        for update
    loop
        select coalesce(sum(cantidad_kg), 0)
        into v_kg
        from capturas
        where faena_id = new.id
          and especie_id = v_cuota.especie_id
          and cast(fecha_hora as date) between v_cuota.periodo_inicio and v_cuota.periodo_fin;

        -- La nueva cuenca consume y la anterior recupera
        if v_cuota.cuenca_id = v_cuenca_despues then
            v_diferencia := v_kg;
        else
            v_diferencia := -v_kg;
        end if;

        if v_diferencia > v_cuota.kg_restante then
            raise exception 'Cuota insuficiente: la cuota de la cuenca de la especie % necesita % kg y tiene % kg.',
                v_cuota.especie_id, v_diferencia, v_cuota.kg_restante;
        end if;

        update cuotas_especies
        set kg_restante = kg_restante - v_diferencia
        where id = v_cuota.id;
    end loop;

    return null;
end;
$$;

create or replace trigger tr_faena_cuota
    after update on faenas
    for each row
    execute function ft_faena_cuota();


comment on trigger tr_cuota_reglas on cuotas_especies is 'Calcula el saldo inicial e impide cuotas cruzadas, modificadas o de especies ausentes en la cuenca.';
comment on trigger tr_captura_cuota on capturas is 'Descuenta y devuelve el saldo de las cuotas.';
comment on trigger tr_faena_cuota on faenas is 'Traslada el saldo cuando la faena cambia de cuenca.';
