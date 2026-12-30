# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 5: Transacciones, concurrencia y pruebas

## Dominio de problema

Cierre del modelo relacional de pesca artesanal. Para proteger las especies se
autoriza capturar una cantidad máxima de kg por especie y período: la **cuota**.
Varios inspectores pueden registrar capturas al mismo tiempo contra la misma cuota,
y el límite debe respetarse aun así.

Registrar una captura deja de ser una sola operación: hay que revisar el saldo,
guardar la captura y descontar. Todo debe ocurrir junto, o no ocurrir.

> Todos los datos se generan con propósitos académicos. No representan la realidad de
> la pesca artesanal ni de las cuotas de captura en Colombia.

---

## Modelo relacional

Cada motor tiene su diagrama en `<motor>/diagramas/`. Las tablas de las unidades
anteriores no cambian; se agrega una.

### `cuotas_especies`

Kg autorizados para capturar una especie durante un período, en todo el país o en
una cuenca.

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `id` | entero | `PRIMARY KEY`, autoincremental | Identificador de la cuota |
| `especie_id` | entero | `NOT NULL`, `FOREIGN KEY` | Especie sujeta a la cuota |
| `cuenca_id` | entero | `FOREIGN KEY` | Cuenca donde aplica. `NULL` indica cuota nacional |
| `periodo_inicio` | fecha | `NOT NULL` | Primer día del período |
| `periodo_fin` | fecha | `NOT NULL`, mayor o igual que `periodo_inicio` | Último día del período |
| `kg_autorizado` | decimal (10,2) | `NOT NULL`, mayor que 0 | Límite del período |
| `kg_restante` | decimal (10,2) | `NOT NULL`, entre 0 y `kg_autorizado` | Saldo disponible; lo calcula la base de datos |

Una captura **aplica** a una cuota cuando coinciden la especie, la fecha de la
captura está dentro del período y la cuota es nacional o de la cuenca del municipio
de salida de la faena. No hay llave foránea entre `capturas` y `cuotas_especies`: la
relación se calcula, igual que con las vedas.

---

## Reglas de negocio

Las reglas 1 a 9 de la unidad 4 siguen vigentes. Se agregan:

| Regla | Descripción |
|---|---|
| 10 | Una captura no puede superar el saldo de ninguna cuota que le aplique |
| 11 | Si aplican una cuota nacional y una de cuenca, la captura descuenta de las dos |
| 12 | Al registrar una cuota se descuentan las capturas que ya existen; si superan el tope, la cuota se rechaza |
| 13 | No hay dos cuotas de la misma especie y el mismo alcance con períodos que se crucen |
| 14 | La especie, la cuenca, el período y el tope de una cuota no se modifican |
| 15 | Una cuota de cuenca solo se registra para una especie de esa cuenca |

La cuota nacional es el conjunto mayor y la de cuenca un subconjunto: lo capturado
en una cuenca consume ambas. Las dos pueden coincidir en el tiempo; la regla 13 solo
impide cruzar dos nacionales, o dos de la misma cuenca.

Si las capturas previas son **iguales** al tope, la cuota se registra con saldo cero.

### Efecto de cada operación en el saldo

| Operación | Saldo |
|---|---|
| Registrar una captura | Se descuenta su peso |
| Aumentar el peso | Se descuenta la diferencia |
| Reducir el peso | Se devuelve la diferencia |
| Cambiar la especie | Se devuelve a las cuotas de la anterior y se descuenta de las de la nueva |
| Borrar una captura | Se devuelve su peso |
| Cambiar el municipio de una faena abierta | Las capturas pasan a las cuotas de la nueva cuenca |

Cualquiera de estos cambios se rechaza completo si no cabe en el saldo, también las
correcciones de una faena cerrada.

---

## Lógica almacenada

### Funciones

| Función | Retorna | Propósito |
|---|---|---|
| `f_kg_capturados` | decimal | Kg de una especie en un período, en una cuenca o en todo el país |
| `f_cuota_disponible` | decimal | Menor saldo entre las cuotas que aplican. `NULL` si no hay cuota |

Se reutilizan las funciones de la unidad 4, como `f_cuenca_de_faena`.

### Triggers

| Trigger | Tabla | Eventos | Qué hace cumplir |
|---|---|---|---|
| `tr_cuota_reglas` | `cuotas_especies` | `INSERT`, `UPDATE` | Saldo inicial, cruce de períodos, datos fijos y especie de la cuenca (12 a 15) |
| `tr_captura_cuota` | `capturas` | `INSERT`, `UPDATE`, `DELETE` | Descuenta y devuelve el saldo (10, 11) |
| `tr_faena_cuota` | `faenas` | `UPDATE` | Traslada el saldo al cambiar de cuenca (10, 11) |

### Procedimientos almacenados

| Procedimiento | Cambio en esta unidad |
|---|---|
| `p_registra_cuota` | Nuevo. Registra una cuota e informa el motivo si se rechaza |
| `p_registra_captura` | Conserva las validaciones de la unidad 4, bloquea las cuotas que aplican y avisa en cuál no hay saldo |

`p_actualiza_captura` y `p_elimina_captura` no cambian: los triggers ajustan el saldo
y sus rechazos llegan como mensaje del procedimiento.

---

## Decisiones de diseño

### 1. El saldo se almacena: una excepción deliberada

El modelo no guarda totales; se calculan al consultarlos. `kg_restante` es la
excepción. Es un valor que se lee y se modifica, y por eso permite ver qué ocurre
cuando dos transacciones lo hacen a la vez y cómo se protege con bloqueos. El costo
es que ahora existe un dato derivado que debe mantenerse correcto.

### 2. Los triggers garantizan, los procedimientos orquestan

El saldo se ajusta con triggers para que ninguna operación sobre `capturas` o
`faenas` lo omita. Los procedimientos validan antes, para responder con un mensaje
claro.

Como en la unidad 4, los triggers no protegen frente a todo: un `update` directo
sobre `kg_restante` puede descuadrar el saldo. En un sistema real, el usuario de la
aplicación no tendría permiso para modificar esa columna.

### 3. Bloquear antes de decidir

Quien va a descontar bloquea primero la cuota (`SELECT ... FOR UPDATE` o su
equivalente). La segunda transacción espera y decide con el saldo ya actualizado.

### 4. Un solo orden de bloqueo

Una captura puede necesitar dos cuotas. Si cada transacción las tomara en un orden
distinto, podrían esperarse entre sí. Todas las bloquean por `id` ascendente.

### 5. Registrar una cuota mientras se registran capturas

El saldo inicial se calcula con las capturas existentes. Para que no entre una
captura de esa especie durante el cálculo, el registro de la cuota y las capturas de
la especie esperan uno por el otro. Dos capturas no se bloquean entre sí por este
motivo.

### 6. Cuotas que no se modifican

Cambiar el período o el tope obligaría a recalcular el saldo. Una cuota mal
registrada se borra y se registra de nuevo.

### 7. Normalización

Con excepción de `kg_restante`, `cuotas_especies` cumple la Tercera Forma Normal.

---

## Transacciones

### Propiedades ACID en el dominio

| Propiedad | En las cuotas |
|---|---|
| Atomicidad | La captura y el descuento se confirman o se revierten juntos |
| Consistencia | El saldo nunca es negativo ni supera lo autorizado |
| Aislamiento | Dos registros simultáneos no gastan el mismo saldo |
| Durabilidad | Lo confirmado permanece aunque el servidor falle después |

Los procedimientos no confirman la transacción de quien los llama: quien inicia la
transacción decide si confirma o revierte. Un procedimiento que responde "registrada"
describe lo ocurrido dentro de la transacción, que todavía puede revertirse.

### Aislamiento y concurrencia

| Escenario | Qué se observa |
|---|---|
| Lectura sucia | Si se puede ver un cambio sin confirmar |
| Lectura no repetible | El saldo cambia entre dos lecturas de una transacción |
| Lectura fantasma | Aparecen filas nuevas al repetir una consulta |
| Actualización perdida | Dos sesiones calculan con el mismo saldo, con y sin bloqueo |
| Registro simultáneo | La segunda captura espera y se evalúa con el saldo actualizado |
| Deadlock | Dos sesiones bloquean dos cuotas en orden contrario |

No todos los motores permiten los mismos niveles ni muestran los mismos problemas.
Donde uno no se pueda reproducir, se plantea un escenario equivalente y se explica
la diferencia.

La concurrencia se reproduce a mano con dos sesiones abiertas: un solo script
ejecuta sus instrucciones una después de otra.

---

## Pruebas unitarias

Cada prueba prepara sus datos, ejecuta una operación, verifica el resultado y deja
la base de datos como estaba.

| Caso | Resultado esperado |
|---|---|
| Captura dentro de la cuota | Se registra y el saldo disminuye |
| Captura mayor que el saldo | Se rechaza; no hay captura ni cambia el saldo |
| Captura sin cuota | Se registra sin descontar |
| Cuota nacional y de cuenca | Descuenta de las dos; si una no alcanza, ninguna cambia |
| Corrección de peso y de especie | El saldo se ajusta |
| Borrado de una captura | El saldo vuelve |
| Cuota con capturas previas | Saldo inicial descontado, o rechazo con el motivo |
| Cuotas que se cruzan | Se rechaza la segunda |
| Captura en veda | Se rechaza y el saldo no cambia |
| Especie fuera de la cuenca | Se rechaza y el saldo no cambia |
| Cuota de una especie ausente en la cuenca | Se rechaza |
| Cambio de cuenca de una faena | El saldo de la cuenca anterior vuelve y el de la nueva disminuye |
| Reversión de la transacción | No quedan captura ni descuento |

El comportamiento bajo concurrencia se valida con los escenarios de `06_isolation`,
que indican el resultado esperado en cada paso.

---

## Glosario

| Término | Significado en este dominio |
|---|---|
| Cuota | Kg autorizados de una especie en un período, en el país o en una cuenca |
| Saldo | Kg de la cuota que todavía se pueden capturar |
| Cuota que aplica | La que coincide con la especie, la fecha y el alcance de una captura |
