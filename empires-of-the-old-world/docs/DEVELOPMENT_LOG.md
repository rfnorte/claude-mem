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

## 2026-12-09 — F1★j QA e lançamento Windows (brief "Fase 11 — Quality Assurance & Windows Release")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ a F1★i continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** preparar a distribuição em Windows. Executar as 9 categorias de teste pedidas, verificar fugas e erros, otimizar só o que a
medição mostrar, preparar build, ícone, ecrã inicial, opções, créditos, instalação e licenças. Não declarar o jogo pronto com erros
críticos ou bloqueadores.

**Decisões de âmbito (respostas do utilizador):**
- pacote: ZIP portátil;
- critério: *release candidate* do âmbito atual (0 bloqueadores e 0 críticos; lacunas do GDD declaradas; versão 0.10.0);
- sessões longas: 6 × 60 min IA vs IA e 1 sessão gráfica de 30 min;
- otimização: guiada por medição.

**Âmbito executado:**
- **QA:** relatório `docs/qa/QA_REPORT_0.10.0.md`:
  - matriz das 9 categorias;
  - as 8 verificações pedidas;
  - defeitos por severidade;
  - antes e depois da otimização;
  - verificação manual em Windows;
  - limitações conhecidas.
- **Ferramentas de QA:**
  - `QAInvariants`, com **defeitos** (falham a sessão) e **avisos** (só ficam no registo):
    - recursos e população;
    - unidades dentro do mapa e com vida válida;
    - edifícios e fontes;
    - unidade parada 30 s (aviso `congestion`) ou 90 s (defeito `stuck_unit`);
    - IA calada 120 s: aviso `ai_silent` sem aldeões inativos, defeito `ai_stalled` com eles;
    - vitória por conquista.
  - `run_long_sessions.gd`: 6 mapas × 6 pares de dificuldade, a partida continua depois do vencedor; mede memória, objetos e recursos.
  - `QASession` (`-- --qa-session=<min>`): o jogo real em janela, IA contra IA, partidas encadeadas, FPS, memória, nós e órfãos.
    Corre também no `.exe`.
  - `export_parity.gd` em cada export.
  - `bench_regions.gd`.
- **Defeitos corrigidos:**
  - **D-01, bloqueador:** missões e mapa de campanha vazios no pacote exportado. A conversão texto → binário do exportador esvazia arrays
    compactados. Desativada (ADR-070), com verificação de paridade de 138 recursos no `tools/export.sh`.
  - **D-02, maior:** picos de tick de 46–107 ms ao abater árvores e colocar fundações. Corrigido com o `RegionMap` incremental e a cache
    de transitabilidade (ADR-071).
- **Lançamento:**
  - ícone 32×32 em pixel art ampliado para 7 tamanhos (`icon.png`/`icon.ico`, embutido no `.exe` com a versão 0.10.0.0);
  - ecrã inicial (logótipo ×4);
  - Opções: limite de fotogramas, câmara pelas bordas, velocidade da câmara;
  - ecrã **Créditos** no menu: jogo, arte, história, licença do Godot, 102 componentes e 19 textos de licença do motor (`LicenseNotices`
    entregue pela shell);
  - versão 0.10.0.
- **Pacote:** `tools/package_windows.sh` (ADR-072): export release, paridade, smoke, ZIP com `.exe`, LEIA-ME/README (CRLF), CREDITS e
  `THIRD_PARTY_LICENSES.txt` gerado do motor, e SHA-256.

**Ficheiros criados/alterados:**
- **Novos:**
  - `scripts/app/{license_notices,qa_session}.gd`, `ui/scripts/screens/credits_screen.gd`, `scripts/tools/ui_release_art.gd`;
  - `tests/ai_soak/{qa_invariants,run_long_sessions}.gd`, `tests/tools/export_parity.gd`, `tests/performance/bench_regions.gd`,
    `tests/unit/app/test_license_notices.gd`;
  - `tools/{package_windows.sh,write_licenses.gd}`, `docs/release/{LEIA-ME,README}.txt`, `docs/qa/QA_REPORT_0.10.0.md`;
  - `assets/icon.{png,ico}`, `assets/ui/splash.png`.
- **Alterados:**
  - `scripts/world/region_map.gd`, `scripts/app/{game_root,smoke_test,ui_capture}.gd`, `ui/scripts/{main_menu,options_menu}.gd`,
    `ui/scenes/options_menu.tscn`, `localization/ui.csv`;
  - `tools/{export.sh,generate_ui_art.gd}`, `project.godot`, `export_presets.cfg`;
  - testes de região, UI art e fluxo;
  - docs: NAVIGATION, TESTING_STRATEGY, TECHNICAL_ARCHITECTURE, ROADMAP, ART_GUIDELINES, CREDITS, README, CLAUDE.md.
- **Removido:** `assets/icon.svg`, substituído pelo ícone em pixel art.

**Testes:** `run_tests.sh` 610/610 testes em 97 scripts (10 602 asserts, 122 s); `check_console.sh` limpo (import, lint 0 violações, testes, smoke com 80 verificações).

**Consola Godot:** sem ERROR nem WARNING em import, testes e smoke.

**Métricas (mesma máquina e semente, antes → depois):**
- picos de tick > 20 ms em 25 min de IA vs IA: 163 → 0 (Danúbio, Difícil) e 133 → 0 (Fiordes, Normal);
- recálculo total do `RegionMap`: 32,7 → 1,8 ms (128²) e 131 → 6,5 ms (256²);
- abater uma árvore: 0,02 ms (era um recálculo total);
- p95 com 500 aldeões: 16,2 → 12,5 ms; com 500 dispersos: 14,6 → 12,7 ms;
- pico da IA Difícil: 30,2 → 17,5 ms;
- combate com 500: p95 10,4 ms, sem alteração.
- Resultados das simulações idênticos (mesmos recursos, mesmos vencedores aos mesmos minutos).
- Sessões longas: 6 × 60 min com 0 defeitos, 15 avisos, objetos +0 por partida, pior tick 106,7 → 37,1 ms e vencedores iguais aos de antes; sessão gráfica de 30 min com 3 partidas, objetos +0 por partida a partir da 2.ª, 0 órfãos, 33–48 FPS em llvmpipe e PASSED.
  A primeira corrida falhou o critério de fugas (+313 objetos); era um artefacto de medição e de aquecimento, confirmado com 12 partidas encadeadas a +0.
  A ferramenta foi corrigida (QA §6.3).

**Decisões (ADR/D/T):**
- ADR-070, ADR-071 e ADR-072.
- T-08 resolvido.
- Novos: T-50 (corredores de 1 célula), T-51 (p95 sintético com 250 dispersos) e T-52 (IA Fácil calada a poupar).

**Limitações e riscos:**
- o `.exe` não foi executado num Windows real (R-14): a verificação manual do relatório de QA (§7) é obrigatória antes de distribuir;
- executável não assinado;
- FPS medidos só em llvmpipe;
- lacunas do GDD (nevoeiro, muralhas, áudio, capítulos III–IV, arte final);
- D-03..D-05 abertos, todos menores.

**Próximo passo proposto:**
- verificação manual em Windows;
- depois, aprovação do M1 e planeamento do M2/M3 (nevoeiro de guerra, áudio, arte final de uma civilização, T-50..T-52).

**Aprovação:** pendente.

---

## 2026-12-08 — F1★i Gravação e conteúdo (brief "Fase 10 — Save System & Content Completion")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ a F1★h continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** sistema completo de gravação e carregamento, com estes requisitos:
- gravação manual e automática, múltiplos slots;
- metadados: data e hora, civilização, mapa, modo;
- estado completo da partida;
- versionamento, validação de integridade e recuperação de ficheiros inválidos.

E ainda:
- completar as quatro civilizações;
- criar mapas de batalha livre e missões de campanha;
- testar gravações em vários estados de jogo: combates, construções em curso, unidades em movimento.

Âmbito escolhido pelo utilizador: capítulo II das quatro campanhas e "especiais + Arqueiro Montado". Mapeamento no ROADMAP: gravação do M3, unidades especiais e gerador de mapas do M4 e capítulo II do M5 antecipados.

**Âmbito executado:**
- **Ficheiro de partida (ADR-066):** a extensão é `.eows`. A estrutura é esta:
  - `EOWS` + esquema u32;
  - cabeçalho JSON legível, que a lista de slots lê sozinho;
  - carga em Variant binário comprimido com Zstd;
  - SHA-256 de todos os bytes anteriores.

  A escrita é atómica (temporário + renomear). O `SaveMigrator` está no esquema 1; a gravação de exemplo `tests/fixtures/saves/match_v1.eows` é gerada por `tests/tools/make_save_fixture.gd`.
  - **Porque não JSON:** o JSON do Godot não relê os `double` exatamente (cerca de um terço difere no último bit, mesmo com precisão total). Uma partida carregada divergia. Com Variant binário, nunca com objetos, a continuação é bit a bit.
- **Partida e sessão (ADR-067):**
  - O `MatchSnapshot` junta:
    - a simulação: mundo, IA e missão;
    - a sessão: pedido de mapa, missão e dificuldade, câmara, zoom, grupos de controlo e relógio.
  - O `SessionLoader` arranca uma sessão a partir de uma missão ou de um *snapshot*.
  - O `SaveService` e o `SaveListing` servem o `GameManager` e o ecrã.
  - Os metadados são data e hora (UTC e local), civilizações, mapa, tamanho, semente, modo, missão, dificuldade, tick, tempo de jogo e versões do jogo e do mundo.
- **Slots e recuperação:**
  - 10 slots manuais com nome, 1 de gravação rápida e 3 autosaves rotativos.
  - Ao sobrescrever, o ficheiro anterior fica como `.bak`.
  - Um ficheiro danificado (truncado, *magic* ou esquema errado, digest falhado, carga ilegível) é posto de parte como `.bad`, e o `.bak` é carregado se for válido.
  - Uma gravação de uma versão mais recente é listada mas nunca tocada.
- **Interface e fluxo:**
  - Ecrã de gravar/carregar: na pausa, Gravar e Carregar; no menu principal, Carregar. Mostra nome, data, civilizações, mapa, modo e tempo de jogo, e pede confirmação para sobrescrever e para apagar.
  - F5 grava rápido e F9 carrega. Os overlays de debug passaram para Shift+F5–F7.
  - Autosave a cada N minutos de jogo, configurável nas Opções (5 por omissão; 0–30, com 0 a desligar), e no início de cada missão.
  - A gravação é recusada durante um diálogo que pausa a missão.
  - Novo argumento `--saves=<pasta>`.
- **Correções na IA encontradas pelos testes de continuação:** passam a ser gravados:
  - a ordem do catálogo de recursos e os locais esquecidos;
  - o défice transportado;
  - a memória de "sem espaço".

  Uma IA carregada toma as mesmas decisões que a original.
- **Civilizações completas (ADR-068):**
  - **Linha do Arqueiro Montado** para todas as civilizações: Campo de tiro, era III, e Veterano na era IV. A lacuna chinesa passa para o Arqueiro Montado Veterano (GDD §5.2), e os Chineses recuperam o Dardeiro Veterano.
  - **Uma unidade especial por civilização**, treinada num edifício comum e no edifício próprio:

    | Civilização | Unidade | Função |
    |---|---|---|
    | Bizantinos | Toxotes de Muralha | +1 de alcance junto de fortificações próprias |
    | Vikings | Escaldo | sem arma; aura de +1 de ataque corpo a corpo à infantaria próxima |
    | Mongóis | Mensageiro do Yam | visão larga; aura de +10% de velocidade |
    | Chineses | Bombarda Trovão | cerco de pólvora com dano em área |

  - **`AuraSystem`:** um passo novo do tick, depois do Combate, a cada 4 ticks (5 Hz), que reutiliza o índice espacial do combate. Os reforços (ataque, velocidade, alcance) ficam no componente `Combat`, não se acumulam (aplica-se o maior) e entram no dano, no alcance e no movimento.
  - **Gravação do mundo v7** com os reforços, migração v6 → v7 e `world_v6.json` gravado a meio de um combate.
  - **IA:** o compositor de exército ignora unidades sem arma (T-44).
  - **Apresentação:** o painel de seleção mostra as auras e os valores reforçados; arte provisória, retratos e traduções.
  - A fotografia de balanceamento foi regenerada (só unidades e campos novos).
- **Mapas de batalha livre (ADR-069):** os 5 tipos do GDD são dados (`MapTypeDef` em `data/maps/templates/`). Cada tipo, com a civilização que favorece ligeiramente:

  | Mapa | Favorece |
  |---|---|
  | Planícies do Danúbio | Mongóis |
  | Fiordes | Vikings |
  | Vale do Rio Amarelo | Chineses |
  | Colinas da Anatólia | Bizantinos |
  | Arena | — |

  - O `TypedMapBuilder` gera mapas com simetria pontual: o terreno é amostrado em meio mapa e espelhado, e os objetos são colocados aos pares.
  - Cada mapa tem elementos genéricos (rio com vaus, anel de montanhas, anéis de floresta), clareiras nos inícios e uma passagem garantida entre as bases.
  - O `MatchSetup.mirror_of` faz do segundo início o espelho exato do primeiro.
  - A configuração de batalha lista os tipos primeiro, com descrição e a civilização favorecida.
  - O `--map-template` aceita os 5 nomes novos.
- **Campanha — capítulo II jogável nas quatro campanhas** (gerado a partir de `tools/campaigns/<civ>.gd`):

  | Missão | Ano | Mecânica central |
  |---|---|---|
  | Crisópolis | 988 | desembarque noturno com os Varegues, prazo até ao amanhecer, piquetes que dão o alarme, Delfinas como alvo secundário |
  | O Funeral de Harald | Sicília, c. 1040 | o cortejo fúnebre abre a porta (ardil da saga), aura do escaldo, surtida e reforços tardios |
  | O Desfiladeiro de Juyong | 1211 | retirada fingida atrai a guarnição ao vale, engenheiros cataios juntam-se com catapultas, cai o forte |
  | O Monte da Cabeça de Boi | 1130 | os homens vestidos de negro dispersam a guarda, emboscada na estrada do rio corta a coluna do saque, Jiankang retomada |

  - Cada missão tem notas FACT/LEGEND/CREATIVE com fontes, personagens, uma entrada nova do Códex (12 no total) e textos PT/EN (+155 chaves).
  - O capítulo II abre ao vencer o I.
  - O `MissionPlaythrough` pode deixar um herói fora do combate (`army_except`, `spared`).

**Ficheiros criados/alterados:** 181 ficheiros (+9118 / −335) desde `c900bcb`, com 59 novos (sem contar `.uid`) (fim da F1★h). Principais:
- `scripts/persistence/{save_file,save_header,save_migrator,save_slots}.gd`;
- `scripts/app/{match_snapshot,session_loader,save_service,save_listing}.gd`;
- `ui/scripts/save_load_menu.gd`;
- `scripts/combat/aura_system.gd`;
- `scripts/defs/map_type_def.gd` e `scripts/world/typed_map_builder.gd`;
- `data/units/{horse_archer,veteran_horse_archer,toxotes,skald,yam_courier,thunderclap_bomb}.tres`;
- `data/maps/templates/*.tres` (5);
- `data/campaigns/*/mission_2.tres` e `data/codex/*` (4);
- `tools/campaigns/*.gd`;
- testes:
  - `tests/unit/persistence/`;
  - `tests/scenario/persistence/test_save_continuation.gd`;
  - `tests/integration/app/test_save_flow.gd`;
  - `tests/unit/combat/test_aura_system.gd`;
  - `tests/unit/world/test_map_types.gd`;
  - `tests/scenario/app/test_map_fairness.gd`;
  - `tests/scenario/campaign/test_mission_*_2.gd`;
  - `tests/performance/bench_save.gd`.

**Testes:** `tests/tools/run_tests.sh` → 96 scripts, **602/602**, 10 344 asserções, 156 s (F1★h: 550). Novos testes:
- **Ficheiro:** cada tipo de dano detetado, `.bak`/`.bad`, gravações mais recentes intocadas, rotação dos autosaves, migrador.
- **Gravação de exemplo:** carrega e a partida continua.
- **Continuação idêntica (hash e evolução)** depois de gravar → ficheiro → carregar, a meio de:
  - um combate;
  - um combate com auras;
  - pesquisa + treino + fundação em curso;
  - uma partida IA vs IA com construções e unidades em marcha;
  - uma missão de campanha.
- **Fluxo de UI:** rápida, pausa, menu, confirmações, slot danificado, recusa em diálogo, autosave.
- **Auras e mundo v7.**
- **Mapas:** completude, simetria, determinismo, carácter de cada tipo; equidade em 3 tamanhos × 2 sementes; economia IA vs IA em cada tipo.
- **Campanha:** um *happy path* por missão II e a abertura do capítulo II.
- **Smoke:** passo de gravação (F5 grava, F9 retoma numa sessão nova).

**Consola Godot:** `tests/tools/check_console.sh` → import, lint, testes e smoke "all clean" (0 ERROR/WARNING, sem fugas), em 2 min 50 s. Lint: 0 violações. O gate apanhou dois problemas que os testes focados não tinham corrido: `test_campaign_flow.gd` ainda esperava "Missão seguinte" escondida depois do capítulo I (agora o II existe) e uma comparação float/int em `test_map_types.gd` gerava um aviso do GUT; ambos corrigidos. Maior script: `world.gd` com 399 linhas (inalterado nesta fase; T-48).

**Métricas:**
- **Gravação**, com `bench_save.gd` (minutos 0, 10, 20; 160²; 3 repetições):
  - partida IA vs IA Normal em Continental 160², melhor de 3;
  - o hash restaurado é igual ao original em todos os minutos.

  | Minuto | Entidades | Gravar (ms) | Carregar (ms) | dos quais restauro (ms) | Ficheiro (KiB) | Em bruto (KiB) |
  |---|---|---|---|---|---|---|
  | 0 | 12 | 13,0 | 193,5 | ~180 | 24 | 492 |
  | 10 | 40 | 14,7 | 191,5 | ~180 | 36 | 587 |
  | 20 | 87 | 16,9 | 196,2 | ~180 | 44 | 695 |

  - A gravação (≤ 17 ms) cabe num frame e meio e é feita entre ticks.
  - O carregamento é dominado pelo restauro da simulação (~180 ms), não pela leitura do ficheiro (~13 ms).
  - O Zstd reduz a carga entre 16× e 20×.
- **Combate antes/depois:** `bench_combat.gd -- --ticks=600`, com o fim da F1★h (`c900bcb`, *worktree*) e a F10 a correr alternadamente, duas vezes cada.

  | Unidades | F9: tick médio (ms) | F10: tick médio (ms) | F9: p95 (ms) | F10: p95 (ms) |
  |---|---|---|---|---|
  | 100 | 1,01 / 1,12 | 1,05 / 1,08 | — | — |
  | 200 | 2,39 / 2,52 | 2,60 / 2,67 | — | — |
  | 250 | 3,23 / 3,38 | 3,53 / 3,56 | — | — |
  | 500 | 7,25 / 7,36 | 7,61 / 8,04 | 10,19 / 10,71 | 10,32 / 11,57 |

  - Mortes e sobreviventes são idênticos: sem unidades de apoio, não há mudança de comportamento.
  - O `AuraSystem` custa 0,01 / 0,03 / 0,03 / 0,08–0,09 ms por tick (100/200/250/500 unidades).
  - O resto da diferença (+3–6%) vem dos reforços lidos no dano e no movimento e está perto da dispersão entre corridas.
  - O máximo isolado de 58 ms numa corrida a 500 unidades (27,9 ms na outra) é ruído do contentor.
- **Geração de mapas:** `bench_world.gd`, em ms.

  | Tipo | 128² | 160² | 256² |
  |---|---|---|---|
  | Planícies do Danúbio | 62 | 95 | 242 |
  | Fiordes | 104 | 160 | 431 |
  | Vale do Rio Amarelo | 71 | 109 | 261 |
  | Colinas da Anatólia | 57 | 88 | 215 |
  | Arena | 75 | 113 | 263 |
  | Continental (referência) | 62 | 101 | 252 |

  Os Fiordes são o tipo mais caro (+60–70% face ao Continental), mas continuam abaixo de 0,5 s a 256².

**Evidência visual:** `tools/capture_world.sh` em 1280x720, 1920x1080, 2560x1440 e 3840x2160. Sem erros na consola; o único aviso do motor é o V-Sync do driver virtual (xvfb), como nas fases anteriores.
- **UI** (`--capture-ui`): 15 por resolução, 60 no total, com o ecrã de gravação novo (`09b_save_screen`: slot com nome, data, civilizações, mapa, modo, tempo de jogo).
- **Campanha** (`--capture-campaign`): 29 por resolução, 116 no total. Cobre todas as missões: diálogo, cartão histórico e missão aos 50 s nas 8 missões, mais lista, mapa, briefing, Códex e resultado. Mostra também o aviso do autosave no início de cada missão.
- **Mundo** (`--map-template=test_pattern --map-size=80 --map-seed=1`): 29 por resolução, 116 no total. A montra das quatro arquiteturas tem agora o Arqueiro Montado ao lado das unidades exclusivas.
- **Mundo em Continental e nos 5 tipos novos** (1080p para os tipos): os mapas são distintos e legíveis.
  - Nos mapas com anéis de floresta à volta dos inícios, o local fixo da montra e da batalha de captura não tem espaço. A captura avisa e segue em frente; por isso a montra foi tirada no padrão de teste.

Revistas a 1080p e por amostragem nas outras resoluções.

**Decisões (ADR/D/T):**
- ADR-066: ficheiro binário com cabeçalho legível e SHA-256.
- ADR-067: `MatchSnapshot` + `SessionLoader`, slots fixos.
- ADR-068: `AuraSystem` e mundo v7.
- ADR-069: tipos de mapa como dados, com simetria pontual.

Dívida nova:
- T-44: a IA não usa unidades de apoio;
- T-45: Toxotes no Campo de tiro, e as fortificações são só o Paço;
- T-46: modelo por omissão continua Continental; fertilidade do Rio Amarelo não modelada;
- T-47: *digest* forjado faz o motor escrever erros ao descodificar;
- T-48: scripts acima de 300 linhas;
- T-49: lados históricos sem civilização própria.

Propriedade intelectual:
- Os nomes novos são históricos: Crisópolis, Delfinas, Varegues, Halldor, Juyong, Jebe, Wuzhu, Huangtiandang, Toxotes, Escaldo, *yam*, Bombarda Trovão.
- Os tipos de mapa têm nomes geográficos.
- Continua **por validar** a sobreposição temática dos títulos de capítulo Kalka e Mohi com campanhas de jogos conhecidos.

**Limitações e riscos:**
- **Gravação:**
  - Sem miniaturas nos slots e sem gravação na nuvem.
  - O carregamento demora ~0,2 s, sem ecrã de progresso.
  - Um ficheiro com o digest recalculado à mão gera erros do motor na consola antes de ser rejeitado (T-47).
- **Unidades e IA:**
  - A IA nunca treina o Escaldo e só usa o Mensageiro do Yam como cavalaria (T-44).
  - Os Toxotes só ganham o bónus junto do Paço da Vila até haver muralhas (T-45).
- **Missões II:** concluíveis por teste mas não afinadas por playtest humano. Os testes poupam o herói, e um jogador que avance com ele pode perdê-lo cedo.
- **Lados históricos:** a cidade siciliana usa a civilização bizantina e os Jin de Juyong a chinesa (T-49, declarado nas notas CREATIVE).
- **Mantêm-se de fases anteriores:** T-39 a T-42, a revisão factual (R-10) e os tempos de frame em hardware com GPU.

**Próximo passo proposto:** aprovação da F1★i. Depois, uma de duas vias:
- playtest e afinação das 8 missões, com T-39, T-40 e T-44;
- seguir o ROADMAP com `Vision` por jogador (nevoeiro), que desbloqueia `reveal_area` e T-35.

**Aprovação:** brief "Fase 10 — Save System & Content Completion" do utilizador (vale como aprovação de início); fecho aguarda aprovação.

---

## 2026-12-08 — F1★h Campanha histórica (brief "Fase 9 — Historical Campaign")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ a F1★g continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** a estrutura de campanha — uma campanha por civilização, com mapa de campanha, capítulos, missões, objetivos principais e
secundários, eventos históricos, diálogos, personagens, progressão, desbloqueios e resultados — com missões configuráveis por dados, a
usar a economia, construção, combate e IA já existentes, distinguindo factos históricos de ficção; começar por **uma missão funcional por
civilização**. Mapeamento no ROADMAP: sistema de campanha do M3, Códex do M4 e estrutura do M5 antecipados.

**Âmbito executado:**
- **Mundo e comandos (ADR-059, ADR-060):**
  - Etiquetas de entidades (`EntityTags`, gravação **v6**, migração v5 → v6 com `world_v5.json`).
  - Comandos de cenário `SpawnUnits`, `GrantResources` e `TransferUnits`, aceites só do jogador 0 e tratados por `ScenarioOrderHandler`.
  - A campanha muda o mundo só por comandos, como o jogador e a IA.
- **Runtime da campanha (`scripts/campaign/`, ADR-061, ADR-062):**
  - 17 defs novas (campanha, capítulo, missão, mapa desenhado e legenda, lados, *placements*, áreas, personagens, objetivos, triggers, diálogos, notas históricas, Códex).
  - Catálogos fechados de 17 condições e 20 ações.
  - `MissionRunner` no passo 11 do tick, a 4 Hz, com delay, repetição, *cooldown*, enable/disable, temporizadores, variáveis e vitória/derrota pelos objetivos ou por eliminação.
  - `MissionState` gravável na chave `mission` do envelope da partida.
  - `MissionValidator`.
  - `CampaignProgress`, com desbloqueios em cadeia, melhores resultados e tentativas.
  - Sem `MissionScript`: as quatro missões cabem no catálogo.
- **Aplicação:**
  - `MissionStart`: mapa, lados, *placements* com etiquetas e IA `follow` da dificuldade.
  - `MissionEvents`: eventos → HUD; a missão decide o resultado, não a conquista.
  - `CampaignService` e `ProfileStore` (ADR-064): perfil versionado, atómico, com SHA-256 e isolamento de ficheiros corrompidos.
  - `--profile=<id>`.
  - Ao voltar de uma missão, o menu reabre nas campanhas.
- **Interface:**
  - Página Campanha no menu principal: lista e mapa de campanha gerado com capítulos bloqueados/disponíveis/concluídos/em preparação.
  - Briefing com personagens, notas com selo Facto/Lenda/Liberdade criativa e fontes, e dificuldade.
  - Códex.
  - Em missão (`MissionOverlay`): objetivos com secundários e temporizador, mostrados/escondidos com `O`; diálogo com retrato que pode pausar a simulação; cartão de evento histórico; notificações.
  - Resultado no ecrã final: motivo, secundários, Códex, epílogo e "Missão seguinte"/"Tentar de novo".
  - Retratos e mapas desenhados em código a partir dos dados (ADR-065).
- **Conteúdo (ADR-063, ADR-065):** 4 campanhas × 4 capítulos, gerados de forma determinística a partir de `tools/campaigns/<civ>.gd` (`tools/generate_campaigns.sh`).
  - **Capítulo I jogável:**

    | Missão | Ano | Tipo |
    |---|---|---|
    | O Cerco de Niceia | 978 | defesa e depois assalto |
    | Fuga de Stiklestad | 1030 | fuga com herói |
    | A Perseguição dos Merkits | 1205 | raide com prazo |
    | As Cinzas de Kaifeng | 1127 | escolta |

  - Cada missão tem objetivos secundários, diálogos e eventos, e notas FACT/LEGEND/CREATIVE com fontes primárias.
  - 14 personagens, 8 entradas do Códex e 303 chaves PT/EN (`localization/campaign.csv`).
- **Correções encontradas pelos testes:**
  - **Fuga de memória:** o runner e o mundo referenciavam-se, e a partida sobrevivia ao fim. O `World` passou a ser guardado por referência fraca, com teste de regressão.
  - **Crash do motor:** uma entrada `[]` vazia num `const Dictionary[StringName, PackedStringArray]` fazia crashar um ciclo tipado. Passou a ser lida para um `Array` local.
  - **Glifos em falta:** o `§` não existe na fonte pixel. O texto usa "secção", e um teste de cobertura de glifos impede a repetição.
  - **Layout:** o cartão histórico tapava o diálogo, e o subtítulo do resultado usava o nome da civilização em vez do lado da missão.

**Ficheiros criados/alterados:** 191 ficheiros (+9769 / −76) desde `28bf786` (fim da F1★g), com 163 novos e 6 removidos (os `.gitkeep` das pastas agora com conteúdo). Principais:
- `scripts/campaign/*` (9);
- `scripts/defs/*_def.gd` (17 novas);
- `scripts/world/entity_tags.gd`;
- `scripts/commands/{spawn_units,grant_resources,transfer_units}_command.gd`;
- `scripts/production/scenario_order_handler.gd`;
- `scripts/app/{mission_start,mission_events,campaign_service,profile_store,campaign_capture}.gd`;
- `scripts/presentation/{campaign_map_art,character_portrait_art}.gd`;
- `ui/scripts/campaign/*` (7) e `ui/scripts/screens/campaign_screen.gd`;
- `tools/campaigns/*` e `tools/generate_campaigns.sh`;
- `data/campaigns/*`, `data/codex/*` e `localization/campaign.csv`;
- testes em `tests/unit/campaign/`, `tests/scenario/campaign/`, `tests/integration/app/test_campaign_flow.gd`, `tests/unit/ui/test_campaign_ui.gd` e `tests/performance/bench_campaign.gd`.

**Testes:** `tests/tools/run_tests.sh` → 84 scripts, **550/550**, 9334 asserções, 120,2 s (F1★g: 482). Os 68 testes novos cobrem:
- condições e ações uma a uma;
- runner: delay, repetição, enable/disable, temporizadores, vitória/derrota, *round-trip* com pendentes, save de outra missão recusado;
- validador;
- etiquetas e migração v5 → v6;
- comandos de cenário;
- progresso e perfil corrompido;
- `MissionStart`, incluindo a regressão da fuga;
- conteúdo: validação nos dois idiomas, estrutura, notas com fontes, Códex, glifos, gerador = `data/`;
- UI de campanha;
- fluxo real menu → missão → resultado → perfil;
- **um *happy path* por missão**, com vitória em 388, 55, 279 e 207 s de jogo.

Smoke com passo de campanha: 74 verificações.
**Consola Godot:** `tests/tools/check_console.sh` → import, lint, testes e smoke "all clean" (0 ERROR/WARNING, sem fugas), em 2 min 17 s. Lint: 0 violações. Maior script tocado: `world.gd` com 399 linhas (era 398).

**Métricas:**
- `bench_campaign.gd -- --seconds=300 --repeats=3`: 300 s sem ordens do jogador, melhor de 3.

  | Missão | Preparação (ms) | Ticks | Tick médio (ms) | Tick p95 (ms) | Runner médio (ms) | Runner p99 (ms) | Runner máx (ms) | Peso do runner | Fim |
  |---|---|---|---|---|---|---|---|---|---|
  | Niceia | 76,7 | 6000 | 0,367 | 0,676 | 0,0156 | 0,093 | 0,424 | 4,3% | — |
  | Stiklestad | 93,3 | 1755 | 0,141 | 0,197 | 0,0115 | 0,066 | 0,899 | 8,2% | derrota (88 s sem ordens) |
  | Merkits | 131,6 | 6000 | 0,359 | 0,475 | 0,0128 | 0,082 | 0,327 | 3,5% | — |
  | Kaifeng | 89,3 | 6000 | 0,361 | 0,491 | 0,0206 | 0,128 | 0,301 | 5,7% | — |

  O runner custa ≤ 0,021 ms por tick em média e < 1 ms no pior tick, ou seja ≤ 0,03% do orçamento de 12 ms.
- Batalha Livre, antes/depois: `bench_combat.gd -- --ticks=600`, com o fim da F8 (`28bf786`) e a F9 a correr alternadamente, duas vezes cada.

  | Unidades | F8: tick médio (ms) | F9: tick médio (ms) | F8: p95 (ms) | F9: p95 (ms) |
  |---|---|---|---|---|
  | 100 | 0,99 / 1,00 | 1,00 / 1,15 | 1,36 / 1,40 | 1,42 / 2,14 |
  | 250 | 3,45 / 3,11 | 3,25 / 3,11 | 5,42 / 4,31 | 4,95 / 3,98 |
  | 500 | 7,42 / 6,94 | 7,22 / 7,41 | 9,87 / 9,46 | 10,05 / 9,65 |

  - Mortes, sobreviventes e projéteis são **idênticos**: o resultado determinístico mantém-se.
  - Os tempos ficam dentro da dispersão entre corridas.
  - As etiquetas e o handler de cenário não têm custo mensurável fora das missões.

**Evidência visual:** `tools/capture_world.sh <dir> 1280x720 1920x1080 2560x1440 3840x2160 -- --capture-campaign` → **17 capturas por
resolução**, 68 no total, sem erros na consola:
- lista de campanhas;
- mapa de campanha;
- briefing;
- Códex;
- e por missão: diálogo, cartão histórico, missão aos 50 s e resultado.
Revistas a 1080p e por amostragem nas outras resoluções.

**Decisões (ADR/D/T):**
- ADR-059: campanha como emissor de comandos e comandos de cenário.
- ADR-060: etiquetas e save v6.
- ADR-061: catálogos fechados, sem `MissionScript`.
- ADR-062: estado da missão no envelope e referência fraca ao mundo.
- ADR-063: fontes GDScript e gerador determinístico.
- ADR-064: perfil próprio.
- ADR-065: historicidade como dado; retratos e mapas gerados.

Dívida nova:
- T-39: limite de população das missões;
- T-40: câmara fora do mapa;
- T-41: Jin com unidades mongóis;
- T-42: ações do catálogo por fazer;
- T-43: `smoke_test` com 362 linhas e `game_session` com 357.

Propriedade intelectual: os protagonistas são os de D-01 (HISTORICAL_REFERENCE §6) e todos os nomes são históricos. Arte, textos, mapas e estrutura das missões são originais. **Fica por validar** a sobreposição temática com campanhas de jogos de referência, sobretudo nos episódios mongóis tardios (Kalka, Mohi), antes de produzir os capítulos II–IV.

**Limitações e riscos:**
- Só o capítulo I é jogável; II–IV mostram "em preparação".
- O prólogo, a voz e a música, o nevoeiro, as alianças e as diretivas de IA ficam fora do âmbito.
- População mal configurada em três missões (T-39): é só visual, porque as missões não pedem produção, mas fica feio.
- Equilíbrio das missões não afinado por playtest humano: os *happy paths* provam que cada missão é concluível, não que é divertida.
- Os Jin usam unidades mongóis (declarado em jogo).
- A revisão factual por um leitor com formação em história continua pendente (R-10).
- Tempos de frame reais por medir em hardware com GPU.

**Próximo passo proposto:** aprovação da F1★h. Depois, uma de duas vias:
- playtest e afinação das quatro missões, com T-39 e T-40 corrigidos;
- seguir o ROADMAP com `Vision` por jogador (nevoeiro), que desbloqueia `reveal_area` nas missões e T-35.
**Aprovação:** brief "Fase 9 — Historical Campaign" do utilizador (vale como aprovação de início); fecho aguarda aprovação.

---

## 2026-12-08 — F1★g Identidade visual e interface (brief "Fase 8 — Visual Identity & UI")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ a F1★f continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** a interface final do jogo — pixel art 16-bit com identidade medieval europeia e asiática, retro e moderna, hierarquia
clara e legível em várias resoluções: menu principal, seleção de civilização, configuração de batalha, barra de recursos, minimapa,
painéis de unidades e edifícios, ordens militares, fila de produção, árvore tecnológica, pausa, configurações, ecrã de vitória e
derrota; animações e feedback para as ações importantes; sem elementos provisórios na interface final. Mapeamento no ROADMAP: resto da
F9 (M2) e a pele/legibilidade do M4 antecipados.

**Âmbito executado:**
- **Arte de UI (ADR-056):** fonte bitmap original *Old World Pixel* (acentos PT, tamanhos 15/30/45), atlas 9-slice (nogueira com placas
  na cor da civilização, pergaminho, *inset*, botões e slots em 4 estados, barras, fita), 56 ícones 16×16, 89 retratos 32×32, fundo do menu
  e logótipo — tudo gerado por `tools/generate_ui_art.sh` e verificado por `test_ui_art.gd`; `UIThemeBuilder` gera o tema do projeto;
  escala da UI inteira (`floor(altura/540)`).
- **Ecrãs:** menu principal com fundo e logótipo; configuração de batalha (cartões de civilização com emblema e lema, ficha com bónus,
  exclusivos, lacunas, Paço da Vila na arquitetura e unidade exclusiva; adversário, dificuldade, tipo/tamanho/semente do mapa); pausa e
  opções no novo tema; ecrã final com duração, lados, tabela de estatísticas e gráfico de população (`MatchStats`, gravação v5 — ADR-057).
- **HUD (ADR-058):** barra superior (recursos com ícone, população em vermelho quando cheia, emblema + era, botão da árvore tecnológica,
  relógio, menu); minimapa isométrico (terreno dos dados, edifícios e unidades na cor de equipa, retângulo da câmara, clique/arrastar,
  pings); botão de aldeões inativos; painel de seleção (retrato ×2, PV, construção, *chips* de atributos, estado; grupo com 16 retratos);
  grelha 5×3 com atalhos Q…B (ordens de aldeão e militares — Mover/Atacar com modo de alvo —, página de construção com emblemas,
  treino/investigação com custo efetivo, tempo e motivo), fila com progresso; árvore tecnológica com ícones por tecnologia e era;
  notificações com ícone; ferramentas de debug numa camada oculta (F10). `HudEvents` tira a apresentação de eventos da sessão.
- **Feedback e animação:** `UIAnim` (aparecer, *pop*, abanão que acaba sempre no repouso, clarão), textos flutuantes no mundo (`+N` com o
  ícone do recurso nas entregas — novo evento `resources_deposited` —, unidade treinada, edifício concluído, tecnologia), números de
  recursos a piscar, população a abanar quando enche, clarão ao premir um slot, slot desativado que se explica, "Recursos insuficientes"
  como motivo, faixa "Uma nova era", alerta de ataque com ping, transições dos ecrãs, retrato e título do ecrã final com *pop*.
- **Sem provisórios:** `placeholder_match_hud` e `selection_panel.tscn` removidos; os botões "[Teste]" vitória/derrota só existem na camada
  F10 de debug.
- **Desempenho (antes/depois):** *chips* da seleção só reconstruídos quando mudam, variação de tema e imagens dos slots só reatribuídas
  quando mudam, *tooltip* do retrato não calculado na vista de grupo; minimapa repinta só as células dos objetos alterados.

**Ficheiros criados/alterados:** 195 ficheiros (+8592 / −956) desde `296b106` (fim da F1★f): 88 novos, 5 removidos. Novos:
`tools/generate_ui_art.{sh,gd}` + `tools/ui_art/`, `assets/ui/*` (fonte, atlas, índices, fundo, logótipo), `ui/themes/old_world_theme.tres`,
`scripts/presentation/{ui_skin,ui_theme_builder,floating_texts}.gd`, `ui/scripts/widgets/*` (10), `ui/scripts/screens/*`,
`ui/scripts/match_hud.gd`, `scripts/world/match_stats.gd`, `scripts/app/{hud_events,world_feedback,ui_capture}.gd`, testes em
`tests/unit/ui/` (4 ficheiros), `test_ui_art.gd`, `test_match_stats.gd`, `tests/performance/bench_hud.gd`. Dados: `icon` em 35 tecnologias,
3 eras e 15 edifícios. Maior script novo: `command_panel.gd` 371 linhas (T-38).

**Testes:** `tests/tools/run_tests.sh` → 69 scripts, **482/482** testes, 8895 asserções, 102,4 s (F1★f: 437). Novos: arte de UI
(determinismo, cobertura da fonte, atlas), estatísticas (contagens, linha temporal, round-trip, migração v4 → v5), ecrãs (configuração,
cartões, ficha, relatório final), HUD (slots/atalhos, construção, fila, tooltips, minimapa incl. repintura por objeto, notificações,
grupos, alertas, ícones de dados), feedback (9) e layout nas 4 resoluções; cenário de economia verifica `resources_deposited`;
smoke com passo de HUD (67 verificações). Teste instável corrigido: espera por ticks com `wait_until` em vez de frames fixos.
**Consola Godot:** `tests/tools/check_console.sh` → import, lint, testes e smoke "all clean" (0 ERROR/WARNING). Lint: 0 violações.

**Métricas** (`bench_hud.gd`, headless, mapa 96², 100 aldeões; "antes" = HUD provisório em `9db03a2`, mesmo script):

| Refresh do HUD (4×/s) | Antes (ms) | F8 inicial (ms) | F8 final (ms) |
|---|---|---|---|
| Nada selecionado | 0,010 | 0,022 | 0,021 |
| 1 aldeão | 0,028 | 0,376 | 0,057 |
| 100 aldeões | 0,132 | 0,365 | 0,224 |
| Paço da Vila + fila de 5 | 0,101 | 0,541 | 0,204 |
| Minimapa: reconstrução 96² | — | 5,9 (até 1×/s ao abater árvores) | 5,9 só ao ligar o mundo |
| Minimapa: por objeto alterado | — | — | 0,010 |

O HUD final faz mais (retratos, *chips*, minimapa, *tooltips* ricos) e custa ≤ 0,22 ms por refresh (≈ 1,3% de um frame de 16,7 ms,
4 vezes por segundo). Frame com o HUD em xvfb: 5,4 ms (antes 7,9) — renderização por software, não significativo.
Evento `resources_deposited`: `bench_economy` (1200 ticks, 500 aldeões) com e sem o evento dentro da mesma dispersão (6,9–8,3 ms/tick
em corridas repetidas); custo não mensurável.
**Evidência visual:** `tools/capture_world.sh <dir> 1280x720 1920x1080 2560x1440 3840x2160 -- --capture-ui` → 14 capturas por resolução
(menu, configuração, partida, aldeões, página de construção, Paço a treinar, uma unidade, feedback a meio, árvore tecnológica, F10,
pausa, opções, partida aos 9 min, ecrã final), sem erros na consola; revistas a 1080p e por amostragem nas outras.

**Decisões (ADR/D/T):** ADR-056 (escala inteira, fonte e pele próprias geradas), ADR-057 (`MatchStats` no `World`, v5), ADR-058 (HUD em
código, eventos apresentados pela app, `resources_deposited`, F10, minimapa incremental). Dívida nova: T-35 (minimapa sem nevoeiro), T-36
(textos flutuantes à escala automática), T-37 (atalhos fixos), T-38 (scripts de UI/app > 300 linhas). Propriedade intelectual: layout
de género (barra de recursos, grelha de ordens, minimapa) com molduras, ícones, fonte e estilo próprios; nenhum nome novo de unidade,
edifício ou tecnologia.

**Limitações e riscos:**
- Minimapa mostra tudo (sem nevoeiro, T-35) — dá informação que a vista do mundo também ainda dá.
- Atalhos fixos (T-37) e escala dos textos flutuantes independente da opção manual (T-36).
- Tempos de frame reais por medir em hardware com GPU (só xvfb/software aqui).
- Sem áudio de interface (fora do âmbito do brief).

**Próximo passo proposto:** aprovação da F1★g; depois, segundo o ROADMAP, fechar M1/M2 — `Vision` por jogador (nevoeiro no mundo e no
minimapa, T-35) e estabilização do MVP (F10) são os candidatos de maior retorno.
**Aprovação:** brief "Fase 8 — Visual Identity & UI" do utilizador (vale como aprovação de início); fecho aguarda aprovação.

---

## 2026-12-08 — F1★f Inteligência artificial (brief "Fase 7 — RTS Artificial Intelligence")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ a F1★e continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** uma IA que joga uma partida completa — recolhe, gere aldeões, constrói, expande a economia, investiga, recruta, defende,
explora, identifica ameaças, organiza ataques, ataca estruturas e adapta a estratégia — com três dificuldades (Fácil, Normal, Difícil)
que mudam o comportamento, o planeamento e a eficiência sem recursos nem vantagens injustas; estados estratégicos Desenvolvimento,
Expansão, Defesa, Preparação militar, Ataque e Recuperação; sem ciclos de decisão inúteis nem CPU excessiva; partidas completas
testadas e métricas recolhidas. Mapeamento no ROADMAP: IA da F8 (M2) antecipada; vitória por eliminação da F9 (parcial).

**Âmbito executado:**
- **Perfis em dados:** `AIProfileDef` (ritmo de decisão, APM, profundidade de planeamento, metas de aldeões, pesos de recolha,
  tecnologias, exército, ataque, micro, batedor, adaptação) e `BuildOrderDef`/`BuildOrderStep` (aberturas) para os três níveis em
  `data/ai_profiles/` e `data/build_orders/`. Nenhum `if difficulty ==` no código; todos os níveis pagam os mesmos custos (ADR-055).
- **IA (`scripts/ai/`, simulação pura, só `Command`s — ADR-049/050):** `AIPlayer` (orquestra, regista o motivo de cada decisão),
  `AIStrategy` (FSM pura com histerese, 6 estados), `AIKnowledge` (perceção pela visão do jogador IA, sectores explorados, memória de
  edifícios, catálogo de recursos, palpite da base inimiga por simetria — ADR-052), `AICensus`, `AICommandBudget` (APM),
  `AIEconomy`/`AISources` (distribuição de recolhedores, caça, quintas, bloqueio de fontes/presas inalcançáveis), `AIBuilder`/
  `AIBasePlanner` (lista de desejos com prioridades, colocação em anéis com corredores livres), `AIMilitary`/`AIArmyComposer`
  (treino com counters, defesa, ataques em grupos, foco de fogo, recuo de feridos), `AIScout` (exploração e caça do inimigo no fim),
  `AIMetrics`.
- **Vitória:** `VictorySystem` (eliminação: sem unidades nem edifícios), derivado do mundo (ADR-053).
- **Integração:** a IA corre em `MatchSimulation.step` antes do `world.tick()` (ADR-050); `MatchStart`/`SessionStart` e `--ai=<nível>`
  (ADR-054); dificuldade no menu principal; estado da IA nas estatísticas do HUD; gravação com a chave `ai` opcional e o RNG em texto
  (ADR-051).
- **Ferramentas:** soak IA vs IA (`tests/ai_soak/run_ai_matches.gd`, falha com IA parada), `tests/performance/bench_ai.gd`,
  capturas `--capture-ai` (`AICapture`: base da IA aos 10 min, ataque dela ao jogador parado aos 21 min).
- **Correções desta reta final (com regressão):** presa inalcançável que esgotava o orçamento de ações (semente 16) → ignorada 120 s
  sem consultar regiões; `AIBasePlanner` que esgotava o orçamento nos anéis interiores cheios ("no room" durante minutos) → só contam
  as verificações completas; requisito da Era IV (edifício da Era III) ausente da lista da IA → oficina de cerco incluída e uma
  EXPANSION sem investigação em 240 s passa a MILITARY_PREP com a era em espera 300 s; estado de `AISources` gravado.

**Ficheiros criados/alterados:** 99 ficheiros (+4809 / −117 linhas) desde `b2115e0` (fim da F1★e), dos quais 68 novos:
`scripts/ai/*` (15), `scripts/victory/victory_system.gd`, `scripts/defs/{ai_profile_def,build_order_def,build_order_step}.gd`,
`scripts/app/{match_start,session_start,ai_capture}.gd`, `data/ai_profiles/*`, `data/build_orders/*`, testes em `tests/unit/ai/`,
`tests/unit/victory/`, `tests/scenario/ai/`, `tests/ai_soak/`, `tests/performance/bench_ai.gd`. Alterados: `match_simulation`,
`game_session`, `world_capture`, menu principal, traduções e a documentação (AI.md, TECHNICAL_ARCHITECTURE, GDD, ROADMAP,
GAME_BALANCE, TESTING_STRATEGY, README, CLAUDE.md). Maior script da IA: `ai_builder.gd` 358 linhas (≤ 400; T-34).

**Testes:** `tests/tools/run_tests.sh` → 63 scripts, **437/437** testes, 7658 asserções, 96,7 s. Novos: perfis (validade, conteúdo
existente, ordenação das dificuldades, requisitos de edifícios das eras), FSM (13 testes de transições, histerese e era em espera),
orçamento de comandos, conhecimento (nevoeiro, ameaças, memória, round-trip), planeador de base, vitória, argumentos `--ai`; cenários:
economia do Normal aos 15 min, presa inalcançável (semente 16), incursão → DEFENSE → retoma, Difícil vence o Fácil destruindo
edifícios, determinismo + gravar/carregar com IAs, dados sem IA.
**Consola Godot:** `tests/tools/check_console.sh` → import, lint, testes e smoke "all clean" (0 ERROR/WARNING). Lint de dependências:
0 violações.

**Métricas — soak oficial** (Normal vs Normal, 20 × 25 min, continental 96², sementes 1–20; 0 partidas falhadas, 0 IAs paradas):

| Métrica | Meta (AI.md §8) | Resultado |
|---|---|---|
| Erros / IAs paradas | 0 / 0 | 0 / 0 ✅ |
| Recusas de comandos | < 2% | ≤ 0,3% ✅ |
| Era II | 9–13 min | 40/40; 12:00–15:57, mediana 13:18; 12/40 dentro ⚠️ |
| Aldeões aos 12 min | ≥ 25 | 22–25, média 23,7; 2/40 ≥ 25 ❌ |
| 1.º ataque | < 16 min | 25/40 atacam; 15:16–22:33, mediana 16:46; 6 < 16 min ❌ |
| CPU média | ≤ 1 ms/tick | 0,056 ms/tick ✅ |
| CPU p99 | ≤ 4 ms | mediana 3,87 ms, máx. 6,03; picos > 20 ms em 14/40 IAs (T-29) ⚠️ |

| Semente | Civs | IA | Era II | Aldeões @12 | 1.º ataque | Ataques (falhados) | Aldeões/exército final | Recusas | ms/tick | p99 | máx. |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | viking vs mongol | P1 | 13:27 | 23 | - | 0 (0) | 27 / 5 | 0.0% | 0.048 | 2.90 | 4.20 |
|  |  | P2 | 13:49 | 24 | - | 0 (0) | 12 / 3 | 0.2% | 0.049 | 2.75 | 4.74 |
| 2 | mongol vs chinese | P1 | 14:53 | 23 | 20:30 | 2 (1) | 34 / 20 | 0.0% | 0.051 | 3.81 | 5.95 |
|  |  | P2 | 13:21 | 23 | 17:32 | 1 (1) | 34 / 3 | 0.0% | 0.051 | 3.45 | 6.63 |
| 3 | chinese vs byzantine | P1 | 13:11 | 24 | 16:59 | 2 (2) | 34 / 11 | 0.0% | 0.055 | 4.27 | 34.28 |
|  |  | P2 | 15:57 | 22 | - | 0 (0) | 33 / 1 | 0.0% | 0.057 | 4.91 | 10.28 |
| 4 | byzantine vs viking | P1 | 14:43 | 24 | 17:03 | 1 (1) | 12 / 1 | 0.0% | 0.052 | 3.24 | 7.66 |
|  |  | P2 | 13:33 | 24 | 17:23 | 2 (1) | 34 / 5 | 0.0% | 0.058 | 3.92 | 8.35 |
| 5 | viking vs mongol | P1 | 13:39 | 24 | 17:12 | 3 (2) | 34 / 15 | 0.0% | 0.058 | 5.11 | 26.74 |
|  |  | P2 | 13:06 | 24 | 16:47 | 2 (1) | 34 / 7 | 0.0% | 0.053 | 4.22 | 6.63 |
| 6 | mongol vs chinese | P1 | 12:00 | 23 | 15:27 | 3 (2) | 34 / 17 | 0.0% | 0.059 | 3.62 | 28.11 |
|  |  | P2 | 13:07 | 25 | 17:55 | 2 (2) | 34 / 12 | 0.0% | 0.058 | 4.17 | 5.90 |
| 7 | chinese vs byzantine | P1 | 14:00 | 24 | - | 0 (0) | 34 / 11 | 0.0% | 0.053 | 4.32 | 5.78 |
|  |  | P2 | 12:27 | 24 | 16:26 | 1 (1) | 34 / 6 | 0.0% | 0.054 | 4.69 | 9.24 |
| 8 | byzantine vs viking | P1 | 13:18 | 24 | 16:23 | 2 (2) | 34 / 25 | 0.0% | 0.058 | 4.64 | 26.60 |
|  |  | P2 | 13:19 | 24 | - | 0 (0) | 27 / 6 | 0.0% | 0.053 | 3.68 | 6.65 |
| 9 | viking vs mongol | P1 | 15:41 | 22 | - | 0 (0) | 19 / 1 | 0.0% | 0.055 | 4.13 | 6.93 |
|  |  | P2 | 12:17 | 24 | 15:16 | 1 (0) | 34 / 52 | 0.0% | 0.066 | 3.66 | 27.91 |
| 10 | mongol vs chinese | P1 | 13:17 | 24 | 16:24 | 2 (2) | 34 / 19 | 0.0% | 0.058 | 4.51 | 30.39 |
|  |  | P2 | 13:34 | 23 | - | 0 (0) | 34 / 4 | 0.0% | 0.048 | 3.37 | 5.88 |
| 11 | chinese vs byzantine | P1 | 13:11 | 24 | - | 0 (0) | 8 / 2 | 0.0% | 0.054 | 3.33 | 7.18 |
|  |  | P2 | 12:23 | 24 | 15:40 | 2 (2) | 34 / 44 | 0.0% | 0.065 | 4.94 | 27.77 |
| 12 | byzantine vs viking | P1 | 14:08 | 22 | 18:22 | 1 (1) | 2 / 0 | 0.3% | 0.052 | 3.09 | 5.54 |
|  |  | P2 | 12:59 | 24 | 15:41 | 2 (1) | 34 / 47 | 0.0% | 0.065 | 4.53 | 35.41 |
| 13 | viking vs mongol | P1 | 13:03 | 24 | - | 0 (0) | 3 / 1 | 0.0% | 0.050 | 2.29 | 4.05 |
|  |  | P2 | 12:20 | 24 | 15:51 | 2 (1) | 34 / 27 | 0.0% | 0.065 | 6.03 | 11.31 |
| 14 | mongol vs chinese | P1 | 13:13 | 25 | 16:31 | 2 (2) | 34 / 12 | 0.0% | 0.057 | 3.81 | 27.47 |
|  |  | P2 | 15:41 | 23 | - | 0 (0) | 29 / 5 | 0.0% | 0.055 | 3.29 | 6.05 |
| 15 | chinese vs byzantine | P1 | 12:48 | 24 | 16:10 | 1 (1) | 33 / 6 | 0.0% | 0.062 | 3.14 | 26.02 |
|  |  | P2 | 14:06 | 24 | - | 0 (0) | 16 / 12 | 0.0% | 0.052 | 3.09 | 7.73 |
| 16 | byzantine vs viking | P1 | 14:25 | 24 | - | 0 (0) | 27 / 12 | 0.0% | 0.050 | 4.01 | 8.88 |
|  |  | P2 | 13:46 | 23 | 16:46 | 2 (2) | 34 / 16 | 0.0% | 0.056 | 4.26 | 26.83 |
| 17 | viking vs mongol | P1 | 12:16 | 24 | 16:08 | 2 (2) | 34 / 10 | 0.0% | 0.059 | 4.63 | 5.96 |
|  |  | P2 | 12:41 | 24 | 22:33 | 1 (1) | 39 / 15 | 0.0% | 0.060 | 4.52 | 6.69 |
| 18 | mongol vs chinese | P1 | 12:47 | 24 | - | 0 (0) | 15 / 1 | 0.0% | 0.051 | 1.88 | 3.71 |
|  |  | P2 | 14:08 | 24 | 17:53 | 1 (0) | 34 / 23 | 0.0% | 0.066 | 3.43 | 28.19 |
| 19 | chinese vs byzantine | P1 | 14:13 | 23 | - | 0 (0) | 34 / 6 | 0.0% | 0.055 | 3.73 | 5.89 |
|  |  | P2 | 12:38 | 24 | 17:19 | 3 (2) | 34 / 19 | 0.0% | 0.065 | 5.04 | 25.99 |
| 20 | byzantine vs viking | P1 | 13:39 | 23 | - | 0 (0) | 3 / 0 | 0.0% | 0.049 | 2.83 | 5.98 |
|  |  | P2 | 13:00 | 24 | 15:30 | 2 (1) | 34 / 46 | 0.0% | 0.064 | 4.74 | 26.64 |

**Antes/depois (desempenho):** p99 da atualização 7,6 → ~3,5 ms com o catálogo de recursos (procura de fontes sem varrer o mapa);
filtro de região na caça (correção da semente 16) subiu o p99 mediano para 4,47 ms e os picos > 20 ms para 28/40 IAs → trocado pelo
bloqueio da presa: 3,87 ms e 14/40.
**Benchmark** (`bench_ai.gd`, 20 min, semente 1, o nível contra si próprio): Fácil 0,012 / Normal 0,045 / Difícil 0,099 ms/tick;
p99 3,52 / 3,15 / 3,47 ms; peso das 2 IAs no tick 4,0 / 12,8 / 22,3%; atualizações/s 0,33 / 1,20 / 2,77.
**Difícil vs Fácil** (50 min, sementes 1–4 com os dois lados): antes das correções finais 2 vitórias, 1 derrota, 5 empates; depois
3 vitórias, 4 partidas dominadas (Fácil com 0–12 aldeões), 1 derrota (semente 4 a partir da posição 1).
**Evidência visual:** `tools/capture_world.sh <dir> 1280x720 1920x1080 2560x1440 3840x2160 -- --map-template=continental
--map-size=96 --map-seed=1 --capture-ai` → base da IA aos 10 min (z1, z2) e ataque de lanceiros da IA ao Paço do jogador aos 21 min,
nas 4 resoluções, sem erros na consola.

**Decisões (ADR/D/T):** ADR-049 (grafo da IA e FSM), ADR-050 (IA antes do tick, orçamento de ações), ADR-051 (chave `ai` opcional na
gravação, RNG em texto), ADR-052 (perceção por sectores, palpite por simetria), ADR-053 (VictorySystem derivado), ADR-054
(MatchStart/SessionStart/`--ai`), ADR-055 (dificuldade sem vantagens). Dívida nova: T-29 (reconstrução do RegionMap), T-30 (equidade
das posições), T-31 (aldeão encurralado), T-32 (ritmo do Normal), T-33 (espaço de construção), T-34 (scripts da IA > 300 linhas).
Propriedade intelectual: nenhum nome novo de unidade, edifício ou tecnologia nesta fase (níveis "Fácil/Normal/Difícil" e estados são
descritivos).

**Limitações e riscos:**
- Metas de ritmo do Normal falhadas (aldeões aos 12 min, 1.º ataque) ou parciais (Era II) — T-32; sem bónus por regra, a abertura e
  os tempos de recolha precisam de afinação com o balanceamento do M4, ou as metas devem ser revistas.
- Desequilíbrio de posições iniciais (T-30): o Difícil ainda perde a semente 4 a partir da posição 1.
- Picos de CPU > 20 ms quando a IA paga a reconstrução do `RegionMap` (T-29).
- Aldeão encurralado impede a vitória por eliminação (T-31); partidas dominadas podem chegar empatadas ao limite de tempo.
- Sem muralhas/torres/comércio/segundo Paço nem diretivas de campanha (sistemas ainda inexistentes).

**Próximo passo proposto:** aprovação da F1★f; depois, segundo o ROADMAP, fechar M1/M2 (T-29 incremental e T-30 com a configuração de
partida são os candidatos de maior retorno).
**Aprovação:** brief "Fase 7 — RTS Artificial Intelligence" do utilizador (vale como aprovação de início); fecho aguarda aprovação.

---

## 2026-12-07 — F1★e Civilizações e tecnologia (brief "Fase 6 — Civilizations & Technology")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ a F1★d continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** as quatro civilizações iniciais (Bizantina, Viking, Mongol, Chinesa), cada uma com dados próprios, bónus económicos e
militares, edifício característico, unidade exclusiva, árvore tecnológica e identidade visual; as quatro eras (Fundação, Expansão,
Império, Hegemonia); investigação com custos, tempos e pré-requisitos; todos os dados fora do código; testes dos bónus de cada
civilização e regressão de balanceamento. Mapeamento no ROADMAP: eras/tecnologias e civilizações do M3/M4, antecipadas.

**Âmbito executado:**
- **Dados (`data/`):** 4 `CivilizationDef` (3–4 bónus como `ModifierDef`/`EffectDef`, 1 unidade e 1 edifício exclusivos, 2 tecnologias
  exclusivas, 2 lacunas, arquitetura e cor de destaque); 3 `AgeDef`; 34 `TechDef` (7 económicas, 10 da forja, 10 melhorias de linha,
  8 exclusivas — ver GAME_BALANCE §2.4, §3.2, §7); 14 unidades novas (10 melhorias + 4 exclusivas); 5 edifícios novos (Forja, Hipódromo,
  Salão do Jarl, Ordu, Academia Hanlin); `age` em todas as unidades/edifícios do roster; 145 chaves de tradução PT/EN.
- **Simulação (pura):** `ModifierMath` (combinação SET/ADD/MUL independente da ordem — ADR-040), `PlayerStats` (defs efetivas por
  jogador) e `PlayerProgress` (re-apontar unidades, edifícios e filas; melhorias mantêm o dano sofrido), `TechTree` (o que o jogador pode
  treinar/construir/investigar agora, com o primeiro motivo de recusa), `ResearchCommand` + `ResearchOrderHandler` (custo efetivo pago ao
  enfileirar, `paid` por item) e `ResearchSystem` (passo 2 do tick, fila partilhada com o treino — ADR-041; eras como tecnologias —
  ADR-042). Catálogo fechado de efeitos `PLUNDER` (saque viking no `CombatResolver`) e `UPGRADE_UNIT`; campos novos `gather_bonus`,
  `low_hp_attack_bonus` (fúria), `work_rate`, `counts_for_age` (ADR-045). Os handlers de treino e construção passam a validar era,
  civilização e lacunas pelo `TechTree` e a cobrar o custo efetivo. `World` v4 (civ, era, investigadas, `paid`) com migração v3 → v4 e
  `WorldCodec` separado (ADR-043); fixture real `world_v3.json`.
- **Interface:** escolha da civilização própria e do adversário no menu (e `--civ=` / `--enemy-civ=`); painel "civ · era" e botão
  **Árvore tecnológica** (lema, bónus, exclusivos, lacunas, tecnologias por era); botões de investigação e de treino/construção com custo
  efetivo e tempo, desativados com o motivo no tooltip; fila com unidades e tecnologias; mensagens de tecnologia, nova era e saque.
- **Identidade visual:** um atlas de edifícios por arquitetura (cúpula bizantina, empena nórdica, tenda da estepe, pagode chinês) derivado
  dos dados (ADR-047); 4 atlas de unidades exclusivas; `WorldCapture` com a vitrine das quatro civilizações, a árvore e a investigação.
- **Regressão de balanceamento:** `BalanceSnapshot` + fotografia dourada `tests/fixtures/balance/balance_snapshot.json` (todos os números
  efetivos × 5 civ. × base/completa + cenários de economia e batalha) e ferramenta de atualização explícita (ADR-048).
- **Bugs anteriores corrigidos (regressão incluída):**
  - smoke dependente da semente (F5): com a semente 714433 o exército de teste nascia noutra região de navegação e a batalha não acontecia
    (reproduzido no commit da F5) → célula de nascimento na região dos aldeões e ciclo de batalha até aos primeiros corpos; verificado em 14 sementes;
  - barra superior a transbordar a 1280×720 (já na F5: "Comida"/"Madeira" e "Forçar derrota" fora do ecrã) → rótulos de debug e do
    tempo encurtados; civ/era e árvore num painel próprio no canto superior direito;
  - captura de produção da F5 tentava treinar Lanceiros na Fundação (agora recusado pela era) → treina Peões.

**Ficheiros criados/alterados:** ~200 ficheiros (127 novos, 71 alterados; ≈ +5 500 linhas) nos commits `feat(F6)`, `data(F6)`, `art(F6)`,
`test(F6)` e `docs(F6)`. Novos: `scripts/defs/{civilization,tech,age,modifier,effect}_def.gd`, `modifier_math.gd`;
`scripts/world/{player_stats,player_progress,tech_tree,world_codec}.gd`; `scripts/technology/{research_order_handler,research_system}.gd`;
`scripts/commands/research_command.gd`; `ui/scripts/{tech_texts,tech_tree_panel}.gd`; `scripts/tools/architecture_art.gd`;
`scripts/app/civ_capture.gd`; `docs/systems/CIVILIZATIONS.md`. Maior script: `world.gd` 398 linhas (≤ 400; a leitura/escrita saiu
para `WorldCodec`).

**Testes:**
- `tests/tools/run_tests.sh` → **394/394** verdes, 7 292 asserções, 56 ficheiros, ~33 s (F1★d: 346).
- Novos: `test_modifier_math` (6), `test_tech_data` (7), `test_world_v4` (round-trip, recusas, gravação v3 real), `test_research` (10),
  `test_civilizations` (11 — cada bónus com valores exatos e só para o dono, ouro ×1,1 medido, aldeão chinês 348 vs 400 ticks, saque,
  fúria, `work_rate`), `test_balance_regression` (3), `test_research_session` (5, cena real) e atlas por arquitetura no `test_placeholder_art`.
  A regressão foi verificada contra uma mudança deliberada (madeira viking 1,1 → 1,12): falha com o caminho exato.
- Smoke em jogo: **57** verificações (52 → 57; civ e era mostradas, investigação pelo painel com o bónus aplicado).

**Consola Godot:** `check_console.sh` → import, lint (**0 violações**), testes e smoke limpos. Capturas nas 4 resoluções sem avisos
(único aviso fora do gate: "V-Sync não suportado" do llvmpipe).

**Métricas:**

| Medida | F1★d | F1★e |
|---|---|---|
| `bench_combat` 500 unidades — tick médio / p95 | 8,29 / 11,51 ms | 7,77 / 9,76 ms (ruído; sem regressão) |
| `bench_combat` 250 — p95 | 4,93 ms | 3,65 ms |
| `bench_economy` recolha 500 — tick médio / p95 | (F1★c: 6,50 / 10,32 ms) | 7,80 / 11,30 ms (diferença vem do `CombatSystem` da F5, 1,15 ms; `ResearchSystem` 0,04 ms) |
| `refresh_player` (Bizantinos + Forja) com 0 / 500 unidades | — | 0,84 / 1,59 ms por evento |
| `BalanceSnapshot.build()` | — | ≈ 2,7 s |

QA visual: `tools/capture_world.sh /tmp/shots 1280x720 1920x1080 2560x1440 3840x2160 -- --map-template=test_pattern --map-size=80 --map-seed=1`
(80²: em 48² não há espaço para a batalha nem para a vitrine das civilizações).

**Decisões (ADR/D/T):** ADR-040 (defs efetivas por jogador), ADR-041 (investigação na fila do edifício), ADR-042 (eras como tecnologias),
ADR-043 (World v4), ADR-044 (localização dos módulos), ADR-045 (catálogo de efeitos), ADR-046 (UI sem `technology`), ADR-047 (arte por
arquitetura), ADR-048 (fotografia de balanceamento). Novos T-24 a T-28. Adaptações ao GDD §8 em CIVILIZATIONS §8 (unidades especiais
adiadas, bónus de muralhas/torres por tag ou trocados, Ji corpo a corpo, Hegemonia com 1 edifício).

**Limitações e riscos:**
- Unidades especiais (Toxotes, Escaldo, Mensageiro do Yam, Bombarda Trovão) adiadas para o M4; sem muralhas, torres, Castelo, Mercado
  nem Universidade — vários bónus do GDD foram adaptados (CIVILIZATIONS §8).
- Balanceamento provisório: o Cavaleiro sem tecnologias vence de igual custo todas as unidades exclusivas exceto o Ji (GAME_BALANCE §9).
  A fotografia fixa estes números; afinar é trabalho explícito do M4.
- Sem IA: o adversário tem civilização mas não investiga nem treina.
- Atlas por arquitetura ≈ 10 MB de VRAM cada (T-24); `MapRequest` guarda as civilizações até haver `MatchRequest` (T-25); mudar de
  civilização a meio não volta a pintar edifícios (T-26).
- `world.gd` a 398 linhas: a próxima adição tem de sair para um colaborador.
- Nomes a confirmar pelo utilizador (IP):
  - *Hipódromo* e *Onagro* são termos históricos, mas surgem em jogos do género;
  - *Academia Hanlin* (instituição histórica) e *Salão do Jarl* são descritivos; *Ulfhednar* e *Escutato/Skoutatos* são termos históricos;
  - o EN *Jinete* (Ginete) e as tecnologias foram renomeados para evitar nomes de outros jogos (Pit Saw, Mouldboard Plough,
    Three-Field System, Carrying Yokes, Crucible Steel, Water-powered Bellows, Armour-piercing Heads, Liquid Fire, Hyperpyron Coinage,
    Keju Examinations, Wujing Formulas);
  - o **conjunto** das quatro civilizações (Bizantinos, Vikings, Mongóis, Chineses) coincide com civilizações de *Age of Empires II* —
    os bónus, exclusivos e lacunas são próprios, mas a escolha vem do brief e deve ser confirmada.

**Próximo passo proposto:** aprovação de F1★–F1★e; depois a fase seguinte do brief (provavelmente IA ou fluxo de partida/vitória),
com a IA a investigar e a escolher civilização por dados.

**Aprovação:** pendente.

---

## 2026-12-07 — F1★d Sistema militar e combate (brief "Fase 5 — Military System & Combat")
**Estado:** Em revisão (aguarda aprovação explícita). F1★, F1★b e F1★c continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** sistema militar — infantaria, arqueiros, cavalaria e cerco; Quartel, Campo de tiro, Estábulo e Oficina de cerco; produção com
filas, custos e tempos; HP, ataque corpo a corpo e à distância, armadura, dano, alcance, recarga, estados de combate, aquisição de alvos,
perseguição, recuo, morte e remoção, destruição de edifícios; vantagens entre categorias; informação da unidade na interface; combate
legível com vários confrontos. **Sem IA estratégica.** Mapeamento no ROADMAP: F6 (produção) e F7 (combate) do MVP, adaptadas ao brief.

**Âmbito executado:**
- **Dados:** 8 `UnitDef` militares (Peão, Lanceiro, Arqueiro, Dardeiro, Batedor, Cavaleiro, Aríete, Catapulta) com ataque, armadura
  corpo a corpo/distância, alcance mínimo e máximo, recarga, *windup*, visão, bónus por classe e área; 4 `BuildingDef` de produção com
  `trains`; `GameRules` com fila máxima (5), trela (8 células) e cadência de aquisição. 9 pares de vantagem (GAME_BALANCE §4).
- **Simulação (pura):** `CombatState` por entidade (alvo, ordem, recarga, *windup*, recuo, regresso), `DamageCalculator`
  (`max(1, ataque − armadura) + bónus`), `TargetFinder` por `SpatialGrid` com prioridades (ADR-032), `CombatSystem` (perseguição,
  golpe, projéteis de alvo único e de área — ADR-030, golpes simultâneos — ADR-031, trela e recuo — ADR-033, morte, remoção e destruição
  de edifícios — ADR-036), `ProductionSystem` (fila, custo ao enfileirar, cancelamento com reembolso total, bloqueio por população, saída
  e ponto de reunião — ADR-035). Comandos `Attack`, `Retreat`, `TrainUnit`, `CancelTrain`, `SetRallyPoint`. Nova ordem do tick (ADR-034);
  `World` v3 com migração v2 → v3 e fixture `world_v2.json` (ADR-037).
- **Interface:** clique direito contextual ataca unidades/edifícios inimigos; `R`/botão Recuar; painel de produção (treino com custo e
  tempo, fila com progresso, clique cancela); clique direito com edifício de produção = ponto de reunião; painel de seleção com HP,
  ataque, armadura, alcance, estado e alvo (composição para grupos); botões de debug de exércitos e recursos.
- **Legibilidade:** cor de equipa por shader de paleta (ADR-038); barras de HP só para selecionados e atingidos (3 s); setas e pedras
  em arco; marca do alvo (linhas só até 4 selecionados); flash de impacto, investida de 3 px, corpos que desvanecem em 3 s, entulho de
  edifícios e marca de impacto de área — tudo dirigido por eventos da simulação (ADR-039).
- **Arte provisória gerada por código (ADR-018):** 8 atlas de unidades militares (com azul de equipa) e 4 edifícios de produção × 4 etapas.
- **QA visual:** `WorldCapture` ganhou duelo, batalha de 2×16 e ponto de reunião, a 1280×720, 1920×1080, 2560×1440 e 3840×2160.

**Ficheiros criados/alterados:** ~150 ficheiros (93 novos) nos commits `feat(F5)` ×2, `test(F5)` ×2, `art(F5)`, `perf(F5)` e `docs(F5)`
(+~5 200 linhas). Novos módulos `scripts/combat/` e `scripts/production/`; `scripts/presentation/{team_colours,combat_overlay}.gd`;
`assets/shaders/team_colour.gdshader`; `scripts/tools/military_placeholder_art.gd`; `tests/fixtures/combat_fixture.gd`.
Maior script: `world.gd` (366 linhas, ≤ 400); `selection_controller.gd` 353.

**Testes:**
- `tests/tools/run_tests.sh` → **346/346** verdes, 5 969 asserções, 49 ficheiros, ~16 s (F1★c: 283).
- Novos: `test_damage_calculator`, `test_target_finder`, `test_combat_state` (round-trip), `test_production` (fila, custos, reembolso,
  população, reunião), cenários `test_combat_behaviour` (estados, perseguição, trela, recuo, recarga, alcance mínimo),
  `test_counters` (os 9 pares, com dados reais), `test_battles_and_destruction` (grupos 20 contra 20 mistos, colisões sem sobreposição, destruição,
  gravar/carregar a meio da batalha, determinismo), compatibilidade de gravação v2 → v3, `test_combat_orders`, `test_combat_visuals`,
  integração `test_combat_session` (ataque e alvo, feedback, treino/cancelamento/reunião, recuo) e atlas militares no `test_placeholder_art`.
- Smoke em jogo: **52** verificações (48 → 52; inclui exércitos de 6 contra 6 por clique direito, baixas e corpos).
- Bug encontrado e corrigido: erro de parse no smoke (`Variant` passado a `bool`) que o `run_tests` não carregava — só o `--check-only` o mostrou.

**Consola Godot:** `check_console.sh` → import, lint (**0 violações**), testes e smoke limpos.

**Métricas:**

`bench_combat.gd` (dois exércitos mistos, mapa 128², 1200 ticks, headless):

| Unidades | Tick médio | p95 | máx | `CombatSystem` | Pico de projéteis | Mortes | Orçamento p95 (§12) |
|---|---|---|---|---|---|---|---|
| 100 | 0,73 ms | 1,29 ms | 6,3 ms | 0,45 ms | 12 | 80 | 5 ms ✔ |
| 200 | 2,11 ms | 3,15 ms | 15,9 ms | 1,34 ms | 13 | 106 | — |
| 250 | 3,15 ms | 4,93 ms | 13,9 ms | 2,08 ms | 18 | 121 | 8 ms ✔ |
| 500 | 8,29 ms | 11,51 ms | 24,8 ms | 5,88 ms | 9 | 124 | 12 ms ✔ (margem curta) |

- 0 sobreposições de unidades em todas as corridas; `MovementSystem` a 500: 1,13 ms.
- Vistas (`bench_unit_view.gd`, refresh headless, mediana de 3): marcha de 500 antes/depois da camada de combate 1,24 → 1,34 ms (ruído,
  depois de otimizar `UnitLayer` — posição escrita uma vez, `modulate` só quando há flash — e redesenhar o `CombatOverlay` só quando
  tem conteúdo); batalha 100/250/500: 0,30 / ~0,65 / ~1,65 ms.
- Frame em xvfb/llvmpipe a 1920×1080 (batalha vs marcha): 100 → 27,0 / 25,2 ms; 250 → 37,8 / 30,3 ms; 500 → 49,5 / 40,4 ms (T-22).
- Escalonar os repedidos de caminho da perseguição foi medido sem ganho mensurável e alterava o desfecho da batalha → revertido.

**Decisões (ADR/D/T):** ADR-030 (projéteis), ADR-031 (golpes simultâneos), ADR-032 (prioridades de alvo), ADR-033 (trela e recuo),
ADR-034 (ordem do tick), ADR-035 (módulo Production), ADR-036 (dano de edifícios), ADR-037 (World v3), ADR-038 (cor de equipa por
shader), ADR-039 (feedback por eventos). T-04 e T-13 resolvidos; novos T-18 a T-23.

**Limitações e riscos:**
- p95 a 500 unidades em batalha (11,5 ms) perto do orçamento de 12 ms; aquisição ≈ 55% do `CombatSystem` (T-18); pico no primeiro tick (T-19).
- Sem posturas nem ataque-movimento (T-20); animações de ataque/morte provisórias (T-21); cerco ocupa 1 célula (T-23).
- Sem IA militar: o inimigo só reage (aquisição automática, trela); exércitos de teste via painel de debug.
- Sem tecnologias, formações, muralhas/torres nem nevoeiro; aldeões não lutam (caça continua sem combate — ADR-026).
- Frame de batalha em llvmpipe acima de 33 ms com 250+ unidades — medir em GPU real antes de otimizar o desenho.
- Nomes a confirmar pelo utilizador (IP): Peão, Lanceiro, Dardeiro, Batedor, Cavaleiro, Aríete, Catapulta, Quartel, Campo de tiro,
  Estábulo, Oficina de cerco são descritivos/históricos, mas vários coincidem com termos do género; os ids internos `militia`,
  `skirmisher`, `scout`, `barracks`, `archery_range`, `siege_workshop` espelham termos de *Age of Empires II*.

**Próximo passo proposto:** aprovação de F1★/F1★b/F1★c/F1★d; depois a fase seguinte do brief (tecnologias/eras ou IA), ou antes
consolidar o núcleo (F0.3: `DataRegistry`, `Rng`, `SpatialGrid` partilhado) e resolver T-18/T-19.

**Aprovação:** pendente.

---

## 2026-12-07 — F1★c Economia e construção (brief "Fase 4 — Economy & Construction")
**Estado:** Em revisão (aguarda aprovação explícita). F1★ e F1★b continuam em revisão; esta fase foi construída por cima delas.

**Objetivo:** sistema económico e de construção — quatro recursos com inventário por jogador, aldeões trabalhadores com ordens de recolha,
árvores/florestas, minas, fazendas, caça, transporte e depósito, custos, construção por etapas, validação de posicionamento, casas e limite
populacional, Paço da Vila e depósitos — com edifícios em dados, fluxos testados e sem valores negativos nem duplicação. **Sem combate nem IA.**
Mapeamento no ROADMAP: F4 + F5 do MVP antecipadas (sem Quartel), partes da F0.3 (`PlayerState`, `GameRules`, `BuildingDef`).

**Âmbito executado:**
- **Dados:** `GameRules` (`data/balance/game_rules.tres`), 6 `BuildingDef` (Paço da Vila, Casa, Moinho, Serração, Entreposto mineiro, Campo de cultivo),
  fontes (árvore com recurso, veio de ouro 2×2, pedreira 2×1, carcaça), veado (`harvest_obstacle`); aldeão com `carry_capacity` e `can_build`.
- **Estado (World, puro):** `ResourceStock` (atómico, limite, sem negativos), `PlayerState` (stock, população), `Building` (etapas, HP, reembolso),
  `Work` (tarefa, fase, carga), recursos restantes por fonte; `World` v2 com migração v1 (ADR-024, ADR-029).
- **Sistemas e comandos:** `EconomySystem` (recolha, admissão por `max_gatherers`, procura de vizinha, caça sem combate — ADR-026, depósito),
  `ConstructionSystem` (progresso `t = t_base × 3 / (n + 2)`, etapas, conclusão), `PopulationSystem`; `Gather`, `Deposit`, `PlaceBuilding`,
  `Build`, `CancelBuilding` com validação e razões de recusa; custo ao colocar e reembolso `floor` (ADR-025); nova ordem do tick (ADR-027).
- **Partida:** `MatchSetup` coloca o Paço da Vila concluído, 3 aldeões, ouro, pedra, árvores e 3 veados perto do jogador.
- **Interface:** barra de recursos e população; painel de comandos (Construir com lista e custos, Recolher, Parar, Cancelar construção com o
  reembolso); seleção e contorno de edifícios; fantasma de colocação com células verde/vermelho e sprite tingido; confirmar (Shift mantém),
  cancelar com clique direito ou Esc (sem abrir a pausa); clique direito contextual (`OrderResolver`); mensagens de recusa traduzidas;
  painel de seleção com tarefa, carga, etapa, HP, depósito e restante; aldeões a trabalhar virados para o alvo.
- **Arte provisória gerada por código (ADR-018):** 6 edifícios × 4 etapas (alicerces, estrutura, paredes, concluído, com adereços distintos),
  veio de ouro, pedreira, carcaça e atlas do veado. Edifícios no y-sort com fatias verticais (ADR-008); campos na camada `GroundObjects`.
- **Desempenho:** `tests/performance/bench_economy.gd` com decomposição por sistema; hot spot encontrado e corrigido (ver Métricas).
- **QA visual:** `WorldCapture` ganhou a sequência económica (início, edifícios por etapa com aldeões à frente e atrás, fantasma válido e
  inválido, fundação selecionada, recolha com HUD).

**Ficheiros criados/alterados:** 140 ficheiros (92 novos, 48 alterados; +5 297/−141 linhas) nos commits `feat(F4)`, `art(F4)` e `test(F4)`.
Novos módulos em `scripts/economy/`, `scripts/construction/`; `scripts/app/match_setup.gd`; `scripts/selection/{order_resolver,placement_mode}.gd`;
`scripts/presentation/{building_visuals,placement_ghost}.gd`; `ui/scripts/{resource_bar,command_panel}.gd`; `data/buildings/`, `data/balance/`;
`assets/placeholders/{buildings,deer}.png`; `tests/fixtures/saves/world_v1.json`. Maior script: `selection_controller.gd` (340 linhas, ≤ 400).

**Testes:**
- `tests/tools/run_tests.sh` → **283/283** verdes, 5 217 asserções, 39 ficheiros, ~9,9 s (F1★b: 204).
- Novos: `test_resource_stock`, `test_economy_state` (inclui gravação v1 real), `test_placement_rules` (uma por razão), `test_match_setup`,
  `test_order_resolver` (ordens contextuais, `PlacementMode`, seleção de edifício), cenários `test_economy_scenarios` (ciclo ±2%, esgotamento,
  caça, fazenda, limite por árvore, conservação em 3000 ticks, gravar/carregar a meio) e `test_construction_scenarios` (1–4 construtores,
  etapas, recusas, reembolso sem duplicação, despejo de unidades, população), integração `test_economy_session` (11 fluxos de interface).
- Smoke em jogo: **48** verificações (40 → 48: colocar uma casa pelo controlador, concluir, ordenar recolha e ver a madeira subir).
- Bug encontrado pelos testes e corrigido: Esc vindo de uma ação (não de tecla) não cancelava a colocação e pausava a partida.

**Consola Godot:** `check_console.sh` → import, lint (**0 violações**), testes e smoke limpos.

**Métricas (`bench_economy.gd`, mapa 128², 1200 ticks = 60 s, headless):**

| Cenário | Aldeões | Tick médio | p95 | máx | Orçamento p95 (§12) |
|---|---|---|---|---|---|
| Recolha mista | 100 | 0,96 ms | 1,49 ms | 6,6 ms | 5 ms ✔ |
| Recolha mista | 250 | 2,21 ms | 2,79 ms | 16,0 ms | 8 ms ✔ |
| Recolha mista | 500 | 6,50 ms | 10,32 ms | 34,1 ms | 12 ms ✔ |
| Construção (5 por casa) | 500 | 1,79 ms | 3,94 ms | 26,1 ms | 12 ms ✔ |

- Antes/depois da otimização (500 a recolher): tick médio 10,0 → 6,5 ms, p95 18,7 → 10,3 ms, `EconomySystem` 8,05 → 4,2 ms. Causas medidas:
  `World.get_buildings()` alocava e ordenava em cada chamada (agora array mantido por id) e o depósito mais próximo era procurado em todos os
  ticks da caminhada (agora quando o aldeão para). Resultados de recolha idênticos antes/depois (determinismo preservado).
- Conservação verificada no fim de cada corrida (stock + cargas + fontes constante, sem negativos).
- Máximos no tick 0 (500 ordens e pedidos de caminho de uma vez) — mesmo padrão de T-14.

**Decisões (ADR/D/T):** ADR-024 (edifícios e fontes como objetos do mapa), ADR-025 (custo ao colocar, reembolso `floor`), ADR-026 (caça sem
combate), ADR-027 (ordem do tick), ADR-028 (arestas de dependência), ADR-029 (World v2 e migração). T-02 revalidado com edifícios reais;
T-03 atualizado; novos T-15 (custo super-linear do `EconomySystem`), T-16 (recolectores por jazida), T-17 (lenhadores em florestas densas).

**Limitações e riscos:**
- Teste económico de referência de 5 min (GAME_BALANCE §2.3) por fazer: depende de bagas, fora do brief.
- Animais não fogem nem reagem; caça sem combate é provisória (ADR-026).
- Sem nevoeiro, a validação não verifica células exploradas; sem reparação nem re-sementeira de campos.
- Nomes originais escolhidos para evitar termos de outros jogos ("Paço da Vila"/"Village Hall", "Serração"/"Sawmill",
  "Entreposto mineiro"/"Mine depot", "Campo de cultivo"/"Field"); os ids internos `building.town_center`, `lumber_camp` e `mining_camp`
  são termos genéricos do género — a confirmar pelo utilizador.
- Mapas continentais muito arborizados podem não ter espaço para a vitrine de capturas (aviso no log); a partida em si usa `MatchSetup`.

**Próximo passo proposto:** aprovação de F1★/F1★b/F1★c; depois F6 (produção: treino no Paço da Vila e Quartel, fila, ponto de reunião,
bloqueio por população) ou, antes, fechar a F0.3 (`DataRegistry`, `Rng`, `SpatialGrid`) se o utilizador preferir consolidar o núcleo.

**Aprovação:** pendente.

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
