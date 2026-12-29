-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 4: Lógica almacenada
-- Archivo: 03_triggers.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar 00_schema.sql, 01_seed.sql y 02_functions.sql de esta unidad.

-- Propósito:
-- Hacer cumplir las reglas del negocio y auditar las capturas, sin importar si
-- el cambio llega por un procedimiento o por una sentencia directa.
--
-- Organización: un trigger de validación por tabla y uno de auditoría.
--
-- En SQL Server un trigger se ejecuta una vez por sentencia, no por fila. Las
-- filas afectadas están en dos tablas virtuales:
--      inserted    filas nuevas (insert y update)
--      deleted     filas anteriores (delete y update)
-- Por eso las validaciones se escriben como consultas sobre conjuntos:
--      insert      la fila está en inserted y no en deleted
--      update      está en las dos
--      delete      está en deleted y no en inserted
-- Cada validación busca una fila que incumpla la regla; si la encuentra, arma
-- el mensaje y lanza el error con throw, que cancela la transacción completa.
--
-- "with (updlock)" bloquea las filas de faenas, embarcaciones o pescadores
-- hasta terminar la transacción, para que dos sesiones no ocupen el mismo cupo.
-- "is distinct from" compara valores tratando NULL como un valor más.
--
-- Los mensajes identifican los datos como los reconoce el negocio: la especie por
-- su nombre común, la embarcación por su matrícula y la faena por la matrícula y
-- la fecha de salida. El pescador no tiene nombre en el modelo: se indica su
-- número y su municipio.
-- =============================================================================

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 0. Funciones para redactar los mensajes
-- -----------------------------------------------------------------------------

create or alter function dbo.f_nombre_especie(@p_especie_id int)
returns nvarchar(150)
as
begin
    return coalesce((select nombre_comun from dbo.especies where id = @p_especie_id), N'desconocida');
end;
go


create or alter function dbo.f_matricula(@p_embarcacion_id int)
returns nvarchar(50)
as
begin
    return coalesce((select matricula from dbo.embarcaciones where id = @p_embarcacion_id), N'desconocida');
end;
go


-- Ejemplo: faena de STA-002 del 2026-04-15 05:00
-- El estilo 120 de convert produce 'AAAA-MM-DD hh:mm:ss'; al usar nvarchar(16)
-- se omiten los segundos.
create or alter function dbo.f_describe_faena(@p_embarcacion_id int, @p_fecha_salida datetime2(0))
returns nvarchar(100)
as
begin
    return concat(N'faena de ', dbo.f_matricula(@p_embarcacion_id), N' del ',
                  convert(nvarchar(16), @p_fecha_salida, 120));
end;
go


-- Ejemplo: 20 (de Magangué)
create or alter function dbo.f_describe_pescador(@p_pescador_id int)
returns nvarchar(200)
as
begin
    return (
        select concat(p.id, N' (de ', m.nombre, N')')
        from dbo.pescadores p
            join dbo.municipios m on m.id = p.municipio_id
        where p.id = @p_pescador_id
    );
end;
go


-- -----------------------------------------------------------------------------
-- 1. Validaciones sobre capturas
--      - Faena cerrada: no admite capturas nuevas ni borrados; solo corregir
--        el peso o la especie
--      - Especie por cuenca y veda vigente
--      - Período de la faena: la captura ocurre entre la salida y el retorno
--      - Capacidad de carga de la embarcación
-- -----------------------------------------------------------------------------

create or alter trigger dbo.tr_captura_reglas
on dbo.capturas
after insert, update, delete
as
begin
    set nocount on;

    if not exists (select 1 from inserted) and not exists (select 1 from deleted)
        return;

    declare @v_mensaje nvarchar(500);
    declare @v_bloqueo int;

    -- Bloquea las faenas afectadas
    select @v_bloqueo = count(*)
    from dbo.faenas with (updlock)
    where id in (select faena_id from inserted union select faena_id from deleted);

    -- Faena cerrada: no se borran capturas
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Faena cerrada: la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida),
        N' está cerrada; no se pueden borrar sus capturas.')
    from deleted d
        join dbo.faenas f on f.id = d.faena_id
    where f.fecha_retorno is not null
      and not exists (select 1 from inserted i where i.id = d.id);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Faena cerrada: solo se corrige el peso o la especie
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Faena cerrada: la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida),
        N' está cerrada; solo se puede corregir el peso o la especie.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f  on f.id  = d.faena_id
        join dbo.faenas fn on fn.id = i.faena_id
    where (f.fecha_retorno is not null or fn.fecha_retorno is not null)
      and (i.faena_id <> d.faena_id
           or i.pescador_id <> d.pescador_id
           or i.metodo_id <> d.metodo_id
           or i.fecha_hora <> d.fecha_hora
           or i.observaciones is distinct from d.observaciones);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Faena cerrada: no admite capturas nuevas
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Faena cerrada: la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida),
        N' está cerrada; no admite nuevas capturas.')
    from inserted i
        join dbo.faenas f on f.id = i.faena_id
    where f.fecha_retorno is not null
      and not exists (select 1 from deleted d where d.id = i.id);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Especie por cuenca. Un update solo vuelve a revisar lo que depende de lo que cambió
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Especie por cuenca: la especie ', dbo.f_nombre_especie(i.especie_id),
        N' no está registrada en la cuenca de la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida), N'.')
    from inserted i
        left join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.faena_id
    where (d.id is null
           or i.faena_id <> d.faena_id
           or i.especie_id <> d.especie_id
           or i.fecha_hora <> d.fecha_hora)
      and dbo.f_especie_en_cuenca(i.especie_id, dbo.f_cuenca_de_faena(i.faena_id)) = 0;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Veda vigente
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Veda vigente: la especie ', dbo.f_nombre_especie(i.especie_id),
        N' está en veda el ', convert(nvarchar(10), i.fecha_hora, 23),
        N' en la cuenca de la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida), N'.')
    from inserted i
        left join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.faena_id
    where (d.id is null
           or i.faena_id <> d.faena_id
           or i.especie_id <> d.especie_id
           or i.fecha_hora <> d.fecha_hora)
      and dbo.f_esta_en_veda(i.especie_id, dbo.f_cuenca_de_faena(i.faena_id), cast(i.fecha_hora as date)) = 1;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Período: la captura ocurre durante la faena
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Período de la faena: la fecha ', convert(nvarchar(16), i.fecha_hora, 120),
        N' está por fuera de la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida), N'.')
    from inserted i
        left join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.faena_id
    where (d.id is null
           or i.faena_id <> d.faena_id
           or i.fecha_hora <> d.fecha_hora)
      and (i.fecha_hora < f.fecha_salida or i.fecha_hora > f.fecha_retorno);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Capacidad de carga. Reducir el peso siempre se permite
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Capacidad de carga: con ', i.cantidad_kg,
        N' kg se supera la capacidad de carga de la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida), N'.')
    from inserted i
        left join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.faena_id
    where (d.id is null or i.faena_id <> d.faena_id or i.cantidad_kg > d.cantidad_kg)
      and dbo.f_calcula_capacidad_disponible(i.faena_id) < 0;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;
end;
go


-- -----------------------------------------------------------------------------
-- 2. Validaciones sobre faenas
--      - Faena cerrada: no se modifica, no se reabre y no se borra
--      - Embarcación y pescadores sin otra faena en el mismo período
--      - Para cerrar: tripulación y capturas dentro del período
--      - Al cambiar embarcación o municipio: capacidades, especies y vedas
-- Una faena nace abierta, se le registran capturas y se cierra. Una vez cerrada
-- no se modifica ni se borra.
-- -----------------------------------------------------------------------------

create or alter trigger dbo.tr_faena_reglas
on dbo.faenas
after insert, update, delete
as
begin
    set nocount on;

    if not exists (select 1 from inserted) and not exists (select 1 from deleted)
        return;

    declare @v_mensaje nvarchar(500);
    declare @v_bloqueo int;

    -- Faena cerrada: no se borra
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Faena cerrada: la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' está cerrada; no se puede borrar.')
    from deleted d
    where d.fecha_retorno is not null
      and not exists (select 1 from inserted i where i.id = d.id);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Faena cerrada: no se modifica ni se reabre
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Faena cerrada: la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' está cerrada; no se puede modificar ni reabrir.')
    from inserted i
        join deleted d on d.id = i.id
    where d.fecha_retorno is not null
      and (i.embarcacion_id <> d.embarcacion_id
           or i.municipio_id <> d.municipio_id
           or i.fecha_salida <> d.fecha_salida
           or i.fecha_retorno is distinct from d.fecha_retorno);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    set @v_mensaje = null;

    select top (1) @v_mensaje = N'Faena cerrada: no se registra una faena ya cerrada; se abre y se cierra al regresar.'
    from inserted i
    where i.fecha_retorno is not null
      and not exists (select 1 from deleted d where d.id = i.id);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Embarcación ocupada: no está en otra faena en el mismo período
    select @v_bloqueo = count(*)
    from dbo.embarcaciones with (updlock)
    where id in (select embarcacion_id from inserted);

    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Embarcación ocupada: la embarcación ', dbo.f_matricula(i.embarcacion_id),
        N' ya está en otra faena en ese período.')
    from inserted i
    where dbo.f_embarcacion_tiene_solape(i.embarcacion_id, i.fecha_salida, i.fecha_retorno, i.id) = 1;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Desde aquí, las consultas unen inserted con deleted: solo revisan un update

    -- Tripulación requerida: no se cierra una faena sin pescadores
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Tripulación requerida: la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' no tiene pescadores; no se puede cerrar.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.id
    where i.fecha_retorno is not null
      and not exists (select 1 from dbo.faenas_pescadores fp where fp.faena_id = i.id);

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Período: cambian las fechas
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Período de la faena: la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' tiene capturas por fuera del nuevo período.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.id
    where (i.fecha_salida <> d.fecha_salida or i.fecha_retorno is distinct from d.fecha_retorno)
      and exists (
            select 1
            from dbo.capturas c
            where c.faena_id = i.id
              and (c.fecha_hora < i.fecha_salida or c.fecha_hora > i.fecha_retorno)
          );

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    select @v_bloqueo = count(*)
    from dbo.pescadores with (updlock)
    where id in (
        select fp.pescador_id
        from dbo.faenas_pescadores fp
            join inserted i on i.id = fp.faena_id
    );

    -- Pescador ocupado: cambian las fechas
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Pescador ocupado: el pescador ', dbo.f_describe_pescador(fp.pescador_id),
        N' ya está en otra faena en ese período.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas_pescadores fp on fp.faena_id = i.id
    where (i.fecha_salida <> d.fecha_salida or i.fecha_retorno is distinct from d.fecha_retorno)
      and dbo.f_pescador_tiene_solape(fp.pescador_id, i.fecha_salida, i.fecha_retorno, i.id) = 1
    order by fp.pescador_id;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Capacidades: cambia la embarcación
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Capacidad de personas: la tripulación de la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' no cabe en la embarcación ', dbo.f_matricula(i.embarcacion_id), N'.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.id
    where i.embarcacion_id <> d.embarcacion_id
      and dbo.f_calcula_cupos_disponibles(i.id) < 0;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Capacidad de carga: la carga de la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' no cabe en la embarcación ', dbo.f_matricula(i.embarcacion_id), N'.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.id
    where i.embarcacion_id <> d.embarcacion_id
      and dbo.f_calcula_capacidad_disponible(i.id) < 0;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Especie por cuenca y veda: cambia el municipio y con él la cuenca
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Especie por cuenca: la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' tiene especies que no están en la nueva cuenca.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.id
        join dbo.capturas c on c.faena_id = i.id
    where i.municipio_id <> d.municipio_id
      and dbo.f_especie_en_cuenca(c.especie_id, dbo.f_cuenca_de_faena(i.id)) = 0;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Veda vigente: la ', dbo.f_describe_faena(d.embarcacion_id, d.fecha_salida),
        N' tiene especies en veda en la nueva cuenca.')
    from inserted i
        join deleted d on d.id = i.id
        join dbo.faenas f on f.id = i.id
        join dbo.capturas c on c.faena_id = i.id
    where i.municipio_id <> d.municipio_id
      and dbo.f_esta_en_veda(c.especie_id, dbo.f_cuenca_de_faena(i.id), cast(c.fecha_hora as date)) = 1;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;
end;
go


-- -----------------------------------------------------------------------------
-- 3. Validaciones sobre la tripulación
--      - Faena cerrada: no cambia su tripulación
--      - Capacidad de personas de la embarcación
--      - Pescador sin otra faena en el mismo período
-- -----------------------------------------------------------------------------

create or alter trigger dbo.tr_tripulacion_reglas
on dbo.faenas_pescadores
after insert, update, delete
as
begin
    set nocount on;

    if not exists (select 1 from inserted) and not exists (select 1 from deleted)
        return;

    declare @v_mensaje nvarchar(500);
    declare @v_bloqueo int;

    select @v_bloqueo = count(*)
    from dbo.faenas with (updlock)
    where id in (select faena_id from inserted union select faena_id from deleted);

    -- La llave de esta tabla puede cambiar, así que las filas no se emparejan:
    -- except deja las que de verdad se agregan (inserted - deleted) o se retiran
    -- (deleted - inserted). Un update que no cambia nada no deja ninguna.
    -- Faena cerrada: ni se agrega ni se retira a nadie
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Faena cerrada: la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida),
        N' está cerrada; no cambia su tripulación.')
    from ((select faena_id, pescador_id from inserted
           except
           select faena_id, pescador_id from deleted)
          union all
          (select faena_id, pescador_id from deleted
           except
           select faena_id, pescador_id from inserted)) x
        join dbo.faenas f on f.id = x.faena_id
    where f.fecha_retorno is not null;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    -- Capacidad de personas. El conteo incluye a todos los que agregó la sentencia
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Capacidad de personas: la ', dbo.f_describe_faena(f.embarcacion_id, f.fecha_salida),
        N' no tiene cupo para toda la tripulación que se quiere registrar.')
    from (select faena_id, pescador_id from inserted
          except
          select faena_id, pescador_id from deleted) n
        join dbo.faenas f on f.id = n.faena_id
    where dbo.f_calcula_cupos_disponibles(n.faena_id) < 0;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;

    select @v_bloqueo = count(*)
    from dbo.pescadores with (updlock)
    where id in (select pescador_id from inserted);

    -- Pescador ocupado: no está en otra faena en el mismo período
    set @v_mensaje = null;

    select top (1) @v_mensaje = concat(N'Pescador ocupado: el pescador ', dbo.f_describe_pescador(n.pescador_id),
        N' ya está en otra faena en ese período.')
    from (select faena_id, pescador_id from inserted
          except
          select faena_id, pescador_id from deleted) n
        join dbo.faenas f on f.id = n.faena_id
    where dbo.f_pescador_tiene_solape(n.pescador_id, f.fecha_salida, f.fecha_retorno, f.id) = 1;

    if @v_mensaje is not null
        throw 50001, @v_mensaje, 1;
end;
go


-- -----------------------------------------------------------------------------
-- 4. Auditoría de capturas
-- Una sola instrucción registra todas las filas afectadas. full join reúne las
-- filas nuevas y las anteriores. modificado_en y usuario_bd toman sus valores
-- por defecto.
-- -----------------------------------------------------------------------------

create or alter trigger dbo.tr_captura_auditoria
on dbo.capturas
after insert, update, delete
as
begin
    set nocount on;

    insert into dbo.auditoria_capturas (
        captura_id, operacion, faena_id, pescador_id, metodo_id, fecha_hora, observaciones,
        especie_id_anterior, especie_id_nueva, cantidad_kg_anterior, cantidad_kg_nueva)
    select
        coalesce(i.id, d.id),
        case when d.id is null then N'INSERT' when i.id is null then N'DELETE' else N'UPDATE' end,
        coalesce(i.faena_id, d.faena_id),
        coalesce(i.pescador_id, d.pescador_id),
        coalesce(i.metodo_id, d.metodo_id),
        coalesce(i.fecha_hora, d.fecha_hora),
        case when i.id is null then d.observaciones else i.observaciones end,
        d.especie_id, i.especie_id, d.cantidad_kg, i.cantidad_kg
    from inserted i
        full join deleted d on d.id = i.id
    -- Una actualización que no cambia nada no se registra: except no devuelve
    -- filas cuando los dos conjuntos de valores son iguales
    where i.id is null
       or d.id is null
       or exists (
            select i.faena_id, i.pescador_id, i.especie_id, i.metodo_id,
                   i.cantidad_kg, i.fecha_hora, i.observaciones
            except
            select d.faena_id, d.pescador_id, d.especie_id, d.metodo_id,
                   d.cantidad_kg, d.fecha_hora, d.observaciones
          );
end;
go


-- Triggers creados. Resultado esperado: 4 filas, ninguno deshabilitado
select name, object_name(parent_id) as tabla, is_disabled
from sys.triggers
order by tabla, name;
go
