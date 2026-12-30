# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 4: Lógica almacenada

## Dominio de problema

Extensión del modelo relacional de pesca artesanal. Hasta la unidad 3 el esquema
aceptaba datos que contradicen el negocio: una canoa con más personas de las que
caben o un pescador en dos faenas al mismo tiempo. Las consultas de validación los
detectaban, pero solo después de guardados. En esta unidad la base de datos los
impide.

Se agregan las **vedas** de especies y la **auditoría** de capturas.

> Todos los datos se generan con propósitos académicos. No representan la realidad de
> la pesca artesanal ni de los períodos de veda en Colombia.

---

## Modelo relacional

Cada motor tiene su diagrama en `<motor>/diagramas/`. Las tablas de las unidades
anteriores no cambian.

### `vedas`

Períodos en que una especie no puede capturarse.

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `id` | entero | `PRIMARY KEY`, autoincremental | Identificador de la veda |
| `especie_id` | entero | `NOT NULL`, `FOREIGN KEY` | Especie en veda |
| `cuenca_id` | entero | `FOREIGN KEY` | Cuenca donde aplica. `NULL` indica veda nacional |
| `fecha_inicio` | fecha | `NOT NULL` | Primer día de la veda |
| `fecha_fin` | fecha | `NOT NULL`, mayor o igual que `fecha_inicio` | Último día de la veda |
| `descripcion` | texto (300) | | Motivo o contexto |

### `auditoria_capturas`

Historial de inserciones, correcciones y borrados de capturas.

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `id` | entero | `PRIMARY KEY`, autoincremental | Identificador del evento |
| `captura_id` | entero | `NOT NULL` | Captura afectada. Sin llave foránea |
| `operacion` | texto (10) | `NOT NULL`, `CHECK` en (`INSERT`, `UPDATE`, `DELETE`) | Operación registrada |
| `faena_id` | entero | `NOT NULL` | Faena de la captura |
| `pescador_id` | entero | `NOT NULL` | Pescador de la captura |
| `metodo_id` | entero | `NOT NULL` | Método de pesca |
| `fecha_hora` | fecha y hora | `NOT NULL` | Momento de la captura |
| `observaciones` | texto (500) | | Observaciones de la captura |
| `especie_id_anterior` | entero | | `NULL` en `INSERT` |
| `especie_id_nueva` | entero | | `NULL` en `DELETE` |
| `cantidad_kg_anterior` | decimal (8,2) | | `NULL` en `INSERT` |
| `cantidad_kg_nueva` | decimal (8,2) | | `NULL` en `DELETE` |
| `modificado_en` | fecha y hora | `NOT NULL` | Hora local de Colombia del cambio |
| `usuario_bd` | texto (128) | `NOT NULL` | Usuario de la base de datos que hizo el cambio |

---

## Reglas de negocio

| Regla | Descripción | Origen |
|---|---|---|
| 1 | Una especie solo se captura en las cuencas donde está registrada | Unidad 2 |
| 2 | Toda faena tiene al menos un pescador | Unidad 3 |
| 3 | La tripulación no supera la capacidad de personas de la embarcación | Unidad 3 |
| 4 | Los kg de una faena no superan la capacidad de carga de la embarcación | Unidad 3 |
| 5 | Cada captura ocurre entre la salida y el retorno de su faena | Unidad 3 |
| 6 | Un pescador no participa en dos faenas que se solapan | Unidad 3 |
| 7 | Una embarcación no está en dos faenas que se solapan | Unidad 3 |
| 8 | No se captura una especie en veda | Unidad 4 |
| 9 | Una faena cerrada solo admite corregir el peso o la especie de sus capturas | Unidad 4 |

Una faena está **cerrada** cuando tiene `fecha_retorno`. La regla 9 implica que en
una faena cerrada no se registran ni se borran capturas, no cambia la tripulación y
no se modifican sus datos, así que tampoco puede reabrirse.

El ciclo de una faena es: abrirla con su tripulación, registrar las capturas y
cerrarla. Por eso no se admite registrar una faena que ya venga cerrada: quedaría
sin tripulación ni capturas, y no podría corregirse ni borrarse.

---

## Lógica almacenada

### Funciones

| Función | Retorna | Propósito |
|---|---|---|
| `f_cuenca_de_faena` | entero | Cuenca del municipio de salida de una faena |
| `f_especie_en_cuenca` | lógico | Regla 1 |
| `f_esta_en_veda` | lógico | Regla 8 |
| `f_faena_cerrada` | lógico | Regla 9 |
| `f_calcula_cupos_disponibles` | entero | Regla 3 |
| `f_calcula_capacidad_disponible` | decimal | Regla 4 |
| `f_pescador_tiene_solape` | lógico | Regla 6 |
| `f_embarcacion_tiene_solape` | lógico | Regla 7 |
| `f_capturas_de_faena` | tabla | Detalle de las capturas de una faena |
| `f_pescadores_disponibles_para_faena` | tabla | Pescadores que pueden sumarse a una faena abierta |

MariaDB no tiene funciones de tabla; las dos últimas se resuelven con procedimientos.

### Triggers

| Trigger | Tabla | Eventos | Reglas |
|---|---|---|---|
| `tr_captura_reglas` | `capturas` | `INSERT`, `UPDATE`, `DELETE` | 1, 4, 5, 8, 9 |
| `tr_faena_reglas` | `faenas` | `INSERT`, `UPDATE`, `DELETE` | 1 a 9 |
| `tr_tripulacion_reglas` | `faenas_pescadores` | `INSERT`, `UPDATE`, `DELETE` | 3, 6, 9 |
| `tr_captura_auditoria` | `capturas` | `INSERT`, `UPDATE`, `DELETE` | Auditoría |

Son triggers `AFTER`: rechazan la operación con un error, que la revierte. Los cuatro
motores usan un trigger de validación por tabla, que cubre los tres eventos; su escritura
cambia de un motor a otro (ver [DIFERENCIAS_MOTORES.md](DIFERENCIAS_MOTORES.md)).

### Procedimientos almacenados

| Procedimiento | Qué orquesta |
|---|---|
| `p_registra_faena` | Crea la faena y su tripulación en una sola operación (reglas 2, 3, 6, 7) |
| `p_registra_participante` | Suma un pescador a una faena abierta (reglas 3, 6, 9) |
| `p_cierra_faena` | Registra el retorno (reglas 2, 5, 9) |
| `p_registra_captura` | Registra una captura (reglas 1, 4, 5, 8, 9) |
| `p_actualiza_captura` | Corrige peso o especie (reglas 1, 4, 8) |
| `p_elimina_captura` | Borra una captura de una faena abierta (regla 9) |

---

## Decisiones de diseño

### 1. Los triggers garantizan, los procedimientos orquestan

Los triggers hacen cumplir las reglas sin importar por dónde llegue el cambio. Los
procedimientos validan antes de actuar para responder con un mensaje claro y agrupan
en una sola operación los pasos de un proceso. Una sentencia directa que no pase por
un procedimiento sigue protegida por los triggers.

### 2. Cada regla se escribe una vez

Las condiciones se implementan como funciones que usan tanto los triggers como los
procedimientos. Si una regla cambia, se modifica en un solo lugar.

### 3. La regla 2 se exige al abrir con el procedimiento y al cerrar

Una faena se inserta antes que su tripulación, así que un trigger no puede exigir
pescadores en ese momento. `p_registra_faena` crea ambas en una sola operación, y
el trigger impide cerrar una faena sin pescadores. Una inserción directa puede
dejar una faena abierta sin tripulación, que todavía se puede completar o borrar.

### 4. Corregir en lugar de borrar

Una faena cerrada es un registro histórico: agregar o quitar capturas después
permitiría alterar lo que se reportó al regresar. Se admite corregir el peso o la
especie, con las reglas revalidadas y el cambio auditado.

### 5. No se guardan totales

La capacidad disponible y los cupos se calculan cuando se consultan. Al borrar una
captura vuelven a su valor anterior sin actualizar ninguna columna.

### 6. La auditoría no tiene llave foránea

El historial debe sobrevivir a la captura borrada. Una llave foránea hacia
`capturas` impediría borrar o perdería el historial.

### 7. Veda nacional o por cuenca

`cuenca_id` nulo indica que la veda aplica en todo el país. En este modelo una veda
aplica a una cuenca o a todas, por lo que no se necesita una tabla intermedia.

### 8. Normalización

`vedas` cumple la Tercera Forma Normal. `auditoria_capturas` es un registro histórico:
copia los valores que tenía la captura en el momento del evento, por lo que no
depende de la fila original.

---

## Glosario

| Término | Significado en este dominio |
|---|---|
| Veda | Período durante el cual no se puede capturar una especie, en una cuenca o en todo el país |
| Faena abierta | Faena sin fecha de retorno; admite capturas y cambios de tripulación |
| Faena cerrada | Faena con fecha de retorno; solo admite correcciones de peso o especie |
| Solape | Dos períodos que comparten algún momento |
| Cupos | Personas que todavía caben en la embarcación de una faena |
