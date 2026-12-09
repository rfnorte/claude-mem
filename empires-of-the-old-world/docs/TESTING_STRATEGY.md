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
| Dados | `tests/unit/data/` | Todas as defs carregam, IDs únicos, referências resolvem, valores em intervalos válidos, civilizações completas F1★h: `test_campaign_content.gd` — as 4 campanhas passam o `MissionValidator` sem problemas e com o texto verificado nos dois idiomas; cada missão tem notas FACT, LEGEND e CREATIVE com fontes; Códex completo; cobertura de glifos da fonte pixel em `campaign.csv`; o gerador (`tools/campaigns`) reproduz `data/` byte a byte, a menos dos caminhos e ids. | Cada commit | < 30 s |
| Unitário | `tests/unit/` | Funções puras e componentes: `IsoMath`, `DamageCalculator`, `ModifierStack`, economia, fórmulas. F1★e: `tests/unit/technology/` (`ModifierMath` — combinação independente da ordem; dados de eras/tecnologias/civilizações — referências, stats, assimetria, traduções) e `test_world_v4.gd`. F1★f: `tests/unit/ai/` (perfis e aberturas — validade, conteúdo existente, ordem das dificuldades; transições e histerese da estratégia com situações sintéticas; orçamento de ações; perceção com nevoeiro e memória; planeador de base) e `tests/unit/victory/`. F1★g: `tests/unit/ui/` (`test_front_end` — configuração de batalha, cartões, ficha da civilização, ecrã final; `test_hud` — slots e atalhos, página de construção, fila e progresso, tooltips, minimapa (projeção, salto, pings, repintura por objeto), notificações, grupos, alertas, ícones de dados no atlas; `test_feedback` — `UIAnim`, textos flutuantes, clarões, recusas explicadas, faixa de era; `test_hud_layout` — HUD e árvore tecnológica dentro do ecrã e sem sobreposições nas 4 resoluções), `tests/unit/tools/test_ui_art.gd` (arte de UI determinística, fonte cobre todas as traduções, atlas) e `tests/unit/world/test_match_stats.gd` (contagens, linha temporal, round-trip, migração v4) F1★h: `tests/unit/campaign/` (condições, runner, validador, progresso), `test_scenario_commands`, `test_entity_tags`, `test_mission_start` (inclui a regressão da fuga runner↔mundo), `test_profile_store` (perfil corrompido), `tests/unit/ui/test_campaign_ui.gd` (ecrã de campanhas, Códex, diálogo, objetivos, cartão histórico, resultado, arte determinística). | Cada commit | < 1 min |
| Integração | `tests/integration/` | Vários sistemas num `World` headless: recolha completa, construção, produção, combate entre grupos. F1★d: `test_combat_session.gd` na cena real (atacar, treinar/cancelar, reunião, recuar, barras, corpos, impactos, cor de equipa) F1★h: `test_campaign_flow.gd` na cena real com perfil temporário: menu → campanhas → mapa → briefing → missão (intro pausa, objetivos, temporizador) → vitória (resultado, perfil gravado, Códex) e tentar de novo após derrota. | Cada commit | < 3 min |
| Cenário | `tests/scenario/` | Mapa fixture + comandos gravados → asserções sobre o estado após N ticks (ex.: "aldeão constrói casa e pop sobe para 10"). F1★b: 15 cenários de navegação com `NavFixture` (mapas por linhas de texto, `MatchSimulation` headless, invariantes de ocupação a cada tick, métricas impressas). F1★c: `EconomyFixture` + cenários de economia e construção (ciclo vs. fórmula ±2%, conservação de recursos e ausência de negativos em 3000 ticks, reembolso sem duplicação, gravar/carregar a meio). F1★d: `CombatFixture` (exércitos por orçamento, espelhados) + cenários de combate (duelos, 9 counters ✔✔ dos dois lados, espelhos sem lado decisivo, aquisição/histerese/trela/recuo, projéteis e área, batalhas em grupo sem sobreposição, destruição, determinismo com gravar/carregar) e de produção. F1★e: `tests/scenario/technology/` (requisitos de era, pré-requisitos, fila partilhada, melhorias com feridas, lacunas, gravar a meio; cada bónus das 4 civilizações com valores exatos e só para o dono) e `tests/scenario/balance/test_balance_regression.gd` (fotografia dourada, abaixo). F1★f: `tests/scenario/ai/test_ai_matches.gd` (economia Normal aos 15 min, incursão → Defesa → retoma, Difícil destrói edifícios e vence o Fácil numa partida completa, determinismo e gravar/carregar com IA, dados sem `ai`; ≈ 60 s) F1★h: `tests/scenario/campaign/test_mission_<civ>.gd` — *happy path* de cada missão com `MissionPlaythrough` (comandos de jogador gravados até à vitória; Niceia 388 s, Stiklestad 55 s, Merkits 279 s, Kaifeng 207 s de jogo). F1★i: `tests/scenario/app/test_map_fairness.gd` — nos 5 tipos de mapa × 3 tamanhos × 2 sementes, Paços da Vila em espelho, ligados por terra, com a mesma distância a ouro, pedra, madeira e caça e o mesmo número de minas/árvores à volta; uma partida IA vs IA por tipo constrói economia; as 4 missões do capítulo II (`tests/scenario/campaign/test_mission_<civ>_2.gd`, caminho feliz com o herói poupado e, nos Chineses, emboscada à coluna). | Cada commit | < 5 min |
| Gravação | `tests/save_compat/` | *Round-trip* + carregar gravações de versões antigas (migrações). F1★c: enquanto não há ficheiro de partida, o round-trip v2 e o carregamento de `tests/fixtures/saves/world_v1.json` (gravação real da F1★b) vivem em `tests/unit/world/test_economy_state.gd`. F1★d: v3 e `tests/fixtures/saves/world_v2.json` (gravação real da F1★c) em `test_combat_state.gd`. F1★e: v4 e `tests/fixtures/saves/world_v3.json` (gravação real da F1★d) em `test_world_v4.gd`. F1★g: v5 e `tests/fixtures/saves/world_v4.json` (gravação real da F1★f) em `test_match_stats.gd` F1★h: v6 (`EntityTags`) com carregamento de `world_v5.json`; *round-trip* do runner com triggers pendentes e recusa de save de outra missão. F1★i: ficheiro de partida `.eows` (ADR-066/067) — `tests/unit/persistence/test_save_file.gd` (cabeçalho, todos os tipos de dano detetados pelo digest SHA-256, `.bak` ao sobrescrever e recuperação, slot danificado posto de parte como `.bad`, gravações mais recentes listadas mas intocadas, rotação de autosaves, migrador recusa esquemas desconhecidos); `test_save_fixture.gd` carrega cada `tests/fixtures/saves/match_*.eows` (gerado por `tests/tools/make_save_fixture.gd`) e a partida continua; `tests/scenario/persistence/test_save_continuation.gd` grava e retoma a meio de um combate, de um combate com auras, de pesquisa + treino + fundação em curso, de uma partida IA vs IA com construções e unidades em marcha e de uma missão de campanha — o hash e a evolução são idênticos aos da partida original; mundo v7 (impulsos de aura) com carregamento de `world_v6.json`; `tests/integration/app/test_save_flow.gd` cobre gravação/carregamento rápidos, pausa, menu principal, confirmações, slot danificado, recusa durante diálogos e autosave no relógio do jogo. | Cada commit | < 1 min |
| Soak IA | `tests/ai_soak/` | N partidas IA vs IA headless (sementes fixas). F1★f: `run_ai_matches.gd -- --matches=20 --minutes=25 [--levels=hard,easy] [--seed=S] [--log]` — por IA: eras, aldeões aos 12 min, 1.º ataque, ataques, comandos recusados, ociosos, ms/tick, p99, máx.; falha com IA parada (> 60 s sem progresso nem comandos podendo pagar um aldeão/unidade), recusas ≥ 2% ou arranque impossível | Noturno / fim de fase | 10–30 min |
| Desempenho | `tests/performance/` | Benchmarks de tick (headless) com orçamentos; render benchmark manual. F1: `bench_world.gd` (geração, vista, nós, frame time). F1★b: `bench_units.gd` (tick com 100/250/500 unidades, `--budget`), `bench_unit_view.gd` (custo das vistas). F1★c: `bench_economy.gd` (recolha/construção com 100/250/500 aldeões, custo por sistema, conservação no fim). F1★d: `bench_combat.gd` (batalhas de 100/200/250/500, p95, pico, projéteis, custo por sistema, sobreposições), `bench_unit_view.gd -- --battle` (vistas em combate). F1★e: `bench_research.gd` (`set_civilization`/`refresh_player` com 0–500 unidades, tempo da fotografia de balanceamento). F1★f: `bench_ai.gd` (cada nível contra si próprio: ms/tick, ms e p99 por atualização, peso no tick, fases mais caras). F1★g: `bench_hud.gd` (custo de um refresh do HUD por seleção, reconstrução e repintura do minimapa, frame com o HUD; usa só membros que o HUD provisório também tinha, para medir antes/depois num *checkout* antigo) F1★h: `bench_campaign.gd -- [--seconds=300 --repeats=3]` — custo do `MissionRunner` por missão (média, p99, máximo, peso no tick). F1★i: `bench_save.gd -- [--minutes=0,10,20 --size=160 --repeats=3]` — partida IA vs IA, gravar/carregar aos minutos 0/10/20 (fotografia, codificação, descodificação, restauro, tamanho do ficheiro e em bruto, hash); `bench_world.gd` mede também a geração por tipo de mapa a 128/160/256. | Fim de fase | 5 min |
| Visual | manual + capturas | Ordenação iso, resoluções, legibilidade, animações. F1: `tools/capture_world.sh` → `WorldCapture` no jogo real (zoom 1–4, pontas do mapa, overlays) nas 4 resoluções; F1★c acrescenta edifícios por etapa com aldeões à frente/atrás, fantasma válido/inválido e HUD em recolha; F1★d uma batalha (choque e batalha alargada com barras, alvos, projéteis, corpos) e um Quartel com fila e ponto de reunião; F1★e as quatro arquiteturas lado a lado (z1/z2, com unidades exclusivas), o painel da árvore tecnológica e o Paço da Vila a investigar a era (mapa de teste 80²); F1★g `--capture-ui` (`UICapture`): menu, configuração de batalha, HUD (aldeões, página de construção, Paço a treinar, uma unidade, feedback a meio da animação, árvore tecnológica, ferramentas F10), pausa, opções, partida aos 9 min e ecrã final F1★h: `--capture-campaign` (lista, mapa, briefing, Códex, e por missão diálogo, cartão histórico, missão a decorrer, resultado — 17 ecrãs por resolução). F1★i: ecrã de gravação nas capturas de UI e todas as missões de cada campanha nas capturas de campanha. | Fim de fase | Checklist |
| Playtest | manual | Sessões guiadas com guião e questionário | Fim de milestone | — |

## 3. Verificação da consola do Godot (obrigatória)
`tests/tools/check_console.sh` (implementado na F0.1; `GODOT_BIN` permite outro binário):
1. **import** — `godot --headless --path . --import`.
2. **lint** — `godot --headless --path . -s res://tests/tools/lint_deps.gd` (grafo de dependências, pureza da simulação, ≤ 400 linhas).
3. **tests** — `tests/tools/run_tests.sh` → `godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json`.
   O script falha também se algum ficheiro de teste não carregar (o GUT apenas avisa e ignora esses ficheiros).
4. **smoke** — `godot --headless --path . -- --smoke-test --settings=user://smoke_settings.cfg`: o `SmokeTest` conduz o jogo real
   pelos botões e ações de input (menu → opções → nova partida → pausa → suspender/continuar → vitória → reiniciar → rendição → menu)
   e sai com 0/1 (2 = *timeout*). Desde a F1 verifica também o mundo (terreno construído, câmara, clique numa célula, F1, regenerar);
   desde a F1★b as unidades (vistas, seleção por caixa, ordem por clique direito, chegada ao destino);
   desde a F1★c a economia (colocar uma casa, concluí-la, ordenar recolha e ver o stock subir);
   desde a F1★d o combate (dois exércitos de teste, ataque por clique direito, mortes e corpos);
   desde a F1★e as civilizações (civ e era mostradas, investigar uma tecnologia pelo painel e ver o bónus aplicado).
   desde a F1★h a campanha (iniciar a missão bizantina pelo briefing, objetivos visíveis, intro que pausa, fechar o diálogo, voltar ao menu pela pausa);
   desde a F1★i a gravação (F5 escreve uma gravação rápida válida, F9 retoma essa partida numa sessão nova).
   A partir de F0.3/MVP passa a incluir uma partida IA vs IA curta.
5. Cada passo falha se o código de saída ≠ 0 ou se a saída contiver `ERROR:`/`WARNING:` do motor, `SCRIPT ERROR`, `Parse Error`,
   linhas `[WARN]`/`[ERROR]` do `Log`, `GUT ERROR/WARNING` ou `leaked`.

Builds: `tools/export.sh [windows|linux|all] [--release]` exporta para `builds/` e corre o smoke em cada build
(Windows: PCK embebido via `--main-pack`; o `.exe` em si com `WINE_SMOKE=1` ou no job `windows-smoke` do CI).
Avisos do GDScript relevantes (tipagem não segura, variáveis não usadas, *shadowing*) configurados como **erro** no `project.godot`.

## 4. Convenções
- Um ficheiro de teste por unidade testada: `test_<nome>.gd`; nomes de teste descrevem o comportamento (`test_villager_returns_to_same_tree_after_deposit`).
- *Fixtures* em `tests/fixtures/` (mapas pequenos, defs de teste isoladas do conteúdo real para que o balanceamento não parta testes de lógica).
- Testes de balanceamento (counters, economia de referência) usam **dados reais** e são marcados `balance` — quebram intencionalmente quando o balanceamento muda e obrigam a atualizar GAME_BALANCE.md.
- **Regressão de balanceamento (F1★e, ADR-048):** `BalanceSnapshot` fotografa todos os números das defs efetivas de cada civilização
  (+ sem civ.), em estado base e com tudo investigado, e cenários de referência (economia e batalha); `test_balance_regression.gd` compara
  com `tests/fixtures/balance/balance_snapshot.json` (precisão 1e-4) e lista os caminhos que mudaram. Mudança intencional:
  `godot --headless --path . -s res://tests/tools/update_balance_snapshot.gd`, commit do JSON e tabela antes/depois em GAME_BALANCE §9.
- Sem `await` de tempo real em testes de simulação; avança-se `World.tick()` manualmente.
- Cada bug corrigido ganha um teste de regressão.

## 5. Integração contínua (`.github/workflows/ci.yml`, criado na F0.1)
GitHub Actions:
- **Job `test` (Linux):** Godot headless fixado (versão do ADR-010) + export templates em cache → estático, dados, unitário, integração, cenário, gravação, consola.
- **Job `export` (Windows, por tag/milestone):** export Windows + arranque *smoke* no runner Windows.
- **Job noturno:** soak IA + benchmarks; resultados guardados como artefactos CSV (tendência de desempenho ao longo do tempo).

> Estado F0.1: os jobs `test` (Linux: gate de consola + exports) e `windows-smoke` (runner Windows executa o `.exe`) estão escritos,
> mas o GitHub só lê workflows na raiz do repositório — ficam ativos quando o projeto tiver repositório próprio (R-13).
> T-07 resolvido: o ambiente de desenvolvimento tem Godot 4.7.2 e corre tudo localmente.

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
