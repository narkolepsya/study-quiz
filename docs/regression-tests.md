# Revisión de regresiones

Ejecutar `node --test tests/*.test.cjs` desde la raíz. No utiliza Supabase, Vercel ni proveedores de IA.

Se comprueba la selección simple/múltiple, evaluación, puntuación ponderada, resultados pendientes, transiciones de sala, paginación y deduplicación de revisiones, sintaxis e identificadores HTML. Las pruebas de estado no sustituyen una prueba de navegador ni una prueba real con varios clientes. Las revisiones de IA se cachean solo en memoria durante la página actual; un error no se cachea. Las salas conservan su política de revelado existente.
