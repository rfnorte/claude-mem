---
paths:
  - "scripts/persistence/**"
  - "scripts/world/**"
  - "scripts/units/**"
  - "tests/save_compat/**"
---
# Sistema de gravação

Referência: `docs/TECHNICAL_ARCHITECTURE.md` §11.

- Todo o estado de simulação novo (componente, sistema, fila, grupo, IA, campanha) implementa `to_dict() -> Dictionary` e `static from_dict(d: Dictionary)`, **na mesma fase** em que é criado, com teste de round-trip.
- Só tipos JSON-compatíveis no dicionário (int, float, String, bool, Array, Dictionary). `Vector2/Vector2i` como arrays `[x, y]`. IDs de defs como String; entidades por ID int.
- Gravação só entre ticks. Escrita atómica (temporário + renomear).
- Qualquer alteração ao formato incrementa `SAVE_SCHEMA_VERSION` e adiciona um migrador `vN → vN+1` + uma gravação de exemplo da versão anterior em `tests/fixtures/saves/`.
- Nunca guardar caminhos de ficheiro, referências a nós ou objetos Godot.
- Perfis (`user://profiles/`) e gravações de partida são formatos separados, ambos versionados.
