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
| [`unidad-02`](unidad-02/) | SQL básico | Scripts DML, consultas de referencia |
| `unidad-03` | SQL avanzado | JOINs, CTEs, funciones de ventana, vistas |
| `unidad-04` | Lógica almacenada | Procedimientos, funciones, triggers |
| `unidad-05` | Transacciones y pruebas | Scripts ACID, casos de prueba |