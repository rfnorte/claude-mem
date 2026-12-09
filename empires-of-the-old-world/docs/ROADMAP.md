# Roadmap — Empires of the Old World

Estado: proposta · Planeamento em **onda deslizante**: as milestones próximas (M1, M2) estão detalhadas por fase;
as seguintes são detalhadas quando a anterior estiver aprovada.

## 1. Regras de execução (resumo — completo em `.claude/rules/workflow-phases.md`)
- Uma fase de cada vez; **nenhuma fase começa sem aprovação explícita** da anterior.
- Cada fase: objetivo · âmbito · ficheiros · critérios de aceitação · testes · documentação · revisão técnica · relatório (resultados, limitações, riscos, próximo passo).
- Commits organizados por fase (`feat(F03): …`), branch por fase, *tag* por milestone.
- Tamanho das fases: **S** (≤ 1 sessão de trabalho) · **M** (2–3) · **L** (4–6). Fases L são divididas se possível.

## 2. Milestones

| ID | Milestone | Objetivo | Critério de saída |
|---|---|---|---|
| **M0** | Pré-produção | Documentação e decisões aprovadas | Esta proposta aprovada; decisões D-xx/T-xx fechadas ou adiadas conscientemente |
| **M1** | Fundação técnica | Projeto, ferramentas, CI e riscos técnicos validados por spikes | Spikes S1–S5 com resultados e ADRs atualizados; suite e consola verdes |
| **M2** | **MVP jogável** | Partida completa 1v1 contra IA na Era da Fundação | Critérios §4 todos verificados |
| **M3** | Vertical Slice | Qualidade final numa fatia: 2 civilizações, Eras I–III, gravação, nevoeiro, formações, 1 missão | Arte final de 1 civilização; playtest ≥ 3,5/5 em clareza e diversão |
| **M4** | Alpha (sistemas completos) | Todas as mecânicas, 4 civilizações, IA com dificuldades, gerador de mapas, tutorial | Feature-complete; 0 bloqueadores |
| **M5** | Campanhas | 4 campanhas × 4 missões + Códex | Todas as missões concluíveis por teste automático |
| **M6** | Beta | Arte e áudio finais, balanceamento por simulação, desempenho com 500 unidades, acessibilidade, localização | KPIs de GAME_BALANCE §8 e orçamentos de desempenho cumpridos |
| **M7** | Release 1.0 (Windows) | Candidato a lançamento | 0 bloqueadores/críticos; build Windows assinada e testada |

## 3. M1 — Fundação técnica (detalhe)

### F0.1 — Repositório e projeto base · S → M (alargada) · **Concluída** (entregue 2026-12-06; o brief seguinte, "Fase 2", foi recebido como continuação)
- **Objetivo:** projeto Godot vazio mas profissional, a abrir e testar sem erros.
- **Alargamento aprovado pelo brief "Fase 1 — Godot Foundation":** além do previsto, inclui serviços base que estavam na F0.3
  (máquina de estados da aplicação, `Log`, `EventBus`, `Settings`) e um menu principal temporário (Nova partida, Continuar, Opções, Sair)
  com partida *placeholder*, pausa e fim de partida. Sem economia, combate nem IA. `SimClock`, `DataRegistry`, `Rng` e World continuam na F0.3.
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-06 — F0.1. Pendentes: CI ativo (depende de R-13) e smoke do `.exe` em Windows real (T-08).
- **Ficheiros:** `project.godot`, estrutura de pastas (TECHNICAL_ARCHITECTURE §4) com `.gdignore`, `addons/gut/`, `tests/tools/run_tests.sh`, `tests/tools/check_console.sh`, `.github/workflows/ci.yml`, `.gitignore`, `.gitattributes` (LFS para PNG/áudio — decisão T-10), `CREDITS.md`, InputMap base, definições de rendering pixel-perfect e avisos-como-erro.
- **Aceitação:** abre no Godot sem erros/avisos · 1 teste de exemplo verde em headless · `check_console.sh` passa · CI verde · versão do Godot registada (ADR-010).
- **Pré-requisito:** resolver T-07 (acesso ao Godot no ambiente de execução ou CI).

### F1★ — Motor de mundo isométrico (brief "Fase 2 — Isometric World Engine") · M · **Em revisão (2026-12-07)**
- **Mapeamento:** o brief do utilizador antecipa a **F1** do MVP (mapa isométrico e câmara) e absorve partes da **F0.2** (spikes **S1**
  projeção/picking, **S2** ordenação — só objetos estáticos —, **S5** resoluções) e da **F0.3** (`MapGrid` e catálogo de defs de terreno/obstáculos).
  Ficam por fazer: S3 (cor de equipa) e S4 (500 agentes) da F0.2; `SimClock`, `DataRegistry`, `Rng`, World/entidades e `Command`s da F0.3.
- **Âmbito:** grelha lógica independente do visual, conversão grelha↔isométrico, TileSet isométrico, 6 terrenos com regras de passagem, ocupação
  de células, obstáculos (1×1, 2×2, 3×3), câmara (setas, bordas, arrasto, zoom inteiro 1–4) com limites, ordenação de profundidade, seleção de
  células, ferramentas de debug (grelha, coordenadas, ocupação, obstáculos), mapas de teste gerados, tamanhos 16²–256². **Sem unidades nem economia.**
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-07 — F1★. Pendente: revalidar a ordenação com unidades (F2) e medir frame time em hardware real (T-12).

### F1★b — Unidades e navegação (brief "Fase 3 — Unit System & Pathfinding") · L · **Em revisão (2026-12-07)**
- **Mapeamento:** antecipa a **F2** (entidades, vistas, seleção, comandos) e a **F3** (navegação e movimento de grupo) do MVP, e absorve da
  **F0.3** `SimClock`, `World`/entidades e `Command`s, e da **F0.2** a parte headless do spike **S4** (500 agentes em 160²).
  Ficam por fazer: `DataRegistry`, `Rng`, `SpatialGrid`, `PlayerState`, `SaveSerializer` (F0.3); S3 cor de equipa e S4b vistas em hardware (F0.2).
- **Âmbito:** aldeões de teste (`UnitDef` em dados), entidade lógica + vista independente, seleção individual/caixa/Shift/duplo clique,
  grupos 1–9, ordens Move (com fila Shift) e Stop por `Command`, A* com regiões, desvio de obstáculos, reserva de células, prevenção de
  congestionamento, estados de unidade, animações de repouso/marcha em 8 direções, overlays de caminhos/reservas/regiões, benchmarks.
  **Sem combate, economia nem formações com forma.**
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-07 — F1★b e NAVIGATION.md §10. Critério "40 por passagem de 2 células em ≤ 2× o ideal"
  **não cumprido** (2,42×); restantes critérios de navegação cumpridos ou medidos.

### F1★c — Economia e construção (brief "Fase 4 — Economy & Construction") · L · **Em revisão (2026-12-07)**
- **Mapeamento:** antecipa a **F4** (recolha) e a **F5** (construção) do MVP, e absorve da **F0.3** `PlayerState`, `GameRules` e `BuildingDef`.
  Ficam fora: Quartel (só com produção, F6), bagas, mercado, reparação, re-sementeira, treino de unidades.
- **Âmbito:** comida/madeira/pedra/ouro com inventário por jogador; aldeões trabalhadores; ordens de recolha (botão e clique direito contextual);
  árvores e florestas, veios de ouro, pedreiras, campos de cultivo, caça (sem combate); transporte e depósito; custos; construção por etapas;
  validação de recursos, terreno, espaço e ocupação; casas e limite populacional; Paço da Vila; depósitos (Moinho, Serração, Entreposto mineiro);
  colocar/confirmar/cancelar; edifícios em dados. **Sem combate nem IA.**
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-07 — F1★c e ECONOMY.md §13. Pendente: teste económico de referência de 5 min (precisa de bagas).

### F1★d — Sistema militar e combate (brief "Fase 5 — Military System & Combat") · L · **Em revisão (2026-12-07)**
- **Mapeamento:** antecipa a **F6** (produção) e a **F7** (combate) do MVP, o Quartel que ficou fora da F1★c, e da **F0.2** o spike **S3**
  (cor de equipa por shader, ADR-038). Acrescenta já arqueiros, cavalaria e cerco (previstos para o Vertical Slice) e o Campo de tiro, o Estábulo e a Oficina de cerco.
- **Âmbito:** infantaria (Peão, Lanceiro), arqueiros (Arqueiro, Dardeiro), cavalaria (Batedor, Cavaleiro), cerco (Aríete, Catapulta);
  Quartel, Campo de tiro, Estábulo, Oficina de cerco; produção com filas, custos, tempos e ponto de reunião; PV, ataque corpo-a-corpo e à distância,
  armadura, dano, alcance, recarga, estados de combate, aquisição de alvos, perseguição, recuo, morte e remoção, destruição de edifícios;
  counters entre categorias; informação da unidade selecionada; testes de combate individual/grupo, colisões, aquisição e desempenho.
  **Sem IA estratégica**, posturas, ataque-movimento, guarnição nem edifícios defensivos.
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-07 — F1★d e COMBAT.md §10–12. 9 counters ✔✔ verificados dos dois lados; p95 com 500 unidades
  em batalha 11,5 ms (orçamento 12). Pendente: medir vistas/shader em hardware de referência (T-22), pico do tick 1 (T-19).

### F1★e — Civilizações e tecnologia (brief "Fase 6 — Civilizations & Technology") · L · **Em revisão (2026-12-07)**
- **Mapeamento:** antecipa do **M3** o sistema de eras/tecnologias/modificadores e Bizantinos/Mongóis, e do **M4** Vikings, Chineses e a Era IV
  (sem muralhas, torres, castelos nem unidades especiais).
- **Âmbito:** 4 civilizações em dados (bónus económicos e militares, edifício e unidade exclusivos, 2 tecnologias exclusivas, 2 lacunas,
  arquitetura própria); 4 eras (Fundação, Expansão, Império, Hegemonia); investigação com custos, tempos, pré-requisitos e requisitos de era;
  melhorias de linha; escolha de civilização no menu; árvore tecnológica na UI; World v4; testes de bónus por civilização e regressão de
  balanceamento por fotografia dourada.
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-07 — F1★e e `docs/systems/CIVILIZATIONS.md`. Pendente: unidades especiais (M4), afinação
  dos exclusivos face ao Cavaleiro (GAME_BALANCE §9), IA a investigar.

### F1★f — Inteligência artificial RTS (brief "Fase 7 — RTS Artificial Intelligence") · L · **Em revisão (2026-12-08)**
- **Mapeamento:** antecipa do **M2** a F8 (IA básica) e parte da F9 (vitória por eliminação, jogar contra a IA a partir do menu), e do **M4**
  as três dificuldades (Fácil, Normal, Difícil; sem "Imperial").
- **Âmbito:** IA capaz de jogar uma partida completa só por `Command`s e com perceção filtrada pela visão — recolha, gestão de aldeões,
  construção, expansão de era, investigação, recrutamento, defesa, exploração, deteção de ameaças, ataques a estruturas, adaptação;
  seis estados estratégicos (Desenvolvimento, Expansão, Defesa, Preparação militar, Ataque, Recuperação); dificuldade em dados sem
  vantagens; vitória/derrota por eliminação; posições iniciais a dois; soak test, cenários e benchmark de CPU.
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-08 — F1★f e `docs/systems/AI.md`. Pendente: metas de ritmo do Normal (T-32), equidade das
  posições iniciais (T-30), aldeão encurralado (T-31), diretivas de campanha.

### F1★g — Identidade visual e interface (brief "Fase 8 — Visual Identity & UI") · L · **Em revisão (2026-12-08)**
- **Mapeamento:** antecipa do **M2** o resto da F9 (menu, ecrã final com estatísticas) e a interface final que o MVP pressupunha; do
  **M4** a pele, a fonte e a legibilidade em várias resoluções.
- **Âmbito:** pipeline de arte de UI (fonte bitmap própria, molduras 9-slice, ícones, retratos, tema — ADR-056); menu principal,
  configuração de batalha com seleção de civilização, pausa, opções, ecrã de vitória/derrota com estatísticas (`MatchStats`, gravação v5
  — ADR-057); HUD final (barra de recursos, minimapa, painel de unidades/edifícios, grelha de ordens com atalhos, fila de produção,
  árvore tecnológica, notificações — ADR-058); animações e feedback das ações importantes; layout testado nas 4 resoluções.
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-08 — F1★g. Pendente: nevoeiro no minimapa (T-35), atalhos remapeáveis (T-37).

### F1★h — Campanha histórica (brief "Fase 9 — Historical Campaign") · L · **Em revisão (2026-12-08)**
- **Mapeamento:** antecipa do **M3** "sistema de campanha + 1 missão de demonstração" (com 4 missões em vez de 1), do **M4** o Códex e do
  **M5** a estrutura das 4 campanhas (capítulos, personagens, retratos, testes automáticos por missão).
- **Âmbito:**
  - **Runtime:**
    - `MissionRunner` no passo 11 do tick;
    - catálogos fechados de 17 condições e 20 ações;
    - validador;
    - estado gravável.
    (ADR-059, ADR-061, ADR-062)
  - **Mundo:** comandos de cenário e etiquetas de entidades, com save v6 (ADR-060).
  - **Conteúdo:**
    - 4 campanhas × 4 capítulos;
    - **capítulo I jogável** em cada campanha;
    - personagens com retrato;
    - eventos históricos;
    - diálogos;
    - objetivos principais e secundários;
    - Códex com 8 entradas;
    - distinção facto/lenda/invenção (ADR-065).
    O conteúdo é gerado de forma determinística a partir de `tools/campaigns` (ADR-063).
  - **Progressão:** perfil com desbloqueios e melhores resultados (ADR-064).
  - **UI:** lista de campanhas, mapa de campanha, briefing, Códex, painéis em missão e resultado.
- **Fora de âmbito:**
  - missões dos capítulos II–IV;
  - prólogo-tutorial;
  - voz e música;
  - nevoeiro;
  - alianças;
  - diretivas de IA (T-42).
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-08 — F1★h. Pendente: limite de população das missões (T-39), câmara limitada ao mapa (T-40), civ Jin (T-41).

### F1★i — Gravação e conteúdo (brief "Fase 10 — Save System & Content Completion") · L · **Em revisão (2026-12-08)**
- **Mapeamento:** antecipa do **M3** "gravação/carregamento completos + autosave"; do **M4** as unidades especiais das 4 civilizações e os
  tipos de mapa do gerador; do **M5** o capítulo II das 4 campanhas.
- **Âmbito:**
  - **Gravação:**
    - ficheiro `.eows` binário com cabeçalho legível, digest SHA-256, esquema versionado e migrador (ADR-066);
    - fotografia completa da partida (simulação com IA e campanha; sessão com câmara, grupos e tempo) e restauro idêntico;
    - 10 slots manuais, gravação rápida (F5/F9) e 3 autosaves rotativos;
    - `.bak` e `.bad` para recuperar de ficheiros inválidos;
    - ecrã de gravar/carregar com metadados: data e hora, civilização, mapa, modo, dificuldade e duração (ADR-067).
  - **Mundo v7:** impulsos de aura (ADR-068).
  - **Civilizações:** linha do Arqueiro Montado e uma unidade especial por civilização (três de apoio, com auras no `AuraSystem`, e uma de cerco).
  - **Batalha livre:** 5 tipos de mapa do GDD como dados, com simetria pontual e equidade testadas (ADR-069).
  - **Campanha:** missão II de cada campanha, com teste de caminho feliz, e 4 entradas de Códex.
- **Fora de âmbito:**
  - missões III–IV;
  - gravação na nuvem;
  - miniaturas nos slots;
  - IA a usar unidades de apoio (T-44);
  - muralhas e fortificações (T-45).
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-08 — F1★i. Pendente: T-44..T-49.

### F1★j — QA e lançamento Windows (brief "Fase 11 — Quality Assurance & Windows Release") · L · **Em revisão (2026-12-09)**
- **Mapeamento:** antecipa do **M3** o "export Windows" e do **M7** o ecrã de créditos e o pacote de distribuição; do **M4** parte do
  "menu de opções" (limite de fotogramas, câmara pelas bordas e velocidade da câmara).
- **Critério acordado:** *release candidate* do âmbito atual — 0 bloqueadores e 0 críticos no que está implementado; as lacunas do GDD
  são limitações conhecidas; versão 0.10.0.
- **Âmbito:**
  - **QA sistemático** nas 9 categorias do brief, com relatório em `docs/qa/QA_REPORT_0.10.0.md`;
  - **sessões longas:** `run_long_sessions.gd` (6 × 60 min IA vs IA, `QAInvariants`) e a sessão gráfica `--qa-session` (`QASession`);
  - **correções:** dados vazios no pacote exportado (bloqueador, ADR-070) e picos de tick de 46–107 ms do `RegionMap` (ADR-071);
  - **otimização guiada por medição:** só o `RegionMap` estava fora do orçamento; o resto foi medido e documentado;
  - **lançamento:** ícone (`.png`/`.ico`), ecrã inicial, opções, ecrã Créditos com os avisos do motor, versão 0.10.0;
  - **pacote:** ZIP portátil para Windows com LEIA-ME/README, créditos, licenças de terceiros e SHA-256 (ADR-072).
- **Fora de âmbito:**
  - novas funcionalidades do GDD (nevoeiro, muralhas, áudio, capítulos III–IV, arte final);
  - assinatura de código e instalador;
  - execução do `.exe` em Windows real (Wine do contentor avariado, R-14): fica na verificação manual do relatório de QA.
- **Resultado:** ver DEVELOPMENT_LOG 2026-12-09 — F1★j. Pendente: T-50..T-52 e a verificação manual em Windows.

### F0.2 — Spikes técnicos · M · *(S1, S2-estático e S5 já cumpridos na F1★)*
- **Objetivo:** validar os maiores riscos antes de construir sistemas. Código de spike vive em `scenes/debug/spikes/` + `tests/spikes/` e só é promovido a produção se cumprir as regras de código.
- **Spikes:** S1 Projeção/picking · S2 Ordenação de edifícios · S3 Cor de equipa/batching · S4 Desempenho 500 agentes (headless + render) · S5 Resoluções/pixel-perfect.
- **Aceitação:** critérios de cada spike (ISOMETRIC.md §10, NAVIGATION.md §10) com evidência (números, capturas); ADR-002/003/008 confirmados ou revistos; relatório com recomendação.

### F0.3 — Núcleo (Game Core + World) · M
- **Objetivo:** esqueleto da simulação pura.
- **Ficheiros:** `scripts/core/` (SimClock, DataRegistry, Rng — EventBus, Log e a FSM de estados já existem desde a F0.1), `scripts/defs/` (EntityDef, UnitDef, BuildingDef, GameRules — mínimos), `scripts/world/` (World, MapGrid, SpatialGrid, EntityRegistry, PlayerState), `scripts/commands/` (Command, CommandQueue, CommandProcessor), `scripts/persistence/` (SaveSerializer mínimo). O lint de dependências já existe desde a F0.1.
- **Aceitação:** World avança ticks headless de forma reprodutível (hash de estado igual com a mesma semente) · DataRegistry carrega e valida defs · round-trip de gravação de um World vazio + 10 entidades · lint de dependências ativo no CI · cobertura de testes unitários do núcleo ≥ 80% das funções públicas.

## 4. M2 — MVP (detalhe)

| Fase | Nome | Tam. | Depende de | Entregável principal |
|---|---|---|---|---|
| F1 | Mapa isométrico e câmara | M | F0.3 | **Antecipada como F1★ (em revisão):** mapas gerados 16²–256² com terreno/obstáculos em dados, câmara (bordas/teclado/arrasto/zoom inteiro), limites, overlays de debug. Falta "mapa carregado de dados" (`data/maps/`, ficheiro de mapa feito à mão) — passa para a F0.3/F2 |
| F2 | Entidades, vistas, seleção e comandos | L | F1 | **Antecipada como F1★b (em revisão)** para unidades; vistas de edifícios e *picking* com prioridade unidade > edifício ficam para a F5. Vistas de unidades/edifícios ligadas ao World, interpolação, ordenação, seleção (clique/caixa/Shift/duplo clique), ordem Move em linha reta |
| F3 | Navegação e movimento de grupo | L | F2 | **Antecipada como F1★b (em revisão)**; sem *steering* contínuo (ADR-019). AStarGrid2D, regiões, fila com orçamento, steering, deteção de bloqueio, grupos (formação compacta), overlays de debug |
| F4 | Economia — recolha | M | F3 | **Antecipada como F1★c (em revisão).** Fontes, FSM de recolha, depósito no TC/Serração/Mina, stock, HUD de recursos |
| F5 | Construção | M | F4 | **Antecipada como F1★c (em revisão)**, exceto o Quartel (entregue na F1★d). Ghost, validação, fundação, construção multi-aldeão, Casa/Serração/Mina/Fazenda/Quartel, população |
| F6 | Produção | M | F5 | **Antecipada como F1★d (em revisão).** Treino no TC/Quartel, fila (5), rally point, bloqueio por população, painel de comandos/fila |
| F7 | Combate | M | F6 | **Antecipada como F1★d (em revisão)**, com unidades à distância e de cerco. Ataque corpo-a-corpo, aquisição de alvos, dano, morte, ataque a edifícios, barras de vida |
| F8 | IA básica | L | F7 | **Antecipada como F1★f (em revisão)**, com 3 dificuldades e 6 estados estratégicos. AIPlayer com Economy/Build/Military/Defense e build order de abertura |
| F9 | Fluxo de partida e vitória | S | F8 | *Parcial na F1★f:* escolha da IA no menu e vitória/derrota por eliminação. *F1★g:* menu e configuração de batalha finais, ecrã final com estatísticas e gráfico, Rendição (pausa) e Reiniciar — fluxo completo, falta só fechar com o MVP. Menu mínimo → partida → vitória/derrota (Conquista, Rendição) → ecrã final com estatísticas → reiniciar |
| F10 | Estabilização do MVP | M | F9 | Benchmarks, correção de bugs, playtest, checklist de aceitação completa |

### 4.1 Critérios de aceitação do MVP (objetivos e verificáveis)

| # | Critério | Verificação |
|---|---|---|
| A1 | Mapa 96×96 isométrico carrega em < 3 s com terreno, floresta, arbustos, ouro e pedra para 2 bases simétricas | Teste de cenário + medição |
| A2 | Jogador começa com 1 Centro Urbano, 3 aldeões e recursos iniciais; IA idem | Teste de cenário |
| A3 | Seleção: clique, caixa, Shift (adicionar/remover), duplo clique (mesmo tipo); seleção correta em 50/50 testes de picking scriptados incluindo unidades atrás de edifícios | Teste automatizado + manual |
| A4 | Movimento: em 20 cenários fixos de navegação, 100% das unidades chegam ao destino (ou ponto alcançável mais próximo) e 0 ficam presas > 3 s | Teste de cenário |
| A5 | Recolha: 1 aldeão a 3 células de distância de uma árvore deposita madeira a ±2% do valor teórico (GAME_BALANCE §2.2) | Teste de integração |
| A6 | Construção: Casa, Serração, Mina, Fazenda e Quartel construíveis; custo descontado; colocação inválida assinalada a vermelho e recusada; população +5 por Casa | Teste de cenário + manual |
| A7 | Produção: Aldeões no TC e Milicianos no Quartel; fila de 5; cancelamento devolve 100%; rally point; bloqueio por população com mensagem | Teste de cenário |
| A8 | Combate: 5 vs 5 Milicianos resolve-se em ≤ 30 s; unidades mortas são removidas; edifícios podem ser destruídos | Teste de integração |
| A9 | IA (Normal): em 10 partidas headless de 20 min, constrói ≥ 15 aldeões, ≥ 1 Quartel, e ataca o jogador antes do minuto 14 em ≥ 8/10 | Soak IA |
| A10 | Vitória/derrota: eliminar todas as unidades e edifícios relevantes do adversário mostra o ecrã correspondente em ≤ 1 s; Rendição funciona | Teste de cenário |
| A11 | UI: barra de recursos/população atualiza no mesmo frame do evento; painel de seleção e grelha de comandos com atalhos; legível a 1280×720, 1920×1080 e 2560×1440 | Manual com capturas |
| A12 | Desempenho: 100 unidades em movimento/combate + 40 edifícios ≥ 60 FPS no PC de referência; tick p95 ≤ 5 ms | Benchmark |
| A13 | Estabilidade: suite completa verde; 0 erros/avisos na consola durante 30 min de partida automatizada; 0 fugas de memória reportadas | `check_console.sh` + soak |
| A14 | Gravação (preparação): round-trip do estado completo do World (sem UI) idêntico | Teste save_compat |

**Fora do MVP:** ver GDD §1.2 e o âmbito de M3+.

## 5. M3–M7 (visão — detalhada quando a milestone anterior for aprovada)

| Milestone | Pacotes de trabalho principais |
|---|---|
| **M3 Vertical Slice** | ~~Eras I–III + sistema de tecnologias/modificadores~~ (antecipado na F1★e) · roster: lanceiro, escaramuçador, arqueiro, batedor, cavaleiro · projéteis e combate à distância · formações completas e posturas · nevoeiro de guerra + minimapa · ~~gravação/carregamento completos + autosave~~ (F1★i) · ecrã de Batalha Livre · ~~Bizantinos e Mongóis (bónus, únicos)~~ (F1★e) · Mercado · ~~sistema de campanha + 1 missão de demonstração~~ (F1★h: 4 missões) · **arte final de 1 civilização** + terreno · primeira passagem de áudio · export Windows |
| **M4 Alpha** | ~~Vikings e Chineses · Era IV~~ (F1★e; unidades especiais na F1★i) · cerco, muralhas, portões, torres, castelos, guarnição · Maravilha e Pontuação · IA com 4 dificuldades · ~~gerador de mapas (5 tipos)~~ (F1★i, como dados) · prólogo-tutorial · ~~Códex~~ (F1★h; faltam entradas base) · menu de opções (vídeo, áudio, controlos, escala UI) · localização PT/EN |
| **M5 Campanhas** | 16 missões (estrutura, 4 capítulos I e testes por missão já na F1★h; capítulo II na F1★i), diálogos, retratos, ilustrações, testes automáticos por missão, revisão factual |
| **M6 Beta** | Arte final das 4 civilizações · música e SFX finais · balanceamento por soak (KPIs) · otimização para 500 unidades (GDExtension se medido necessário) · acessibilidade · polimento de UI · QA completo |
| **M7 Release** | Correções finais, build Windows (instalador/loja a definir), notas de versão, `CREDITS.md` final |

## 6. Dependências entre sistemas (ordem de construção)

```mermaid
graph LR
  core[F0.3 Core/World] --> map[F1 Mapa/Câmara]
  map --> sel[F2 Entidades/Seleção]
  sel --> nav[F3 Navegação]
  nav --> eco[F4 Economia]
  eco --> con[F5 Construção]
  con --> prod[F6 Produção]
  prod --> com[F7 Combate]
  com --> ai[F8 IA]
  ai --> win[F9 Vitória/Fluxo]
  win --> mvp[F10 MVP]
  mvp --> tech[M3 Eras/Tecnologias]
  tech --> civ[M3 Civilizações]
  mvp --> fog[M3 Nevoeiro]
  fog --> aiplus[M4 IA dificuldades]
  mvp --> save[M3 Gravação]
  save --> camp[M3 Campanha]
  civ --> camp
```

## 7. Registo de riscos

| ID | Risco | Prob. | Impacto | Mitigação | Gatilho de revisão |
|---|---|---|---|---|---|
| R-01 | Desempenho do GDScript com centenas de unidades | Baixa–Média (S4 headless: 500 unidades p95 ≤ 10,3 ms) | Alto | Simulação centralizada, ticks escalonados, spatial hash, spike S4 cedo, GDExtension para hot paths medidos | S4 ou benchmark F10 fora do orçamento |
| R-02 | Pathfinding: unidades presas, congestionamento, grupos | Média (F1★b: 0 presas em 15 cenários; 1 desistência em 500 "massa"; gargalos 2,4× o ideal) | Alto | Regiões, ocupação por célula com regras de congestionamento (ADR-019), deteção de bloqueio, cenários fixos, overlays de debug | > 0 presas nos cenários; queixa de playtest sobre gargalos |
| R-03 | Ordenação isométrica incorreta (edifícios grandes) | Média | Médio | Fatias verticais (ADR-008), spike S2 | Erros visuais no S2 |
| R-04 | Seleção imprecisa em iso (sprites sobrepostos/altos) | Média | Médio | Hit rects, desempate por profundidade, contornos de oclusão | < 50/50 no teste A3 |
| R-05 | **Produção de arte** (8 direções × civs × animações) | Alta | Muito alto | Placeholders gerados até M3; pipeline 3D→pixel; corpo base partilhado; style guide validado numa civ. antes de escalar | Atraso > 25% no Vertical Slice |
| R-06 | Scope creep (campanha + 4 civs + IA) | Alta | Alto | Onda deslizante, gates por fase, D-01 ajustável (nº de missões) | Fase excede 2× o tamanho estimado |
| R-07 | IA fraca ou exploráveis | Média | Alto | Paridade por comandos, soak tests, métricas, perfis de dificuldade em dados | Playtest ≤ 2,5/5 em desafio |
| R-08 | Retrofit da gravação | Baixa (mitigado) | Alto | Contrato `to_dict/from_dict` desde F0.3 + round-trip em CI | Estado novo sem teste de gravação |
| R-09 | Propriedade intelectual (semelhança com jogos de referência) | Média | Muito alto | Regras de originalidade, checklist por fase, revisão de nomes/ícones | Qualquer asset/nome sinalizado |
| R-10 | Rigor histórico / sensibilidade cultural | Média | Médio | HISTORICAL_REFERENCE + revisão por leitor com formação em história | Antes do Beta |
| R-11 | Ambiente de desenvolvimento sem Godot (T-07) | **Fechado (F0.1)** | — | Godot 4.7.2 + templates instalados a partir das *releases* oficiais | — |
| R-12 | Atualizações do Godot quebram o projeto | Baixa | Médio | Versão fixada (ADR-010); upgrades como fase própria | Nova versão com funcionalidade necessária |
| R-13 | Projeto alojado dentro do repositório `claude-mem` | Certa (hoje) | Médio | Mover para repositório dedicado; até lá o CI (`.github/workflows/ci.yml`) e `.claude/rules/` não ficam ativos na raiz | Antes de F0.2 |
| R-14 | `.exe` Windows não executado em Windows real (Wine do contentor falha) | Média | Médio | PCK embebido validado com `--main-pack` e paridade de dados (F11); job `windows-smoke` no CI (inativo enquanto R-13); verificação manual em Windows (`docs/qa/QA_REPORT_0.10.0.md` §7) antes de distribuir o ZIP | Antes de distribuir a 0.10.0 |
| R-15 | Nós de vista por árvore em mapas grandes (256² ≈ 15,6 k nós) | Média | Médio | Culling do motor hoje; *chunking*/MultiMesh se o benchmark em hardware de referência falhar (T-12) | Frame > 16,6 ms no PC de referência |
