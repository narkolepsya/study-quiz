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
| **Biblioteca personal** | Importa bancos JSON, organiza por asignatura y exporta tus cuestionarios. Incluye un banco inicial de Arquitectura. |
| **Práctica con retroalimentación** | Selección única y múltiple, verdadero/falso, cálculos y desarrollo. Explicaciones por alternativa, fórmulas y fundamentaciones. |
| **Sesiones a medida** | Estudio, simulacro con temporizador, favoritos, pendientes y repaso de errores. Consulta historial y progreso local. |
| **Estudiar juntos** | Crea una sala privada, comparte el código y responde en grupo. El anfitrión controla el avance; los cursores son opcionales. |
| **Asistencia con IA** | Extrae texto de PDF o TXT localmente. Genera bancos y revisa respuestas escritas con un proveedor configurado por el administrador. |
| **Tu espacio** | Seis paletas, modos claro y oscuro, tipografías, sonidos, animaciones opcionales y reproductor de Spotify. |

## Guía de uso

1. Abrir [Study Quiz](https://study-quiz-one.vercel.app/) y crear un perfil local opcional.
2. Seleccionar un banco de la biblioteca o importar un archivo JSON.
3. Elegir dificultad, cantidad de preguntas y modo de estudio.
4. Confirmar respuestas, revisar explicaciones y consultar el progreso.
5. Para estudiar en grupo, crear una sala y compartir el código privado.
6. Para música, activar Spotify en Personalización y guardar un enlace o inserción oficial.

La IA es opcional: requiere proveedores habilitados y acceso autorizado. Los PDF se procesan localmente para extraer texto; no incluye OCR ni interpretación visual de diagramas.

## Arquitectura

```mermaid
flowchart LR
    A[Navegador] --> B[HTML CSS JavaScript]
    B --> C[Biblioteca y progreso local]
    B --> D[Supabase Auth y Realtime]
    D --> E[Salas y respuestas]
    B --> F[Funciones Vercel]
    F --> G[Cuota en Supabase]
    F --> H[Proveedor de IA autorizado]
    B --> I[Spotify Embed opcional]
```

| Componente | Responsabilidad |
| :--- | :--- |
| `public/` | Interfaz, cuestionarios, temas, música y lógica local |
| `api/` | Configuración pública, IA y métricas privadas |
| `supabase/` | Migraciones, políticas de acceso y mantenimiento |
| `docs/` | Documentación y auditoría de contraste |

## Despliegue

La interfaz no requiere instalación ni compilación local. Vercel sirve el directorio `public`; las funciones de servidor se encuentran en `api`.

- Aplicar las migraciones de Supabase en orden y configurar autenticación anónima y políticas Realtime.
- Configurar las variables de servidor y producción; nunca publicar claves secretas.
- Consultar [configuración de IA](docs/ai-setup.md) y [mantenimiento](docs/maintenance.md).
- El reproductor Spotify es opcional y no requiere una clave propia de Spotify.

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

## Privacidad y recursos

El progreso individual se guarda localmente; las salas y respuestas compartidas se almacenan en Supabase. La IA solo recibe contenido cuando se solicita explícitamente y está limitada por cuotas internas. Spotify se carga al abrir el reproductor. Las funciones opcionales dependen de sus proveedores.

## Estado del proyecto

El proyecto está en desarrollo. Las funciones colaborativas, proveedores de IA, extracción PDF, accesibilidad integral y reproducción musical requieren pruebas completas en navegador y dispositivos reales. El modo competitivo y la corrección grupal por IA siguen pendientes.

---

<div align="center">

**✳ Study Quiz** · Aprender un concepto a la vez.

</div>
