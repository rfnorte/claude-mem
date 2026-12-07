# Development Log — Empires of the Old World

Registo cronológico de fases, decisões, resultados e problemas. Entradas mais recentes no topo.
Cada fase concluída **tem** de ter uma entrada (ver `.claude/rules/documentation.md`).

## Modelo de entrada
```
## AAAA-MM-DD — <Fase/ID> <título>
**Estado:** Proposta | Em curso | Em revisão | Aprovada | Rejeitada
**Objetivo:**
**Âmbito executado:**
**Ficheiros criados/alterados:**
**Testes:** (comando, resultado, nº de testes, duração)
**Consola Godot:** (erros/avisos)
**Métricas:** (desempenho, se aplicável)
**Decisões (ADR/D/T):**
**Limitações e riscos:**
**Próximo passo proposto:**
**Aprovação:** (quem/quando)
```

---

## 2026-12-07 — F1★b Unidades e navegação (brief "Fase 3 — Unit System & Pathfinding")
**Estado:** Em revisão (aguarda aprovação explícita). A F1★ continua igualmente em revisão; esta fase foi construída por cima dela.

**Objetivo:** sistema de unidades e navegação com aldeões de teste — entidade lógica e vista independentes, seleção individual e por caixa,
ordens de movimento, A* com desvio de obstáculos, reserva de células, prevenção de congestionamento, estados e animações, grupos de seleção —
numa arquitetura reutilizável por soldados, arqueiros e cavalaria, determinística e medida para centenas de unidades. **Sem combate.**
Mapeamento no ROADMAP: F2 + F3 antecipadas, partes da F0.3 (`SimClock`, `World`, `Command`s) e S4 headless da F0.2.

**Âmbito executado:**
- **Núcleo da simulação (puro):** `SimClock` (20 Hz, máx. 4 ticks/frame, `alpha`), `UnitDef` + `data/units/villager.tres` (25 HP, 1,8 células/s),
  `World` (entidades por ID em ordem, sistemas, eventos, estatísticas, `to_dict`/`from_dict`/`state_hash`), `Entity` (estado IDLE/MOVING/WAITING),
  `Locomotion` (componente de movimento reutilizável), `UnitOccupancy` (ocupantes + reservas de destino — ADR-019), `RegionMap` (preguiçoso).
- **Comandos (ADR-009, ADR-020):** `Command`/`MoveCommand`/`StopCommand`, `CommandCodec`, `CommandQueue`, `CommandProcessor` (handlers
  registados pelo módulo dono; tipo desconhecido → `unknown_command`), `CommandResult`, `CommandSystem` (histórico, `command_rejected`).
- **Navegação:** `NavGrid` (`AStarGrid2D` com pesos, sem JPS, célula `avoid` por consulta), `PathRequestQueue` + `PathfindingSystem`
  (16 pedidos/tick — ADR-021), `Navigator` (ordens, fila Shift até 16 destinos, chegada, desistência, novo destino se o original ficar bloqueado),
  `MovementSystem` (passos célula-a-célula, regras de congestionamento ordenadas — NAVIGATION §5), `DestinationPlanner` (formação Compacta:
  destinos distintos por região, ordenados pela direção de marcha).
- **Unidades/formações:** `UnitFactory` (criação em células livres da mesma região), `UnitBehaviourSystem`, `MoveOrderHandler`;
  `MatchSimulation` como raiz de composição (ADR-023), gravando também a fila de caminhos e os comandos pendentes.
- **Apresentação:** `UnitLayer` (refresh central, interpolação, posição arredondada ao pixel, 8 direções = 5 linhas + espelho, repouso
  4 fotogramas a 6 fps, marcha 8 a 12 fps — ADR-022), `UnitVisuals`, `GroundDecals` (sombra, anel de seleção, marcador de ordem, caixa),
  `NavDebugDraw` + overlays F5 caminhos · F6 reservas · F7 regiões; arte provisória do aldeão gerada (`UnitPlaceholderArt`, atlas 576×240).
- **Seleção:** `SelectionModel` (máx. 60, grupos 1–9, limpeza de IDs mortos) e `SelectionController`: clique, Shift (alternar), duplo clique
  (mesmo tipo visível), caixa (> 6 px), clique direito = Move (Shift = em fila), S = Stop, Ctrl+N/N = grupos, N duplo = centrar câmara.
  `CellPicker` continua a inspecionar células quando o clique não acerta numa unidade.
- **UI/sessão:** `SelectionPanel` (contagem; para uma unidade: nome, ID, estado, célula, destino, HP e velocidade); painel de debug com F5–F7, "Gerar aldeões" e contadores de navegação;
  `GameSession` cria 12 aldeões, avança a simulação no `_process` e reconstrói a simulação ao regenerar o mapa; 17 chaves de tradução novas.
- **QA:** `NavFixture` (mapas por linhas de texto, invariantes de ocupação), 15 cenários de navegação, 7 testes de integração com input real,
  smoke alargado (+6 verificações de unidades), capturas de unidades (`WorldCapture`), `bench_units.gd`, `bench_unit_view.gd`.

**Ficheiros criados/alterados:** `scripts/core/sim_clock.gd`, `scripts/defs/unit_def.gd`, `scripts/world/{sim_system,locomotion,entity,
unit_occupancy,region_map,world}.gd`, `scripts/commands/*` (8), `scripts/navigation/*` (6), `scripts/units/*` (2),
`scripts/formations/move_order_handler.gd`, `scripts/app/{match_simulation,game_session,smoke_test,world_capture}.gd`,
`scripts/presentation/{unit_layer,unit_visuals,ground_decals,nav_debug_draw,world_debug_overlay,world_view}.gd`,
`scripts/selection/{selection_model,selection_controller,cell_picker}.gd`, `scripts/tools/{unit_placeholder_art,dependency_linter}.gd`,
`ui/{scenes,scripts}/selection_panel.*`, HUD e painel de debug, `scenes/game/{world_view,game_session}.tscn`, `data/units/villager.tres`,
`assets/placeholders/villager.png`, `project.godot` (13 ações), `localization/ui.csv`, `tools/generate_placeholders.gd`, testes
(17 ficheiros novos + 3 alterados + `.gutconfig.json`), documentação (NAVIGATION reescrito, TECHNICAL_ARCHITECTURE, ROADMAP, TESTING_STRATEGY, README, CLAUDE.md).
33 scripts novos (2 363 linhas, máx. 204) + 1 361 linhas de testes novos.

**Testes:**
- `tests/tools/run_tests.sh` → **204/204** verdes, 4 390 asserções, 31 ficheiros, ~4,1 s (F1★: 136).
- `tests/tools/check_console.sh` → import, lint (**0 violações**), testes e smoke limpos (~15 s).
- Smoke em jogo: **40** verificações (34 → 40: aldeões criados, uma vista por unidade, seleção por caixa, clique direito dá ordem, comando
  executado num tick, unidades selecionadas chegam ao destino);
  verde no editor, na build Linux e no PCK da build Windows (`--main-pack`).
- Determinismo: duas execuções do mesmo cenário dão o mesmo `state_hash`; gravar/carregar nos ticks 0, 2 e 60 continua com o mesmo hash.

**Consola Godot:** 0 erros, 0 avisos (import, testes, smoke, exports).

**Métricas** (detalhe em NAVIGATION §10; CPU do contentor; llvmpipe só indicativo):

| Medição | Resultado |
|---|---|
| Tick, 100 unidades em 160² (dispersos / massa) | médio 0,69 / 0,44 ms · p95 2,16 / 0,64 ms (orçamento MVP p95 ≤ 5 ms ✔) |
| Tick, 250 unidades | médio 2,48 / 1,37 ms · p95 8,12 / 2,31 ms (orçamento VS 8 ms: no limite no pior caso) |
| Tick, 500 unidades | médio 4,32 / 2,67 ms · p95 10,25 / 4,13 ms · máx 29,3 ms (orçamento v1.0 12 ms ✔; picos nos ticks de ordem) |
| A* (160², sem JPS) | médio 0,08–0,34 ms · máx 7,0 ms; NavGrid + World: 150 ms na criação |
| Orçamento 8 / 16 / 32 pedidos (500 dispersos) | p95 7,5 / 10,3 / 13,4 ms · máx 15,7 / 29,3 / 44,2 ms → 16 escolhido (ADR-021) |
| Vistas: `refresh` 100 / 250 / 500 unidades | 0,23 / 0,57 / 1,06 ms headless · 0,31 / 0,70 / 1,32 ms llvmpipe 1080p |
| 20 unidades para o mesmo ponto | 612 ticks, 0 desistências |
| 40 unidades por passagem de 2 células | 901 ticks = **2,42×** o ideal (critério ≤ 2× não cumprido) |

Antes/depois durante a fase (rules/performance.md): orçamento 32 → 16 pedidos/tick (p95 500 dispersos 13,4 → 10,3 ms, máx 44,2 → 29,3 ms);
atribuição de destinos pela direção de marcha (20 unidades: 638 → 566 ticks quando introduzida; o valor final, 612, inclui as regras de
prioridade e de assentar adicionadas depois para eliminar desistências).

**Evidência visual:** capturas em 1280×720, 1920×1080, 2560×1440 e 3840×2160 (padrão de teste 48²: aldeões parados z3, selecionados em
marcha z3, multidão com caminhos e reservas z2, regiões z1) e continental 96² — ordenação correta com árvores, penedos e picos, anéis e
marcadores no chão por baixo das unidades, UI legível (painel de debug em 2 colunas a 720p).

**Decisões (ADR/D/T):** ADR-019 ocupação por célula (substitui NAVIGATION §2 original), ADR-020 handlers registados pelos módulos
(aresta `formations → commands`), ADR-021 orçamento por contagem, ADR-022 `UnitLayer` central, ADR-023 `MatchSimulation`;
ADR-003, ADR-004 e ADR-009 passam a Aceite. T-02 e T-03 atualizados; novos T-13 (cor de equipa) e T-14 (custo de navegação em grupo).

**Limitações e riscos:**
- Gargalos: 2,42× o tempo ideal (critério ≤ 2× falhado); cada unidade calcula o seu A*, repaths ≈ metade do trabalho de A*; picos de
  tick até 29 ms com 500 unidades nos ticks de ordem.
- Movimento célula-a-célula sem *string pulling* nem *steering*; ordem de processamento por ID cria um pequeno viés de prioridade.
- Sem formações com forma nem velocidade de grupo; sem *clearance* para unidades grandes (T-05).
- Cor de equipa desenhada no atlas (T-13); frame time só medido em llvmpipe (T-12, S4b pendente).
- Obstáculos colocados por debug não consideram unidades por baixo (só ferramentas; a construção real tratará disto).
- A 720p o painel de debug ainda se sobrepõe aos botões de teste do HUD provisório (só debug).
- Uma unidade empurrada para dar passagem mantém os destinos em fila, mas volta primeiro à sua célula.

**Próximo passo proposto:** revisão e aprovação de F1★ + F1★b. Opções a seguir (decisão do utilizador): (a) fechar a F0.3 em falta
(`DataRegistry`, `Rng`, `SpatialGrid`, `PlayerState`, `SaveSerializer`); (b) reduzir o custo dos gargalos (desvio local + caminho partilhado,
com benchmark antes/depois) para cumprir o ≤ 2×; (c) avançar para a F4 (recolha).

**Aprovação:** pendente.

---

## 2026-12-07 — F1★ Motor de mundo isométrico (brief "Fase 2 — Isometric World Engine")
**Estado:** Em revisão (aguarda aprovação explícita)

**Objetivo:** mundo isométrico jogável sem unidades nem economia — grelha lógica independente do visual, conversão de coordenadas validada,
TileSet isométrico, terrenos com regras de passagem, ocupação, obstáculos, câmara com zoom e limites, ordenação de profundidade, seleção de
células, mapas de teste e ferramentas de debug. Mapeamento no ROADMAP: F1 antecipada + S1/S2(estático)/S5 da F0.2 + `MapGrid` da F0.3.

**Âmbito executado:**
- **Simulação (pura):** `TerrainDef`/`ObstacleDef` (`data/terrain`, `data/obstacles`), `DefCatalog` (ADR-016), `MapGrid` (arrays compactos),
  `WorldMap` (regras: transitável = terreno ∧ sem ocupante bloqueante; construível = terreno ∧ sem ocupante; custo por terreno; sinais de mudança;
  `to_dict/from_dict` com paleta de IDs e `state_hash`), `MapObstacle`, `MapRequest` (modelo, tamanho, semente; argumentos de linha de comando),
  `MapGenerator` (`flat`, `test_pattern`, `continental` com ruído determinístico), `MapAnalysis` (histograma, regiões transitáveis).
- **6 terrenos:** relva, terra, areia, floresta (chão + árvore em cada célula — ADR-015), água, montanha (bloqueada + picos decorativos).
  **4 obstáculos:** árvore 1×1, rocha 1×1, penedo 2×2, afloramento 3×3.
- **Apresentação:** `IsoMath` (projeção única; spike S1 → `TileMapLayer` deslocada (−32, 0)), `DepthSort` + `MapObjectView` (pés para 1×1,
  fatias de 32 px para multi-célula — ADR-008), `TerrainVisuals`/`ObjectVisuals`, `WorldView` (terreno → entidades y-sort → overlay → realce → câmara),
  `WorldCamera`/`CameraMath` (setas, bordas, botão do meio, zoom inteiro 1–4 no cursor, limites no losango, snap ao pixel — ADR-014).
- **Seleção:** `CellPicker` (hover, clique esquerdo seleciona, direito limpa) + `CellHighlight` (footprint inteiro do ocupante).
- **Debug:** `WorldDebugOverlay` F1 grelha · F2 coordenadas · F3 ocupação · F4 obstáculos/passagem (só células visíveis); `WorldDebugPanel`
  (checkboxes sincronizadas com F1–F4, modelo/tamanho/semente, "Gerar mapa", tempos); `CellInfoPanel` (terreno, transitável, construível, custo, ocupante).
- **Integração:** `GameSession` gera e mostra o mapa; `GameManager.map_request` com `--map-template`, `--map-size`, `--map-seed`
  (sem semente fixa, cada nova partida sorteia uma; reiniciar repete o mapa); definições `edge_scroll_enabled`/`camera_pan_speed` aplicadas à câmara.
- **Arte provisória gerada por código** (ADR-018): atlas de terreno 256×192 (6 terrenos × 4 variantes, máscara de losango exata, *dither*) e de
  objetos 384×240; TileSet gerado (`tools/generate_placeholders.sh`).
- **Ferramentas de QA:** `WorldCapture` (`-- --capture=<pasta>`) + `tools/capture_world.sh` (capturas por resolução); `tests/performance/bench_world.gd`.
- 36 chaves de tradução novas (pt_PT/en); `tools/*` excluído dos exports.

**Ficheiros criados/alterados:** `scripts/defs/*`, `scripts/world/*` (7), `scripts/presentation/{iso_math,depth_sort,terrain_visuals,object_visuals,
map_object_view,camera_math,world_camera,world_view,world_debug_overlay,cell_highlight}.gd`, `scripts/selection/cell_picker.gd`,
`scripts/app/{game_session,game_manager,game_root,smoke_test,world_capture}.gd`, `scripts/core/settings_data.gd` (getters de câmara),
`scripts/tools/placeholder_art.gd`, `ui/scripts/{world_debug_panel,cell_info_panel,placeholder_match_hud}.gd`, `ui/scenes/*` (2 novas + HUD),
`scenes/game/{world_view,game_session}.tscn`, `data/{terrain,obstacles}/*.tres`, `assets/{placeholders,tilesets}/*`, `project.godot` (10 ações),
`export_presets.cfg`, `localization/ui.csv`, `tools/{generate_placeholders,capture_world}.*`, testes (8 ficheiros novos + 3 alargados),
documentação (ISOMETRIC, TECHNICAL_ARCHITECTURE, ROADMAP, TESTING_STRATEGY, README, CLAUDE.md).

**Testes:**
- `tests/tools/run_tests.sh` → **136/136** verdes, 3 486 asserções, 17 ficheiros, ~2,2 s (F0.1: 74).
  Destaques: S1 1000 células vs `TileMapLayer` (0 divergências); partição exata do plano pela máscara de losango; ordenação de vizinhos à volta
  de todos os footprints 1×2–5×5 (0 violações); picking ecrã→célula nos 4 zooms; round-trip JSON do `WorldMap`; determinismo do gerador;
  16²–256²; conectividade ≥ 70% em 4 sementes; PNG versionados = saída do gerador.
- `tests/tools/check_console.sh` → import, lint (0 violações), testes e smoke limpos (~11 s).
- Smoke em jogo: **34** verificações (28 → 34: mundo construído, câmara ativa, clique seleciona a célula, F1 alterna grelha, painel espelha F1,
  regenerar) — verde no editor, na build Linux e no PCK da build Windows.

**Consola Godot:** 0 erros, 0 avisos (import, testes, smoke, exports). Único aviso fora do gate: "V-Sync não suportado" do llvmpipe nas capturas.

**Métricas** (`tests/performance/bench_world.gd`, modelo `continental`, semente 2024; frame time em llvmpipe = renderização por software,
só indicativo — T-12):

| Mapa | Obstáculos | Geração | Construção da vista | Nós na vista | Frame z1 / z2 + debug (llvmpipe 1080p) |
|---|---|---|---|---|---|
| 48² | 313 | 8 ms | 7 ms | 509 | 22,7 / 27,3 ms |
| 96² | 1 437 | 30–33 ms | 34–43 ms | 2 209 | 23,1 / 26,9 ms |
| 128² (pré-definido) | 2 702 | 55–74 ms | 60 ms | 3 944 | 28,0 / 35,0 ms |
| 160² | 4 458 | 85–92 ms | 89–98 ms | 6 265 | 28,3 / 28,2 ms |
| 256² | 11 211 | 222–226 ms | 242–252 ms | 15 611 | 31,7 / 39,1 ms |

Distribuição típica (128²): ~42% relva, 17% floresta, 13% terra, 12% água, 8% areia, 6% montanha; maior região transitável 81–99%.
Código: 50 scripts de jogo/ferramentas (4 238 linhas, máx. 262) + 1 605 linhas de testes.

**Evidência visual:** capturas do padrão de teste 48² em 1280×720, 1920×1080, 2560×1440 e 3840×2160 (zoom 1–4, anéis de árvores à volta da
rocha/penedo/afloramento, 4 pontas do mapa, overlays) e do modelo continental 160² — sem *seams*, ordenação correta, UI legível.
Reproduzir: `tools/capture_world.sh /tmp/shots 1280x720 1920x1080 2560x1440 3840x2160 -- --map-template=test_pattern --map-size=48 --map-seed=1`.

**Decisões (ADR/D/T):** ADR-002 aceite (S1); ADR-008 aceite para objetos estáticos; novos ADR-014 (câmara), ADR-015 (floresta/montanha),
ADR-016 (`DefCatalog`), ADR-017 (mutação direta do mapa até aos `Command`s), ADR-018 (arte provisória gerada); T-02 resolvido (estático);
T-10 atualizado; T-12 e R-15 criados.

**Limitações e riscos:**
- Ordenação validada só com objetos estáticos; unidades em movimento (e o desempate de picking por profundidade) chegam na F2.
- Frame time medido só em renderização por software; 1 nó por árvore pode pesar em 256² no PC de referência (T-12/R-15).
- Sem transições entre terrenos (bordas em degrau); arte provisória.
- O mapa ainda não é carregado de um ficheiro de dados feito à mão (`data/maps/`) — só gerado.
- `WorldMap` é mutado diretamente (ADR-017) até existirem `Command`s (F0.3).
- Herdado: CI inativo (R-13); `.exe` não executado em Windows real (R-14).

**Próximo passo proposto:** completar o núcleo da F0.3 (`SimClock`, `DataRegistry` absorvendo o `DefCatalog`, `Rng`, `World` com entidades,
`Command`s, gravação mínima) antes da F2 (entidades, vistas, seleção de unidades). Alternativa: S3/S4 da F0.2 primeiro, se o risco de desempenho for prioritário.

**Aprovação:** pendente.

---

## 2026-12-06 — F0.1 Fundação Godot (brief "Fase 1 — Godot Foundation")
**Estado:** Em revisão (aguarda aprovação explícita)

**Objetivo:** projeto Godot 4 configurado para Windows, com arranque, gestor central de estados, settings, eventos, logging/diagnóstico,
escala pixel-art, menu principal temporário e base de testes automáticos — sem economia, combate nem IA.

**Âmbito executado:**
- Godot **4.7.2-stable** fixado (ADR-010); renderer Compatibility (ADR-012); avisos de tipagem como erro; filtro *nearest* + *snap* ao pixel; `stretch = disabled`.
- Estrutura de pastas definitiva (TECHNICAL_ARCHITECTURE §4) + novo módulo `scripts/app/` (ADR-011).
- Autoloads: `Log` → `EventBus` → `Settings` → `GameManager`.
- `GameStateMachine` pura: BOOT, MAIN_MENU, LOADING, IN_MATCH, PAUSED, GAME_OVER, QUITTING, com transições validadas e histórico.
- `GameManager`: ciclo de vida da sessão (nova, pausa, suspender/continuar em memória — ADR-013, vitória/derrota/rendição, reiniciar, sair), pausa global da árvore, fecho de janela.
- `Settings`: modelo `SettingsData` validado (tipos, intervalos, listas permitidas, *schema_version*), gravação atómica em `user://settings.cfg`, aplicação a janela/vsync/FPS/áudio/idioma/log; `--settings=` para corridas automáticas.
- `Log`: consola + ficheiro rotativo (`user://logs/`, 10 ficheiros) + *buffer* circular; captura de erros/avisos do motor (`OS.add_logger`); `--log-level=`.
- Overlay de diagnóstico (F12): FPS, memória, objetos/nós/órfãos, *draw calls*, estado, contadores de log, últimas linhas.
- Resolução/escala: presets 720p–4K, janela/ecrã inteiro/exclusivo, escala de UI automática ou 100–200% via `UIRoot`; zoom inteiro do mundo definido em `DisplayMath`.
- UI temporária localizada (pt_PT/en, 40 chaves): menu principal, opções, pausa, fim de partida, HUD *placeholder*.
- Testes: GUT 9.7.1, 74 testes (unitários, configuração do projeto, linter, integração do fluxo real); `SmokeTest` em jogo; `DependencyLinter`; scripts `run_tests.sh`, `check_console.sh`, `tools/export.sh`; presets de export Windows/Linux; CI escrito.

**Ficheiros criados/alterados:** `project.godot`, `export_presets.cfg`, `.gutconfig.json`, `.gitignore`, `.gitattributes`, `CREDITS.md`,
`.github/workflows/ci.yml`, `scripts/{core,app,presentation,tools}/*.gd`, `ui/{scenes,scripts,themes}/*`, `scenes/{boot,game}/*.tscn`,
`localization/ui.csv`, `audio/default_bus_layout.tres`, `assets/icon.svg`, `addons/gut/`, `tests/{unit,integration,tools}/*`,
`tools/export.sh`, documentação (TECHNICAL_ARCHITECTURE, ROADMAP, TESTING_STRATEGY, README, CLAUDE.md).

**Testes:**
- `tests/tools/run_tests.sh` → 74/74 verdes, 298 asserções, 8 ficheiros, ~0,6 s.
- `tests/tools/check_console.sh` → import, lint (0 violações), testes e smoke limpos; ~10 s.
- Smoke (28 verificações) verde em: editor headless, build Linux exportada, PCK da build Windows (debug e release) via `--main-pack`.

**Consola Godot:** 0 erros, 0 avisos (import, testes, smoke).

**Métricas:** arranque até ao menu ≈ 0,05 s (headless); smoke completo 0,5–0,7 s; pico de memória do processo 107 MB (headless);
`.exe` Windows ≈ 99 MB debug / 104 MB release (template do motor; PCK do jogo < 1 MB); 26 scripts (2 004 linhas, máx. 252) + 739 linhas de testes.

**Decisões (ADR/D/T):** ADR-007 e ADR-010 aceites; novos ADR-011 (App Shell), ADR-012 (Compatibility), ADR-013 (Continuar em memória);
T-01 e T-07 resolvidos; T-08 e T-10 atualizados; risco R-14 criado.

**Limitações e riscos:**
- O `.exe` não foi executado em Windows: o Wine 9.0 do contentor falha no próprio `wineboot`. O PCK embebido foi validado com o motor Linux (R-14).
- CI e `.claude/rules/` inativos enquanto o projeto estiver numa subpasta do `claude-mem` (R-13).
- "Continuar" só retoma partidas suspensas na sessão atual (sem gravação em disco até ao Save System).
- Tema e fonte da UI provisórios (fonte do motor); sem ícone `.ico` no executável (`modify_resources=false`).
- `gdlint`/`gdformat` (gdtoolkit) ainda não integrados no gate.

**Próximo passo proposto:** F0.2 — Spikes técnicos (S1–S5), após aprovação desta fase.

**Aprovação:** pendente.

---

## 2026-12-06 — M0 Pré-produção: proposta de design e arquitetura
**Estado:** Em revisão (aguarda aprovação explícita)

**Objetivo:** analisar o conceito, avaliar a viabilidade em Godot 4 e produzir a documentação base, sem implementar mecânicas.

**Âmbito executado:**
- GDD completo (modos Campanha e Batalha Livre, 4 civilizações, eras, economia, combate, IA, UI).
- Arquitetura técnica com módulos, camadas, grafo de dependências, modelo de dados, gravação, desempenho e ADRs.
- Planos de sistema: isométrico, navegação/formações, combate, economia, IA, campanha.
- Estratégia de testes, guidelines visuais, balanceamento v0, referência histórica, roadmap por milestones.
- `CLAUDE.md` e regras em `.claude/rules/`.

**Ficheiros criados:** `README.md`, `CLAUDE.md`, `.claude/rules/*.md`, `docs/*.md`, `docs/systems/*.md`.

**Histórico da etapa:** um primeiro brief (vista top-down/isométrica em aberto, sem campanha) foi substituído pelo brief
"Master Project Initialization V1.0" (isométrico fechado, campanha, gravações, novos documentos obrigatórios). O rascunho
`GAME_DESIGN_DOCUMENT.md`, ainda sem commit, foi reescrito como `docs/GDD.md` segundo o novo brief.

**Testes / Consola:** não aplicável (sem código).

**Decisões propostas:** ADR-001 a ADR-010 (TECHNICAL_ARCHITECTURE §14); decisões de design D-01 a D-10 (GDD §17);
questões técnicas T-01 a T-09 (TECHNICAL_ARCHITECTURE §15).

**Limitações e riscos identificados:**
- O ambiente cloud desta sessão não tem Godot e bloqueia downloads do GitHub (T-07 / R-11).
- O projeto está alojado numa subpasta do repositório `claude-mem` (R-13); `.claude/rules/` só é carregado automaticamente quando esta pasta for a raiz do projeto aberto no Claude Code.
- Valores de balanceamento são v0 e não validados.

**Próximo passo proposto:** aprovação de M0 → F0.1 (repositório e projeto base), após resolver T-07 e R-13.

**Aprovação:** pendente.
