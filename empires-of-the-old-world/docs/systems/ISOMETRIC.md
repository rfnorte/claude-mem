# Estratégia de Desenvolvimento Isométrico

Estado: proposta · Relacionado: TECHNICAL_ARCHITECTURE.md ADR-002, ADR-008 · ART_GUIDELINES.md §3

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
- Com este layout, `map_to_local(Vector2i(x, y))` coincide com `IsoMath.cell_to_iso(x, y)` (centro do losango).
  **Teste obrigatório** (Fase 0, spike S1): verificar a igualdade para uma amostra de células; se o motor divergir, `IsoMath` delega no `TileMapLayer`.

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

### 5.3 Solução proposta (ADR-008): fatias verticais
- O sprite do edifício é cortado (na importação, automaticamente) em **fatias verticais de 32 px** (meio tile).
- Cada fatia é um `Sprite2D` filho com origem de ordenação na **aresta frontal do footprint por baixo dessa fatia**.
- Como as unidades nunca ocupam o footprint (edifícios bloqueiam), cada fatia ordena-se corretamente contra unidades à sua frente/atrás.
- Custo: N fatias por edifício (4×4 → 8 fatias); irrelevante para dezenas de edifícios.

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
- Limites: o losango do mapa projetado + margem; a câmara não mostra mais de ~15% de vazio.
- Movimento por bordas, teclado e arrasto; velocidade constante em píxeis de ecrã (não lógicos).
- Zoom em níveis inteiros (1×, 2×, 3×) para pixel art nítida; posição arredondada ao pixel após cada movimento.
- Minimapa: losango renderizado a partir de `MapGrid` + `Vision` numa textura de baixa resolução atualizada a 2–4 Hz.

## 8. Pixel-perfect e resoluções
- Filtro *Nearest*, `snap_2d_transforms_to_pixel`, sem escalas não inteiras de sprites no mundo.
- Interpolação de posições acontece em float; **o nó de vista é arredondado ao pixel** ao desenhar (evita *shimmering*).
- Validação: capturas em 1280×720, 1920×1080, 2560×1440, 3840×2160 — sem artefactos, sem linhas entre tiles (*seams*), UI legível.

## 9. Terreno
- Tipos v1.0: erva, terra, erva seca/estepe, areia, neve, floresta (base sob árvores), água rasa (não navegável), rocha.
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
