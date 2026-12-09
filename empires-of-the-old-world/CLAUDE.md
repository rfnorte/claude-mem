# Empires of the Old World — Instruções para Claude Code

RTS isométrico em pixel art 16-bit para Windows, em **Godot 4.7.2 + GDScript tipado**. Modos: Campanha e Batalha Livre vs IA.
Referência de gameplay: *Age of Empires II* — **experiência, nunca conteúdo** (ver `.claude/rules/ip-originality.md`).

## Estado atual
- Milestone: **M1 — Fundação técnica**. F0.1 concluída. **F1★ (motor de mundo isométrico — brief "Fase 2"), F1★b (unidades e navegação — brief "Fase 3"), F1★c (economia e construção — brief "Fase 4"), F1★d (sistema militar e combate — brief "Fase 5"), F1★e (civilizações e tecnologia — brief "Fase 6"), F1★f (inteligência artificial — brief "Fase 7"), F1★g (identidade visual e interface — brief "Fase 8"), F1★h (campanha histórica — brief "Fase 9"), F1★i (gravação e conteúdo — brief "Fase 10") e F1★j (QA e lançamento Windows — brief "Fase 11", versão 0.10.0) em revisão**;
  a fase seguinte só começa com aprovação explícita.
- Versão do Godot: **4.7.2-stable** (ADR-010), renderer Compatibility (ADR-012), GUT 9.7.1.
- Autoloads (ordem): `Log`, `EventBus` (`scripts/core/`), `Settings`, `GameManager` (`scripts/app/` — ADR-011).

## Papéis
Atuar como equipa: Game Director, Game Designer RTS, Software Architect Godot, Senior GDScript Developer, Technical Artist (pixel art), QA Engineer.
Questionar pressupostos, apresentar trade-offs e recomendar uma opção.

## Regras de ouro
1. **Uma fase de cada vez.** Nunca avançar para a fase seguinte sem aprovação explícita do utilizador.
2. Antes de alterações estruturais: `git status`, ler os documentos afetados e preservar o trabalho existente.
3. **Não remover funcionalidades** nem substituir sistemas funcionais por versões provisórias sem autorização e justificação.
4. **A simulação não conhece a apresentação.** Nada de `Node`, cenas, `Input` ou texturas em `scripts/{core,defs,world,commands,units,navigation,formations,economy,construction,production,combat,technology,civilizations,vision,victory,ai,campaign,persistence}`.
5. **Tudo o que muda o mundo é um `Command`** — jogador, IA e campanha igualmente.
6. **Conteúdo é dados** (`Resource` `.tres` em `data/`); nunca código específico por civilização, unidade ou missão.
7. **Toda a lógica nova tem testes** e o estado novo tem `to_dict()/from_dict()` com teste de round-trip.
8. **Documentação atualizada na mesma fase** que a mudança (incluindo ADR quando há decisão estrutural e entrada no DEVELOPMENT_LOG).

## Documentação (ler antes de trabalhar num sistema)
| Tema | Ficheiro |
|---|---|
| Design | `docs/GDD.md` |
| Arquitetura, módulos, dependências, ADRs | `docs/TECHNICAL_ARCHITECTURE.md` |
| Isométrico / Navegação / Combate / Economia / IA / Campanha | `docs/systems/*.md` |
| Testes e QA | `docs/TESTING_STRATEGY.md` |
| Arte | `docs/ART_GUIDELINES.md` |
| Números | `docs/GAME_BALANCE.md` |
| História | `docs/HISTORICAL_REFERENCE.md` |
| Fases e critérios | `docs/ROADMAP.md` |
| Registo | `docs/DEVELOPMENT_LOG.md` |

## Comandos
```bash
tests/tools/run_tests.sh          # suite completa headless (GUT, .gutconfig.json)
tests/tools/check_console.sh      # import + lint + testes + smoke; falha com ERROR/WARNING na consola
godot --headless --path . -s res://tests/tools/lint_deps.gd   # grafo de dependências / pureza / ≤400 linhas
godot --headless --path . -- --smoke-test --settings=user://smoke_settings.cfg   # smoke do jogo real
tools/export.sh [windows|linux|all] [--release]               # builds em builds/ + smoke de cada build
tools/capture_world.sh <pasta> [WxH ...] [-- args do jogo]     # capturas de QA visual do mundo (xvfb)
tools/generate_placeholders.sh                                 # regenera a arte provisória e o TileSet
tools/generate_ui_art.sh                                       # regenera a arte da UI (fonte, molduras, ícones, retratos) e o tema
godot --headless --path . -s res://tests/performance/bench_world.gd   # benchmark do mundo (geração, vista, nós)
godot --headless --path . -s res://tests/performance/bench_units.gd -- [--ticks=600] [--budget=16]   # tick com 100/250/500 unidades
godot --headless --path . -s res://tests/performance/bench_economy.gd -- [--ticks=1200]   # recolha/construção com 100/250/500 aldeões + custo por sistema
godot --headless --path . -s res://tests/performance/bench_unit_view.gd [-- --battle]   # custo das vistas de unidades, em marcha ou em batalha (xvfb-run para frame time)
godot --headless --path . -s res://tests/performance/bench_combat.gd -- [--ticks=1200]   # batalhas de 100/200/250/500 unidades: p95, pico, custo por sistema
godot --headless --path . -s res://tests/performance/bench_research.gd -- [--repeats=50] # custo de set_civilization/refresh_player + fotografia de balanceamento
godot --headless --path . -s res://tests/tools/update_balance_snapshot.gd                # regenera a fotografia de balanceamento (só para mudanças intencionais)
godot --headless --path . -s res://tests/ai_soak/run_ai_matches.gd -- [--matches=20 --minutes=25 --levels=normal,normal --seed=1 --log]   # soak IA vs IA (métricas, falha com IA parada)
godot --headless --path . -s res://tests/performance/bench_ai.gd -- [--minutes=20 --seed=1]   # CPU da IA por dificuldade (ms/tick, p99, fases)
godot --headless --path . -s res://tests/performance/bench_hud.gd       # custo do refresh do HUD por seleção e do minimapa
tools/generate_campaigns.sh [-- --out=<dir>]                   # gera data/campaigns e data/codex a partir de tools/campaigns/*.gd (determinístico)
godot --headless --path . -s res://tests/performance/bench_campaign.gd -- [--seconds=300 --repeats=3]   # custo do MissionRunner por missão
godot --headless --path . -s res://tests/performance/bench_save.gd -- [--minutes=0,10,20 --size=160 --repeats=3]   # gravar/carregar a meio de uma partida IA vs IA (ms, KiB, hash)
godot --headless --path . -s res://tests/tools/make_save_fixture.gd   # gera a gravação de exemplo do esquema atual em tests/fixtures/saves/ (só ao mudar o formato)
godot --headless --path . -s res://tests/ai_soak/run_long_sessions.gd -- [--matches=6 --minutes=60 --size=128 --seed=1]   # sessões longas IA vs IA + invariantes de QA (falha com defeitos ou fugas)
xvfb-run -a godot --path . --rendering-driver opengl3 -- --qa-session=30 [--qa-sample=2 --qa-speed=3 --qa-match=<min>]   # sessão gráfica longa no jogo real (FPS, memória, nós, órfãos)
godot --headless --path . -s res://tests/performance/bench_regions.gd   # custo do RegionMap (recálculo total e atualização incremental)
tools/package_windows.sh                                       # ZIP portátil Windows (export release + paridade + smoke + LEIA-ME + licenças + SHA-256) em builds/release/
```
Argumentos do jogo (depois de `--`): `--smoke-test`, `--settings=<caminho>`, `--log-level=debug|info|warning|error`,
`--map-template=flat|test_pattern|continental|danube_plains|fjords|yellow_river|anatolian_hills|arena`, `--map-size=<n>|<w>x<h>`, `--map-seed=<n>`, `--capture=<pasta>` (com `--capture-ui`: ecrãs e HUD),
`--civ=<byzantine|viking|mongol|chinese|none>`, `--enemy-civ=<…>` (por defeito Bizantinos contra Vikings), `--ai=<easy|normal|hard|none>` (adversário IA; por defeito normal; none = sandbox).
`--profile=<id>` (perfil de campanha em `user://profiles/<id>`), `--saves=<pasta>` (gravações de partida; por defeito `user://saves`), `--capture-campaign` (com `--capture=<pasta>`: ecrãs de campanha e de cada missão),
`--qa-session=<min>` (sessão longa IA vs IA com amostras de FPS/memória/nós; `--qa-sample=<min>`, `--qa-speed=<x>`, `--qa-match=<min>` termina cada partida pelo ecrã de fim ao fim de N min reais).
No jogo: setas/bordas/botão do meio movem a câmara, roda ou `+`/`−` faz zoom (1–4), F1–F4 alternam os overlays de debug do mundo.
Unidades: clique/caixa selecionam (Shift alterna, duplo clique = mesmo tipo visível), clique direito contextual (recolher, caçar, construir, entregar, mover; Shift = em fila), `S` para,
Ctrl+1–9 grava grupo, 1–9 chama (duas vezes centra), Shift+F5 caminhos · Shift+F6 reservas · Shift+F7 regiões.
Economia: painel de comandos (Construir → edifício → fantasma; clique esquerdo confirma, Shift mantém, clique direito/Esc cancela;
Recolher → clique numa fonte), clique num edifício seleciona-o (fundação: Cancelar construção devolve a parte não usada).
Combate: clique direito num inimigo/edifício inimigo ataca (soldados atacam animais; aldeões caçam), `R` ou botão Recuar volta ao edifício próprio mais próximo;
edifício de produção selecionado: botões de treino (custo, tempo), fila (clique cancela, devolve tudo), clique direito define o ponto de reunião.
Civilizações (F6): escolha no menu principal; "Árvore tecnológica" (botão junto da era, ao centro da barra superior) mostra bónus, exclusivos, lacunas e tecnologias por era;
edifício selecionado: botões de investigação (custo efetivo · tempo; desativados com o motivo no tooltip), na mesma fila do treino; a era investiga-se no Paço da Vila.
IA (F7): dificuldade no menu principal; o estado da IA (dificuldade, estado estratégico, exército, última decisão) aparece nas estatísticas; vitória/derrota por eliminação.
Interface (F8): barra superior (recursos, população, era, árvore tecnológica, relógio, menu ☰ = pausa), minimapa (clique/arrastar move a câmara),
botão de aldeões inativos, painel da seleção (grupo: clique num retrato foca-o), grelha 5×3 com atalhos Q W E R T / A S D F G / Z X C V B
(Mover/Atacar pedem um alvo no mapa; um slot desativado explica o motivo ao clique/atalho), fila de produção por cima da grelha.
Campanha (F9): menu principal → Campanha → civilização → mapa de campanha (capítulos I e II jogáveis; III–IV "em preparação") → briefing (personagens,
notas Facto/Lenda/Liberdade criativa, dificuldade) → missão; `O` mostra/esconde os objetivos, Espaço/Enter avança e Esc salta os diálogos;
Códex no ecrã de campanhas; ecrã final com epílogo, secundários, Códex e "Missão seguinte"/"Tentar de novo". Conteúdo: editar `tools/campaigns/<civ>.gd`
e textos em `localization/campaign.csv`, depois `tools/generate_campaigns.sh` (o teste de conteúdo falha se `data/` divergir das fontes).
Gravação (brief "Fase 10"): F5 grava rápido, F9 carrega a gravação rápida; pausa → Gravar (10 slots com nome, confirmação ao sobrescrever)
e menu principal → Carregar (manuais, rápida e 3 autosaves, com data, civilização, mapa, modo e duração; apagar pede confirmação). Autosave nas Opções (0–30 min).
Ficheiros `.eows` em `user://saves/`; um ficheiro danificado é recuperado do `.bak` ou posto de parte como `.bad`.
Debug (F10 mostra/esconde): painel Mundo (gerar mapa, overlays, "Exército próprio"/"Exército inimigo", "+1000 recursos"), inspeção de células, [Teste] vitória/derrota.
Créditos (F11): menu principal → Créditos (créditos do jogo, licença do Godot e avisos dos componentes de terceiros do motor).
Opções (F11): limite de fotogramas, câmara pelas bordas e velocidade da câmara. `tools/export.sh` verifica a paridade dos dados no pacote (`tests/tools/export_parity.gd`).
Logs em `user://logs/` (Windows: `%APPDATA%/EmpiresOfTheOldWorld/logs`). F12 mostra o overlay de diagnóstico.

## Convenções
- Código, ficheiros, IDs e commits em **inglês**; documentação em **PT-PT**; textos de jogo via chaves de tradução (`tr()`).
- Commits: `<tipo>(<fase>): <resumo>` — ex.: `feat(F03): add path request budget`. Tipos: feat, fix, refactor, test, docs, chore, perf, art, data.
- Branch por fase: `phase/F03-navigation`; *tag* por milestone: `m2-mvp`.
  Exceção atual: nas sessões cloud o ambiente impõe a branch `claude/empires-old-world-design-obvccn`; os commits continuam separados por fase.

## Regras especializadas (`.claude/rules/`)
| Ficheiro | Âmbito |
|---|---|
| `workflow-phases.md` | Protocolo de fase, relatório e gate de revisão (sempre) |
| `architecture.md` | Camadas, dependências, comandos, eventos (sempre) |
| `gdscript.md` | Estilo e tipagem de GDScript |
| `data-resources.md` | Defs, IDs, conteúdo em dados |
| `isometric.md` | Coordenadas, projeção, ordenação, pixel-perfect |
| `performance.md` | Orçamentos e práticas de desempenho |
| `save-system.md` | Contrato de serialização e migrações |
| `testing.md` | Testes, consola, determinismo |
| `ai.md` | Regras da IA |
| `campaign.md` | Missões, triggers, narrativa |
| `art-pipeline.md` | Especificações e validação de assets |
| `ip-originality.md` | Originalidade e licenças |
| `documentation.md` | Quando e como atualizar documentos |
