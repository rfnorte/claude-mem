# Estratégia de Testes e QA

Estado: proposta · Framework: GUT (ADR-007) · Pastas: `tests/`

## 1. Princípios
1. **A simulação é testável sem rendering** (ADR-001) → a maioria dos testes corre headless e rápido.
2. **Nenhuma fase é concluída** com testes a falhar, erros ou avisos na consola do Godot.
3. **Testes acompanham o código** na mesma fase (não há "fase de testes" no fim).
4. **Reprodutibilidade:** testes de simulação usam sementes fixas e comandos gravados.
5. **Desempenho é requisito testado**, com orçamentos explícitos (TECHNICAL_ARCHITECTURE §12).

## 2. Pirâmide de testes

| Nível | Pasta | O quê | Quando corre | Duração alvo |
|---|---|---|---|---|
| Estático | `tests/tools/` | `gdlint`/`gdformat` (gdtoolkit), import do projeto sem erros, lint de dependências entre módulos, validação de paleta/assets | Cada commit | < 1 min |
| Dados | `tests/unit/data/` | Todas as defs carregam, IDs únicos, referências resolvem, valores em intervalos válidos, civilizações completas | Cada commit | < 30 s |
| Unitário | `tests/unit/` | Funções puras e componentes: `IsoMath`, `DamageCalculator`, `ModifierStack`, economia, fórmulas | Cada commit | < 1 min |
| Integração | `tests/integration/` | Vários sistemas num `World` headless: recolha completa, construção, produção, combate entre grupos | Cada commit | < 3 min |
| Cenário | `tests/scenario/` | Mapa fixture + comandos gravados → asserções sobre o estado após N ticks (ex.: "aldeão constrói casa e pop sobe para 10") | Cada commit | < 5 min |
| Gravação | `tests/save_compat/` | *Round-trip* + carregar gravações de versões antigas (migrações) | Cada commit | < 1 min |
| Soak IA | `tests/ai_soak/` | N partidas IA vs IA headless (sementes fixas) | Noturno / fim de fase | 10–30 min |
| Desempenho | `tests/performance/` | Benchmarks de tick (headless) com orçamentos; render benchmark manual | Fim de fase | 5 min |
| Visual | manual + capturas | Ordenação iso, resoluções, legibilidade, animações | Fim de fase | Checklist |
| Playtest | manual | Sessões guiadas com guião e questionário | Fim de milestone | — |

## 3. Verificação da consola do Godot (obrigatória)
`tests/tools/check_console.sh`:
1. `godot --headless --path . --import` (importação; falha se houver erros de parse/import).
2. `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit` (suite).
3. Arranque *smoke*: `godot --headless --path . --scene res://scenes/debug/smoke_match.tscn --quit-after <N frames>` — partida IA vs IA curta.
4. Captura `stdout`/`stderr` e **falha se encontrar** `ERROR`, `SCRIPT ERROR`, `WARNING`, `Leaked instance`, `ObjectDB instances leaked`.
Avisos do GDScript relevantes (tipagem não segura, variáveis não usadas, *shadowing*) configurados como **erro** no `project.godot`.

## 4. Convenções
- Um ficheiro de teste por unidade testada: `test_<nome>.gd`; nomes de teste descrevem o comportamento (`test_villager_returns_to_same_tree_after_deposit`).
- *Fixtures* em `tests/fixtures/` (mapas pequenos, defs de teste isoladas do conteúdo real para que o balanceamento não parta testes de lógica).
- Testes de balanceamento (counters, economia de referência) usam **dados reais** e são marcados `balance` — quebram intencionalmente quando o balanceamento muda e obrigam a atualizar GAME_BALANCE.md.
- Sem `await` de tempo real em testes de simulação; avança-se `World.tick()` manualmente.
- Cada bug corrigido ganha um teste de regressão.

## 5. Integração contínua (proposta)
GitHub Actions:
- **Job `test` (Linux):** Godot headless fixado (versão do ADR-010) + export templates em cache → estático, dados, unitário, integração, cenário, gravação, consola.
- **Job `export` (Windows, por tag/milestone):** export Windows + arranque *smoke* no runner Windows.
- **Job noturno:** soak IA + benchmarks; resultados guardados como artefactos CSV (tendência de desempenho ao longo do tempo).

> Restrição atual (T-07): o ambiente cloud desta sessão não tem Godot e bloqueia downloads do GitHub. Antes da Fase 0 é necessário
> permitir o acesso de rede ao host de downloads do Godot **ou** correr os testes apenas em CI.

## 6. Revisão técnica (gate de cada fase)
Checklist obrigatória antes de declarar uma fase concluída (ver `.claude/rules/workflow-phases.md`):
- [ ] Critérios de aceitação da fase verificados um a um (com evidência: output de testes, capturas, métricas)
- [ ] Suite completa verde; consola sem erros/avisos
- [ ] Sem violações do grafo de dependências; sem scripts > 400 linhas sem justificação
- [ ] Contrato de gravação implementado para estado novo (`to_dict/from_dict` + teste)
- [ ] Documentação atualizada (sistemas afetados, ADR se houve decisão, DEVELOPMENT_LOG)
- [ ] Limitações e riscos identificados e registados
- [ ] Próximo passo proposto — **sem avançar sem aprovação**

## 7. QA manual e playtests
- Checklists por milestone em `docs/qa/` (criadas na fase respetiva): seleção, ordens, construção, iso, UI a 4 resoluções, áudio, gravação.
- Playtests de milestone: 3–5 sessões com guião (tarefas + observação + questionário curto). Métricas: tempo para a primeira casa, erros de seleção, perceção de dificuldade (1–5), clareza da UI (1–5).
- Registo de bugs com severidade (Bloqueador / Crítico / Maior / Menor / Cosmético); critério de saída de cada milestone definido no ROADMAP.
