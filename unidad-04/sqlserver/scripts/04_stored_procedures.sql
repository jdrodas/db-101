-- =============================================================================
-- Scripts de clase - Diciembre 2026
-- Curso db-101: Fundamentos de Bases de Datos Relacionales
-- Juan Dario Rodas - jdrodas@hotmail.com

-- Proyecto: Pesca artesanal en Colombia
-- Motor de Base de datos: Microsoft SQL Server 2025

-- Unidad 4: Lógica almacenada
-- Archivo: 04_stored_procedures.sql

-- Importante:
-- Este script no es para ejecutar de manera autónoma.

-- Prerequisito:
-- Ejecutar los scripts 00 a 03 de esta unidad.

-- Propósito:
-- Orquestar los procesos del negocio: validar antes de actuar, agrupar pasos y
-- responder con un mensaje claro. Las validaciones usan las mismas funciones que
-- los triggers, que siguen siendo la garantía.
--
-- Manejo de excepciones
--   throw                          lanza un error definido por el programador
--   begin try ... begin catch      captura el error y decide cómo responder
--   error_number(), error_message()
--
-- Transacciones
-- Si no hay una transacción abierta, el procedimiento abre la suya y la confirma
-- o la deshace. Si quien llama ya abrió una, marca un punto de guardado (save
-- transaction) y ante un error deshace solo lo suyo.
--
-- Los parámetros output indican el resultado: el identificador creado (NULL si
-- se rechazó) y el mensaje.
-- =============================================================================

-- Ingresar a sqlcmd con el usuario del modelo
--   docker exec -it -e LANG=C.UTF-8 mssql-pesca /opt/mssql-tools18/bin/sqlcmd -S localhost -C -W -U pesca_usr -P unaClav3 -d pesca_db
-- En sqlcmd las instrucciones se ejecutan al escribir go en una línea aparte

use pesca_db;
go

-- -----------------------------------------------------------------------------
-- 1. p_registra_faena: faena y tripulación en una sola operación
-- @p_pescadores es una lista de identificadores separados por comas (N'23,9').
-- -----------------------------------------------------------------------------
create or alter procedure dbo.p_registra_faena
    @p_embarcacion_id   int,
    @p_municipio_id     int,
    @p_fecha_salida     datetime2(0),
    @p_pescadores       nvarchar(500),
    @p_faena_id         int             output,
    @p_mensaje          nvarchar(1000)  output
as
begin
    set nocount on;

    declare @v_transacciones int = @@trancount;
    declare @v_mensaje nvarchar(500);
    declare @v_lista nvarchar(500) = trim(@p_pescadores);
    declare @v_pescadores table (orden bigint primary key, pescador_id int);
    declare @v_orden bigint = 1;
    declare @v_pescador_id int;

    begin try
        if @v_transacciones = 0
            begin transaction;
        else
            save transaction sp_registra_faena;

        if coalesce(@v_lista, N'') = N''
        begin
            set @v_mensaje = N'Tripulación requerida: una faena necesita al menos un pescador.';
            throw 50001, @v_mensaje, 1;
        end;

        -- regexp_like es novedad de SQL Server 2025
        if not regexp_like(@v_lista, N'^[0-9]+( *, *[0-9]+)*$')
        begin
            set @v_mensaje = N'La lista de pescadores solo admite números separados por comas.';
            throw 50001, @v_mensaje, 1;
        end;

        -- Bloquea la embarcación antes de revisar
        if not exists (select 1 from dbo.embarcaciones with (updlock) where id = @p_embarcacion_id)
        begin
            set @v_mensaje = concat(N'La embarcación ', coalesce(cast(@p_embarcacion_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if not exists (select 1 from dbo.municipios where id = @p_municipio_id)
        begin
            set @v_mensaje = concat(N'El municipio ', coalesce(cast(@p_municipio_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if dbo.f_embarcacion_tiene_solape(@p_embarcacion_id, @p_fecha_salida, null, null) = 1
        begin
            set @v_mensaje = concat(N'Embarcación ocupada: la embarcación ', @p_embarcacion_id,
                N' ya está en otra faena en ese período.');
            throw 50001, @v_mensaje, 1;
        end;

        insert into dbo.faenas (embarcacion_id, municipio_id, fecha_salida)
        values (@p_embarcacion_id, @p_municipio_id, @p_fecha_salida);

        -- scope_identity() devuelve el id generado en este procedimiento
        set @p_faena_id = scope_identity();

        -- string_split separa la lista; ordinal conserva la posición
        insert into @v_pescadores (orden, pescador_id)
        select ordinal, try_cast(trim(value) as int)
        from string_split(@v_lista, N',', 1);

        while exists (select 1 from @v_pescadores where orden = @v_orden)
        begin
            select @v_pescador_id = pescador_id
            from @v_pescadores
            where orden = @v_orden;

            if not exists (select 1 from dbo.pescadores with (updlock) where id = @v_pescador_id)
            begin
                set @v_mensaje = concat(N'El pescador ', coalesce(cast(@v_pescador_id as nvarchar(12)), N'NULL'), N' no existe.');
                throw 50001, @v_mensaje, 1;
            end;

            if exists (select 1 from dbo.faenas_pescadores
                       where faena_id = @p_faena_id and pescador_id = @v_pescador_id)
            begin
                set @v_mensaje = concat(N'El pescador ', @v_pescador_id, N' está repetido en la lista.');
                throw 50001, @v_mensaje, 1;
            end;

            if dbo.f_calcula_cupos_disponibles(@p_faena_id) <= 0
            begin
                set @v_mensaje = N'Capacidad de personas: la tripulación supera la capacidad de la embarcación.';
                throw 50001, @v_mensaje, 1;
            end;

            if dbo.f_pescador_tiene_solape(@v_pescador_id, @p_fecha_salida, null, @p_faena_id) = 1
            begin
                set @v_mensaje = concat(N'Pescador ocupado: el pescador ', @v_pescador_id,
                    N' ya está en otra faena en ese período.');
                throw 50001, @v_mensaje, 1;
            end;

            insert into dbo.faenas_pescadores (faena_id, pescador_id)
            values (@p_faena_id, @v_pescador_id);

            set @v_orden += 1;
        end;

        set @p_mensaje = concat(N'Faena ', @p_faena_id, N' registrada.');

        if @v_transacciones = 0
            commit transaction;
    end try
    begin catch
        -- xact_state() = -1: la transacción quedó inservible y solo se puede
        -- deshacer completa. Ocurre cuando el error viene de un trigger
        if xact_state() = -1 or (@v_transacciones = 0 and @@trancount > 0)
            rollback transaction;
        else if xact_state() = 1
            rollback transaction sp_registra_faena;

        set @p_faena_id = null;
        set @p_mensaje = case
            when error_number() = 50001 then concat(N'Rechazado. ', error_message())
            else concat(N'Error inesperado (', error_number(), N'): ', error_message())
        end;
    end catch;
end;
go


-- -----------------------------------------------------------------------------
-- 2. p_registra_participante: sumar un pescador a una faena abierta
-- -----------------------------------------------------------------------------
create or alter procedure dbo.p_registra_participante
    @p_faena_id         int,
    @p_pescador_id      int,
    @p_mensaje          nvarchar(1000)  output
as
begin
    set nocount on;

    declare @v_transacciones int = @@trancount;
    declare @v_mensaje nvarchar(500);
    declare @v_salida datetime2(0);
    declare @v_retorno datetime2(0);

    begin try
        if @v_transacciones = 0
            begin transaction;
        else
            save transaction sp_registra_participante;

        select @v_salida = fecha_salida, @v_retorno = fecha_retorno
        from dbo.faenas with (updlock)
        where id = @p_faena_id;

        if @@rowcount = 0
        begin
            set @v_mensaje = concat(N'La faena ', coalesce(cast(@p_faena_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if @v_retorno is not null
        begin
            set @v_mensaje = concat(N'Faena cerrada: la faena ', @p_faena_id, N' está cerrada; no cambia su tripulación.');
            throw 50001, @v_mensaje, 1;
        end;

        if dbo.f_calcula_cupos_disponibles(@p_faena_id) <= 0
        begin
            set @v_mensaje = concat(N'Capacidad de personas: la faena ', @p_faena_id, N' no tiene cupos.');
            throw 50001, @v_mensaje, 1;
        end;

        if not exists (select 1 from dbo.pescadores with (updlock) where id = @p_pescador_id)
        begin
            set @v_mensaje = concat(N'El pescador ', coalesce(cast(@p_pescador_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if dbo.f_pescador_tiene_solape(@p_pescador_id, @v_salida, null, @p_faena_id) = 1
        begin
            set @v_mensaje = concat(N'Pescador ocupado: el pescador ', @p_pescador_id,
                N' ya está en otra faena en ese período.');
            throw 50001, @v_mensaje, 1;
        end;

        insert into dbo.faenas_pescadores (faena_id, pescador_id)
        values (@p_faena_id, @p_pescador_id);

        set @p_mensaje = concat(N'Pescador ', @p_pescador_id, N' agregado a la faena ', @p_faena_id, N'.');

        if @v_transacciones = 0
            commit transaction;
    end try
    begin catch
        -- xact_state() = -1: la transacción quedó inservible y solo se puede
        -- deshacer completa. Ocurre cuando el error viene de un trigger
        if xact_state() = -1 or (@v_transacciones = 0 and @@trancount > 0)
            rollback transaction;
        else if xact_state() = 1
            rollback transaction sp_registra_participante;

        set @p_mensaje = case
            when error_number() = 50001 then concat(N'Rechazado. ', error_message())
            when error_number() = 2627 then N'Rechazado. El pescador ya participa en la faena.'
            else concat(N'Error inesperado (', error_number(), N'): ', error_message())
        end;
    end catch;
end;
go


-- -----------------------------------------------------------------------------
-- 3. p_cierra_faena: registrar el retorno
-- -----------------------------------------------------------------------------
create or alter procedure dbo.p_cierra_faena
    @p_faena_id         int,
    @p_fecha_retorno    datetime2(0),
    @p_mensaje          nvarchar(1000)  output
as
begin
    set nocount on;

    declare @v_transacciones int = @@trancount;
    declare @v_mensaje nvarchar(500);
    declare @v_salida datetime2(0);
    declare @v_retorno datetime2(0);

    begin try
        if @v_transacciones = 0
            begin transaction;
        else
            save transaction sp_cierra_faena;

        select @v_salida = fecha_salida, @v_retorno = fecha_retorno
        from dbo.faenas with (updlock)
        where id = @p_faena_id;

        if @@rowcount = 0
        begin
            set @v_mensaje = concat(N'La faena ', coalesce(cast(@p_faena_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if @v_retorno is not null
        begin
            set @v_mensaje = concat(N'Faena cerrada: la faena ', @p_faena_id, N' ya está cerrada.');
            throw 50001, @v_mensaje, 1;
        end;

        if @p_fecha_retorno is null or @p_fecha_retorno <= @v_salida
        begin
            set @v_mensaje = concat(N'El retorno debe ser posterior a la salida (',
                convert(nvarchar(16), @v_salida, 120), N').');
            throw 50001, @v_mensaje, 1;
        end;

        if not exists (select 1 from dbo.faenas_pescadores where faena_id = @p_faena_id)
        begin
            set @v_mensaje = concat(N'Tripulación requerida: la faena ', @p_faena_id, N' no tiene pescadores.');
            throw 50001, @v_mensaje, 1;
        end;

        if exists (select 1 from dbo.capturas
                   where faena_id = @p_faena_id and fecha_hora > @p_fecha_retorno)
        begin
            set @v_mensaje = N'Período de la faena: hay capturas posteriores al retorno indicado.';
            throw 50001, @v_mensaje, 1;
        end;

        update dbo.faenas
        set fecha_retorno = @p_fecha_retorno
        where id = @p_faena_id;

        set @p_mensaje = concat(N'Faena ', @p_faena_id, N' cerrada.');

        if @v_transacciones = 0
            commit transaction;
    end try
    begin catch
        -- xact_state() = -1: la transacción quedó inservible y solo se puede
        -- deshacer completa. Ocurre cuando el error viene de un trigger
        if xact_state() = -1 or (@v_transacciones = 0 and @@trancount > 0)
            rollback transaction;
        else if xact_state() = 1
            rollback transaction sp_cierra_faena;

        set @p_mensaje = case
            when error_number() = 50001 then concat(N'Rechazado. ', error_message())
            else concat(N'Error inesperado (', error_number(), N'): ', error_message())
        end;
    end catch;
end;
go


-- -----------------------------------------------------------------------------
-- 4. p_registra_captura
-- -----------------------------------------------------------------------------
create or alter procedure dbo.p_registra_captura
    @p_faena_id         int,
    @p_pescador_id      int,
    @p_especie_id       int,
    @p_metodo_id        int,
    @p_cantidad_kg      decimal(8,2),
    @p_fecha_hora       datetime2(0),
    @p_observaciones    nvarchar(500),
    @p_captura_id       int             output,
    @p_mensaje          nvarchar(1000)  output
as
begin
    set nocount on;

    declare @v_transacciones int = @@trancount;
    declare @v_mensaje nvarchar(500);
    declare @v_salida datetime2(0);
    declare @v_retorno datetime2(0);
    declare @v_cuenca_id int;
    declare @v_disponible decimal(10,2);

    begin try
        if @v_transacciones = 0
            begin transaction;
        else
            save transaction sp_registra_captura;

        select @v_salida = fecha_salida, @v_retorno = fecha_retorno
        from dbo.faenas with (updlock)
        where id = @p_faena_id;

        if @@rowcount = 0
        begin
            set @v_mensaje = concat(N'La faena ', coalesce(cast(@p_faena_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if @v_retorno is not null
        begin
            set @v_mensaje = concat(N'Faena cerrada: la faena ', @p_faena_id, N' está cerrada; no admite nuevas capturas.');
            throw 50001, @v_mensaje, 1;
        end;

        if not exists (select 1 from dbo.faenas_pescadores
                       where faena_id = @p_faena_id and pescador_id = @p_pescador_id)
        begin
            set @v_mensaje = concat(N'El pescador ', coalesce(cast(@p_pescador_id as nvarchar(12)), N'NULL'),
                N' no participa en la faena ', @p_faena_id, N'.');
            throw 50001, @v_mensaje, 1;
        end;

        if @p_cantidad_kg is null or @p_cantidad_kg <= 0
        begin
            set @v_mensaje = N'La cantidad debe ser mayor que cero.';
            throw 50001, @v_mensaje, 1;
        end;

        if @p_fecha_hora is null or @p_fecha_hora < @v_salida
        begin
            set @v_mensaje = concat(N'Período de la faena: la captura no puede ser anterior a la salida (',
                convert(nvarchar(16), @v_salida, 120), N').');
            throw 50001, @v_mensaje, 1;
        end;

        set @v_cuenca_id = dbo.f_cuenca_de_faena(@p_faena_id);

        if dbo.f_especie_en_cuenca(@p_especie_id, @v_cuenca_id) = 0
        begin
            set @v_mensaje = concat(N'Especie por cuenca: la especie ', coalesce(cast(@p_especie_id as nvarchar(12)), N'NULL'),
                N' no está registrada en la cuenca de la faena.');
            throw 50001, @v_mensaje, 1;
        end;

        if dbo.f_esta_en_veda(@p_especie_id, @v_cuenca_id, cast(@p_fecha_hora as date)) = 1
        begin
            set @v_mensaje = concat(N'Veda vigente: la especie ', @p_especie_id, N' está en veda el ',
                convert(nvarchar(10), @p_fecha_hora, 23), N'.');
            throw 50001, @v_mensaje, 1;
        end;

        set @v_disponible = dbo.f_calcula_capacidad_disponible(@p_faena_id);

        if @p_cantidad_kg > @v_disponible
        begin
            set @v_mensaje = concat(N'Capacidad de carga: se pidieron ', @p_cantidad_kg,
                N' kg y quedan ', @v_disponible, N' kg disponibles.');
            throw 50001, @v_mensaje, 1;
        end;

        insert into dbo.capturas (faena_id, pescador_id, especie_id, metodo_id, cantidad_kg, fecha_hora, observaciones)
        values (@p_faena_id, @p_pescador_id, @p_especie_id, @p_metodo_id, @p_cantidad_kg, @p_fecha_hora, @p_observaciones);

        -- No sirve @@identity: devolvería el id que genera el trigger de auditoría
        set @p_captura_id = scope_identity();

        set @p_mensaje = concat(N'Captura ', @p_captura_id, N' registrada.');

        if @v_transacciones = 0
            commit transaction;
    end try
    begin catch
        -- xact_state() = -1: la transacción quedó inservible y solo se puede
        -- deshacer completa. Ocurre cuando el error viene de un trigger
        if xact_state() = -1 or (@v_transacciones = 0 and @@trancount > 0)
            rollback transaction;
        else if xact_state() = 1
            rollback transaction sp_registra_captura;

        set @p_captura_id = null;
        set @p_mensaje = case
            when error_number() = 50001 then concat(N'Rechazado. ', error_message())
            when error_number() = 2627 then N'Rechazado. Esa captura ya está registrada.'
            when error_number() = 547 then concat(N'Rechazado. El método de pesca ', @p_metodo_id, N' no existe.')
            else concat(N'Error inesperado (', error_number(), N'): ', error_message())
        end;
    end catch;
end;
go


-- -----------------------------------------------------------------------------
-- 5. p_actualiza_captura: corregir peso o especie (también en faenas cerradas)
-- Un parámetro en NULL conserva el valor actual.
-- -----------------------------------------------------------------------------
create or alter procedure dbo.p_actualiza_captura
    @p_captura_id           int,
    @p_cantidad_kg_nueva    decimal(8,2),
    @p_especie_id_nueva     int,
    @p_mensaje              nvarchar(1000)  output
as
begin
    set nocount on;

    declare @v_transacciones int = @@trancount;
    declare @v_mensaje nvarchar(500);
    declare @v_faena_id int;
    declare @v_bloqueo int;
    declare @v_especie_id int;
    declare @v_cantidad_kg decimal(8,2);
    declare @v_fecha_hora datetime2(0);
    declare @v_cuenca_id int;
    declare @v_maximo decimal(10,2);

    begin try
        if @v_transacciones = 0
            begin transaction;
        else
            save transaction sp_actualiza_captura;

        -- Bloquea primero la faena y luego la captura, en el mismo orden que los
        -- demás procedimientos, para evitar interbloqueos
        select @v_faena_id = faena_id from dbo.capturas where id = @p_captura_id;

        if @v_faena_id is null
        begin
            set @v_mensaje = concat(N'La captura ', coalesce(cast(@p_captura_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        select @v_bloqueo = id from dbo.faenas with (updlock) where id = @v_faena_id;

        select @v_especie_id = especie_id, @v_cantidad_kg = cantidad_kg, @v_fecha_hora = fecha_hora
        from dbo.capturas with (updlock)
        where id = @p_captura_id;

        if @@rowcount = 0
        begin
            set @v_mensaje = concat(N'La captura ', coalesce(cast(@p_captura_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if @p_cantidad_kg_nueva is null and @p_especie_id_nueva is null
        begin
            set @v_mensaje = N'No se indicó ningún cambio.';
            throw 50001, @v_mensaje, 1;
        end;

        if @p_cantidad_kg_nueva <= 0
        begin
            set @v_mensaje = N'La cantidad debe ser mayor que cero.';
            throw 50001, @v_mensaje, 1;
        end;

        if @p_cantidad_kg_nueva > @v_cantidad_kg
        begin
            -- El máximo incluye el peso que ya ocupa esta captura
            set @v_maximo = dbo.f_calcula_capacidad_disponible(@v_faena_id) + @v_cantidad_kg;

            if @p_cantidad_kg_nueva > @v_maximo
            begin
                set @v_mensaje = concat(N'Capacidad de carga: esta captura puede pesar máximo ', @v_maximo, N' kg.');
                throw 50001, @v_mensaje, 1;
            end;

        end;

        if @p_especie_id_nueva <> @v_especie_id
        begin
            set @v_cuenca_id = dbo.f_cuenca_de_faena(@v_faena_id);

            if dbo.f_especie_en_cuenca(@p_especie_id_nueva, @v_cuenca_id) = 0
            begin
                set @v_mensaje = concat(N'Especie por cuenca: la especie ', @p_especie_id_nueva,
                    N' no está registrada en la cuenca de la faena.');
                throw 50001, @v_mensaje, 1;
            end;

            if dbo.f_esta_en_veda(@p_especie_id_nueva, @v_cuenca_id, cast(@v_fecha_hora as date)) = 1
            begin
                set @v_mensaje = concat(N'Veda vigente: la especie ', @p_especie_id_nueva, N' está en veda el ',
                    convert(nvarchar(10), @v_fecha_hora, 23), N'.');
                throw 50001, @v_mensaje, 1;
            end;

        end;

        update dbo.capturas
        set cantidad_kg = coalesce(@p_cantidad_kg_nueva, cantidad_kg),
            especie_id  = coalesce(@p_especie_id_nueva, especie_id)
        where id = @p_captura_id;

        set @p_mensaje = concat(N'Captura ', @p_captura_id, N' actualizada.');

        if @v_transacciones = 0
            commit transaction;
    end try
    begin catch
        -- xact_state() = -1: la transacción quedó inservible y solo se puede
        -- deshacer completa. Ocurre cuando el error viene de un trigger
        if xact_state() = -1 or (@v_transacciones = 0 and @@trancount > 0)
            rollback transaction;
        else if xact_state() = 1
            rollback transaction sp_actualiza_captura;

        set @p_mensaje = case
            when error_number() = 50001 then concat(N'Rechazado. ', error_message())
            when error_number() = 2627 then N'Rechazado. La corrección duplicaría otra captura.'
            else concat(N'Error inesperado (', error_number(), N'): ', error_message())
        end;
    end catch;
end;
go


-- -----------------------------------------------------------------------------
-- 6. p_elimina_captura: borrar en una faena abierta
-- No hay totales que restaurar: la capacidad disponible se calcula y vuelve sola
-- a su valor anterior. El borrado queda en la auditoría.
-- -----------------------------------------------------------------------------
create or alter procedure dbo.p_elimina_captura
    @p_captura_id       int,
    @p_mensaje          nvarchar(1000)  output
as
begin
    set nocount on;

    declare @v_transacciones int = @@trancount;
    declare @v_mensaje nvarchar(500);
    declare @v_faena_id int;
    declare @v_bloqueo int;
    declare @v_antes decimal(10,2);
    declare @v_despues decimal(10,2);

    begin try
        if @v_transacciones = 0
            begin transaction;
        else
            save transaction sp_elimina_captura;

        -- Bloquea primero la faena y luego la captura, en el mismo orden que los
        -- demás procedimientos, para evitar interbloqueos
        select @v_faena_id = faena_id from dbo.capturas where id = @p_captura_id;

        if @v_faena_id is null
        begin
            set @v_mensaje = concat(N'La captura ', coalesce(cast(@p_captura_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        select @v_bloqueo = id from dbo.faenas with (updlock) where id = @v_faena_id;

        if not exists (select 1 from dbo.capturas with (updlock) where id = @p_captura_id)
        begin
            set @v_mensaje = concat(N'La captura ', coalesce(cast(@p_captura_id as nvarchar(12)), N'NULL'), N' no existe.');
            throw 50001, @v_mensaje, 1;
        end;

        if dbo.f_faena_cerrada(@v_faena_id) = 1
        begin
            set @v_mensaje = concat(N'Faena cerrada: la faena ', @v_faena_id,
                N' está cerrada. Corrija la captura con p_actualiza_captura.');
            throw 50001, @v_mensaje, 1;
        end;

        set @v_antes = dbo.f_calcula_capacidad_disponible(@v_faena_id);

        delete from dbo.capturas where id = @p_captura_id;

        set @v_despues = dbo.f_calcula_capacidad_disponible(@v_faena_id);

        set @p_mensaje = concat(N'Captura ', @p_captura_id, N' eliminada. Capacidad disponible: de ',
                                @v_antes, N' a ', @v_despues, N' kg.');

        if @v_transacciones = 0
            commit transaction;
    end try
    begin catch
        -- xact_state() = -1: la transacción quedó inservible y solo se puede
        -- deshacer completa. Ocurre cuando el error viene de un trigger
        if xact_state() = -1 or (@v_transacciones = 0 and @@trancount > 0)
            rollback transaction;
        else if xact_state() = 1
            rollback transaction sp_elimina_captura;

        set @p_mensaje = case
            when error_number() = 50001 then concat(N'Rechazado. ', error_message())
            else concat(N'Error inesperado (', error_number(), N'): ', error_message())
        end;
    end catch;
end;
go


-- Procedimientos creados. Resultado esperado: 6 filas
select name
from sys.procedures
order by name;
go
