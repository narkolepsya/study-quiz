# Sistema de diseño

Inspiración: Material Design 3 (roles de color), Matugen (matices derivados), Catppuccin (acentos pastel) y navegación modular de Hyprland/Waybar. Iconos Lucide 0.468.0 locales bajo ISC, licencia en public/licenses/lucide.txt. No se copia un tema completo ni se agrega un paquete de ejecución.

- design-system.css contiene los 36 esquemas (6 paletas × 2 modos × 3 intensidades), roles semánticos, espaciado, radios y navegación.
- components.css contiene los componentes compartidos de cuestionario; ui-refinement.css ajustes específicos; style.css conserva reglas históricas aún usadas. No declarar la limpieza completa.
- Los valores de docs/design-contrast.json corresponden exclusivamente a pares sólidos de colores calculados con luminancia relativa WCAG. No certifican toda la aplicación ni los degradados, transparencias o contenido importado.
- La barra lateral distingue puntero, foco de teclado y fijación. Al seleccionar destino o pulsar Escape se cierra la expansión temporal. El modo fijado permanece. Pruebas puras: node --test tests/rail.test.cjs.

Referencias: https://m3.material.io/styles/color/overview ; https://github.com/InioX/matugen ; https://catppuccin.com/palette/ ; https://lucide.dev/license/ .

Pendiente: ejecutar pruebas de navegador y revisar estados reales con lector de pantalla, zoom y axe-core.
