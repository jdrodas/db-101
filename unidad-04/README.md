# db-101: Fundamentos de Bases de Datos Relacionales
## Unidad 4: Lógica almacenada

### Descripción

En esta unidad das un paso hacia la programabilidad de las bases de datos: aprendes
a encapsular reglas de negocio en el motor mediante funciones, triggers y
procedimientos almacenados. La lógica almacenada deja de ser un complemento y pasa a
garantizar la calidad de los datos. Aquí se evidencia que entiendes el negocio: para
impedir un dato inválido primero hay que saber por qué es inválido.


### Competencia

Implementa lógica almacenada en bases de datos relacionales para hacer cumplir
reglas de negocio, orquestar procesos y garantizar la integridad de los datos.


### Propósitos de aprendizaje

- P4.1. Diseñar un modelo relacional que incorpore entidades y relaciones que
  soporten reglas y procesos implementables con lógica almacenada.
- P4.2. Aplicar con plena autonomía los criterios de nomenclatura, normalización y
  restricciones aprendidos a lo largo del curso.
- P4.3. Implementar funciones y procedimientos almacenados que reutilicen la lógica
  del dominio y manejen los errores de forma controlada.
- P4.4. Crear triggers que hagan cumplir las reglas de negocio y auditen los cambios,
  sin depender del camino por el que llegue la operación.


### Criterios de evaluación

| Componente | Criterio |
|---|---|
| Diagrama relacional | Refleja un diseño maduro y autónomo, coherente con el dominio del problema. Las entidades y relaciones justifican la implementación de funciones, triggers y procedimientos. Las decisiones de diseño están sustentadas. |
| Script SQL | Incluye al menos un procedimiento almacenado con parámetros de entrada y salida y manejo de errores. Implementa al menos una función definida por el usuario (escalar o de tabla). Crea triggers para al menos dos tipos de eventos (`INSERT`, `UPDATE` o `DELETE`). La lógica responde a reglas reales del dominio trabajado. |


### Contenidos de la unidad

1. Funciones definidas por el usuario: funciones escalares y de tabla, reutilización
   de reglas y consideraciones de rendimiento.
2. Triggers y manejo de eventos: triggers `AFTER` para `INSERT`, `UPDATE` y
   `DELETE`; cumplimiento de reglas, auditoría y consideraciones de rendimiento.
3. Procedimientos almacenados: creación y ejecución, parámetros, control de flujo,
   orquestación y manejo de excepciones.


### Alcance de los triggers

Los triggers de esta unidad protegen los datos frente a las operaciones de quien usa
la base de datos, sea desde una aplicación o con sentencias directas. **No protegen
frente a quien la administra:** el dueño de las tablas (en este curso, `pesca_usr`)
y los administradores pueden desactivarlos o eliminarlos. En un sistema real, la
aplicación se conecta con un usuario distinto del dueño, sin permiso para modificar
la estructura, y las acciones de administración se auditan por separado.

Tampoco vigilan los cambios en los catálogos. Por ejemplo, reducir la capacidad de un
tipo de embarcación o registrar una veda no revisa los datos ya guardados.


### Cómo organizar los triggers: cohesión frente a reutilización

Los scripts de esta unidad agrupan las validaciones **por tabla**: una función
revisa todo lo relacionado con las capturas, otra con las faenas y otra con la
tripulación, y usan `TG_OP` (o su equivalente en cada motor) para distinguir la
operación. La alternativa es un trigger pequeño **por cada validación**, con alta
cohesión. Ninguna es mejor en todos los casos.

| Aspecto | Agrupados por tabla | Uno por validación (alta cohesión) |
|---|---|---|
| Responsabilidad | Cada función tiene varias | Cada función tiene una |
| Dónde se consulta | Todo lo de una tabla está junto | Hay que recorrer varios objetos |
| Pasos comunes (leer y bloquear la faena) | Se escriben una vez | Se repiten y es fácil olvidar uno |
| Cambiar una validación | Se edita una función grande, con riesgo de afectar otras | Se edita o desactiva solo la suya |
| Pruebas | Hay que preparar casos para todas las ramas | Cada validación se prueba aislada |
| Cantidad de objetos | Pocos | Muchos |

**Agrupar por tabla conviene** cuando las validaciones son pocas, comparten datos
y pasos, cambian juntas y las mantiene un equipo pequeño.

**Un trigger por validación conviene** cuando las reglas cambian con frecuencia y
de forma independiente, las mantienen distintas personas, se necesita activarlas
o desactivarlas por separado o una función ya es difícil de leer.

La repetición en el segundo enfoque se reduce llevando las condiciones a
funciones, como `f_esta_en_veda`. Lo que sigue repitiéndose es el trigger, la
lectura de los datos y el mensaje.


### Recursos de esta carpeta - unidad 4

| Recurso | Descripción |
|---------|-------------|
| [README.md](README.md) | Este archivo |
| [DESCRIPCION_MODELO.md](DESCRIPCION_MODELO.md) | Descripción del dominio, reglas y lógica almacenada |
| [DIFERENCIAS_MOTORES.md](DIFERENCIAS_MOTORES.md) | Diferencias entre los motores en esta unidad |

Antes de comenzar se deben ejecutar los scripts `00_schema.sql` y `01_seed.sql` de
las unidades 1, 2 y 3. Cada motor tiene su carpeta con los scripts, que se ejecutan
en este orden:

| Script | Propósito |
|---|---|
| `00_schema.sql` | Tablas `vedas` y `auditoria_capturas` |
| `01_seed.sql` | Vedas y faenas de prueba |
| `02_functions.sql` | Reglas reutilizables y funciones de tabla |
| `03_triggers.sql` | Cumplimiento de reglas y auditoría |
| `04_stored_procedures.sql` | Orquestación y manejo de excepciones |
| `05_validaciones.sql` | Escenarios que deben pasar y fallar |
| `06_texto_y_fechas.sql` | Consultas de texto y fechas, de dificultad progresiva |
| `99_drop.sql` | Retorno al estado de la unidad 3 |

| Motor | Scripts | Diagramas |
|---|---|---|
| PostgreSQL | [postgresql/scripts/](postgresql/scripts/) | [postgresql/diagramas/](postgresql/diagramas/) |
| SQL Server | [sqlserver/scripts/](sqlserver/scripts/) | [sqlserver/diagramas/](sqlserver/diagramas/) |
| Oracle | [oracle/scripts/](oracle/scripts/) | [oracle/diagramas/](oracle/diagramas/) |
| MariaDB | [mariadb/scripts/](mariadb/scripts/) | [mariadb/diagramas/](mariadb/diagramas/) |


### Glosario rápido

| Término | Significado |
|---|---|
| Función definida por el usuario | Objeto que encapsula lógica reutilizable y retorna un valor o un conjunto de filas. |
| Trigger | Objeto que se ejecuta automáticamente ante una inserción, actualización o eliminación. |
| Procedimiento almacenado | Secuencia de instrucciones y lógica de control guardada con un nombre, con parámetros de entrada y salida. |
| Excepción | Error que interrumpe la ejecución y puede capturarse para responder de forma controlada. |
| Auditoría | Registro automático de los cambios realizados sobre los datos. |
| Orquestar | Coordinar en orden las validaciones y operaciones que componen un proceso de negocio. |
