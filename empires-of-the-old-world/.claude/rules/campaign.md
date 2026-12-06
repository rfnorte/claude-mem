---
paths:
  - "scripts/campaign/**"
  - "data/campaigns/**"
  - "data/codex/**"
---
# Campanha

Referência: `docs/systems/CAMPAIGN.md`, `docs/HISTORICAL_REFERENCE.md`.

- Missões são dados (`MissionDef`, `ObjectiveDef`, `TriggerDef`, `DialogueDef`, `CharacterDef`). Usar o catálogo de condições/ações.
- `MissionScript` só para casos excecionais; lógica repetida em ≥ 2 missões passa a condição/ação do catálogo.
- Todo o texto via chaves de tradução; diálogos com personagem, retrato e indicação de pausa.
- Estado da missão (triggers, timers, variáveis, objetivos) é gravável.
- Cada missão tem validação de dados e um teste "happy path" automatizado.
- Conteúdo histórico distingue facto, lenda e liberdade criativa, com fonte em `HISTORICAL_REFERENCE.md`.
