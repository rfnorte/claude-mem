---
paths:
  - "scripts/ai/**"
  - "data/ai_profiles/**"
  - "data/build_orders/**"
---
# Inteligência artificial

Referência: `docs/systems/AI.md`.

- A IA atua **só** através de `Command`s; nunca altera o `World` diretamente.
- Perceção via `AIKnowledge` filtrado pela visão do jogador IA. Batota só se explícita no `AIProfileDef` e declarada ao jogador.
- Dificuldade e estilo em dados (`AIProfileDef`, `BuildOrderDef`); sem `if difficulty == ...` espalhados pelo código.
- Decisões estratégicas ≤ 2 Hz; orçamento ≤ 1 ms/tick por IA (média).
- Cada decisão relevante regista o motivo no log de debug da IA.
- IA de campanha = mesma IA + diretivas; não criar uma segunda IA.
- Mudanças na IA correm o soak test (`tests/ai_soak/`) e reportam as métricas.
