# Arquitetura Técnica — Empires of the Old World

| Campo | Valor |
|---|---|
| Versão | 0.3 — F0.1 implementada (fundação técnica) |
| Motor | **Godot 4.7.2-stable** (fixado na F0.1 — ADR-010); renderer Compatibility (ADR-012) |
| Linguagem | GDScript **tipado** (avisos de tipagem tratados como erros) |
| Alvo | Windows 10/11 x64 |

Planos detalhados por sistema: [ISOMETRIC](systems/ISOMETRIC.md) · [NAVIGATION](systems/NAVIGATION.md) ·
[COMBAT](systems/COMBAT.md) · [ECONOMY](systems/ECONOMY.md) · [AI](systems/AI.md) · [CAMPAIGN](systems/CAMPAIGN.md) ·
Testes: [TESTING_STRATEGY](TESTING_STRATEGY.md).

---

## 1. Viabilidade técnica em Godot 4

| Requisito | Suporte em Godot 4 | Avaliação |
|---|---|---|
| Mapa isométrico em tiles | `TileMapLayer` com `TileSet.tile_shape = ISOMETRIC`, terrenos/autotiling | ✅ Nativo |
| Ordenação de profundidade | `y_sort_enabled` em `Node2D`, `z_index` | ⚠️ Nativo para unidades; **edifícios multi-célula exigem técnica própria** (ver ISOMETRIC.md §5) |
| Pathfinding A* em grelha | `AStarGrid2D` (implementado em C++) | ✅ Rápido; atualização dinâmica de células sólidas |
| Dados configuráveis | `Resource` personalizados (`class_name`, `@export`), ficheiros `.tres` em texto | ✅ Ideal (editáveis no inspetor, comparáveis em Git) |
| Eventos | Sinais tipados, autoload EventBus | ✅ |
| Lógica independente do rendering | Acumulador de tempo fixo + interpolação | ✅ (implementação própria, simples) |
| Gravações | `FileAccess` (com compressão), `JSON`, `var_to_bytes` | ✅ |
| Testes automatizados | GUT / gdUnit4, execução `--headless` | ✅ |
| Exportação Windows | Export templates oficiais | ✅ (pode ser feita a partir de Linux em CI) |
| **Centenas de unidades** | Sem framework RTS; GDScript ~10–50× mais lento que C++ | ⚠️ **Principal risco**. Viável com sistemas centralizados, *spatial hashing*, ticks escalonados e uso de APIs C++ do motor. Plano de escape: GDExtension (C++) para os 1–2 hot paths medidos |

**Conclusão:** viável. O risco não está no motor, está em (1) desempenho do GDScript com centenas de agentes,
(2) ordenação isométrica de edifícios grandes e (3) custo de produção de arte isométrica em 8 direções.
Os três são atacados com *spikes* técnicos na Fase 0 **antes** de construir sistemas (ROADMAP.md M1).

---

## 2. Princípios arquiteturais

1. **Simulação pura, apresentação separada.** O estado do jogo vive em objetos `RefCounted` sem `Node`. As cenas (`.tscn`) apenas *mostram* esse estado. Permite testes headless, gravação trivial, IA sem rendering e substituição da arte sem tocar na lógica.
2. **Tudo o que muda o mundo é um Comando.** Jogador, IA e campanha emitem `Command`s validados pelo mesmo `CommandProcessor`. Sem atalhos para a IA.
3. **Dados, não código, definem conteúdo.** Unidades, edifícios, tecnologias, civilizações, eras, perfis de IA, missões e formações são `Resource`s. Adicionar uma civilização = adicionar ficheiros `.tres` + arte.
4. **Tempo fixo.** A simulação avança em *ticks* de duração fixa (20 Hz por defeito), independentes do FPS.
5. **Dependências num só sentido.** Camadas inferiores nunca conhecem as superiores. Verificado automaticamente (§5.3).
6. **Medir antes de otimizar; não assumir escala sem benchmark.** Orçamentos de desempenho com testes (§12).
7. **Ficheiros pequenos e coesos.** Limite indicativo de 300 linhas por script; >400 exige justificação na revisão.
8. **Reprodutibilidade.** RNG com semente por partida, iteração ordenada por ID, sem `randf()` global na simulação.

---

## 3. Visão em camadas

```
┌──────────────────────────────────────────────────────────────────────┐
│ L5  UI (HUD, menus, painéis)            ── lê estado, emite comandos   │
├──────────────────────────────────────────────────────────────────────┤
│ L4  Apresentação (vistas iso, câmara, seleção, input, VFX, áudio)     │
├──────────────────────────────────────────────────────────────────────┤
│ L3  Controladores (AI, Campaign)        ── só via Comandos/Consultas  │
├──────────────────────────────────────────────────────────────────────┤
│ L2  Sistemas de simulação (Navigation, Formations, Economy,          │
│     Construction, Units, Combat, Technology, Civilizations, Vision)  │
├──────────────────────────────────────────────────────────────────────┤
│ L1  World (estado: entidades, componentes, grelhas, jogadores)        │
│     Commands (definições + processador)  ·  Persistence (Save)       │
├──────────────────────────────────────────────────────────────────────┤
│ L0  Game Core (relógio, RNG, EventBus, DataRegistry, Log, Settings)   │
│     Defs (classes Resource de dados)                                  │
└──────────────────────────────────────────────────────────────────────┘
        Godot Engine (TileMapLayer, AStarGrid2D, Rendering, Audio, Input)
```

Fluxo de um frame:
```
Input ─► SelectionController ─► Command ─► CommandQueue
                                              │ (aplicado no próximo tick)
SimClock (acumulador) ─► N × World.tick():   ▼
    CommandProcessor → Technology → Production/Construction → Economy
    → Navigation(pedidos) → Movement/Formations → Combat → Vision → Victory
    → flush de eventos de simulação ─► EventBus
Render: Views interpolam posições (alpha = acumulador/tick) ─► UI atualiza por eventos
```

---

## 4. Estrutura de pastas

A raiz do repositório **é** a raiz do projeto Godot (`res://`). Pastas sem conteúdo de jogo têm `.gdignore`.

```
empires-of-the-old-world/
├── project.godot
├── CLAUDE.md                     # instruções para Claude Code
├── CREDITS.md                    # licenças de código/assets de terceiros (GUT, Godot)
├── export_presets.cfg            # presets "Windows Desktop" e "Linux" (exclui tests/ e addons/gut/)
├── .gutconfig.json               # configuração do runner GUT
├── builds/          (.gdignore)  # saída de exports (ignorada pelo Git)
├── tools/                        # export.sh (builds + smoke), generate_placeholders.sh, capture_world.sh (QA visual) — excluída dos exports
├── .claude/rules/                # regras especializadas (ver CLAUDE.md)
├── docs/            (.gdignore)  # documentação (este ficheiro, GDD, …)
│   └── systems/                  # planos detalhados por sistema
├── art_source/      (.gdignore)  # ficheiros fonte: .aseprite, .blend, paletas, concept art
├── addons/                       # plugins (gut, importador aseprite) — versões fixadas
├── assets/
│   ├── sprites/
│   │   ├── units/{common,byzantine,viking,mongol,chinese}/
│   │   ├── buildings/{common,byzantine,viking,mongol,chinese}/
│   │   ├── resources/  terrain/  effects/  projectiles/  portraits/  icons/
│   ├── tilesets/                 # TileSet .tres isométricos
│   ├── palettes/                 # paleta mestra + rampas de cor de equipa (PNG)
│   ├── shaders/                  # team_color, outline_highlight, fog
│   ├── fonts/
│   └── placeholders/             # placeholders gerados por ferramenta (nunca em release)
├── audio/
│   ├── sfx/{units,combat,economy,ui,ambience}/
│   ├── music/
│   ├── voice/                    # (reservado — D-09)
│   └── default_bus_layout.tres
├── data/                         # CONTEÚDO de jogo (.tres) — sem lógica
│   ├── terrain/  obstacles/      # TerrainDef / ObstacleDef (F1)
│   ├── units/                    # UnitDef (F1★b: villager.tres)
│   ├── buildings/  resources/  technologies/  ages/
│   ├── civilizations/{byzantine,viking,mongol,chinese}/
│   ├── formations/  ai_profiles/  build_orders/
│   ├── maps/{templates,handmade}/
│   ├── campaigns/{prologue,byzantine,viking,mongol,chinese}/
│   ├── codex/
│   └── balance/                  # constantes globais (GameRules.tres)
├── localization/                 # CSV → .translation (pt_PT, en)
├── scenes/
│   ├── boot/  main_menu/  skirmish_setup/  campaign_map/  loading/
│   ├── game/                     # game_session.tscn, world_view.tscn
│   ├── entities/                 # unit_view.tscn, building_view.tscn, resource_view.tscn, projectile_view.tscn
│   ├── map/  effects/
│   └── debug/                    # overlays (grelha, paths, regiões, profiler)
├── scripts/
│   ├── core/                     # GAME CORE: FSM de estados, Log, EventBus, modelo de settings (puro)
│   ├── app/                      # APP SHELL (ADR-011): GameManager, Settings service, boot, sessão, smoke test
│   ├── defs/                     # classes Resource (UnitDef, BuildingDef, …)
│   ├── world/                    # WORLD: World, Entity, Locomotion, UnitOccupancy, RegionMap, MapGrid/WorldMap (+ SpatialGrid, PlayerState)
│   ├── commands/                 # Command + CommandProcessor + registo de handlers
│   ├── units/                    # UNITS: UnitFactory, UnitBehaviourSystem (estados), futuros componentes de comportamento
│   ├── navigation/               # NAVIGATION: NavGrid (A*), PathRequestQueue, Navigator, DestinationPlanner, Pathfinding/MovementSystem
│   ├── formations/               # FORMATIONS: MoveOrderHandler (Move/Stop → Navigation), FormationDef no futuro
│   ├── economy/                  # ECONOMY
│   ├── construction/             # CONSTRUCTION
│   ├── combat/                   # COMBAT
│   ├── technology/               # TECHNOLOGY: ResearchOrderHandler, ResearchSystem (F6; consultas em world/, ADR-044)
│   ├── civilizations/            # CIVILIZATIONS: vazio na F6 — aplicar uma civ é World.set_civilization (ADR-044)
│   ├── vision/                   # nevoeiro de guerra (Vertical Slice)
│   ├── victory/                  # condições de vitória
│   ├── ai/                       # AI
│   ├── campaign/                 # CAMPAIGN: MissionRunner, triggers, objetivos, diálogos
│   ├── persistence/              # SAVE SYSTEM
│   ├── presentation/             # IsoMath, vistas, câmara, VFX/áudio bridges
│   ├── selection/                # SELECTION (input → seleção → comandos)
│   └── tools/                    # ferramentas (DependencyLinter, validação de dados, export de balanceamento)
├── ui/
│   ├── scenes/   scripts/   themes/   icons/
└── tests/
    ├── unit/  integration/  scenario/  ai_soak/  performance/  save_compat/
    ├── fixtures/                 # mapas e gravações de teste
    └── tools/                    # run_tests.sh, check_console.sh, lint_deps.gd
```

**Trade-off assumido:** o brief pede separação por tipo (scenes/scripts/data/…). A convenção Godot recomenda cena+script juntos.
Optámos pela separação por tipo **com subpastas espelhadas por módulo** (ex.: `scenes/entities/unit_view.tscn` ↔
`scripts/presentation/views/unit_view.gd`). A UI é um módulo autocontido (`ui/`) por ser desenvolvida e testada de forma independente.

---

## 5. Módulos e responsabilidades

### 5.1 Tabela de módulos

| Módulo | Camada | Responsabilidade | Não faz |
|---|---|---|---|
| **Game Core** | L0 | `GameStateMachine`, `EventBus`, `Log` (+`LogBuffer`, `LogFormatter`, `EngineLogCapture`), `SettingsData` (modelo puro), `MatchOutcome`; **F1★b:** `SimClock` (20 Hz, máx. 4 ticks/frame, `alpha`); a partir da F0.3: `DataRegistry`, `Rng` | Lógica de jogo, nós de cena, acesso a disco de settings |
| **App Shell** | topo | Autoloads `GameManager` (estado da aplicação, ciclo de vida da sessão, pausa global, saída) e `Settings` (persistência + aplicação ao motor); `GameRoot` (boot e encaminhamento de ecrãs); `GameSession`; `Diagnostics`; `SmokeTest` (ADR-011) | Regras de jogo; UI própria (usa `ui/`) |
| **Defs** | L0 | Classes `Resource` tipadas (§6) + validação estrutural | Estado de partida |
| **World** | L1 | Contentor do estado: entidades, componentes, `MapGrid` (terreno/ocupação), `SpatialGrid` (consultas espaciais), `PlayerState` (recursos, pop, era, techs). **Desde a F1:** `MapGrid`, `WorldMap` (terreno + obstáculos + regras de passagem), `DefCatalog`, `MapGenerator`/`MapRequest`/`MapAnalysis`. **F1★b:** `World` (entidades por ID, sistemas por ordem, eventos, estatísticas, `to_dict`/`state_hash`), `Entity`, `Locomotion`, `UnitOccupancy` (ADR-019), `RegionMap`. **F4:** `ResourceStock`, `PlayerState`, `Building`, `Work`, recursos restantes das fontes, `World` v2 (ADR-024, ADR-029) | Regras de jogo |
| **Commands** | L1 | Definições de comandos serializáveis, fila, validação (dono, custo, requisitos), *dispatch* para handlers registados pelos módulos. **F1★b:** `Command`, `MoveCommand`, `StopCommand`, `CommandCodec`, `CommandQueue`, `CommandProcessor`, `CommandResult`, `CommandSystem` (passo 1 do tick, histórico) | Conhecer módulos concretos (inversão de dependência) |
| **Units** | L2 | Entidade, componentes (Health, Mover, Attacker, Gatherer, Builder, Producer, Garrison…), FSM de comportamento por unidade (Idle, Move, Gather, Build, Attack, Garrisoned, Dead). **F1★b:** `UnitFactory` (criação em células livres da mesma região), `UnitBehaviourSystem` (IDLE/MOVING/WAITING; F4 GATHERING/BUILDING; F5 ATTACKING/CHASING/RETREATING) | Pathfinding, cálculo de dano |
| **Navigation** | L2 | `AStarGrid2D`, regiões conectadas, fila de pedidos com orçamento, seguimento de caminho, resolução de congestionamento, deteção de bloqueio. **F1★b:** implementado (NAVIGATION.md §2–6) | Decidir para onde ir |
| **Formations** | L2 | Geração de *slots*, atribuição unidade→slot, sincronização de velocidade, orientação. **F1★b:** `MoveOrderHandler` (handlers de Move/Stop, formação Compacta via `DestinationPlanner`) | Pathfinding (usa Navigation) |
| **Economy** | L2 | Fontes de recursos, ciclo recolha/depósito, stock, população, Mercado, estatísticas económicas. **F4:** `EconomySystem` (recolha, caça, depósito, admissão por `max_gatherers`), `ResourceFinder`, `GatherOrderHandler` (Gather/Deposit), `PopulationSystem` (ECONOMY.md §3–7) | UI |
| **Construction** | L2 | Validação de colocação, fundações, progresso, reparação, muralhas (segmentos/portões), atualização de ocupação. **F4:** `PlacementRules`, `ConstructionOrderHandler` (Place/Build/CancelBuilding, pagamento e reembolso), `ConstructionSystem` (progresso, etapas, conclusão) (ECONOMY.md §5, §9) | Desenho do *ghost* (Apresentação) |
| **Combat** | L2 | Aquisição de alvos, ciclo de ataque, `DamageCalculator`, projéteis, dano de área, guarnição ofensiva, morte. **F5:** `CombatSystem` (aquisição 5 Hz, histerese, perseguição, trela, golpes simultâneos), `TargetFinder`, `SpatialIndex` (blocos 4×4), `CombatResolver` (golpes, projéteis, área, mortes, destruição), `CombatOrderHandler` (Attack/Retreat) (COMBAT.md) | Animações |
| **Production** | L2 | Filas de produção dos edifícios, tempos, saída das unidades, ponto de reunião. **F5:** `ProductionOrderHandler` (Train/CancelTrain/SetRallyPoint, pagamento e reembolso), `ProductionSystem` (progresso, bloqueio por população/espaço, ida para o ponto de reunião) (COMBAT.md §8, ADR-035) | UI |
| **Technology** | L2 | Investigação, eras, `ModifierStack` (aplicação de modificadores a stats), desbloqueios. **F6:** `ResearchOrderHandler` (Research: validação pelo `TechTree`, pagamento do custo efetivo, fila partilhada), `ResearchSystem` (passo 2 do tick, conclusão, eras); defs efetivas `PlayerStats`/`PlayerProgress`/`TechTree` em `world/` e `ModifierMath` em `defs/` (ADR-040–045, CIVILIZATIONS.md) | Bónus específicos de civilização em código |
| **Civilizations** | L2 | Aplicar `CivilizationDef` no arranque: bónus (modificadores), árvore tecnológica (lacunas), unidades/edifícios únicos, mapeamento visual. **F6:** sem código — `World.set_civilization` + dados em `data/civilizations/` (ADR-044) | Conter código por civilização |
| **Vision** | L2 | Nevoeiro de guerra por jogador (grelha de visibilidade), consultas "é visível para P?" | Desenho do nevoeiro |
| **Victory** | L2 | Avaliar condições de vitória/derrota por modo. **F7:** `VictorySystem` (eliminação, derivado do mundo — ADR-053) | — |
| **AI** | L3 | Jogadores IA: estratégia, economia, construção, militar; apenas `Command`s + consultas filtradas por visão. **F7:** `AIPlayer` e managers (`scripts/ai/`, AI.md; ADR-049 a 052, 055) | Alterar estado diretamente |
| **Campaign** | L3 | Executar `MissionDef`: objetivos, triggers, diálogos, heróis, progressão de perfil | Regras de combate/economia |
| **Save System** | L1 (+L3) | Serializar/desserializar World + controladores, versão de esquema, migrações, autosave, perfis | Saber detalhes internos (cada componente serializa-se) |
| **Selection** | L4 | *Picking* isométrico, caixa de seleção, grupos de controlo, resolução de ordem contextual → `Command`. **F1:** `CellPicker` (célula sob o cursor / selecionada). **F1★b:** `SelectionModel` (máx. 60, grupos 1–9), `SelectionController` (clique, Shift, duplo clique, caixa, ordem Move/Stop, grupos). **F4:** `OrderResolver` (clique direito contextual), `PlacementMode` (pré-visualização com `PlacementRules`), seleção de edifício, modos Colocar/Recolher. **F5:** Atacar (unidades/edifícios inimigos), caçar vs atacar animais, ponto de reunião, Recuar (R) | Alterar o mundo |
| **Presentation** | L4 | `IsoMath`, vistas de entidades (sprites, animação, interpolação), câmara, ordenação, VFX, ponte de áudio. **F1:** `WorldView`, `WorldCamera`/`CameraMath`, `DepthSort`, `MapObjectView`, `TerrainVisuals`/`ObjectVisuals`, `WorldDebugOverlay`, `CellHighlight`. **F1★b:** `UnitLayer` (vistas de unidades, interpolação, ADR-022), `UnitVisuals`, `GroundDecals` (sombras, anéis, marcadores, caixa), `NavDebugDraw`. **F4:** `BuildingVisuals` (atlas por etapa), `PlacementGhost`, camada `GroundObjects` (campos sob as unidades), contorno do edifício selecionado. **F5:** `TeamColours` + shader de paleta (ADR-038), `CombatOverlay` (barras de PV, projéteis, alvos, reunião), clarão/investida/corpos no `UnitLayer`, entulho e impactos de área no `GroundDecals` (ADR-039) | Regras |
| **UI** | L5 | HUD, painéis, menus, ecrãs de configuração, diálogos, Códex; lê estado e emite comandos. **F8:** pele própria (ADR-056: `UISkin`/`UIThemeBuilder` em `presentation`, tema `ui/themes/old_world_theme.tres`), *widgets* em `ui/scripts/widgets/` (`SlotButton`, `CostRow`, `Minimap`, `NotificationFeed`, `HudBanner`, `PixelPicture`, `TimelineChart`, `UIAtlas`, `UIAnim`, `UIFormat`), ecrãs em `ui/scripts/screens/` (`BattleSetup`, `CivDetails`), `MatchHud` construído em código (ADR-058); a apresentação de eventos vive na app (`HudEvents`, `WorldFeedback`) | Lógica de jogo |

### 5.2 Grafo de dependências permitidas

```mermaid
graph BT
  core[Game Core] --> defs[Defs]
  world[World] --> core
  world --> defs
  commands[Commands] --> world
  persistence[Save System] --> world
  units[Units] --> world
  navigation[Navigation] --> world
  technology[Technology] --> world
  technology --> commands
  civilizations[Civilizations] --> technology
  formations[Formations] --> navigation
  formations --> units
  formations --> commands
  economy[Economy] --> units
  economy --> navigation
  economy --> commands
  construction[Construction] --> units
  construction --> navigation
  construction --> commands
  construction --> economy
  production[Production] --> units
  production --> navigation
  production --> commands
  combat[Combat] --> units
  combat --> navigation
  combat --> commands
  combat --> technology
  vision[Vision] --> world
  victory[Victory] --> world
  ai[AI] --> commands
  ai --> vision
  campaign[Campaign] --> commands
  campaign --> victory
  presentation[Presentation] --> world
  selection[Selection] --> commands
  selection --> presentation
  selection --> construction
  ui[UI] --> commands
  ui --> presentation
  app[App Shell] --> ui
  app --> selection
  app --> ai
  app --> campaign
  app --> persistence
  app --> civilizations
  app --> technology
  app --> formations
  app --> economy
  app --> construction
  app --> combat
  app --> production
```
(As setas apontam para a dependência. Módulos L2 registam handlers no `CommandProcessor`; o `CommandProcessor` não os importa.
O **App Shell** é a raiz de composição: pode usar todos os módulos, e nenhum módulo o pode usar — a UI comunica com ele por sinais de intenção ligados no `GameRoot`.)

### 5.3 Regras anti-dependência circular (verificadas automaticamente)
- Um script em `scripts/<módulo>/` só pode referenciar (`preload`, `load`, `class_name` usado como tipo) módulos permitidos no grafo acima.
- **Proibido em L0–L3:** `Node`, `get_tree()`, `Input`, `get_viewport()`, cenas, texturas. A simulação é *headless by design*.
- Comunicação ascendente (L2 → L4/L5) **apenas por eventos** (`EventBus`).
- Exceção: `scripts/core/log_service.gd` e `scripts/core/event_bus.gd` estendem `Node` por serem autoloads (contentores); não contêm regras.
- `scripts/tools/dependency_linter.gd` (`DependencyLinter`) implementa as regras: deteta `class_name`, nomes de autoload e caminhos `res://scripts/<módulo>/` (ignorando comentários e strings), verifica o fecho transitivo do grafo, a pureza da simulação e o limite de 400 linhas.
  Executado por `tests/tools/lint_deps.gd` (CLI), por `tests/unit/tools/test_dependency_linter.gd` e pelo `check_console.sh`.

---

## 6. Modelo de dados (Resources)

### 6.1 Princípios
- Cada def tem um `id: StringName` único e estável (ex.: `&"unit.militia"`). Gravações e referências cruzadas usam IDs, **nunca caminhos de ficheiro**.
- Defs são **imutáveis em jogo**. Valores efetivos = def base + `ModifierStack` do jogador.
- Defs não contêm lógica (no máximo *getters* triviais).
- `DataRegistry` carrega todas as defs de `res://data/` no arranque e valida referências (teste dedicado).

### 6.2 Classes principais (esboço — sem implementação)

| Classe | Campos principais |
|---|---|
| `EntityDef` (base) | `id`, `display_name_key`, `icon`, `tags: Array[StringName]`, `cost: ResourceAmounts`, `hp`, `armor_melee`, `armor_pierce`, `los`, `footprint: Vector2i`, `age_required`, `prerequisites` |
| `UnitDef` | `speed`, `attack: AttackDef`, `pop_cost`, `train_time`, `trained_at`, `upgrades_to`, `gather_rates`, `carry_capacity`, `build_rate`, `view_scene` |
| `BuildingDef` | `build_time`, `pop_provided`, `dropoff_types`, `trains: Array[UnitDef]`, `researches: Array[TechDef]`, `garrison_capacity`, `blocks_movement`, `era_visuals` |
| `AttackDef` | `damage_melee`, `damage_pierce`, `bonuses: Array[BonusDamage]`, `range_min`, `range_max`, `cooldown`, `impact_time`, `projectile: ProjectileDef`, `area_radius`, `friendly_fire` |
| `ResourceNodeDef` | `resource_type`, `amount`, `max_gatherers`, `blocks_movement`, `regrows` |
| `TechDef` | `cost`, `research_time`, `researched_at`, `modifiers: Array[ModifierDef]`, `unlocks`, `age_required` |
| `AgeDef` | `index`, `name_key`, `cost`, `research_time`, `required_buildings_count` |
| `ModifierDef` | `target_tags`/`target_ids`, `stat`, `op` (`add`, `mul`, `set`), `value` |
| `CivilizationDef` | `bonuses: Array[ModifierDef]`, `unique_units`, `unique_buildings`, `unique_techs`, `disabled_techs`, `disabled_units`, `architecture_set`, `palette`, `start_overrides` |
| `FormationDef` | `type`, `spacing`, `row_width_rule`, `class_order` |
| `AIProfileDef` | parâmetros de dificuldade (ver AI.md §6) |
| `BuildOrderDef` | passos ordenados (treinar/construir/investigar/alocar) |
| `MapTemplateDef` | tamanho, regras do gerador, distribuição de recursos, terreno |
| `CampaignDef` / `MissionDef` / `ObjectiveDef` / `TriggerDef` / `DialogueDef` / `CharacterDef` | ver CAMPAIGN.md |
| `GameRules` | constantes globais (tick rate, capacidades base, multiplicadores de construção, taxas do mercado) |

### 6.3 Sistema de modificadores (base de tecnologias e civilizações)
- Cada jogador tem um `ModifierStack`. Bónus de civilização entram no arranque; tecnologias quando concluídas.
- Consulta: `stats.get(player, unit_def, &"speed")` → valor base × multiplicadores + aditivos (ordem fixa: `set` → `add` → `mul`).
- Valores derivados são **cacheados por (jogador, def)** e invalidados quando o stack muda (evita recálculo por tick).
- **Implementado na F6 (ADR-040):** em vez de um stack consultado stat a stat, cada jogador tem **defs efetivas** (`PlayerStats`)
  construídas por `ModifierMath` — (último `set` ou base) + Σ`add`, × Π`mul`, independente da ordem — e reconstruídas só quando a
  civilização ou as investigações mudam. Catálogo de stats e efeitos: CIVILIZATIONS.md §4.
- Bónus que não são stats (ex.: *Saque* viking, auras) são **efeitos parametrizados** de um catálogo fechado (`EffectDef` com tipo enumerado), implementados uma vez no módulo competente — não código por civilização.

---

## 7. Modelo de entidades e simulação

### 7.1 Entidades
- `Entity` (`RefCounted`): `id: int` (sequencial, nunca reutilizado na partida), `def`, `owner`, `cell`/`position` (coordenadas lógicas cartesianas — ver ISOMETRIC.md §2), e componentes opcionais.
- Componentes são objetos de dados com `to_dict()/from_dict()`. Sistemas iteram listas de componentes registadas no `World` (não há `_process` por entidade).
- Referências entre entidades são **por ID**, resolvidas via `World.get_entity(id)` (que pode devolver `null` se morreu).

### 7.2 Relógio de simulação
- `SimClock`: acumulador alimentado pelo `_process(delta)` da `GameSession` através do `MatchSimulation` (ADR-023); executa `World.tick()` enquanto `acc ≥ TICK` (máx. 4 ticks por frame; o atraso excedente é descartado para evitar *spiral of death*).
- `TICK = 1/20 s` (configurável em `GameRules`). Velocidade de jogo altera ticks por segundo real.
- Sistemas caros correm escalonados: aquisição de alvos 5 Hz em *buckets* por ID, IA 1–2 Hz, visão 5 Hz.
- Vistas interpolam entre posição anterior e atual (`alpha = acc / TICK`) → movimento suave a 60+ FPS.

### 7.3 Ordem do tick (fixa e documentada)
1. Aplicar comandos da fila (ordem: jogador, IA por índice, campanha)
2. Technology (concluir investigações) → 3. Production → 4. Construction → 5. Economy (recolha/depósito)
6. Navigation (processar pedidos com orçamento) → 7. Movement + Formations + Steering → 8. Combat (ataques, projéteis, mortes)
9. Vision → 10. Victory → 11. Campaign triggers → 12. Flush de eventos para o `EventBus`

**Implementado na F1★b** (`MatchSimulation.create`): `CommandSystem` (1) → `PathfindingSystem` (6, orçamento) → `MovementSystem` (7) →
`UnitBehaviourSystem` (estados derivados, fim do 7). O `World.tick()` guarda `previous_position` antes dos sistemas (interpolação).
Os eventos ficam na fila do `World` e são drenados pela `GameSession` depois do avanço do frame (12); ainda não há sinais de simulação no `EventBus`.

**F4** (ADR-027): `CommandSystem` (1) → `ConstructionSystem` (4) → `EconomySystem` (5) → `PathfindingSystem` (6) → `MovementSystem` (7) →
`UnitBehaviourSystem` (estados derivados, incluindo GATHERING/BUILDING) → `PopulationSystem` (recontagem de população usada/limite).

**F5** (ADR-034): `CommandSystem` (1) → `ProductionSystem` (3) → `ConstructionSystem` (4) → `EconomySystem` (5) → `PathfindingSystem` (6) →
`MovementSystem` (7) → `CombatSystem` (8: aquisição, perseguição, ataques, projéteis; mortes e destruições processadas no fim do passo) →
`UnitBehaviourSystem` (estados, incluindo ATTACKING/CHASING/RETREATING) → `PopulationSystem`. A `GameSession` entrega cada evento drenado
à `WorldView.handle_event` (feedback de combate) e ao HUD (mensagens); ainda sem sinais de simulação no `EventBus`.

**F6** (ADR-041): `CommandSystem` (1) → `ResearchSystem` (2: tecnologias à cabeça das filas; ao concluir, reconstrói as defs
efetivas e re-aponta o jogador) → `ProductionSystem` (3) → … (resto igual à F5). Eventos novos: `tech_researched`, `age_reached`, `plundered`.

**F7** (ADR-050, ADR-053): antes de cada `world.tick()`, a `MatchSimulation` chama `update()` de cada `AIPlayer` (pensam em ticks
escalonados; os comandos entram na fila e são aplicados no passo 1 do mesmo tick). `VictorySystem` (10) corre depois do `PopulationSystem`,
a cada 20 ticks; eventos `player_defeated` e `match_ended`.

**F10** (ADR-068): `AuraSystem` entra logo a seguir ao `CombatSystem` (fim do passo 8), antes do `UnitBehaviourSystem`. A cada 4 ticks
repõe os reforços de todas as unidades e aplica, a partir do índice espacial já construído pelo combate, o **maior** reforço de cada fonte
(sem acumular): auras de unidades de apoio (ataque corpo a corpo, velocidade) e alcance extra junto de edifícios próprios com a etiqueta
`fortification`. Os reforços ficam no `Combat` de cada unidade (gravação **v7**) e são lidos pelo dano, pelo alcance e pelo movimento.

### 7.4 Eventos
- **Dentro da simulação:** sistemas acumulam eventos numa fila do `World` (ex.: `EntityDied`, `ResourceDeposited`, `BuildingCompleted`); processados no passo 12 em ordem determinística. Evita reentrância.
- **Para fora (L4/L5, áudio, estatísticas):** `EventBus` com sinais tipados, emitidos no flush.
- Regra: sinais diretos entre nós de UI são permitidos *dentro* do módulo UI; entre módulos usa-se `EventBus`.

---

## 8. Selection (seleção)

- Seleção é estado de **apresentação** (não é gravada; IDs validados quando entidades morrem via evento).
- *Picking* por clique: candidatos via `SpatialGrid` numa vizinhança do ponto convertido para lógica; teste final em **espaço de ecrã** contra o retângulo de *hit* do sprite (unidades altas sobressaem da célula); desempate por profundidade (o que está à frente ganha).
- Caixa: retângulo de ecrã → paralelogramo no espaço lógico → AABB de células → filtragem em espaço de ecrã pelo ponto dos pés.
- Regras: unidades têm prioridade sobre edifícios; só entidades próprias em seleção múltipla; máx. 60 por seleção (configurável); duplo clique = mesmo tipo visível.
- Resolução de ordem contextual (clique direito) por tabela: alvo recurso → `Gather`; fundação própria → `Build`; inimigo → `Attack`; chão → `Move`/`FormationMove`.
- **F4:** `OrderResolver` implementa animal → caçar, fonte/fazenda própria → `Gather`, fundação própria → `Build`, depósito que aceita a carga → `Deposit`, resto → `Move`.
  Modos do controlador: Normal, Colocar (fantasma; clique confirma, Shift mantém, clique direito/Esc cancela) e Recolher (clique na fonte).
  Com um modo ativo, Esc é consumido pela seleção (as cenas recebem `_unhandled_input` antes do autoload `GameManager`), por isso não abre a pausa.

---

## 9. Formations

Resumo (detalhe em NAVIGATION.md §7): `FormationDef` gera *slots* relativos ao destino e direção; atribuição gulosa
unidade→slot por distância (custo O(n²) aceitável até 60 unidades por grupo); o grupo move-se à velocidade da unidade mais lenta;
reformação no destino. Grupos são entidades lógicas leves (`GroupState`) gravadas com a partida.

---

## 10. Civilizations & Technology

Detalhe em `docs/systems/CIVILIZATIONS.md` (implementado na F6).
- Arranque de partida: `World.set_civilization` grava a civ no `PlayerState` e reconstrói as defs efetivas (ADR-040, ADR-044 — sem `CivilizationApplier`).
- `TechTree` (consultas puras em `world/`) = conteúdo comum − lacunas (diretas ou por pré-requisito) + exclusivos da civ, filtrado por era,
  pré-requisitos e edifícios; devolve OK ou o primeiro motivo de recusa, usado pelos handlers e pela UI.
- Investigação na fila do edifício (ADR-041); eras são tecnologias (ADR-042); efeitos num catálogo fechado (ADR-045).
- Teste de dados obrigatório: cada civilização tem os elementos mínimos do modelo de assimetria (GDD §8) e nenhuma referência quebrada
  (`test_tech_data.gd`); regressão de balanceamento por fotografia dourada (ADR-048).

---

## 11. Save System

| Aspeto | Decisão |
|---|---|
| Formato | **F10 (ADR-066):** cabeçalho JSON legível + carga `Dictionary` como Variant binário (`var_to_bytes`, sem objetos) comprimido com Zstd + SHA-256. *Proposta inicial (substituída): JSON comprimido* |
| Porquê binário | O JSON do Godot não relê todos os `float` bit a bit (≈ 1/3 diferem no último bit, mesmo com precisão total); uma partida carregada tem de continuar idêntica. O dicionário continua só com tipos JSON-compatíveis, por isso a migração e a inspeção (`bytes_to_var` → JSON) mantêm-se simples |
| Conteúdo | `schema_version`, `game_version`, `created_at`, `mode`, `mission_id`, `tick`, `rng_state`, `rules_hash`, `players`, `entities`, estado dos sistemas (filas, pedidos pendentes, grupos), estado da IA, estado da campanha (triggers disparados, objetivos, variáveis) |
| Referências | IDs de entidades e IDs de defs; nunca caminhos ou referências a nós |
| Momento | Só entre ticks (nunca a meio) |
| Versões | `SaveMigrator` com cadeia `v(n) → v(n+1)`; gravações antigas de teste em `tests/fixtures/saves/` |
| Perfis | `user://profiles/<id>/profile.json` (campanha, desbloqueios, Códex, opções) separado das gravações |
| Integridade | Escrita atómica (ficheiro temporário + renomear); *checksum* para detetar corrupção |

Contrato: **cada componente e sistema implementa `to_dict()` e `from_dict()`** desde a primeira fase em que existe.
Teste de *round-trip* (gravar → carregar → gravar = idêntico) corre em CI desde a Fase 2 — preparar cedo é barato, retrofitar é caro.

Estado (F4): `World.SAVE_VERSION = 2` (jogadores, edifícios, recursos restantes, `work` por entidade); um mundo v1 carrega com a parte económica
vazia — prova com uma gravação real da F1★b em `tests/fixtures/saves/world_v1.json` (ADR-029). O ficheiro de partida completo (`SaveMigrator`,
compressão, escrita atómica) continua por fazer (F0.5/M2).
F5: v3 (combate, filas, projéteis — ADR-037). **F6: v4** (civilização, era e investigações por jogador; `paid` por item de fila);
v3 → v4 coloca os jogadores na última era, sem civilização (ADR-043); codificação em `WorldCodec`.
**F8: v5** — `MatchStats` por jogador (recursos recolhidos por tipo, unidades treinadas/mortas/perdidas, edifícios construídos/
arrasados/perdidos, tecnologias, instante de cada era, amostra da população a cada 30 s), alimentado pelos eventos do `World` e pelas
entregas; v4 → v5 começa a contar no carregamento (gravação real da F1★f em `tests/fixtures/saves/world_v4.json`,
`test_match_stats.gd`) — ADR-057.
**F9: v6** — etiquetas de entidades (`EntityTags`: tag → ids de unidades e edifícios, incluindo os que já morreram); v5 → v6 começa sem
etiquetas (gravação v5 em `tests/fixtures/saves/world_v5.json`, `test_entity_tags.gd`) — ADR-060. O estado da missão fica no
envelope da `MatchSimulation` (`mission`, ADR-062) e o perfil de campanha em `user://profiles/<id>/profile.json`, já com escrita atómica e
SHA-256 (ADR-064).
**F10: v7** — reforços de aura no `Combat` (`boost_attack`, `boost_speed`, `boost_range`); v6 → v7 começa sem reforços (o `AuraSystem`
repõe-os no tick seguinte; gravação v6 a meio de um combate em `tests/fixtures/saves/world_v6.json`, `test_aura_system.gd`) — ADR-068.

**Ficheiro de partida (F10, ADR-066/067):**

| Aspeto | Implementação |
|---|---|
| Ficheiro | `.eows` em `user://saves`: `"EOWS"` · esquema u32 · cabeçalho JSON · carga Zstd · SHA-256 de todos os bytes anteriores (`SaveFile`) |
| Cabeçalho (`SaveHeader`) | tipo (manual/rápida/automática), nome, data e hora (Unix + local), modo, civilizações, mapa (modelo, tamanho, semente) ou missão, dificuldade, tempo jogado, tick, versões do jogo, do esquema e do mundo. Lido sozinho pela lista de *slots* |
| Carga (`MatchSnapshot`) | `{"simulation": MatchSimulation.to_dict() (mundo v7, filas, IA, missão), "session": {pedido do mapa, missão, dificuldade, câmara, zoom, grupos, relógio}}` |
| *Slots* (`SaveSlots`) | 10 manuais, 1 rápida (F5 / F9), 3 automáticas em rotação (a mais antiga é substituída) |
| Escrita | Temporário + renomear; o ficheiro anterior fica como `.bak` |
| Recuperação | Ficheiro danificado (ilegível, não é gravação, *checksum* errado, inválido) → posto de parte como `.bad` e carregada a `.bak` se for válida; versão mais recente → intocado, recusado com mensagem |
| Versões | `SaveFile.SCHEMA_VERSION` = 1 com `SaveMigrator` (cadeia vazia, pronta) + fixture `tests/fixtures/saves/match_v1.eows` (`test_save_fixture.gd`); o mundo migra pelo seu próprio `SAVE_VERSION` (v1 → v7) |
| Quando | Só entre ticks; recusada durante um diálogo que pausa a missão; automática a cada N minutos de jogo (Opções; 0 = desligada) e ao começar uma missão |
| Restauro (`SessionLoader`) | Constrói a `GameSession` a partir do *snapshot*, com a mesma vista, câmara, grupos e relógio; a simulação continua com *hash* idêntico ao da partida original |

---

## 12. Desempenho

### 12.1 Orçamentos (validados por benchmark, não assumidos)

| Cenário | Unidades ativas | Alvo | Medição |
|---|---|---|---|
| MVP | 100 + 40 edifícios | ≥ 60 FPS; tick ≤ 5 ms (p95) | `tests/performance/` |
| Vertical Slice | 250 | ≥ 60 FPS; tick ≤ 8 ms (p95) | idem |
| v1.0 (4 jogadores) | 500 | ≥ 45 FPS; tick ≤ 12 ms (p95) | idem + teste manual em PC de referência |

**PC de referência (proposta):** Windows 10/11, CPU 4–6 núcleos de 2019 (ex.: Ryzen 5 3600 / i5-9400), 8 GB RAM, GPU integrada Iris Xe ou GTX 1050, 1920×1080.

### 12.2 Técnicas previstas
- Sem `CharacterBody2D`/física para unidades; movimento e separação próprios sobre `SpatialGrid` (células de 4×4 tiles).
- Pathfinding em C++ (`AStarGrid2D`), pedidos com orçamento por tick, cache de caminhos por grupo, pré-verificação de regiões.
- Ticks escalonados para sistemas caros; sem alocações por tick nos *hot paths* (arrays reutilizados, `PackedInt32Array`).
- Rendering: atlas por civilização/categoria para *batching*; cor de equipa via vértice/`modulate` + shader de paleta (não quebra batching); *pooling* de projéteis e efeitos; *culling* de vistas fora do ecrã (só sincroniza vistas visíveis).
- Plano de escalada: (1) perfilar → (2) algoritmo → (3) frequência de atualização → (4) GDExtension C++ apenas para o hot path medido.

---

## 13. Resolução e rendering

- Janela base 1920×1080; suporte a 1280×720 até 3840×2160, janela/ecrã inteiro/sem bordas.
- `stretch_mode = disabled` para o mundo; **zoom inteiro** da câmara (1×–4×, ADR-014) com `Camera2D` arredondada ao pixel → pixel art nítida em qualquer resolução. Zoom por defeito: 1× até 1440p, 2× em 4K.
- `textures/canvas_textures/default_texture_filter = Nearest`; `rendering/2d/snap/snap_2d_transforms_to_pixel = true`.
- UI num `CanvasLayer` separado com tema próprio e **escala de UI** independente (100%–200%, passos de 25% com fonte pixel em múltiplos inteiros quando possível).
  Implementação F0.1: cada camada de UI tem um `UIRoot` (grupo `ui_roots`) que escala o `CanvasLayer` e se dimensiona a `viewport / escala`;
  "Automático" = 100% até 1619 px de altura, 150% a partir de 1620 px, 200% a partir de 2160 px (`DisplayMath`).
- Validação na Fase 0: capturas a 720p, 1080p, 1440p e 4K (ver ISOMETRIC.md §8).

---

## 14. Registo de decisões técnicas (ADR)

| ID | Decisão | Alternativas consideradas | Justificação | Estado |
|---|---|---|---|---|
| ADR-001 | Simulação pura em `RefCounted`, vistas em cenas | Nós com componentes filhos; ECS externo | Testes headless, gravação, IA sem rendering, desempenho previsível | Proposta |
| ADR-002 | Isométrico 2:1 apenas na apresentação; lógica em grelha cartesiana | Lógica em coordenadas iso | Pathfinding, distâncias e colisões simples; projeção isolada em `IsoMath` | **Aceite (F1)** — spike S1: `TileMapLayer` deslocada (−32, 0); 0 divergências em 1000 células |
| ADR-003 | `AStarGrid2D` + regiões + steering próprio | `NavigationServer2D` (navmesh + RVO) | Atualização barata ao construir edifícios, controlo, reprodutibilidade, sem re-bake | **Aceite (F1★b)** — `NavGrid` + `RegionMap`; o *steering* contínuo foi substituído por ocupação por célula (ADR-019) |
| ADR-004 | Tick fixo 20 Hz com interpolação | Lógica em `_physics_process` | Independência de FPS, velocidade de jogo variável, reprodutibilidade | **Aceite (F1★b)** — `SimClock` 20 Hz, máx. 4 ticks/frame, vistas interpoladas com `alpha` |
| ADR-005 | Defs como `Resource` `.tres` | JSON/CSV | Tipagem, inspetor, referências cruzadas, diffs legíveis. Export CSV para análise de balanceamento | Proposta |
| ADR-006 | Gravações em JSON comprimido com migrações | `var_to_bytes`/`store_var` | Migrabilidade e debug > tamanho | Proposta |
| ADR-007 | GUT como framework de testes | gdUnit4 | Maturidade, 100% GDScript, CLI simples. Reavaliar na Fase 0 se a versão do Godot fixada não for suportada | **Aceite (F0.1)** — GUT 9.7.1 em `addons/gut/`, compatível com 4.7.2 |
| ADR-008 | Edifícios multi-célula ordenados por fatias verticais | Ordenação topológica; `z_index` manual | Correção visual robusta sem custo O(n²) — **validar em spike** | **Aceite para objetos estáticos (F1)** — fatias de 32 px criadas em runtime; prova automática 1×2–5×5; revalidar com unidades na F2 |
| ADR-009 | Comandos como única via de mutação | Chamadas diretas da IA/UI | Paridade jogador/IA, gravação, replays futuros, testes de cenário | **Aceite (F1★b)** — `MoveCommand`/`StopCommand`; os testes de cenário só usam comandos |
| ADR-010 | Versão do Godot fixada por projeto | Seguir sempre a última | Estabilidade; upgrades são fases próprias com testes completos | **Aceite (F0.1)** — Godot **4.7.2-stable** (official, ed1daf0bf) |
| ADR-011 | Módulo **App Shell** (`scripts/app/`) como raiz de composição: `GameManager` e `Settings` (autoloads), boot, sessão | Pôr GameManager/Settings em `core/` (como no plano 0.2) | `core/` é L0 e puro; o gestor de estado instancia cenas e controla a árvore (pausa, saída), e o serviço de settings toca no motor (janela, áudio). Em `app/` o grafo continua acíclico e `core/` continua testável headless | Aceite (F0.1) |
| ADR-012 | Renderer **Compatibility** (OpenGL 3.3 / ANGLE em Windows) | Forward+ (Vulkan/D3D12); Mobile | Jogo 2D pixel art não usa funcionalidades Forward+; maior compatibilidade com GPUs integradas/antigas e drivers Windows; arranque mais rápido. Reavaliar se surgirem efeitos que o exijam | Aceite (F0.1) |
| ADR-013 | "Continuar" = retomar a partida **suspensa em memória** (sessão guardada ao sair para o menu pela pausa) | Desativar "Continuar" até haver gravações; gravar já um ficheiro | Cumpre o menu pedido sem antecipar o Save System (F0.5/M2). Quando existir, "Continuar" passa a carregar o último autosave | Aceite (F0.1), provisório até ao Save System |
| ADR-014 | Câmara: zoom só inteiro **1×–4×**; pan por **setas**, bordas e botão do meio; centro limitado ao losango com recuo de ½ meia-vista | Zoom contínuo/fracionário (incl. < 1×); WASD para pan; limite pelo retângulo envolvente | Pixel art sem *shimmering* em todos os níveis; < 1× tornaria o pixel art ilegível. WASD fica para atalhos de comando (convenção do género). O retângulo envolvente mostraria até 50% de vazio nas pontas; o recuo mantém as pontas visíveis com ≤ ~¼ do ecrã vazio | Aceite (F1) |
| ADR-015 | Floresta = **chão** (`terrain.forest`, transitável) + uma **árvore-obstáculo** por célula; montanha = terreno bloqueado + pico decorativo na camada de entidades | Floresta como terreno bloqueado; árvores só visuais | O corte de árvores (F4) liberta a célula removendo o obstáculo, sem mudar o terreno; as regras de passagem vêm sempre de terreno + ocupação. Os picos são só visuais (a regra está no terreno) | Aceite (F1) |
| ADR-016 | `DefCatalog` (catálogo ordenado por ID carregado de `data/<tipo>/`) como precursor do `DataRegistry` | Antecipar o `DataRegistry` completo da F0.3 | Âmbito da fase: só terreno e obstáculos. Índices estáveis por ID; gravações guardam IDs (paleta) e não índices. A F0.3 absorve-o no `DataRegistry` (validação, referências cruzadas) | Aceite (F1), provisório |
| ADR-017 | `WorldMap` mutável diretamente (gerador, testes, debug) até existir o sistema de `Command`s | Criar já `Command`s de terreno/obstáculos | Hoje só há preparação do mapa (antes do primeiro tick) e ferramentas de debug; a regra de ouro 5 aplica-se a partir da F0.3, quando os comandos existirem (mutações em jogo — p. ex. cortar árvores — serão `Command`s) | Aceite (F1), provisório até F0.3 |
| ADR-018 | Arte provisória **gerada por código** (`PlaceholderArt`, determinística) e versionada como PNG; um teste garante que os PNG correspondem ao gerador | Desenhar placeholders à mão; gerar em runtime | Pipeline reproduzível, sem IP de terceiros, PNG pequenos (sem LFS — T-10); gerar em runtime atrasaria o arranque e impediria a importação/atlas do motor | Aceite (F1) |
| ADR-019 | **Ocupação exclusiva por célula** para unidades: reserva da célula seguinte antes do passo, libertação a meio; reservas de destino; congestionamento resolvido por regras ordenadas (empurrar parado → troca frente a frente → troca por prioridade → esperar/desviar → assentar/desistir). Substitui NAVIGATION §2 "unidades não bloqueiam células" | Células partilhadas + *steering* por forças de separação (plano original); RVO do `NavigationServer2D` | Determinismo e invariantes verificáveis a cada tick (nunca 2 unidades na mesma célula), sem sobreposição visual, base direta para recolha/construção. Custo aceite: movimento célula-a-célula, congestionamento explícito (40 por passagem de 2 células = 2,42× o ideal) e mais repaths | Aceite (F1★b) |
| ADR-020 | Handlers de comandos registados **pelo módulo dono** (`MoveOrderHandler` em Formations) num `CommandProcessor` que não conhece módulos; aresta `formations → commands` no grafo | Handlers dentro de `commands/`; `MatchSimulation` com a lógica das ordens | Mantém Commands em L1 sem dependências ascendentes (inversão de dependência); o módulo que interpreta a ordem é o que a valida. O handler é mantido vivo pelo `MatchSimulation` (o `Callable` não segura a instância) | Aceite (F1★b) |
| ADR-021 | Orçamento de pathfinding por **contagem** (16 pedidos/tick), não por tempo | Orçamento em ms (1,5 ms, plano original); sem orçamento | Um orçamento em ms tornaria o resultado dependente da máquina (gravações/testes não reprodutíveis). Medido em 500 unidades: 8 → p95 7,5 ms / máx 15,7 ms; 16 → 10,3 / 29,3; 32 → 13,4 / 44,2. 16 limita a latência a ≤ 1,6 s com 500 ordens simultâneas | Aceite (F1★b) |
| ADR-022 | `UnitLayer` com **refresh central** por frame (sem `_process` por unidade): `Sprite2D` por unidade no nó y-sort `Entities`, posição interpolada (`previous_position → position`, `alpha`) e arredondada ao pixel; direção por octante do vetor projetado no ecrã (5 linhas desenhadas + espelho); sombras/anéis/marcadores num `GroundDecals` abaixo das entidades | Cena `unit_view.tscn` com script por unidade; `AnimatedSprite2D`; `MultiMesh` | Custo medido 1,06 ms/frame para 500 unidades (headless); ordenação com árvores/edifícios herdada do y-sort (ADR-008); decalques no chão nunca tapam unidades. `MultiMesh` adiado até medição em hardware (T-12) | Aceite (F1★b) |
| ADR-023 | `MatchSimulation` (`scripts/app/`) como **raiz de composição da simulação**: cria `World`, `SimClock`, `Navigator`, fila/processador de comandos e sistemas pela ordem do tick; `to_dict` inclui a fila de pedidos de caminho e os comandos pendentes | Montar tudo na `GameSession` (nó); `World` a criar os seus próprios sistemas | A mesma composição serve o jogo, os testes de cenário e os benchmarks, sem nós. Gravar as filas é necessário para o *reload* a meio dar o mesmo hash (verificado) | Aceite (F1★b) |
| ADR-024 | **Edifícios e fontes são objetos do mapa**: `BuildingDef` estende `ObstacleDef`; o id do objeto é o id do edifício; o estado (`Building`: dono, progresso, concluído) e o restante das fontes tocadas vivem no `World`. Fazendas são edifícios que também são fonte (não bloqueiam) | Edifícios como entidades com componentes; quantidade restante guardada no próprio `MapObstacle` | Reutiliza ocupação, regras de passagem, fatias de profundidade (ADR-008), picking e gravação do mapa sem duplicar; o mapa continua só com dados estáticos + ids, e o que muda em jogo fica no `World` (gravado e com hash). Custo: edifícios não são entidades — quando houver combate/HP real, o dano é aplicado ao `Building` por id | Aceite (F4) |
| ADR-025 | Custo de construção **pago ao colocar**; cancelar devolve `floor(custo × (1 − progresso))` por recurso, limitado a `[0, custo]`, e remove o edifício no mesmo passo; um `add` que exceda o limite falha sem alterar nada | Pagar ao longo da construção; reembolso 100% | Convenção do género, fácil de ler (o jogador vê o gasto imediatamente); `floor` nunca cria recursos (sem duplicação por colocar/cancelar repetido — testado); remoção atómica impede duplo reembolso | Aceite (F4) |
| ADR-026 | **Caça sem combate**: a ordem sobre um animal leva o aldeão até ele; o animal sai do mundo e é substituído pelo `harvest_obstacle` (carcaça), recolhido como qualquer fonte | Matar o animal com o sistema de combate | O brief exclui combate na F4. A conversão animal → fonte mantém a conservação (a comida vem da def da carcaça) e será precedida por dano/fuga quando o combate existir, sem mudar o resto do ciclo | Aceite (F4), provisório até ao combate |
| ADR-027 | Ordem do tick F4: Commands → **Construction → Economy** → Pathfinding → Movement → UnitBehaviour → **Population** (§7.3) | Economy depois de Movement; população recontada só por eventos | Os sistemas de trabalho decidem e pedem caminhos antes de o orçamento de pathfinding correr no mesmo tick (sem um tick de atraso); a recontagem no fim vê as mudanças do tick todo (O(n), medida ≤ 0,4 ms com 500 unidades) | Aceite (F4) |
| ADR-028 | Arestas novas: `economy → navigation, commands`; `construction → navigation, commands, economy`; `selection → construction` (a pré-visualização usa a mesma `PlacementRules` que o comando). O reembolso mostrado na UI vem de `Building.refund()` (World) para `ui` não depender de `construction` | Duplicar a validação na UI; `ui → construction` | Uma só regra de colocação (o fantasma nunca diz "válido" a algo que o comando recusa); a UI continua a depender só de L1/L4. Verificado pelo linter de dependências | Aceite (F4) |
| ADR-029 | `World` gravado em **v2** com migração v1 → v2 por defeitos (parte económica vazia) e gravação real da fase anterior em `tests/fixtures/saves/` | Recusar v1; migrador separado já agora | Não há ainda ficheiro de partida nem `SaveMigrator` (F0.5/M2): a versão vive no `World` e a migração é trivial. Quando o `SaveMigrator` existir, esta passa a ser a primeira etapa da cadeia | Aceite (F4) |
| ADR-030 | Projéteis de **alvo único perseguem o alvo** (acertam se ≤ 0,75 da mira à chegada; falham se o alvo morreu); projéteis de **área** voam para um ponto fixo e atingem tudo no raio, incluindo os próprios | Balística para todos (mira no ponto); *hitscan* | Arqueiros previsíveis e legíveis (o counter depende de dano, não de sorte de trajetória); a catapulta continua esquivável e com risco de fogo amigo, que é a sua contrapartida. Custo: unidades rápidas não se esquivam a setas (fica para a tecnologia de mira/esquiva) | Aceite (F5) |
| ADR-031 | **Golpes simultâneos**: mortes e destruições recolhidas durante o passo e processadas no fim; uma unidade morta antes no mesmo tick ainda desfere o golpe devido nesse tick | Processar mortes de imediato; ordem aleatória | Sem isto, espelhos corpo-a-corpo eram decididos pelo id (0/7 vitórias de um lado). Com isto os espelhos ficam ≤ 50% de diferença (teste) e o resultado não depende da ordem das entidades | Aceite (F5) |
| ADR-032 | Aquisição por **lista de prioridades** (último atacante → inimigo mais próximo em visão → atacante de um aliado próximo → edifício) com histerese por regras (troca só por inimigo em alcance quando o atual não está) | Função de pontuação com margem (plano original §4) | Mais barata e explicável ao jogador; o "pedido de ajuda" resolveu unidades paradas a ver aliados morrer fora da sua visão. A pontuação por classe fica para quando houver posturas e prioridades em dados | Aceite (F5) |
| ADR-033 | **Trela** de 8 células para combates automáticos (regresso interrompível se atacado); **Recuar** como ordem que ignora inimigos até ao edifício próprio mais próximo | Posturas completas já na F5; perseguição sem limite | Impede exércitos arrastados pelo mapa por um batedor, sem antecipar o sistema de posturas. O regresso interrompível era necessário para os counters (lanceiros contra cavalaria perdiam a correr de volta) | Aceite (F5), posturas por decidir |
| ADR-034 | Ordem do tick F5: Commands → **Production** → Construction → Economy → Pathfinding → Movement → **Combat** → UnitBehaviour → Population (§7.3) | Combat antes do Movement | O combate vê as posições do tick (alcances corretos) e as suas ordens de perseguição entram no orçamento de caminhos do tick seguinte; a produção corre cedo para a unidade nova já existir para os restantes sistemas | Aceite (F5) |
| ADR-035 | Módulo **Production** (`scripts/production/`) separado do combate: custo pago ao **enfileirar**, cancelar devolve 100%, máx. 5 por fila, espera terminada com evento único quando falta população/espaço. Arestas `production → units, navigation, commands`; `Building.ticks_to_train` vive no World para a UI mostrar o progresso sem depender de `production` | Produção dentro de Construction ou Combat; pagar ao concluir | A produção serve economia (aldeões) e exército; pagar ao enfileirar é a convenção do género e torna o cancelamento trivial e sem duplicação. Verificado pelo linter | Aceite (F5) |
| ADR-036 | Dano de edifício em `Building.damage`, separado do progresso: `hp = hp_construído(progresso) − dano`; fundações atacadas perdem HP construído | Guardar HP absoluto; dano a reduzir o progresso | Construir e reparar (futuro) não interferem com o dano já sofrido; o HP cresce com a construção como na F4 | Aceite (F5) |
| ADR-037 | `World` em **v3** (HP e combate das entidades; dano, fila, progresso e reunião dos edifícios; projéteis em voo com sequência de ids), migração v2 → v3 por defeitos, gravação real da F4 em `tests/fixtures/saves/world_v2.json` | Não gravar projéteis (perder-se-iam ao carregar) | Gravar a meio de uma batalha e carregar dá o mesmo hash (teste); a v2 carrega com HP cheio e sem filas | Aceite (F5) |
| ADR-038 | **Cor de equipa por shader de paleta**: pixels cujo azul excede max(vermelho, verde) em > 0,15 são repintados com a cor do dono, escalada pelo brilho do texel (rampa preservada); um `ShaderMaterial` partilhado por jogador; espelho em CPU testado | Atlas por cor; `modulate` | Um só atlas por unidade, *batching* por jogador, a arte continua com a rampa azul. A chave só apanha a rampa de equipa (verificado em todos os atlas). Resolve T-04/T-13 | Aceite (F5) |
| ADR-039 | Feedback de combate **dirigido por eventos** da simulação entregues pela `GameSession` à `WorldView.handle_event` (sem `EventBus` ainda); `CombatOverlay` num só `_draw` acima das entidades, redesenhado só quando há conteúdo; entulho/impactos no `GroundDecals` | Sinais por entidade; nós por barra/projétil | Sem nós por efeito nem `_process` por unidade; a ordem dos eventos é a da simulação. Barras e alvos limitados (seleção + atingidos há 3 s; linhas só com ≤ 4 selecionadas) para continuar legível com vários confrontos | Aceite (F5) |
| ADR-040 | **Defs efetivas por jogador** (`PlayerStats`): cópias das defs de unidades/edifícios/tecnologias tocadas por algum modificador, construídas por `ModifierMath` (valor = (último SET ou base) + ΣADD, × ΠMUL; inteiros arredondados, ≥ 0; dicionários por entrada) e reconstruídas só quando a civilização muda ou uma investigação termina; `PlayerProgress.repoint` muda entidades, edifícios e filas para as novas defs (unidades mantêm o dano sofrido). Substitui o `ModifierStack` consultado stat a stat do §6.3 | `ModifierStack` com consulta por stat e cache por (jogador, def); aplicar bónus diretamente aos valores das entidades | Os sistemas continuam a ler `entity.def.<stat>` sem saber de modificadores (zero custo por tick, nenhuma alteração nos *hot paths*); a regra de combinação é comutativa (testado); reconstruir custa 0,8–1,6 ms por evento com 0–500 unidades (CIVILIZATIONS §7) | Aceite (F6) |
| ADR-041 | **Investigação na fila de produção do edifício** (partilhada com o treino, máx. 5): cada item guarda o que foi pago (`paid`), cancelar devolve exatamente isso; `ResearchSystem` no passo 2 do tick avança só tecnologias à cabeça da fila, `ProductionSystem` (passo 3) só unidades | Fila de investigação separada por edifício; investigação global por jogador | É a convenção do género (o Paço da Vila não treina aldeões enquanto investiga a era — trade-off P2 do GDD §7); uma só fila na UI e na gravação; `paid` torna o reembolso correto mesmo quando o custo efetivo muda a meio (nova tecnologia ou civ) | Aceite (F6) |
| ADR-042 | **Eras como tecnologias** (`AgeDef extends TechDef`, `data/ages/`), investigadas no Paço da Vila; requisito = N tipos distintos de edifícios concluídos da era atual com `counts_for_age` (Casa, Campo e Paço não contam); Hegemonia exige 1 (não 2) | Sistema de eras separado; contar edifícios de qualquer era | Reutiliza custo, tempo, pré-requisitos, fila e modificadores (Hiperpiro, Exames keju); tipos distintos evitam "spam" de casas. Na F6 só existe 1 edifício comum do Império (Oficina de cerco) | Aceite (F6) |
| ADR-043 | **`World` v4**: jogadores com `civ`, `age` e `researched`; filas com `paid` por item. Migração v3 → v4: jogadores na **última era**, sem civilização e sem investigações (uma gravação anterior não tinha eras — mantém tudo o que podia treinar); `paid` reconstruído a partir do custo base. Leitura/escrita movidas para `WorldCodec` (o `World` estava a 398 linhas). Gravação real da F5 em `tests/fixtures/saves/world_v3.json` | Migrar para a Fundação; não gravar `paid` | Carregar uma partida antiga não pode tirar unidades ao jogador; as defs efetivas não são gravadas (derivam de civ + investigadas) | Aceite (F6) |
| ADR-044 | **Localização dos módulos de tecnologia:** `ModifierMath` em `defs` (L0, puro); `PlayerStats`, `PlayerProgress` e `TechTree` em `world` (L1), porque produção, construção, combate e UI os consultam; `scripts/technology/` (L2) só com `ResearchOrderHandler` e `ResearchSystem`; aresta nova `technology → commands`; `app → technology` (registo do handler). `scripts/civilizations/` fica vazio: aplicar uma civilização é `World.set_civilization` (dados + reconstrução), sem `CivilizationApplier` | Tudo em `technology` (e `production`/`construction` → `technology`) | Evita arestas laterais L2 → L2 e ciclos; as consultas são leitura pura do estado do jogador. Verificado pelo linter | Aceite (F6) |
| ADR-045 | **Efeitos num catálogo fechado** (`EffectDef.Type`: `PLUNDER`, `UPGRADE_UNIT`), cada um implementado uma vez no módulo dono; comportamentos simples ficam como **campos de def** alvo de modificadores (`low_hp_attack_bonus`, `gather_bonus[recurso]`, `work_rate`, `counts_for_age`) | Scripts por civilização; um efeito por bónus | Regra de ouro 6: nenhuma linha de código por civilização; um campo numérico aceita modificadores e entra na fotografia de balanceamento (ADR-048) | Aceite (F6) |
| ADR-046 | **UI sem dependência de `technology`**: tempos de treino e investigação vêm de `Building.ticks_for` / `ticks_to_train` (com `work_rate`, no `World`); textos e motivos de recusa em `TechTexts` (UI) a partir das consultas do `TechTree` | UI a chamar `ResearchSystem.ticks_to_research` | A UI só depende de `commands`/`presentation` (grafo §5.2) e mostra os mesmos números que a simulação usa (teste de integração) | Aceite (F6) |
| ADR-047 | **Arquitetura por civilização derivada dos dados**: um atlas de edifícios por arquitetura (`buildings_<arquitetura>.png`, mesma grelha do atlas genérico) gerado por `BuildingPlaceholderArt` + `ArchitectureArt`; a vista escolhe o atlas pela civilização do dono (`BuildingDef.civ` → `CivilizationDef.architecture` para os exclusivos, que se desenham sempre na sua arquitetura); texturas em cache estática | Um atlas com todas as variantes; *shader* de paleta por civilização | A silhueta (cúpula, empena, tenda, pagode) é o que distingue a civilização, não a cor; o layout comum mantém as âncoras e a ordenação iso. Custo: ≈ 10 MB de VRAM por atlas carregado (T-24) | Aceite (F6) |
| ADR-048 | **Regressão de balanceamento por fotografia dourada** (`BalanceSnapshot` → `tests/fixtures/balance/balance_snapshot.json`): todos os números das defs efetivas de cada civilização em estado base e com tudo investigado, mais cenários de referência (economia 2400 ticks, batalha da unidade exclusiva); comparação com precisão 1e-4; atualização só pela ferramenta `tests/tools/update_balance_snapshot.gd` | Testes de valores escolhidos à mão; hash único | Uma mudança num `.tres`, num modificador ou na fórmula de combate aparece no diff do JSON, com o caminho exato; os testes de bónus (exatos) explicam o porquê, a fotografia apanha o resto | Aceite (F6) |
| ADR-049 | **IA = `AIPlayer` + managers que partilham um `AIContext`** (economia, construtor, militar, batedor) e uma **máquina de estados estratégica pura** (`AIStrategy.decide(AISituation, perfil)`) com os seis estados do brief, histerese por tempo mínimo e regras de saída explícitas (AI.md §2–4) | *Utility AI* + `AIBlackboard` com *arbiter* (plano do M0); árvores de comportamento | Os seis estados pedidos são legíveis e testáveis com situações sintéticas; o "árbitro" reduz-se a `committed` (recursos já prometidos na decisão) e à ordem fixa dos managers; menos código e sem ciclos de decisão | Aceite (F7) |
| ADR-050 | **IA corre em `MatchSimulation.step` antes do `world.tick()`**, em ticks escalonados por jogador (`think_interval` ≥ 0,5 s, tática à parte); comandos para a fila normal, aplicados no passo 1 do mesmo tick; orçamento de ações por balde de fichas (APM do perfil) | IA como `SimSystem` dentro do tick; IA em *thread* | A IA lê um mundo estável (fim do tick anterior) e só escreve por `Command`; fora do `World.tick` não altera a ordem fixa dos sistemas (§7.3); o APM é o travão de eficiência sem batota | Aceite (F7) |
| ADR-051 | **Estado da IA na chave opcional `ai` do envelope da `MatchSimulation`** (mesmo padrão de `path_queue`/`commands`); `World` continua **v4** sem *bump*; dados sem `ai` = partida sem IA; dificuldade desconhecida = dados inválidos; RNG gravado como **texto** (o JSON perde a precisão de 64 bits) | Bump do World para v5 com a IA dentro | A IA é um controlador (L3), não estado do mundo; gravações antigas continuam válidas; o teste de cenário prova que uma partida carregada continua idêntica (hash do mundo e estado das IAs) | Aceite (F7) |
| ADR-052 | **Perceção da IA por sectores de 8×8 células**: observadores (unidades com `def.sight`, edifícios concluídos com `GameRules.building_sight` = 7) agrupados por sector; fontes de recursos **catalogadas uma vez por sector explorado** (as novas — carcaças — quando vistas); a base inimiga é **deduzida por simetria** do mapa (o palpite de um jogador), nunca lida | Consultar a `Vision` por entidade (ainda não há Vision por jogador); procurar fontes no mapa todo | Sem batota e barato: uma passagem por refresh e testes só contra os 3×3 sectores vizinhos; o catálogo baixou o p99 da decisão Normal de 7,6 para ~3,5 ms. Quando existir `Vision` (M2), o `AIKnowledge` passa a lê-la | Aceite (F7) |
| ADR-053 | **`VictorySystem` derivado do mundo**: derrotado quem não tem unidades vivas nem edifícios relevantes (concluídos ou com progresso; recursos como quintas não contam); vence o último; eventos `player_defeated`/`match_ended`; corre no fim do tick (passo 10) a cada 20 ticks; **sem estado gravado** (recalculado do mundo ao carregar) | Regicídio/maravilha já agora; estado gravado | Regra de eliminação é a mínima para "partida completa"; outras condições entram por modo (M2) | Aceite (F7) |
| ADR-054 | **Início de partida a dois em `MatchStart`** (`MatchSetup.start_cells`: duas posições em terra ligadas, distância mínima; cada uma com Paço, aldeões e recursos com semente própria) usado pelo jogo (`SessionStart`: jogador 1 contra IA 2), pelo soak, pelos testes e pelo benchmark; dificuldade no `MapRequest.ai_difficulty` (`--ai=`, menu; `none` = *sandbox*) | Configuração de partida completa (M2) | Um único caminho de arranque para jogo, testes e soak; o pedido de partida continua no `MapRequest` até haver `MatchRequest` (T-25) | Aceite (F7) |
| ADR-055 | **Dificuldade sem vantagens**: os perfis diferem em reação, APM, profundidade de planeamento, poupança para o prioritário, divisão adaptativa da recolha, calendário militar, counters, micro e adaptação — nunca em recursos, custos ou visão; sem nível "Imperial" nem omnisciência no M1 | Bónus económico/omnisciência declarados (plano do M0) | Pedido explícito do brief; perfis validados (≤ 2 Hz) e ordenados por teste (Fácil ≤ Normal ≤ Difícil) | Aceite (F7) |
| ADR-056 | **Interface em pixel art à escala inteira com pele própria gerada**: escala da UI = `floor(altura/540)` (1–4; tela lógica 960×540 a 1080p/4K e 1280×720 a 720p/1440p; valores manuais antigos arredondados); fonte bitmap original *Old World Pixel* (BMFont, corpo 15/título 30/herói 45 px lógicos); molduras 9-slice, 56 ícones 16×16, 89 retratos 32×32, fundo e logótipo gerados por `tools/generate_ui_art.sh` (determinístico, testado); `UIThemeBuilder` gera o tema do projeto com variações (`ParchmentPanel`, `SlotButton`, `TitleLabel`, barras…) | Escala fracionária (100–200%) com fonte vetorial; fonte OFL de terceiros; arte desenhada à mão fora do repositório | Pixel art só fica nítida a fatores inteiros; a fonte própria cobre os acentos PT e evita licenças; gerar em código mantém tudo reprodutível e auditável (sem traçado de outros jogos) | Aceite (F8) |
| ADR-057 | **`MatchStats` no estado do `World` (gravação v5)**, contado a partir dos eventos já emitidos (`World.push_event` → `record`) e das entregas, com amostras de população a cada 30 s | Contar na UI/sessão; recalcular no fim a partir de um registo de eventos | O ecrã final tem de sobreviver a gravar/carregar e a partidas longas; os eventos já existiam, por isso o custo é uma `match` por evento | Aceite (F8) |
| ADR-058 | **HUD final construído em código a partir de *widgets*; apresentação de eventos na app**: `MatchHud` (barra superior, minimapa, botão de aldeões inativos, painel de seleção, grelha 5×3 com atalhos Q…B e fila, notificações, faixa de era) não decide nada — `HudEvents` (mensagens, notificações, alertas, faixa) e `WorldFeedback` (textos flutuantes no mundo) traduzem eventos do jogador local; novo evento `resources_deposited` (sem estado); ferramentas de debug numa camada oculta (F10); minimapa repinta só as células dos objetos que mudam (sinais do `WorldMap`) | Cena `.tscn` por painel; sessão a formatar eventos; minimapa reconstruído a cada mudança | Painéis gerados escalam com dados (páginas de construção/treino por civilização); a sessão fica abaixo de 300 linhas; reconstrução total do minimapa custava ~6 ms (96²) a cada árvore abatida, repintura 0,01 ms | Aceite (F8) |
| ADR-059 | **A campanha é um controlador que emite `Command`**: `MissionRunner` é um `SimSystem` no passo 11 do tick ("Campaign triggers"), avalia triggers e objetivos a 4 Hz (`EVAL_PERIOD` = 5 ticks) e muda o mundo só por comandos; três **comandos de cenário** novos (`SpawnUnitsCommand`, `GrantResourcesCommand`, `TransferUnitsCommand`) só são aceites com `player == 0` e são tratados por `ScenarioOrderHandler` (Production); ataques e movimentos usam os comandos normais | Runner a escrever no `World` diretamente; runner na app fora do tick | Mantém a regra de ouro 5 (jogador, IA e campanha iguais perante o mundo), torna as missões reprodutíveis e testáveis headless e garante que os comandos de cenário nunca chegam do jogador ou da IA |
| ADR-060 | **Etiquetas de entidades no `World` (`EntityTags`, gravação v6)**: tag → ids de unidades e de edifícios (espaços separados), guardados mesmo depois da morte para distinguir "nunca existiu" de "foi destruído"; consultas devolvem só o que existe; v5 → v6 começa sem etiquetas | IDs fixos nos dados da missão; componente de etiqueta em cada entidade | Os IDs dependem da ordem de criação; as etiquetas sobrevivem a gravar/carregar e a `spawn_units` dinâmicos, e `tag_destroyed` precisa de memória — fica um dicionário pequeno no mundo, não um campo por entidade |
| ADR-061 | **Missões 100 % em dados com catálogos fechados**: 17 condições (`ConditionCatalog`) e 20 ações (`ActionCatalog`); mapas desenhados à mão em texto (`MissionMapDef` + legenda); `MissionValidator` verifica referências, catálogo, decidibilidade dos objetivos, fontes e traduções; **sem `MissionScript`** | *Escape hatch* em GDScript por missão (plano inicial); mapas gerados com sementes | O brief pede missões configuráveis por dados sem lógica espalhada pelo motor; as 4 missões couberam no catálogo — o *escape hatch* fica por criar até haver necessidade comprovada (regra dos 2 usos mantém-se) |
| ADR-062 | **Estado da missão na chave opcional `mission` do envelope da `MatchSimulation`** (mesmo padrão da IA, ADR-051): `MissionState` (objetivos, disparos, pendentes, variáveis, temporizadores, diálogos, Códex, resultado) + dificuldade e jogador; carregar exige o mesmo `MissionDef`; o runner guarda o `World` por **referência fraca** | Estado dentro do `World` (v7); referência forte | A missão é um controlador (L3), não estado do mundo; a referência forte runner↔mundo formava um ciclo de `RefCounted` que mantinha a partida viva depois de terminar (fuga detetada no smoke, teste de regressão em `test_mission_start`) |
| ADR-063 | **Conteúdo de campanha escrito em fontes GDScript (`tools/campaigns/<civ>.gd`) e gerado para `.tres` de forma determinística** (`tools/generate_campaigns.sh`; ids de sub-recursos fixos); `test_campaign_content` exige que a geração reproduza `data/` | Editar só os `.tres` no inspetor; JSON próprio | Uma missão tem centenas de sub-recursos: a fonte é revisível num *diff* e legível (mapa ASCII, triggers em linhas), o resultado continua a ser `Resource` editável e carregado como qualquer def; a reprodutibilidade impede divergência silenciosa entre fonte e dados |
| ADR-064 | **Progressão em perfil próprio na app**: `CampaignProgress` (L3, puro) gravado por `ProfileStore` em `user://profiles/<id>/profile.json` — versionado, escrita atómica, SHA-256 do JSON canónico, ficheiro inválido posto de lado (`.bad`); `CampaignService` liga catálogo, perfil e resultado; `MissionEvents` traduz eventos do runner para a UI | Progresso dentro das gravações de partida; `ConfigFile` | O progresso sobrevive às partidas e não pode ser perdido por um ficheiro corrompido; a UI recebe valores simples, sem conhecer o runner |
| ADR-065 | **Historicidade como dado**: `HistoryNoteDef`, `CharacterDef` e `CodexEntryDef` têm estatuto `FACT` / `LEGEND` / `CREATIVE` mostrado em selo, e fonte obrigatória fora de `CREATIVE`; cada missão tem os três tipos; retratos e mapas de campanha desenhados em código a partir dos dados (`CharacterPortraitArt`, `CampaignMapArt`) | Texto livre com a distinção no próprio parágrafo; ilustrações externas | O brief exige distinguir facto de ficção: como dado é verificável por teste e visível de forma consistente; a arte gerada é original, determinística e sem licenças de terceiros |
| ADR-066 | **Ficheiro de partida binário com cabeçalho legível e integridade** (F10): cabeçalho JSON sem compressão (lido sozinho pela lista), carga `Dictionary` JSON-compatível guardada como Variant binário + Zstd, SHA-256 de todo o ficheiro, escrita atómica com `.bak`, ficheiros danificados postos de parte como `.bad` | JSON comprimido (ADR original de §11) não continua bit a bit (≈ 1/3 dos `float` mudam o último bit); `ResourceSaver`/objetos acoplariam o formato às classes e permitem código no ficheiro. Substitui a linha "Formato" original de §11 |
| ADR-067 | **Gravação ao nível da sessão por `MatchSnapshot` + `SessionLoader`; *slots* fixos** (F10): o *snapshot* junta a simulação e a sessão à volta dela (pedido, missão e dificuldade, câmara, grupos, relógio); 10 manuais + rápida + 3 automáticas em rotação; `SaveService` (app) faz a ponte com o `GameManager` e o ecrã; recusa durante diálogos que pausam | Gravar só o `World` perde câmara, grupos e missão; nomes livres de ficheiros complicam a UI e a recuperação. A rotação de três automáticas limita o disco e protege de uma gravação feita num mau momento |
| ADR-068 | **`AuraSystem` como passo próprio depois do `CombatSystem`, com reforços no `Combat` (gravação v7)** (F10): período de 4 ticks, reutiliza o índice espacial do combate, aplica o maior reforço (não acumulável); unidades de apoio definem `aura_radius`/`aura_tags`/`aura_attack`/`aura_speed` e `fortified_range`/`fortified_radius` na `UnitDef` | Modificadores no `ModifierStack` são por jogador e def, não por posição; calcular a aura em cada ataque multiplicaria consultas espaciais. Acumular auras daria pilhas de escaldos — degenerado |
| ADR-069 | **Tipos de mapa da Batalha Livre como dados (`MapTypeDef`) e simetria pontual** (F10): os 5 tipos do GDD são `.tres` em `data/maps/templates` lidos por `TypedMapBuilder` (terreno amostrado em meio mapa e espelhado, rio com vaus, anel de montanhas, clareiras e passagem garantidas); `MatchSetup.mirror_of` copia a posição inicial do jogador 1 espelhada para o 2 | Geradores por tipo em código violariam "conteúdo é dados"; posições geradas por semente própria deixavam distâncias e recursos diferentes (T-30). A simetria pontual garante equidade exata a dois jogadores; com 3+ jogadores será precisa simetria rotacional |
| ADR-070 | **Exportar os recursos de texto tal como estão (`export/convert_text_resources_to_binary=false`) e verificar a paridade dos dados no pacote** (F11) | Manter a conversão (por omissão no Godot 4.7) e contornar campo a campo; guardar os `.tres` como `.res` no repositório | A conversão do exportador esvaziava `PackedStringArray`/`PackedVector2Array` e alguns campos: as 8 missões perdiam as linhas do mapa e o mapa de campanha as etiquetas (bloqueador presente desde a F9, invisível nos testes que correm no projeto). 13 recursos divergiam com a conversão, 0 sem ela; o `ResourceSaver` binário não tem o problema, só o conversor. `tests/tools/export_parity.gd` compara cada `.tres` de `data/` (digest por propriedade) entre projeto e pacote e corre em `tools/export.sh` antes do smoke; custo: PCK com texto (+~1 MB) e carregamento ligeiramente mais lento | **Aceite (F11)** |
| ADR-071 | **`RegionMap` incremental com cache de transitabilidade** (F11) | Recálculo total preguiçoso (F1★b); recálculo total em C++/GDExtension; orçamento de tempo por tick | O recálculo total (~46 ms em 128², 131 ms em 256²) disparava em cada árvore abatida ou fundação colocada: 163 picos > 20 ms em 25 min de IA vs IA. A remoção junta as células à região à volta; a colocação só limpa as células quando uma pesquisa local (retângulo + 2) prova que o contorno continua ligado; divisão/fusão real, bolsão ou terreno → recálculo total, agora 1,8 ms (cache `PackedByteArray` + fila fixa). Partição igual à do recálculo total (teste de propriedade); a numeração pode diferir e o código só compara por igualdade. Resultado: 0 picos > 20 ms nas mesmas partidas | **Aceite (F11)** |
| ADR-072 | **Distribuição Windows como ZIP portátil, avisos de terceiros gerados do motor e sessão de QA dentro do jogo** (F11) | Instalador (Inno/NSIS/MSIX); avisos copiados à mão; sessão longa só em script de teste | ZIP: sem privilégios nem registo, desinstala-se apagando a pasta, coerente com `%APPDATA%` para dados. `tools/package_windows.sh` = export release + paridade + smoke + LEIA-ME/README (CRLF) + `THIRD_PARTY_LICENSES.txt` gerado por `LicenseNotices` (o mesmo texto do ecrã Créditos) + SHA-256; o `.exe` (ícone e versão embutidos pelo exportador, sem rcedit) não é assinado (aviso SmartScreen documentado). `-- --qa-session=<min>` (`QASession`, ao lado do `--smoke-test` e do `--capture`) corre a sessão longa no jogo real, também no `.exe`, porque os scripts `-s` não veem as autoloads | **Aceite (F11)** |

---

## 15. Problemas técnicos e decisões em aberto

| ID | Questão | Proposta / próximo passo |
|---|---|---|
| T-01 | Versão exata do Godot 4.x | **Resolvido (F0.1):** 4.7.2-stable (ADR-010) |
| T-02 | Ordenação de edifícios grandes (ADR-008) | **Resolvido para objetos estáticos (F1):** fatias verticais com prova automática e capturas. **F1★b:** unidades em movimento no mesmo y-sort, verificadas em capturas nas 4 resoluções junto a árvores, penedos e picos. **F4:** revalidado com edifícios reais (6 tipos × 4 etapas, aldeões a passar à frente e atrás, fazendas na camada do chão) em capturas nas 4 resoluções |
| T-03 | Escala real com 500 unidades | **S4 headless medido (F1★b):** 500 unidades em 160² → tick médio 2,7–4,3 ms, p95 4,1–10,3 ms (NAVIGATION §10) — GDExtension **não** é necessária por agora. Pendente: S4b (500 vistas) em hardware de referência. **F4:** `bench_economy.gd` — 500 aldeões a recolher → tick médio 6,5 ms, p95 10,3 ms (orçamento v1.0: 12 ms); a construir → 1,8 / 3,9 ms |
| T-04 | Cor de equipa sem quebrar batching | **Resolvido (F5):** shader de paleta com um material partilhado por jogador (ADR-038). Medir o custo do shader em hardware de referência (T-12) |
| T-05 | Unidades grandes (cerco) com raio > 0,5 célula | Pathfinding com *clearance* (grelha por tamanho) vs. caminho normal + steering; decidir no Vertical Slice |
| T-06 | Determinismo estrito (lockstep) | **Não** é requisito (sem multiplayer). Objetivo: reprodutível com semente para testes. Registar se mudar |
| T-07 | Ambiente de execução de testes | **Resolvido (F0.1):** Godot 4.7.2 + templates instalados a partir das *releases* oficiais; suite, lint, smoke e exports correm headless. Workflow CI em `.github/workflows/ci.yml` (inativo enquanto o projeto viver numa subpasta de outro repositório) |
| T-08 | Export Windows com ícone/metadados a partir de Linux | F0.1: `application/modify_resources=false` (sem rcedit). O Wine 9.0 deste contentor falha no próprio `wineboot` (`free(): invalid pointer`), por isso o `.exe` é validado com o motor Linux via `--main-pack` (mesmo PCK embebido). **Pendente:** smoke test do `.exe` em Windows real ou runner `windows-latest`. **Resolvido (F11):** `application/modify_resources=true` — o exportador 4.7.2 embute ícone (7 tamanhos) e versão 0.10.0.0 sem rcedit (verificado nos bytes do `.exe`); a execução real em Windows continua por fazer (R-14) |
| T-09 | Localização de nomes de unidades históricas | Chaves de tradução desde a Fase 0; glossário PT/EN em HISTORICAL_REFERENCE.md |
| T-10 | Git LFS para PNG/áudio/`.aseprite`/`.blend` | F1: continua adiado — os únicos PNG são placeholders gerados (≈ 32 KB no total, ADR-018). Decidir antes do primeiro lote de arte final |
| T-11 | Identificadores de código | Código, nomes de ficheiros e IDs em inglês; documentação em PT-PT; textos de jogo por chaves de tradução |
| T-12 | Nº de nós da camada de entidades em mapas grandes | F1: 1 nó por árvore/obstáculo (+ fatias) → 128² ≈ 3,9 k nós, 256² ≈ 15,6 k. O *culling* do motor mantém o custo de frame estável no llvmpipe, mas falta medir em hardware de referência. Se exceder o orçamento: agrupar árvores por *chunk* (MultiMesh / desenho em lote) — com benchmark antes/depois | **F1★b:** +1 `Sprite2D` por unidade (500 unidades = 508 nós na camada; `refresh` 1,1 ms headless)

| T-13 | Cor de equipa das unidades | **Resolvido (F5):** ADR-038; unidades e edifícios repintados por dono, animais sem material |
| T-14 | Custo de navegação em grupos grandes | F1★b: 1 A* por unidade; repaths ≈ metade dos A*; picos de tick (até 29 ms com 500) nos ticks de ordem. Opções medidas a seguir: desvio local antes de A* completo, caminho partilhado por grupo, flow field (NAVIGATION §12) |
| T-15 | Custo do `EconomySystem` cresce mais do que linearmente | F4: 0,6 / 1,35 / 4,2 ms por tick com 100 / 250 / 500 aldeões (depois da otimização do depósito: 8,05 → 4,2 ms). Candidatos medidos a seguir: índice de depósitos por jogador e tipo, `StringName` de estatística pré-calculado, contagens de recolectores incrementais em vez de recontar por tick. **F11:** o pico de 40 ms era o recálculo do `RegionMap` (ADR-071); com 500 aldeões p95 16,2 → 12,5 ms; o custo médio (≈ 4,8 ms) mantém-se e fica para o v1.0 (4 jogadores) |
| T-16 | Recolectores por jazida | GAME_BALANCE §2.1 previa "1 por célula adjacente" para ouro/pedra; a F4 deixa sem limite (`max_gatherers = 0`) — a aglomeração resolve-se pela ocupação de células adjacentes (2×2 → até 12; 2×1 → até 10). Decidir no balanceamento do MVP |
| T-17 | Lenhadores em florestas densas | No benchmark (bosques 2×2 com corredores de 1 célula), a madeira por lenhador cai com a densidade (100 → 330, 500 → 150 em 60 s): congestionamento nos corredores (T-14). Avaliar escolha de árvore por proximidade ao depósito/área livre quando a IA económica existir |
| T-18 | Custo da aquisição de alvos | F5: ≈ 55% do `CombatSystem` (5,9 ms/tick com 500 em batalha; p95 total 11,5 ms, orçamento 12). Candidatos a medir: consulta única que devolve inimigo mais próximo + aliado atacado num só varrimento; memória "atingido há pouco" para saltar scans de unidades sem inimigos perto. Um escalonamento extra dos repaths de perseguição foi medido **sem ganho** e revertido (mudava o resultado das batalhas) |
| T-19 | Pico no primeiro tick de uma batalha grande | F5: 24,8 ms (máx.) com 500 unidades quando todas recebem ordem de ataque no mesmo tick (pedidos de caminho, T-14). Opções: escalonar ordens de grupo; caminho partilhado por grupo |
| T-20 | Posturas e ataque-movimento | Fora do âmbito da F5 (trela fixa de 8 células, ADR-033). Necessário antes da IA militar: definir posturas em `GameRules`/defs e o comando de ataque-movimento |
| T-21 | Animações de ataque e morte | F5 usa investida de 3 px e corpo rodado 90° (legível, mas provisório). Frames dedicados quando houver arte final (ART_GUIDELINES §4.2) |
| T-22 | Custo de desenho do `CombatOverlay` com seleções grandes | F5 (llvmpipe, 1920×1080): batalha de 500 com 250 selecionadas 40–49 ms/frame vs marcha 40 ms — software rendering, não representativo. Medir em hardware de referência; se pesar: barras num `MultiMesh` ou só no ecrã visível |
| T-23 | Unidades de cerco ocupam 1 célula | F5: aríete e catapulta usam a mesma grelha que a infantaria (T-05 continua aberto) |
| T-24 | VRAM dos atlas por arquitetura | F6: cada atlas de edifícios tem 1024×2464 RGBA ≈ 10 MB; com 4 civilizações + genérico podem estar 5 carregados (≈ 50 MB). Aceitável no M1; no M3 compactar a grelha (vários edifícios não usam a altura toda) ou carregar só as arquiteturas em jogo |
| T-25 | `MapRequest` como pedido de partida | F6: `player_civ`/`enemy_civ` vivem no `MapRequest` (menu e `--civ=`). Mover para um `MatchRequest` (mapa + jogadores + civilizações + IA) quando existir a configuração de partida do M2 |
| T-26 | Mudar de civilização não volta a pintar edifícios desenhados | F6: só acontece no arranque e em debug/capturas (a civ escolhe-se antes da partida). Se a campanha precisar (mudança de dono), a `WorldView` deve reagir a um evento de mudança de civ/dono |
| T-27 | Pico ao concluir uma investigação | F6: `refresh_player` 1,6 ms com 500 unidades (evento raro, fora do *hot path*). Se pesar em partidas de 4 jogadores: reconstruir só as defs tocadas pela tecnologia concluída |
| T-28 | Duração da suite com a fotografia de balanceamento | F6: `BalanceSnapshot.build()` ≈ 2,7 s por execução (10 simulações). Se crescer com mais civilizações, correr os cenários uma vez por suite e partilhar o resultado |
| T-29 | Reconstrução completa do `RegionMap` | F7: preenchimento de 96×96 ≈ 25 ms, ~5 vezes/min numa partida (cada árvore esgotada marca o mapa sujo); paga por quem consulta primeiro (navegação ou o filtro de alvos do ataque da IA — picos > 20 ms em 14/40 IAs no soak final; a caça da IA deixou de consultar regiões, p99 mediano 4,47 → 3,87 ms). Atualização incremental (só a vizinhança do obstáculo removido) ou reconstrução fora do tick |
| T-30 | Posições iniciais sem equidade de recursos | F7: `MatchSetup` garante mínimos por posição, mas o gerador não equilibra o resto do mapa — no lote final de 8 partidas Difícil vs Fácil o Difícil só perde a semente 4 a partir da posição 1. Medir recursos acessíveis por posição e espelhar/compensar (M2, configuração de partida) |
| T-31 | Aldeão encurralado impede a vitória | F7: uma unidade numa bolsa isolada (região própria) não pode ser alcançada; a regra de eliminação (ADR-053) nunca termina. Opções: rendição/derrota sem edifícios após N min, revelar e permitir ataque à distância, ou impedir bolsas na construção |
| T-32 | Ritmo do Normal abaixo das metas do AI.md §8 | F7: Era II 12:00–15:57, mediana 13:18 (meta 9–13; 12/40 dentro), 22–25 aldeões aos 12 min, média 23,7 (meta ≥ 25), 1.º ataque 15:16–22:33, mediana 16:46, 25/40 IAs (meta < 16). Afinar abertura (`BuildOrderDef`) e tempos de recolha, ou rever as metas com o balanceamento do M4 |
| T-33 | Espaço de construção da IA esgota-se | F7: após ~40 min o raio 4–16 em torno do Paço fica cheio ("no room" no log) e os aldeões ficam ociosos. Atenuado: o `AIBasePlanner` gastava o orçamento de 360 candidatos nos anéis interiores cheios e já não chegava aos exteriores; agora só contam as verificações completas; anéis em torno de depósitos/expansão quando houver segundo Paço |
| T-34 | Scripts da IA acima do alvo de 300 linhas | F7: `ai_builder` 358, `ai_knowledge` 342, `ai_military` 334 (≤ 400). Próxima adição: extrair a lista de desejos do construtor e a caça/sectores do conhecimento |
| T-35 | Minimapa sem nevoeiro de guerra | F8: o minimapa mostra o mapa e as unidades de todos (como a vista do mundo). Quando existir `Vision` por jogador (M2), desenhar só o explorado/visível |
| T-36 | Textos flutuantes seguem a escala automática da UI | F8: `FloatingTexts.text_scale` usa `DisplayMath.auto_ui_scale`, não a escala escolhida nas Opções (a camada do mundo não conhece o `Settings`). Passar a escala efetiva pela sessão |
| T-37 | Atalhos da grelha fixos | F8: Q W E R T / A S D F G / Z X C V B em `CommandPanel.HOTKEYS`; o GDD pede atalhos remapeáveis (v1.0) — mover para ações do `InputMap` com ecrã de controlos |
| T-38 | Scripts de UI/app acima de 300 linhas | F8: `world` 398 (comentário de versões condensado para caber), `command_panel` 371, `selection_panel` 349, `world_capture` 346, `smoke_test` 335 (≤ 400). Candidatos: `WorldEvents`/consultas fora do `World`, páginas da grelha (`CommandPages`), vista de grupo do painel de seleção e passos do smoke em ficheiros próprios |
| T-39 | População das missões | F9: a Fuga de Stiklestad e a Perseguição dos Merkits começam com limite de população 0 (barra "18/0" a vermelho, sem efeito porque não há produção), as Cinzas de Kaifeng com 21/20. Dar às missões um limite próprio (`MissionPlayerDef.population_cap`) ou casas iniciais |
| T-40 | Câmara mostra o vazio fora dos mapas pequenos | F9: os mapas das missões (64² a 112×64 células) deixam ver fundo preto nas bordas; limitar a câmara ao retângulo do mapa (também útil na Batalha Livre) |
| T-41 | Jin sem civilização própria | F9: os Jin das Cinzas de Kaifeng usam as unidades mongóis (declarado na nota CREATIVE). Criar uma civ Jurchen/Jin quando houver capacidade de conteúdo, ou um "reskin" de inimigo por dados |
| T-42 | Ações do catálogo por fazer | F9: `reveal_area` (sem nevoeiro), `ai_directive` (IA sem diretivas de missão), `play_sound/music` (sem áudio), alianças. Entram no catálogo quando o sistema de que dependem existir |
| T-43 | Scripts da app acima de 300 linhas | F9: `smoke_test` 335 → 362, `game_session` 297 → 357 (≤ 400); `world` 399. Candidatos: passos do smoke em ficheiros próprios (`SmokeCampaign`), arranque de missão vs Batalha Livre da sessão em `SessionStart`/`MissionSession` |
| T-44 | A IA não usa unidades de apoio | F10: o `AIArmyComposer` só escolhe unidades que atacam (`can_attack`), por isso nunca treina o escaldo e só treina o estafeta do *yam* como cavalaria. Ensinar a composição a juntar 1 apoio por grupo de N quando o *counter* o permitir |
| T-45 | Toxotes no Campo de tiro e fortificações só com o Paço | F10: o GDD fala de "Quartel de Guarda" (edifício inexistente); o reforço de alcance usa a etiqueta `fortification`, hoje só no Paço da Vila. Muralhas e torres (M4) recebem a etiqueta sem código novo |
| T-46 | Modelo de mapa por omissão e "agricultura rica" | F10: o menu abre ainda em Continental; o Rio Amarelo representa a fertilidade só com terra aberta (não há bónus de quinta por terreno). Decidir o modelo por omissão com a revisão de design; fertilidade exige um modificador por terreno |
| T-47 | Ficheiro adulterado com *digest* forjado | F10: um ficheiro com SHA-256 recalculado e bytes de Variant malformados é rejeitado (`INVALID`), mas o `decode_var` do motor escreve erros na consola antes. Validar a estrutura do Variant antes de o descodificar, ou aceitar (exige edição deliberada) |
| T-48 | Scripts acima de 300 linhas (F10) | `world` 399, `selection_controller` 383, `smoke_test` 380, `ai_knowledge` 374, `game_session` 372, `selection_panel` 357, `game_manager` 355 (≤ 400). Candidatos: `SaveFlow` fora do `GameManager`, passos do smoke em ficheiros, chips do painel de seleção num *widget* |
| T-49 | Lados históricos sem civilização própria (cont. T-41) | F10: a cidade siciliana usa a civ bizantina e os Jin da Passagem de Juyong a chinesa (nas Cinzas de Kaifeng usam a mongol). Declarado nas notas CREATIVE; resolve-se com civs de "inimigo de campanha" ou *reskins* |
| T-50 | Congestionamento em corredores de 1 célula (F11) | Soak: 2 unidades 30–35 s à espera atrás de aliadas paradas a combater num corredor de 1 célula (fiordes, continental); resolvem-se sozinhas. Candidatos: trocar de lugar com aliadas paradas em `ATTACKING`, ou formações a evitar corredores estreitos. Medir com `QAInvariants` (`congestion`) |
| T-51 | p95 do cenário sintético "250 dispersos" acima do orçamento VS (F11) | `bench_units` 250 dispersos: p95 9,3 ms (orçamento 8); dominado pelo orçamento de 16 A*/tick (ADR-021). Nas partidas IA vs IA o tick médio é ≤ 3,5 ms; no soak de 6 × 60 min o pior tick é 37,1 ms (3 janelas de 5 min acima de 20 ms em 6 h, todas em fim de partida com exércitos grandes; o perfil por sistema fica para o VS). Rever com o roster do VS (reduzir o orçamento por tick ou caminhos de grupo) |
| T-52 | IA Fácil calada enquanto poupa para a era (F11) | Soak: 120 s ou mais sem comandos, sem aldeões inativos, a juntar recursos para a era ou à espera de um edifício. Por desenho (dificuldade baixa), mas o jogador vê um adversário parado; afinar no playtest (ex.: continuar a treinar aldeões até ao alvo da era seguinte) |
