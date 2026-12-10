<div align="center">

<img src="docs/banner.svg" alt="Study Quiz — Estudia para entender" width="100%">

[![Abrir Study Quiz](https://img.shields.io/badge/Abrir_Study_Quiz-775B9B?style=for-the-badge&logo=vercel&logoColor=white)](https://study-quiz-one.vercel.app/)
![JavaScript](https://img.shields.io/badge/JavaScript-282432?style=flat-square&logo=javascript)
![Supabase](https://img.shields.io/badge/Supabase-282432?style=flat-square&logo=supabase)
![KaTeX](https://img.shields.io/badge/KaTeX-282432?style=flat-square)

**Aplicación web para crear cuestionarios, preparar simulacros y estudiar en grupo.**

[Funciones](#funciones) · [Guía de uso](#guía-de-uso) · [Arquitectura](#arquitectura) · [Despliegue](#despliegue) · [Formato JSON](#formato-json)

</div>

## Funciones

| Área | Qué ofrece |
| :--- | :--- |
| **Biblioteca personal** | Crea, importa y organiza tus propios cuestionarios por asignatura. La biblioteca empieza vacía. |
| **Práctica con retroalimentación** | Selección única y múltiple, verdadero/falso, cálculos y desarrollo. Explicaciones por alternativa, fórmulas y fundamentaciones. |
| **Sesiones a medida** | Estudio, simulacro con temporizador, favoritos, pendientes y repaso de errores. Guarda filtros, cantidad y orden por cuestionario sin iniciar una sesión. Consulta historial y progreso local. |
| **Estudiar juntos** | Salas privadas colaborativas y competitivas, acceso por código, gestión de salas, perfiles y cursores opcionales. |
| **Modo colaborativo** | Ingreso tardío, espectadores, pistas, omisión de preguntas, revisión de respuestas entregadas, controles del anfitrión y avance por mayoría. |
| **Modo competitivo** | Preguntas de corrección objetiva, soluciones protegidas hasta revelar la ronda y clasificación por puntos. |
| **Revisión por conceptos** | Comparación local de palabras y frases en desarrollos y fundamentaciones, con compatibilidad para bancos antiguos. No requiere IA ni asigna notas. |
| **Editor de bancos** | Títulos, contextos, preguntas, código, diagramas e imágenes PNG/JPEG/WebP incorporadas. |
| **Asistencia con IA** | Extrae texto de PDF o TXT localmente. Genera bancos y revisa respuestas escritas con los proveedores habilitados. Admite también una clave personal de OpenAI en memoria. |
| **Tu espacio** | Seis paletas, modos claro y oscuro, tipografías, sonidos y animaciones opcionales. |

## Guía de uso

1. Abrir [Study Quiz](https://study-quiz-one.vercel.app/) y crear un perfil local opcional.
2. Seleccionar un banco de la biblioteca o importar un archivo JSON.
3. Personalizar dificultad, cantidad, orden y modo de estudio. Guardar la configuración o iniciar directamente.
4. Confirmar respuestas, revisar explicaciones y consultar el progreso.
5. Para estudiar en grupo, crear una sala y compartir el código privado. Usar **Mis salas** para recuperar, abandonar o eliminar salas propias.

### Salas colaborativas

El anfitrión puede retirar participantes y avanzar o retroceder entre preguntas. Se permite entrar con el código mientras la sala está activa, también como espectador. Los espectadores no responden ni votan. Los participantes pueden omitir preguntas y ver las respuestas entregadas una vez confirmada la propia; los espectadores también pueden verlas. Las pistas se muestran si el banco incluye `hint`.

Cuando todos han respondido u omitido, una mayoría estricta de confirmaciones (más de la mitad de los participantes no espectadores) inicia un plazo de 30 segundos. La unanimidad permite avanzar antes. Se utiliza el reloj de la base de datos y al menos un cliente activo para solicitar el avance al vencimiento. El anfitrión puede avanzar manualmente. Las fotos se comparten por defecto al entrar, con opción de desactivarlo.

### Salas competitivas

El competitivo admite preguntas de corrección objetiva, no desarrollos ni imágenes personalizadas actualmente. Las soluciones permanecen protegidas hasta revelar la ronda. La clasificación utiliza puntos, sin bonificación por velocidad; el creador del banco queda fuera de la clasificación. No se aplican los permisos de navegación libre ni la revelación anticipada del colaborativo.

La IA es opcional: requiere proveedores habilitados y acceso autorizado. Los PDF se procesan localmente para extraer texto; no incluye OCR ni interpretación visual de diagramas.

## Arquitectura

El banco de ejemplo se conserva en [`tests/fixtures/architecture.json`](tests/fixtures/architecture.json) para pruebas e importación voluntaria. No se incluye como banco automático en producción.

```mermaid
flowchart LR
    A[Navegador] --> B[HTML CSS JavaScript]
    B --> C[Biblioteca y progreso local]
    B --> D[Supabase Auth y Realtime]
    D --> E[Salas y respuestas]
    B --> F[Funciones Vercel]
    F --> G[Cuota en Supabase]
    F --> H[Proveedor de IA autorizado]
```

| Componente | Responsabilidad |
| :--- | :--- |
| `public/` | Interfaz, cuestionarios, temas y lógica local |
| `api/` | Configuración pública, IA y métricas privadas |
| `supabase/` | Migraciones, políticas de acceso y mantenimiento |
| `docs/` | Documentación y auditoría de contraste |

## Despliegue

La interfaz no requiere instalación ni compilación local. Vercel sirve el directorio `public`; las funciones de servidor se encuentran en `api`.

- Aplicar las migraciones de [`supabase/migrations/`](supabase/migrations/) en orden cronológico y configurar autenticación anónima y políticas Realtime. Fusionar un PR no ejecuta las migraciones automáticamente. Aplicarlas fuera de partidas activas.
- Configurar las variables de servidor y producción; nunca publicar claves secretas.
- Consultar [configuración de IA](docs/ai-setup.md) y [mantenimiento](docs/maintenance.md).

### Pruebas

Las comprobaciones automatizadas incluyen pruebas unitarias con Node.js, Playwright para navegador y pruebas SQL con PostgreSQL de prueba. Consultar [GitHub Actions](https://github.com/narkolepsya/study-quiz/actions) para ver el resultado de cada versión.

```bash
node --test tests/*.test.cjs
npm install --prefix tests/browser
cd tests/browser
npx playwright install chromium
npx playwright test
```

## Formato JSON

```json
{
  "name": "Introducción a Arquitectura",
  "description": "Ejemplo de banco",
  "questions": [
    {
      "id": "arquitectura-ejemplo-01",
      "subject": "Arquitectura",
      "unit": "Rendimiento",
      "difficulty": "básica",
      "type": "single",
      "prompt": "¿Qué significa CPI?",
      "options": ["Ciclos por instrucción", "Instrucciones por ciclo"],
      "correct": 0,
      "explanations": [
        "Mide los ciclos promedio por instrucción.",
        "Corresponde al concepto inverso, IPC."
      ]
    }
  ]
}
```

Tipos admitidos: `single`, `multiple`, `tf`, `tf-reason`, `numeric` y `development`. Los índices comienzan en cero. El tipo numérico utiliza `correct`, `tolerance` y `feedback`; el desarrollo utiliza `model` y `criteria`.

Para solicitar una fundamentación adicional, se puede incluir `justification` con `required`, `prompt`, `model` y `criteria`. Las expresiones LaTeX deben utilizar delimitadores y escapar las barras invertidas en JSON. Los identificadores deben ser únicos y estables. La plantilla completa está disponible en la aplicación.

Campos opcionales: `title`, `context` y `question` separan el título, contexto y apartado; `prompt` conserva el enunciado completo. `code` muestra instrucciones en un bloque independiente; `hint` proporciona una pista. `promptImage` acepta `src` con una imagen PNG/JPEG/WebP en base64 (hasta 180000 caracteres) y `alt` con descripción alternativa. Los bancos compartidos tienen un máximo de 1 MB y 200 preguntas.

### Revisión por conceptos

```json
{
  "keywordCriteria": [
    {
      "label": "Conservación del estado",
      "groups": [["memoria", "almacenamiento"], ["estado anterior", "estado previo"]]
    }
  ]
}
```

Cada grupo admite alternativas y todos los grupos deben coincidir. Se ignoran mayúsculas, tildes y puntuación. El editor admite estos criterios sin editar el JSON. Si faltan, la aplicación calcula una coincidencia textual aproximada con `criteria` o `justification.criteria`, sin modificar el banco. Esta alternativa no reconoce sinónimos automáticamente y es menos precisa. Ninguna modalidad verifica por sí sola el razonamiento ni cambia la calificación. Los bancos antiguos no requieren reimportación.

## Privacidad y recursos

El progreso individual se guarda localmente; las salas y respuestas compartidas se almacenan en Supabase. La IA solo recibe contenido cuando se solicita explícitamente. Las cuotas internas se aplican al acceso compartido; las claves personales de OpenAI permanecen en memoria y se usan bajo los límites del proveedor. Las funciones opcionales dependen de sus proveedores.

## Estado del proyecto

El proyecto está en desarrollo. Las modalidades individual, colaborativa y competitiva están implementadas, junto con la revisión orientativa local y opcional con IA. La disponibilidad en producción depende del despliegue, las migraciones aplicadas y la configuración de proveedores. Se mantienen pruebas automatizadas; el funcionamiento con varios participantes y dispositivos reales requiere verificación adicional.

---

<div align="center">

**✳ Study Quiz** · Aprender un concepto a la vez.

</div>
