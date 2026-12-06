---
paths:
  - "**/*.gd"
---
# GDScript

- **Tipagem estática obrigatória:** variáveis, parâmetros, retornos (`-> void`), arrays e dicionários tipados (`Array[UnitDef]`, `Dictionary[StringName, int]`). Usar `:=` só quando o tipo é óbvio.
- Avisos do GDScript tratados como erros (configurado no `project.godot`) — não os silenciar com `@warning_ignore` sem comentário a justificar.
- Ordem no ficheiro: `class_name`, `extends`, doc comment `##`, sinais, enums, constantes, `@export`, variáveis públicas, privadas (`_prefixo`), `_init/_ready`, métodos públicos, privados.
- Nomes: `snake_case` para ficheiros/funções/variáveis, `PascalCase` para classes/nós, `UPPER_SNAKE_CASE` para constantes, sinais no passado (`entity_died`).
- Um ficheiro = uma responsabilidade. Alvo ≤ 300 linhas; > 400 exige justificação na revisão. Funções ≤ 40 linhas.
- Sem números mágicos de jogo: valores vêm de defs ou `GameRules`.
- `assert()` para invariantes internas; erros recuperáveis devolvem resultados explícitos (ex.: `CommandResult`) — nunca falhar em silêncio.
- Sem `get_node()` com caminhos longos; usar `@onready var x: T = %Nome` (unique names) em cenas.
- Sem `await` na simulação. Sem `randf()`/`randi()` globais na simulação — usar o `Rng` da partida.
- Formatação com `gdformat`; `gdlint` sem erros. Comentários explicam o porquê, não o quê.
