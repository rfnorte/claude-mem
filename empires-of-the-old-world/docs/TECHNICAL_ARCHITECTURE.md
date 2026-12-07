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
│   ├── technology/               # TECHNOLOGY: ModifierStack, TechSystem, AgeSystem
│   ├── civilizations/            # CIVILIZATIONS: aplicação de CivilizationDef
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
| **World** | L1 | Contentor do estado: entidades, componentes, `MapGrid` (terreno/ocupação), `SpatialGrid` (consultas espaciais), `PlayerState` (recursos, pop, era, techs). **Desde a F1:** `MapGrid`, `WorldMap` (terreno + obstáculos + regras de passagem), `DefCatalog`, `MapGenerator`/`MapRequest`/`MapAnalysis`. **F1★b:** `World` (entidades por ID, sistemas por ordem, eventos, estatísticas, `to_dict`/`state_hash`), `Entity`, `Locomotion`, `UnitOccupancy` (ADR-019), `RegionMap` | Regras de jogo |
| **Commands** | L1 | Definições de comandos serializáveis, fila, validação (dono, custo, requisitos), *dispatch* para handlers registados pelos módulos. **F1★b:** `Command`, `MoveCommand`, `StopCommand`, `CommandCodec`, `CommandQueue`, `CommandProcessor`, `CommandResult`, `CommandSystem` (passo 1 do tick, histórico) | Conhecer módulos concretos (inversão de dependência) |
| **Units** | L2 | Entidade, componentes (Health, Mover, Attacker, Gatherer, Builder, Producer, Garrison…), FSM de comportamento por unidade (Idle, Move, Gather, Build, Attack, Garrisoned, Dead). **F1★b:** `UnitFactory` (criação em células livres da mesma região), `UnitBehaviourSystem` (IDLE/MOVING/WAITING) | Pathfinding, cálculo de dano |
| **Navigation** | L2 | `AStarGrid2D`, regiões conectadas, fila de pedidos com orçamento, seguimento de caminho, resolução de congestionamento, deteção de bloqueio. **F1★b:** implementado (NAVIGATION.md §2–6) | Decidir para onde ir |
| **Formations** | L2 | Geração de *slots*, atribuição unidade→slot, sincronização de velocidade, orientação. **F1★b:** `MoveOrderHandler` (handlers de Move/Stop, formação Compacta via `DestinationPlanner`) | Pathfinding (usa Navigation) |
| **Economy** | L2 | Fontes de recursos, ciclo recolha/depósito, stock, população, Mercado, estatísticas económicas | UI |
| **Construction** | L2 | Validação de colocação, fundações, progresso, reparação, muralhas (segmentos/portões), atualização de ocupação | Desenho do *ghost* (Apresentação) |
| **Combat** | L2 | Aquisição de alvos, ciclo de ataque, `DamageCalculator`, projéteis, dano de área, guarnição ofensiva, morte | Animações |
| **Technology** | L2 | Investigação, eras, `ModifierStack` (aplicação de modificadores a stats), desbloqueios | Bónus específicos de civilização em código |
| **Civilizations** | L2 | Aplicar `CivilizationDef` no arranque: bónus (modificadores), árvore tecnológica (lacunas), unidades/edifícios únicos, mapeamento visual | Conter código por civilização |
| **Vision** | L2 | Nevoeiro de guerra por jogador (grelha de visibilidade), consultas "é visível para P?" | Desenho do nevoeiro |
| **Victory** | L2 | Avaliar condições de vitória/derrota por modo | — |
| **AI** | L3 | Jogadores IA: estratégia, economia, construção, militar; apenas `Command`s + consultas filtradas por visão | Alterar estado diretamente |
| **Campaign** | L3 | Executar `MissionDef`: objetivos, triggers, diálogos, heróis, progressão de perfil | Regras de combate/economia |
| **Save System** | L1 (+L3) | Serializar/desserializar World + controladores, versão de esquema, migrações, autosave, perfis | Saber detalhes internos (cada componente serializa-se) |
| **Selection** | L4 | *Picking* isométrico, caixa de seleção, grupos de controlo, resolução de ordem contextual → `Command`. **F1:** `CellPicker` (célula sob o cursor / selecionada). **F1★b:** `SelectionModel` (máx. 60, grupos 1–9), `SelectionController` (clique, Shift, duplo clique, caixa, ordem Move/Stop, grupos) | Alterar o mundo |
| **Presentation** | L4 | `IsoMath`, vistas de entidades (sprites, animação, interpolação), câmara, ordenação, VFX, ponte de áudio. **F1:** `WorldView`, `WorldCamera`/`CameraMath`, `DepthSort`, `MapObjectView`, `TerrainVisuals`/`ObjectVisuals`, `WorldDebugOverlay`, `CellHighlight`. **F1★b:** `UnitLayer` (vistas de unidades, interpolação, ADR-022), `UnitVisuals`, `GroundDecals` (sombras, anéis, marcadores, caixa), `NavDebugDraw` | Regras |
| **UI** | L5 | HUD, painéis, menus, ecrãs de configuração, diálogos, Códex; lê estado e emite comandos | Lógica de jogo |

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
  civilizations[Civilizations] --> technology
  formations[Formations] --> navigation
  formations --> units
  formations --> commands
  economy[Economy] --> units
  construction[Construction] --> units
  construction --> navigation
  combat[Combat] --> units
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
  ui[UI] --> commands
  ui --> presentation
  app[App Shell] --> ui
  app --> selection
  app --> ai
  app --> campaign
  app --> persistence
  app --> civilizations
  app --> formations
  app --> economy
  app --> construction
  app --> combat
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

---

## 9. Formations

Resumo (detalhe em NAVIGATION.md §7): `FormationDef` gera *slots* relativos ao destino e direção; atribuição gulosa
unidade→slot por distância (custo O(n²) aceitável até 60 unidades por grupo); o grupo move-se à velocidade da unidade mais lenta;
reformação no destino. Grupos são entidades lógicas leves (`GroupState`) gravadas com a partida.

---

## 10. Civilizations & Technology

- Arranque de partida: `CivilizationApplier` aplica `CivilizationDef` ao `PlayerState` (modificadores, árvore filtrada, unidades únicas, conjunto arquitetónico).
- `TechTree` por jogador = tecnologias globais − `disabled_techs` + `unique_techs`. UI lê a árvore resultante.
- Teste de dados obrigatório: cada civilização tem os elementos mínimos do modelo de assimetria (GDD §8) e nenhuma referência quebrada.

---

## 11. Save System

| Aspeto | Decisão |
|---|---|
| Formato | `Dictionary` → JSON → compressão (Zstd via `FileAccess.open_compressed`) |
| Porquê JSON | Legível para debug, migrações simples, independente da serialização interna de Variants entre versões do Godot |
| Conteúdo | `schema_version`, `game_version`, `created_at`, `mode`, `mission_id`, `tick`, `rng_state`, `rules_hash`, `players`, `entities`, estado dos sistemas (filas, pedidos pendentes, grupos), estado da IA, estado da campanha (triggers disparados, objetivos, variáveis) |
| Referências | IDs de entidades e IDs de defs; nunca caminhos ou referências a nós |
| Momento | Só entre ticks (nunca a meio) |
| Versões | `SaveMigrator` com cadeia `v(n) → v(n+1)`; gravações antigas de teste em `tests/fixtures/saves/` |
| Perfis | `user://profiles/<id>/profile.json` (campanha, desbloqueios, Códex, opções) separado das gravações |
| Integridade | Escrita atómica (ficheiro temporário + renomear); *checksum* para detetar corrupção |

Contrato: **cada componente e sistema implementa `to_dict()` e `from_dict()`** desde a primeira fase em que existe.
Teste de *round-trip* (gravar → carregar → gravar = idêntico) corre em CI desde a Fase 2 — preparar cedo é barato, retrofitar é caro.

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

---

## 15. Problemas técnicos e decisões em aberto

| ID | Questão | Proposta / próximo passo |
|---|---|---|
| T-01 | Versão exata do Godot 4.x | **Resolvido (F0.1):** 4.7.2-stable (ADR-010) |
| T-02 | Ordenação de edifícios grandes (ADR-008) | **Resolvido para objetos estáticos (F1):** fatias verticais com prova automática e capturas. **F1★b:** unidades em movimento no mesmo y-sort, verificadas em capturas nas 4 resoluções junto a árvores, penedos e picos. Falta revalidar com edifícios reais (F5) |
| T-03 | Escala real com 500 unidades | **S4 headless medido (F1★b):** 500 unidades em 160² → tick médio 2,7–4,3 ms, p95 4,1–10,3 ms (NAVIGATION §10) — GDExtension **não** é necessária por agora. Pendente: S4b (500 vistas) em hardware de referência |
| T-04 | Cor de equipa sem quebrar batching | Spike S3: shader com índice de equipa em `modulate`/vertex color |
| T-05 | Unidades grandes (cerco) com raio > 0,5 célula | Pathfinding com *clearance* (grelha por tamanho) vs. caminho normal + steering; decidir no Vertical Slice |
| T-06 | Determinismo estrito (lockstep) | **Não** é requisito (sem multiplayer). Objetivo: reprodutível com semente para testes. Registar se mudar |
| T-07 | Ambiente de execução de testes | **Resolvido (F0.1):** Godot 4.7.2 + templates instalados a partir das *releases* oficiais; suite, lint, smoke e exports correm headless. Workflow CI em `.github/workflows/ci.yml` (inativo enquanto o projeto viver numa subpasta de outro repositório) |
| T-08 | Export Windows com ícone/metadados a partir de Linux | F0.1: `application/modify_resources=false` (sem rcedit). O Wine 9.0 deste contentor falha no próprio `wineboot` (`free(): invalid pointer`), por isso o `.exe` é validado com o motor Linux via `--main-pack` (mesmo PCK embebido). **Pendente:** smoke test do `.exe` em Windows real ou runner `windows-latest` |
| T-09 | Localização de nomes de unidades históricas | Chaves de tradução desde a Fase 0; glossário PT/EN em HISTORICAL_REFERENCE.md |
| T-10 | Git LFS para PNG/áudio/`.aseprite`/`.blend` | F1: continua adiado — os únicos PNG são placeholders gerados (≈ 32 KB no total, ADR-018). Decidir antes do primeiro lote de arte final |
| T-11 | Identificadores de código | Código, nomes de ficheiros e IDs em inglês; documentação em PT-PT; textos de jogo por chaves de tradução |
| T-12 | Nº de nós da camada de entidades em mapas grandes | F1: 1 nó por árvore/obstáculo (+ fatias) → 128² ≈ 3,9 k nós, 256² ≈ 15,6 k. O *culling* do motor mantém o custo de frame estável no llvmpipe, mas falta medir em hardware de referência. Se exceder o orçamento: agrupar árvores por *chunk* (MultiMesh / desenho em lote) — com benchmark antes/depois | **F1★b:** +1 `Sprite2D` por unidade (500 unidades = 508 nós na camada; `refresh` 1,1 ms headless)

| T-13 | Cor de equipa das unidades | F1★b: aldeão provisório com a cor (azul) desenhada no atlas. Resolver com o spike S3 (shader de paleta) antes do segundo jogador visível |
| T-14 | Custo de navegação em grupos grandes | F1★b: 1 A* por unidade; repaths ≈ metade dos A*; picos de tick (até 29 ms com 500) nos ticks de ordem. Opções medidas a seguir: desvio local antes de A* completo, caminho partilhado por grupo, flow field (NAVIGATION §12) |