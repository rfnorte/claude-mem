---
paths:
  - "docs/**"
---
# Documentação

- Documentação em PT-PT, objetiva, com tabelas para dados e decisões.
- Atualizar **na mesma fase** que a alteração:
  - decisão estrutural → ADR em `TECHNICAL_ARCHITECTURE.md` §14 (nova linha; ADRs substituídos ficam marcados "Substituído por ADR-xxx", nunca apagados);
  - mudança de sistema → `docs/systems/<sistema>.md`;
  - mudança de valores → `GAME_BALANCE.md`;
  - mudança de design → `GDD.md` (e §17 se fechar uma decisão em aberto);
  - fim de fase → entrada em `DEVELOPMENT_LOG.md` (modelo no próprio ficheiro) e estado em `ROADMAP.md`.
- Não reescrever histórico do DEVELOPMENT_LOG; correções são novas entradas.
- `CHANGELOG`/notas de versão só a partir do M3.
