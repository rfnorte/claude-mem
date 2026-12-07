# Estratégia de Desenvolvimento Isométrico

Estado: **implementado na F1 (motor de mundo isométrico, 2026-12-07)** — ver §11 · Relacionado: TECHNICAL_ARCHITECTURE.md ADR-002, ADR-008, ADR-014–018 · ART_GUIDELINES.md §3

## 1. Decisão central
**A lógica do jogo é cartesiana; o isométrico é só uma projeção.**
Todo o estado (posições, células, distâncias, alcance, pathfinding, áreas) vive numa grelha quadrada.
Apenas a camada de Apresentação converte para ecrã, através de um único módulo: `scripts/presentation/iso_math.gd`.

Benefícios: distâncias euclidianas simples, `AStarGrid2D` direto, testes sem rendering, possibilidade de mudar o ângulo
ou o tamanho do tile sem tocar na simulação.

## 2. Sistemas de coordenadas

| Espaço | Tipo | Unidade | Uso |
|---|---|---|---|
| **Célula** | `Vector2i` | 1 célula | Ocupação, edifícios, recursos, pathfinding |
| **Lógico** | `Vector2` (float) | células (centro da célula = `c + 0.5`) | Posição de unidades, alcance, velocidade (células/s) |
| **Mundo iso** | `Vector2` | píxeis do mundo | Posição dos nós de vista |
| **Ecrã** | `Vector2` | píxeis do ecrã | Input, UI, seleção (via `Camera2D`) |

### 2.1 Projeção (tile 64×32, razão 2:1)
```
TILE_W = 64, TILE_H = 32
iso.x = (lx − ly) × TILE_W/2      = (lx − ly) × 32
iso.y = (lx + ly) × TILE_H/2      = (lx + ly) × 16
Inversa:
lx = (iso.x / 32 + iso.y / 16) / 2
ly = (iso.y / 16 − iso.x / 32) / 2
```
O eixo lógico +X aponta para baixo-direita no ecrã; +Y para baixo-esquerda. A célula (0,0) é o vértice superior do losango do mapa.

### 2.2 Alinhamento com `TileMapLayer`
- `TileSet`: `tile_shape = ISOMETRIC`, `tile_layout = DIAMOND_DOWN`, `tile_size = (64, 32)`.
- ~~Com este layout, `map_to_local(Vector2i(x, y))` coincide com `IsoMath.cell_to_iso(x, y)`.~~ **Resultado do spike S1 (F1):** não coincide —
  o Godot 4.7 coloca o centro da célula (0,0) em (32, 16), ou seja, `map_to_local(c) = cell_to_iso(c) + (32, 0)`.
  Solução: a `TileMapLayer` do terreno é deslocada por `IsoMath.TILEMAP_LAYER_OFFSET = (−32, 0)`; `IsoMath` continua a ser a única fonte da projeção.
  Teste `test_iso_math.gd::test_matches_tilemap_layer_with_offset`: 1000 células, `map_to_local` **e** `local_to_map`, 0 divergências.

## 3. Consequências visuais a aceitar
- O mesmo movimento lógico tem comprimentos diferentes no ecrã: 1 célula em X ≈ 35,8 px; diagonal lógica (1,1) = 32 px vertical; (1,−1) = 64 px horizontal. Os jogadores percebem movimentos horizontais como "mais rápidos" — comportamento normal no género; não compensamos na lógica.
- O alcance circular lógico aparece como **elipse 2:1** no ecrã — os indicadores de alcance desenham-se como elipses.
- A direção do sprite (8 direções) é calculada a partir da **velocidade projetada no ecrã**, não da lógica.

## 4. Camadas de desenho (de trás para a frente)

| # | Camada | Ordenação | Conteúdo |
|---|---|---|---|
| 1 | Terreno | `TileMapLayer` | Terreno base + transições |
| 2 | Decalques de chão | z fixo | Fazendas, estradas, círculos de seleção, marcadores de ordem, rally points |
| 3 | Sombras | `CanvasGroup` (alpha uniforme) | Sombras de unidades/edifícios — agrupadas para não escurecerem ao sobrepor |
| 4 | **Entidades** | `y_sort_enabled` | Unidades, fatias de edifícios, árvores, minas, muralhas, projéteis no solo |
| 5 | Projéteis aéreos/VFX | z fixo acima | Flechas em voo, pedras, fumo, fogo |
| 6 | Nevoeiro de guerra | z fixo | Textura de visibilidade (shader) |
| 7 | Overlays do mundo | z fixo | Barras de vida, ícones de estado, *ghost* de construção |
| 8 | UI | `CanvasLayer` | HUD |

## 5. Ordenação de profundidade

### 5.1 Unidades, árvores e objetos de 1 célula
`y_sort` padrão com a origem do nó **nos pés** (centro da célula/posição). Suficiente.

### 5.2 Edifícios multi-célula — o problema
Um edifício 4×4 com um único ponto de ordenação falha: uma unidade junto ao canto esquerdo/direito do edifício pode estar
"à frente" em profundidade real mas ter `y` menor que o ponto de ordenação (ou vice-versa) → a unidade aparece atrás de
uma parede que devia tapar, ou por cima de um telhado.

### 5.3 Solução (ADR-008, validada na F1 para objetos estáticos): fatias verticais
- O sprite do edifício é cortado (na importação, automaticamente) em **fatias verticais de 32 px** (meio tile).
- Cada fatia é um `Sprite2D` filho com origem de ordenação na **aresta frontal do footprint por baixo dessa fatia**.
- Como as unidades nunca ocupam o footprint (edifícios bloqueiam), cada fatia ordena-se corretamente contra unidades à sua frente/atrás.
- Custo: N fatias por edifício (4×4 → 8 fatias); irrelevante para dezenas de edifícios.
- **Implementação F1** (`DepthSort`, `MapObjectView`): nº de fatias = `w + h`; a fatia *i* começa no vértice esquerdo + 32·*i* e ordena-se pela
  aresta frontal (esquerdo→inferior→direito, declive ½) no seu centro. Os vértices do footprint caem sempre em fronteiras de fatia.
  Fatias criadas em tempo de execução a partir do *frame* do atlas (`region_rect`), sem pipeline de corte de ficheiros.
- **Prova:** `test_depth_sort.gd` verifica, para todos os footprints de 1×2 a 5×5, que cada fatia que se sobrepõe horizontalmente a um
  objeto de 1 célula vizinho (até 3 células de distância) fica atrás dos vizinhos da frente e à frente dos de trás (0 violações);
  e capturas do padrão de teste (rocha 1×1, penedo 2×2 e afloramento 3×3 rodeados por anéis de árvores) sem erros visíveis.
  **F1★b:** unidades em movimento no mesmo nó y-sort, verificadas em capturas nas 4 resoluções (junto a árvores, penedos, afloramentos e
  picos) sem erros; falta repetir junto a edifícios reais (F5).

### 5.4 Alternativas (avaliadas no spike S2)
| Técnica | Prós | Contras |
|---|---|---|
| A. Fatias verticais (proposta) | Correta para footprints retangulares, barata | Pipeline de corte; atenção a sombras e efeitos sobre o edifício |
| B. Ponto único no canto frontal + restrição de não passar "atrás" | Trivial | Erros visíveis em cantos laterais |
| C. Ordenação topológica por sobreposição de AABB | Correta em geral | O(n²) local, implementação complexa, instabilidade (*flicker*) |

Critério de aceitação do spike: 0 erros de ordenação visíveis em 12 posições de teste à volta de edifícios 2×2, 3×3, 4×4 e 5×5,
com unidades a circular em volta (captura de ecrã comparativa).

### 5.5 Casos especiais
- **Muralhas:** segmentos de 1 célula ordenados como objetos de 1 célula; ligações escolhidas por máscara de vizinhança (16 variantes).
- **Portões:** fatias como edifícios; abertos/fechados mudam a ocupação lógica.
- **Fazendas:** decalque de chão (camada 2), não bloqueiam.
- **Unidades atrás de edifícios:** silhueta/contorno da cor do jogador visível através de edifícios (shader de *occlusion outline*) — essencial para legibilidade (P4). Opção nas definições.

## 6. Picking e seleção
- Ponto do rato → `Camera2D` → mundo iso → `IsoMath.iso_to_logic()` → candidatos via `SpatialGrid` num raio de 2 células.
- Teste final em espaço de mundo iso contra o **retângulo de hit** do sprite (definido na def visual, mais pequeno que o canvas).
- Desempate: o candidato com maior profundidade (mais à frente) ganha.
- Edifícios: teste contra o losango do footprint **ou** o retângulo do sprite (telhados altos são clicáveis).
- Caixa de seleção: retângulo de ecrã → 4 cantos convertidos para lógico → AABB de células → filtragem pelo ponto dos pés projetado.

## 7. Câmara
- Limites: o **centro** da câmara fica dentro do losango do mapa, recuado de metade da meia-altura da vista (`CameraMath.LIMIT_INSET_FACTOR = 0.5`).
  Nas pontas do losango aparece no máximo ~¼ do ecrã vazio (a meta "≤ 15% de vazio" do plano original é incompatível com ver as pontas do mapa;
  ver ADR-014). Mapas mais pequenos que a vista ficam centrados.
- Movimento por **setas**, bordas do ecrã (margem 6 px, só com a janela focada) e arrasto com o botão do meio; velocidade constante em píxeis de ecrã
  (`BASE_PAN_SPEED` 900 px/s × definição `camera_pan_speed`). WASD fica livre para atalhos de comando (ADR-014).
- Zoom em níveis inteiros **1×–4×** (roda do rato, `+`/`−`), centrado no cursor; posição arredondada ao pixel do ecrã após cada movimento.
  Zoom inicial: 1× até 1440p, 2× em 4K (`DisplayMath.default_world_zoom`).
- Minimapa: losango renderizado a partir de `MapGrid` + `Vision` numa textura de baixa resolução atualizada a 2–4 Hz.

## 8. Pixel-perfect e resoluções
- Filtro *Nearest*, `snap_2d_transforms_to_pixel`, sem escalas não inteiras de sprites no mundo.
- Interpolação de posições acontece em float; **o nó de vista é arredondado ao pixel** ao desenhar (evita *shimmering*).
- Validação: capturas em 1280×720, 1920×1080, 2560×1440, 3840×2160 — sem artefactos, sem linhas entre tiles (*seams*), UI legível.

## 9. Terreno
- **Implementado na F1** (`data/terrain/*.tres`, `TerrainDef`): 6 tipos com regras de passagem em dados.

| Terreno | ID | Transitável | Construível | Custo de movimento | Notas |
|---|---|---|---|---|---|
| Relva | `terrain.grass` | Sim | Sim | 1,0 | Base |
| Terra | `terrain.dirt` | Sim | Sim | 1,0 | Sopés de montanha, zonas secas |
| Areia | `terrain.sand` | Sim | Sim | 1,25 | Margens de água |
| Floresta | `terrain.forest` | Sim* | Sim* | 1,0 | *Chão da floresta: cada célula tem uma árvore (obstáculo) que bloqueia; ao cortar a árvore (economia) a célula fica livre — ADR-015 |
| Água | `terrain.water` | Não | Não | — | Rasa, não navegável |
| Montanha | `terrain.mountain` | Não | Não | — | Picos desenhados como decoração na camada de entidades |

- Regras combinadas (`WorldMap`): **transitável** = terreno transitável e sem ocupante que bloqueie movimento; **construível** = terreno construível
  e sem ocupante; custo = `move_cost` do terreno ou `INF`. Unidades nunca ocupam células.
- Obstáculos (`data/obstacles/*.tres`, `ObstacleDef`): árvore 1×1 (só floresta/relva), rocha 1×1, penedo 2×2, afloramento 3×3 — todos bloqueiam
  movimento e construção; só em terreno transitável.
- Tipos ainda previstos para v1.0: erva seca/estepe, neve.
- Transições via *terrain sets* do Godot no modo cantos (*Match Corners*) — 16 tiles por par de transição; transições sempre contra uma base (erva/terra) para limitar a combinatória.
- 3–4 variantes por tile base para evitar padrão repetido; decoração (pedras, flores) como camada de detalhe opcional.

## 10. Spikes técnicos da Fase 0 (validam esta estratégia antes de construir sistemas)

| Spike | Pergunta | Critério de sucesso |
|---|---|---|
| S1 Projeção | `IsoMath` = `TileMapLayer`? Picking preciso? | 100% de igualdade em 1000 células aleatórias; clique correto em 50 testes |
| S2 Ordenação | Técnica A resolve edifícios grandes? | 0 erros nas 12 posições de teste por tamanho |
| S3 Cor de equipa | Shader de paleta mantém *batching*? | 8 cores distintas; *draw calls* não crescem com nº de jogadores |
| S5 Resoluções | Zoom inteiro + UI escalável funciona? | Capturas aprovadas nas 4 resoluções |

(S4 — desempenho — está em NAVIGATION.md §10.)

**Estado após a F1:** S1 **cumprido** (1000 células, 0 divergências; picking validado por teste em 4 níveis de zoom e pelo smoke test).
S2 **cumprido para objetos estáticos** (prova automática 1×2–5×5 + capturas) e com unidades em movimento junto a objetos (F1★b, capturas). S5 **cumprido para o mundo**
(capturas nas 4 resoluções, zoom 1–4, sem *seams*). S3 por fazer.

## 11. Implementação (F1)

| Peça | Ficheiro | Notas |
|---|---|---|
| Grelha lógica | `scripts/world/map_grid.gd` | `PackedByteArray` de terreno + `PackedInt32Array` de ocupante por célula |
| Mapa | `scripts/world/world_map.gd` | Terreno, obstáculos, ocupação, regras; `to_dict/from_dict` (paleta de IDs + base64), `state_hash()` |
| Defs | `scripts/defs/{terrain,obstacle}_def.gd`, `scripts/world/def_catalog.gd` | Catálogo ordenado por ID (precursor do `DataRegistry`, ADR-016) |
| Gerador | `scripts/world/map_generator.gd`, `map_request.gd`, `map_analysis.gd` | Modelos `flat`, `test_pattern`, `continental`; 16²–256² (presets 48/96/128/160); determinístico por semente |
| Projeção | `scripts/presentation/iso_math.gd` | Conversões, cantos, máscara do losango, células visíveis |
| Ordenação | `scripts/presentation/depth_sort.gd`, `map_object_view.gd` | Pés para 1×1, fatias para multi-célula |
| Vista | `scenes/game/world_view.tscn` + `world_view.gd` | `TileMapLayer` (terreno) → `Entities` (y-sort) → overlay de debug (z 10) → realce (z 11) → câmara |
| Câmara | `world_camera.gd`, `camera_math.gd` | §7 |
| Seleção de célula | `scripts/selection/cell_picker.gd`, `presentation/cell_highlight.gd` | Clique esquerdo seleciona, direito limpa; realça o footprint inteiro do ocupante |
| Debug | `presentation/world_debug_overlay.gd`, `ui/scripts/world_debug_panel.gd`, `cell_info_panel.gd` | F1 grelha · F2 coordenadas (só com ≤ 2500 células visíveis) · F3 células ocupadas (cor por ocupante + contorno do footprint) · F4 obstáculos/passagem (vermelho = terreno bloqueado, laranja = objeto bloqueia, amarelo = não construível) |
| Arte provisória | `scripts/tools/placeholder_art.gd`, `tools/generate_placeholders.sh` | Atlas gerados por código (determinísticos, verificados por teste); TileSet gerado |

Linha de comando (depois de `--`): `--map-template=flat|test_pattern|continental`, `--map-size=<n>|<w>x<h>`, `--map-seed=<n>`.
Sem `--map-seed`, cada nova partida sorteia uma semente; "reiniciar" repete o mesmo mapa.
QA visual: `tools/capture_world.sh <pasta> 1280x720 1920x1080 2560x1440 3840x2160 -- --map-template=test_pattern --map-size=48`.

## 12. Unidades (F1★b)
| Regra | Implementação |
|---|---|
| Origem nos pés | `Sprite2D` (fotograma 48×48, pés em (24, 42)) filho do nó `Entities` (y-sort) — ordena com árvores e fatias sem regras novas |
| Interpolação | `previous_position.lerp(position, alpha)` em `float` (lógico) → `IsoMath.logic_to_iso` → **`.round()`** antes de atribuir |
| Direção | Octante do vetor de movimento **projetado no ecrã** (`UnitVisuals.facing_for`); 5 linhas desenhadas (S, SW, W, NW, N) + `flip_h` para SE, E, NE |
| Animação | Repouso 4 fotogramas a 6 fps, marcha 8 a 12 fps; fase derivada do ID (determinística; evita passos sincronizados em grupo) |
| Chão | `GroundDecals` (z abaixo de `Entities`): sombras elípticas 2:1 a 45% de alfa, anéis de seleção, marcador de ordem, caixa de seleção |
| Picking | Retângulo 18×32 px acima dos pés; desempate pelo maior `y` dos pés (o que está à frente). Pesquisa linear nas vistas (só em cliques; `SpatialGrid` quando existir) |
| Caixa | Retângulo de ecrã → mundo iso; filtragem pelo ponto dos pés |
