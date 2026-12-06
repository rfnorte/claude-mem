---
paths:
  - "data/**"
  - "scripts/defs/**"
---
# Dados e Resources

- Todo o conteúdo (unidades, edifícios, tecnologias, eras, civilizações, formações, perfis de IA, build orders, mapas, missões) é `Resource` em `data/` (`.tres` em texto).
- Cada def tem `id: StringName` único, estável e com prefixo de tipo: `unit.militia`, `building.house`, `tech.iron_axes`, `civ.byzantine`, `mission.byz_01`. **Nunca renomear um ID publicado** (gravações dependem dele) — usar migração.
- Defs são imutáveis em jogo e não têm lógica (só getters triviais). Valores efetivos = def + `ModifierStack`.
- Bónus de civilização e tecnologias exprimem-se com `ModifierDef`/`EffectDef` do catálogo existente. Um tipo de efeito novo exige revisão técnica e atualização de `docs/systems/COMBAT.md` §8 ou do documento do sistema.
- Textos visíveis são chaves de tradução (`display_name_key = "UNIT_MILITIA_NAME"`), nunca texto literal.
- Alterar valores numéricos → atualizar `docs/GAME_BALANCE.md` na mesma fase (o teste `balance` deteta divergências).
- Nova def → o teste de validação de dados tem de passar (IDs únicos, referências resolvem, intervalos válidos).
- Defs de teste vivem em `tests/fixtures/`, separadas do conteúdo real.
