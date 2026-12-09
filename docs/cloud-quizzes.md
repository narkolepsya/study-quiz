# Guardado de cuestionarios grupales

La migración crea un almacén separado de las salas. Cada miembro puede guardar explícitamente una copia de preguntas y soluciones. No se guardan alias, fotos ni respuestas individuales. Acceso limitado al propietario mediante RLS; 20 bancos de hasta 1 MiB y 200 preguntas cada uno; copias idénticas se reutilizan. El listado solicita solo metadatos y descarga el contenido al usar/exportar. No hay suscripción Realtime adicional.

La sesión anónima de Supabase se conserva en el navegador. Si se borra el almacenamiento local o el usuario anónimo, no se podrá recuperar el acceso; exportar JSON antes de limpiar. El borrado de salas no afecta a los bancos. No ejecutar una limpieza global de usuarios mientras existan bancos que se quieran conservar.

## Limpieza de lanzamiento (pendiente)
Antes de borrar nada, revisar los recuentos en SQL Editor:
```sql
select status,count(*) from public.rooms group by status;
select count(*) from public.room_members;
select count(*) from public.room_answers;
select count(*) from auth.users where is_anonymous;
select count(*) from public.saved_room_quizzes;
```
Exportar bancos útiles y revisar propietarios. Eliminar solamente salas y usuarios de prueba identificados, no usuarios reales ni propietarios con bancos guardados. No reiniciar las cuotas de IA. Retirar el preset de Arquitectura del catálogo al final y preservar una copia de desarrollo. El progreso y perfil local se gestionan por navegador, no mediante SQL. No se ha ejecutado ninguna eliminación.

## Pruebas
GitHub Actions ejecuta Node y Chromium con Playwright y axe-core. Los paquetes se instalan solo en tests/browser y no en public. El servidor local no conecta a Supabase ni IA; se bloquean recursos externos en las pruebas, por lo que no comprueba KaTeX real, fuentes externas ni la conexión multijugador. Los resultados se consultan en Actions. No equivale a una certificación AAA.
