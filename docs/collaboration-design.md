# Salas colaborativas — diseño pendiente de conexión

La vista previa del frontend es ilustrativa, no una sala activa. El siguiente paso requiere un proyecto Supabase y configuración de autenticación y políticas de acceso.

- Salas privadas con identificador aleatorio y membresía autorizada.
- Host controla el avance y el modo de estudio.
- Presence: lista de miembros conectados, alias y color, sin correo ni foto por defecto.
- Broadcast: cursores relativos al área compartida de la pregunta (coordenadas normalizadas), limitados a 10 actualizaciones/s por participante como máximo, con eliminación al salir y opción de ocultarlos.
- Sincronizar identificador de pregunta y selección, no posiciones absolutas de pantalla.
- Estudio colaborativo: mostrar elecciones si todos aceptan el modo visible; simulacro: mantener elecciones privadas hasta finalizar.
- Guardar respuestas con autorización por miembro y pregunta. Validar cambios del host en servidor.
- No enviar pulsaciones de teclado, movimientos fuera del cuestionario, ni información del perfil local sin consentimiento.
- Las claves secretas de IA deben permanecer del lado servidor, en variables de entorno de Vercel. Repositorio privado no protege los recursos enviados al navegador. Usar autenticación, límites por usuario y presupuesto; nunca incluir una clave secreta en public/ ni en localStorage.
