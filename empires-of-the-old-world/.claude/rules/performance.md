# Desempenho

Orçamentos em `docs/TECHNICAL_ARCHITECTURE.md` §12. **Não assumir escala — medir.**

- Nenhum `_process` por entidade; sistemas centralizados iteram arrays.
- Consultas espaciais só via `SpatialGrid`; nunca iterar todas as entidades para encontrar vizinhos. Sem `Area2D`/física para unidades.
- Sistemas caros escalonados (buckets por ID): alvos 5 Hz, IA 1–2 Hz, visão 5 Hz.
- Sem alocações por tick em hot paths: reutilizar arrays, `PackedInt32Array`/`PackedVector2Array`, pools para projéteis/efeitos.
- Stats efetivos cacheados por (jogador, def) e invalidados por evento.
- Pathfinding só através da `PathRequestQueue` (com orçamento); nunca chamar A* diretamente fora do módulo Navigation.
- Vistas: atualizar só as visíveis no ecrã; atlas partilhados para batching; cor de equipa por shader de paleta.
- Otimizações exigem **antes/depois** medido (benchmark em `tests/performance/`) e registo no DEVELOPMENT_LOG.
- GDExtension/C++ só com ADR e evidência de hot path medido.
