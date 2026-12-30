# db-101: Fundamentos de Bases de Datos Relacionales

Repositorio de recursos de apoyo para el curso. Un único dominio de problema, la
**pesca artesanal en Colombia**, implementado en cuatro motores de bases de datos
relacionales para comparar cómo cada uno resuelve los mismos fundamentos.

---

## Motores utilizados
 
Dentro de cada unidad, las implementaciones específicas se encuentran en una carpeta por motor asi:

| Motor | Carpeta de scripts | Imagen de contenedor | Puerto |
|---|---|---|---|
| PostgreSQL 19 | `postgresql/` | `postgres:19` | 5432 |
| Microsoft SQL Server 2025 | `sqlserver/` | `mcr.microsoft.com/mssql/server:2025-latest` | 1433 |
| Oracle AI Database 26ai Free | `oracle/` | `container-registry.oracle.com/database/free:latest` | 1521 |
| MariaDB | `mariadb/` | `mariadb:13.1` | 3306 | 
---

## Estructura del repositorio
 
El modelo crece unidad a unidad. El de la unidad anterior se extiende en la
siguiente, acumulando entidades y complejidad de forma progresiva. La
documentación y el modelo lógico son comunes; los scripts y los diagramas
cambian según el motor.
 
```
db-101/
├── README.md
├── unidad-01/
│   ├── README.md               # competencias y criterios (común)
│   ├── DESCRIPCION_MODELO.md   # modelo lógico (común)
│   └── postgresql/
│   │   ├── diagramas/
│   │   └── scripts/
│   │       ├── 00_schema.sql
│   │       └── 01_seed.sql
│   ├── sqlserver/
│   ├── oracle/
│   └── mariadb/
├── unidad-02/
│   ...
└── unidad-05/
```
---

## Estructura de unidades del curso
 
Cada unidad contiene la descripción de competencias, propósitos de aprendizaje y criterios de evaluación que se esperan lograr con su ejecución. Ubica el respectivo archivo **`README.md`** para más detalles.   
 
 
| Carpeta | Unidad | Contenido |
|---|---|---|
| [`unidad-01`](unidad-01/) | Fundamentos y diseño relacional | Esquema base, datos semilla, diagrama ER inicial |
| [`unidad-02`](unidad-02/) | SQL básico | Extensión del modelo, índices, DML con transacciones, consultas con joins y agrupamiento |
| [`unidad-03`](unidad-03/) | SQL avanzado | JOINs, subconsultas, CTEs, funciones de ventana, vistas |
| [`unidad-04`](unidad-04/) | Lógica almacenada | Procedimientos, funciones, triggers |
| [`unidad-05`](unidad-05/) | Transacciones y pruebas | Scripts ACID, casos de prueba |


---
 
## Nota sobre los datos

Todos los datos de este repositorio (especies, pescadores, embarcaciones, faenas,
capturas y vedas) se generan con propósitos académicos. No representan la realidad
de la pesca artesanal ni de los períodos de veda en Colombia. No deben usarse
como referencia normativa.

---

## Nota sobre el uso de inteligencia artificial
 
En señal de transparencia, se declara que la actualización de este repositorio se
realiza con el apoyo de un asistente de inteligencia artificial: Claude, de Anthropic.
 
**Qué hace el asistente**
 
- Adapta los scripts de cada unidad a los cuatro motores, a partir del diseño del docente.
- Revisa la coherencia de los datos semilla, de las consultas y de los escenarios de transacciones.
- Propone y redacta la documentación de las unidades y la comparación entre motores.
- Ejecuta pruebas preliminares cuando el entorno lo permite. En la unidad 02, PostgreSQL y MariaDB se probaron en versiones anteriores a las del curso; Oracle y SQL Server no pudieron ejecutarse en ese entorno.
 
**Qué hace el docente**
 
- Define el dominio, el modelo, los criterios de evaluación y las decisiones de diseño.
- Revisa y aprueba cada cambio.
- Ejecuta y valida todos los scripts en cada motor, con las versiones indicadas en este documento.
- Genera los diagramas y los archivos DBML a partir del modelo.
 
Los scripts publicados son los que el docente ejecutó y validó. Si encuentras un error o
una inconsistencia, puedes reportarlo abriendo un *issue* en el repositorio.