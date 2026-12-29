-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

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
--      - Una función de tabla retorna filas y se usa en la cláusula FROM.
--
-- Particularidades de SQL Server:
--   - Una función escalar se invoca con el nombre del esquema: dbo.f_nombre.
--   - No hay tipo lógico: las preguntas retornan bit (1 sí, 0 no) y se comparan
--     con = 1 o = 0.
--   - Una función no puede lanzar errores: si la faena no existe retorna NULL.
--   - Cada create or alter function va solo en su lote (entre instrucciones go).
-- =============================================================================

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. Funciones escalares
-- -----------------------------------------------------------------------------

-- 1.1. Cuenca donde ocurre una faena. Retorna NULL si la faena no existe.
create or alter function dbo.f_cuenca_de_faena(@p_faena_id int)
returns int
as
begin
    return (
        select m.cuenca_id
        from dbo.faenas f
            join dbo.municipios m on m.id = f.municipio_id
        where f.id = @p_faena_id
    );
end;
go


-- 1.2. Especie por cuenca: ¿la especie está registrada en la cuenca?
create or alter function dbo.f_especie_en_cuenca(@p_especie_id int, @p_cuenca_id int)
returns bit
as
begin
    return case when exists (
        select 1
        from dbo.especies_cuencas
        where especie_id = @p_especie_id
          and cuenca_id = @p_cuenca_id
    ) then 1 else 0 end;
end;
go


-- 1.3. Veda vigente: ¿la especie está en veda en esa cuenca y en esa fecha?
-- Aplican las vedas de la cuenca y las nacionales (cuenca_id nulo).
create or alter function dbo.f_esta_en_veda(@p_especie_id int, @p_cuenca_id int, @p_fecha date)
returns bit
as
begin
    return case when exists (
        select 1
        from dbo.vedas
        where especie_id = @p_especie_id
          and (cuenca_id is null or cuenca_id = @p_cuenca_id)
          and @p_fecha between fecha_inicio and fecha_fin
    ) then 1 else 0 end;
end;
go


-- 1.4. Faena cerrada: ¿la faena está cerrada? Retorna NULL si la faena no existe.
create or alter function dbo.f_faena_cerrada(@p_faena_id int)
returns bit
as
begin
    return (
        select case when fecha_retorno is null then 0 else 1 end
        from dbo.faenas
        where id = @p_faena_id
    );
end;
go


-- 1.5. Capacidad de personas: cuántas todavía caben en la embarcación de una faena.
-- Un valor negativo indica que la capacidad se superó.
create or alter function dbo.f_calcula_cupos_disponibles(@p_faena_id int)
returns int
as
begin
    declare @v_capacidad int;
    declare @v_ocupados  int;

    select @v_capacidad = te.capacidad_personas
    from dbo.faenas f
        join dbo.embarcaciones     e  on e.id = f.embarcacion_id
        join dbo.tipos_embarcacion te on te.id = e.tipo_embarcacion_id
    where f.id = @p_faena_id;

    select @v_ocupados = count(*)
    from dbo.faenas_pescadores
    where faena_id = @p_faena_id;

    -- Si la faena no existe, @v_capacidad queda en NULL y la resta también
    return @v_capacidad - @v_ocupados;
end;
go


-- 1.6. Capacidad de carga: kg que todavía puede cargar la embarcación de una faena.
-- Un valor negativo indica que la capacidad se superó.
create or alter function dbo.f_calcula_capacidad_disponible(@p_faena_id int)
returns decimal(10,2)
as
begin
    declare @v_capacidad decimal(8,2);
    declare @v_cargado   decimal(10,2);

    select @v_capacidad = te.capacidad_carga_kg
    from dbo.faenas f
        join dbo.embarcaciones     e  on e.id = f.embarcacion_id
        join dbo.tipos_embarcacion te on te.id = e.tipo_embarcacion_id
    where f.id = @p_faena_id;

    select @v_cargado = coalesce(sum(cantidad_kg), 0)
    from dbo.capturas
    where faena_id = @p_faena_id;

    return @v_capacidad - @v_cargado;
end;
go


-- 1.7. Pescador ocupado: ¿el pescador está en otra faena que se solapa con el período?
-- Dos períodos se solapan cuando cada uno empieza antes de que termine el otro.
-- Una faena abierta (fecha_retorno nula) se trata como si no terminara.
-- @p_faena_excluida evita comparar una faena consigo misma; es NULL para una
-- faena que todavía no existe.
create or alter function dbo.f_pescador_tiene_solape(
    @p_pescador_id     int,
    @p_fecha_salida    datetime2(0),
    @p_fecha_retorno   datetime2(0),
    @p_faena_excluida  int
)
returns bit
as
begin
    return case when exists (
        select 1
        from dbo.faenas_pescadores fp
            join dbo.faenas f on f.id = fp.faena_id
        where fp.pescador_id = @p_pescador_id
          and (@p_faena_excluida is null or f.id <> @p_faena_excluida)
          and f.fecha_salida < coalesce(@p_fecha_retorno, '9999-12-31T00:00:00')
          and @p_fecha_salida < coalesce(f.fecha_retorno, '9999-12-31T00:00:00')
    ) then 1 else 0 end;
end;
go


-- 1.8. Embarcación ocupada: ¿la embarcación está en otra faena que se solapa con el período?
create or alter function dbo.f_embarcacion_tiene_solape(
    @p_embarcacion_id     int,
    @p_fecha_salida    datetime2(0),
    @p_fecha_retorno   datetime2(0),
    @p_faena_excluida  int
)
returns bit
as
begin
    return case when exists (
        select 1
        from dbo.faenas f
        where f.embarcacion_id = @p_embarcacion_id
          and (@p_faena_excluida is null or f.id <> @p_faena_excluida)
          and f.fecha_salida < coalesce(@p_fecha_retorno, '9999-12-31T00:00:00')
          and @p_fecha_salida < coalesce(f.fecha_retorno, '9999-12-31T00:00:00')
    ) then 1 else 0 end;
end;
go


-- -----------------------------------------------------------------------------
-- 2. Funciones de tabla
-- A diferencia de una vista, aceptan parámetros. Estas son "en línea" (inline):
-- su cuerpo es una sola consulta. No admiten order by; el orden se pide al
-- consultarlas.
-- -----------------------------------------------------------------------------

-- 2.1. Detalle de las capturas de una faena
create or alter function dbo.f_capturas_de_faena(@p_faena_id int)
returns table
as
return
    select c.id as captura_id, c.pescador_id, e.nombre_comun as especie,
           mp.nombre as metodo, c.cantidad_kg, c.fecha_hora
    from dbo.capturas c
        join dbo.especies      e  on e.id = c.especie_id
        join dbo.metodos_pesca mp on mp.id = c.metodo_id
    where c.faena_id = @p_faena_id;
go


-- 2.2. Pescadores que pueden sumarse a una faena
-- Retorna vacío si la faena no existe, está cerrada o no tiene cupos. Excluye a
-- quienes ya participan y a quienes están en otra faena en el mismo período.
create or alter function dbo.f_pescadores_disponibles_para_faena(@p_faena_id int)
returns table
as
return
    select p.id as pescador_id, m.nombre as municipio_base
    from dbo.faenas f
        cross join dbo.pescadores p
        join dbo.municipios m on m.id = p.municipio_id
    where f.id = @p_faena_id
      and f.fecha_retorno is null
      and dbo.f_calcula_cupos_disponibles(f.id) > 0
      and not exists (
            select 1
            from dbo.faenas_pescadores fp
            where fp.faena_id = f.id
              and fp.pescador_id = p.id
          )
      and dbo.f_pescador_tiene_solape(p.id, f.fecha_salida, f.fecha_retorno, f.id) = 0;
go


-- -----------------------------------------------------------------------------
-- Consultas de verificación
-- El resultado esperado aparece en el nombre de cada columna. 1 significa sí.
-- -----------------------------------------------------------------------------

-- Veda por cuenca: el bocachico en abril está vedado en el Magdalena y no en el
-- Caribe. Los dos límites de la veda están incluidos.
select
    c.nombre as cuenca,
    dbo.f_esta_en_veda(e.id, c.id, '2026-04-15') as magdalena_1_demas_0,
    dbo.f_esta_en_veda(e.id, c.id, '2026-04-30') as ultimo_dia,
    dbo.f_esta_en_veda(e.id, c.id, '2026-05-01') as dia_siguiente_0
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas c on c.id = ec.cuenca_id
where e.nombre_comun = N'Bocachico'
order by c.nombre;

-- Veda nacional: la lisa en junio está vedada en todas sus cuencas
select
    c.nombre as cuenca,
    dbo.f_esta_en_veda(e.id, c.id, '2026-06-15') as en_junio_1,
    dbo.f_esta_en_veda(e.id, c.id, '2026-05-31') as antes_0
from especies e
    join especies_cuencas ec on ec.especie_id = e.id
    join cuencas c on c.id = ec.cuenca_id
where e.nombre_comun = N'Lisa'
order by c.nombre;

-- Capacidad, cupos y estado de la canoa STA-002. Esperado: 50.00 kg, 1 cupo, 0
select
    f.id as faena_id,
    dbo.f_calcula_capacidad_disponible(f.id) as kg_disponibles,
    dbo.f_calcula_cupos_disponibles(f.id)    as cupos,
    dbo.f_faena_cerrada(f.id)                as cerrada
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
where e.matricula = N'STA-002'
  and f.fecha_salida = '2026-04-15T05:00:00';

-- Solape: el pescador 20 está en la faena abierta de MAG-001 desde el 10 de abril.
-- Esperado: 1 en mayo y 0 en marzo de 2025
select
    dbo.f_pescador_tiene_solape(20, '2026-05-01T05:00:00', '2026-05-01T12:00:00', null) as en_mayo,
    dbo.f_pescador_tiene_solape(20, '2025-03-01T05:00:00', '2025-03-01T12:00:00', null) as en_2025;

-- Detalle de las capturas de la canoa. Esperado: 1 fila, bocachico, 30.00 kg
-- cross apply invoca la función de tabla para cada fila de la izquierda.
select d.*
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross apply dbo.f_capturas_de_faena(f.id) as d
where e.matricula = N'STA-002'
  and f.fecha_salida = '2026-04-15T05:00:00'
order by d.fecha_hora, d.captura_id;

-- Pescadores que podrían sumarse a la canoa (hay 1 cupo)
select top (10) d.*
from faenas f
    join embarcaciones e on e.id = f.embarcacion_id
    cross apply dbo.f_pescadores_disponibles_para_faena(f.id) as d
where e.matricula = N'STA-002'
  and f.fecha_salida = '2026-04-15T05:00:00'
order by d.pescador_id;
go
