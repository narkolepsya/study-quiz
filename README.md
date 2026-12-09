# Study Quiz

Aplicación estática de práctica universitaria. Se despliega en Vercel con preset Other, directorio public, sin instalación ni compilación. Ofrece seis paletas, modo claro/oscuro, estudio, simulacros temporizados, evaluaciones adaptadas, favoritos, pendientes, errores, historial, progreso y bancos JSON. Los PDF no se sirven. KaTeX se carga desde CDN; si falla se muestra la fórmula como texto.

## Esquema de bancos
Un arreglo JSON con id único, subject, unit, difficulty, prompt y type (single por defecto, multiple, tf, tf-reason, numeric o development). Las opciones usan índices desde cero: options, explanations y correct (índice o arreglo de índices). Numeric usa correct numérico, tolerance y feedback. Development usa model y criteria; la corrección es manual. Campos opcionales: points, formula, latex, source, evaluation, classification, hint, code, steps, errors, observation y diagram (pipeline, stall, raw, bits, memory). La plantilla se descarga desde la aplicación. Los identificadores deben conservarse para preservar el progreso.

Banco inicial: 25 ejercicios; no constituye cobertura íntegra de los siete PDF. Pruebas de navegador y ampliación académica pendientes de verificación. No requiere npm en el computador.

## Biblioteca de bancos
El preset Arquitectura se incluye en public/presets/architecture.json. Los bancos importados se guardan independientemente y pueden seleccionarse, renombrarse, exportarse o retirarse. El formato recomendado es un objeto con name, description y questions (arreglo); también se admiten los arreglos antiguos. Los datos se guardan en este navegador, no en GitHub ni en un servidor. La interfaz permite copiar instrucciones para generar bancos compatibles en ChatGPT. Los IDs deben ser únicos entre todos los bancos.

## Fórmulas en contenido
Se admiten delimitadores LaTeX en enunciados, opciones y explicaciones; las barras invertidas deben escaparse en JSON. El campo latex sigue siendo una fórmula independiente sin delimitadores.

## Fundamentaciones por pregunta

Fundamentación escrita por pregunta: añade "justification": {"required": true, "prompt": "Explica tu razonamiento", "model": "Fundamentación esperada", "criteria": ["Concepto que debe incluir", "Segundo criterio"]}. Puede combinarse con single, multiple, tf, tf-reason o numeric. Omite el campo si no requiere respuesta escrita. El tipo se declara con type; si falta, se infiere de la estructura de options, correct y model, no del significado del enunciado. El tipo tf-reason antiguo conserva alternativas con fundamentación; usa justification para solicitar texto libre. No incluyas claves API.
La revisión local muestra modelo y criterios y permite autoevaluarse. La corrección automática por IA aún no está conectada. El historial registra el texto confirmado y su autoevaluación por separado del puntaje de selección.
