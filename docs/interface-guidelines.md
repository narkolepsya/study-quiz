# Criterios de interfaz
- Textos funcionales y breves: indicar acciones y condiciones reales, evitar eslóganes repetidos.
- Animaciones finitas de 160–240 ms, principalmente opacidad y transformaciones.
- Web Animations API y CSS sin nueva dependencia ni build. Motion se evaluó como alternativa para secuencias complejas; se prefiere evitar una librería mientras las transiciones nativas sean suficientes.
- No animar nuevamente cada alternativa al seleccionarla; la entrada de pregunta depende de su título/navegación.
- Respetar preferencias de movimiento del sistema y de Study Quiz. Cancelar animaciones al ocultar pestaña.
- Referencias: https://developer.mozilla.org/en-US/docs/Web/API/View_Transition_API ; https://developer.mozilla.org/en-US/docs/CSS/@media/prefers-reduced-motion ; https://motion.dev/docs/animate
- Pendiente: pruebas visuales de contraste y movimiento, teclado, móvil y reproducción Spotify. No constituye certificación WCAG.
