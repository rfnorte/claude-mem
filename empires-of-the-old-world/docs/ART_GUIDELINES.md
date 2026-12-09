# Guidelines Visuais — Empires of the Old World

Estado: proposta · Relacionado: [systems/ISOMETRIC.md](systems/ISOMETRIC.md) · regras: `.claude/rules/art-pipeline.md`

## 1. Direção
**"Iluminura em pixel":** pixel art 16-bit isométrica, cores saturadas mas controladas, inspirada em manuscritos iluminados,
mosaicos bizantinos, pedra rúnica, pintura de seda chinesa e tecidos das estepes — cada civilização com acento cultural
sobre uma base visual comum.

Prioridades (por ordem): **1. Legibilidade** → 2. Coerência → 3. Identidade cultural → 4. Detalhe.

## 2. Especificações técnicas globais

| Elemento | Especificação |
|---|---|
| Projeção | Isométrica 2:1 (dimétrica), linhas de 2 px horizontais por 1 px vertical |
| Tile base | **64 × 32 px** (losango); tiles de terreno podem ter até 64 × 48 px com detalhe vertical |
| Resolução de autoria | 1× (sem escala); o jogo amplia por fatores inteiros |
| Filtro | Nearest; sem anti-aliasing automático; sem sub-pixel no mundo |
| Paleta | **Paleta mestra de 64 cores** (`assets/palettes/master.png`) — validada automaticamente |
| Fonte de luz | Única, do **alto-esquerda** (noroeste do ecrã); sombras projetam para baixo-direita |
| Contorno | *Sel-out* de 1 px: tom escuro da cor local (nunca preto puro), mais escuro na base |
| Sombras | Sprites separados (camada de sombras com alpha uniforme 45%) — nunca pintadas dentro do sprite da unidade |
| Cor de equipa | Rampa reservada de 4 tons (magentas-chave) substituída por shader; 8 cores de jogador |
| Dithering | Só padrões ordenados em superfícies grandes (céu de ilustrações, telhados grandes); nunca em unidades |
| Formato | PNG indexado/RGBA sem perdas; *spritesheets* exportados do Aseprite com JSON |

## 3. Escala

| Categoria | Canvas | Altura visível | Notas |
|---|---|---|---|
| Aldeão | 48 × 48 | 22–26 px | Ferramentas visíveis por tarefa (machado, picareta, cesto, martelo) |
| Infantaria | 48 × 48 | 26–30 px | Escudos/armas definem a silhueta da classe |
| Arqueiros | 48 × 48 | 26–30 px | Arco sempre legível em silhueta |
| Cavalaria | 64 × 64 | 34–40 px | Comprimento ~48 px |
| Cerco | 80 × 80 | 30–48 px | |
| Heróis | 48/64 | +2–4 px da classe | Detalhe/estandarte distintivo |
| Casa (2×2) | 128 × 128 | ~100 px | |
| Edifício 3×3 | 192 × 176 | ~140 px | |
| Centro Urbano / Castelo (4×4) | 256 × 240 | ~200 px | |
| Maravilha (5×5) | 320 × 320 | ~280 px | |
| Árvore | 64 × 96 | 70–90 px | Copa com alpha nas bordas de seleção (ver §6) |

**Regra de escala:** os edifícios são intencionalmente reduzidos face às unidades (convenção RTS). Relação fixa:
altura de unidade de infantaria ≈ 28% da altura de uma Casa. Nunca reescalar sprites em jogo para "acertar".

## 4. Paleta
- **Mestra (64 cores):** 8 rampas de terreno/natureza, 6 rampas de materiais (pedra, madeira, palha, telha, metal, tecido), 4 rampas de pele, rampas de UI, neutros.
- **Acentos por civilização (8 cores cada, subconjunto da mestra):**
  - Bizantinos — púrpura imperial, dourado, azul-mosaico, branco-mármore.
  - Vikings — madeira escura, verde-musgo, vermelho-ocre, cinza-ferro.
  - Mongóis — feltro creme, azul-céu (*tengri*), vermelho-laca, castanho-couro.
  - Chineses — vermelho-cinábrio, verde-jade, telha cinzenta, dourado-pálido.
- **Cores de jogador (8):** azul, vermelho, verde, amarelo, ciano, laranja, violeta, cinza — escolhidas com contraste testado para deuteranopia/protanopia; cada cor também tem um **padrão** no estandarte/escudo (acessibilidade).
- Ferramenta de validação: `scripts/tools/validate_palette.gd` falha o CI se um PNG em `assets/sprites/` usar cores fora da paleta.

## 5. Animação

| Animação | Frames | FPS | Direções |
|---|---|---|---|
| Idle | 4 | 6 | 8 |
| Andar | 8 | 12 | 8 |
| Ataque (com frame de impacto marcado) | 6–8 | 12 | 8 |
| Morte | 6 | 10 | 4 (diagonais) |
| Recolher (madeira/ouro/pedra/comida) | 6 | 10 | 8 |
| Construir/reparar | 6 | 10 | 8 |
| Cavalaria a andar/galope | 8 | 14 | 8 |
| Edifício — fumo/bandeiras | 4–6 | 6 | 1 |
| Edifício — construção | 4 estágios | — | 1 |
| Edifício — danificado | fogo em 2 níveis (overlay) | 8 | 1 |

- **8 direções, 5 desenhadas** (S, SO, O, NO, N) e 3 espelhadas (SE, E, NE) → **só se a unidade for simétrica** (armas na mão direita invertem — aceitável para unidades genéricas, não para heróis).
- Frame de impacto do ataque registado nos metadados (`impact_frame`) — a vista sincroniza com `impact_time` da simulação.
- Antecipação e *follow-through* em ataques (1–2 frames) para legibilidade do golpe.

## 6. Legibilidade (requisitos obrigatórios)
1. **Silhueta por classe:** reconhecível só pela silhueta preta a 1×.
2. **Cor de equipa** visível em ≥ 15% dos píxeis da unidade (escudo, túnica, estandarte).
3. **Unidades atrás de edifícios/árvores:** contorno de oclusão na cor do jogador (ISOMETRIC.md §5.5).
4. **Seleção:** elipse de chão 2:1 na cor do jogador; inimigos a vermelho; aliados a amarelo.
5. **Barras de vida:** 2 px de altura, largura proporcional ao tipo, visíveis em seleção/dano/tecla Alt.
6. **Recursos:** cada tipo com cor dominante distinta (bagas vermelhas, ouro amarelo, pedra cinza-azulada, árvores verde escuro) e coerente com os ícones da UI.
7. **Contraste com o terreno:** terrenos com saturação mais baixa do que unidades e edifícios.

## 7. Interface (retro + moderna)
Implementada na F8 (ADR-056). Tudo é gerado por `tools/generate_ui_art.sh` (`tools/ui_art/`, determinístico, verificado por
`tests/unit/tools/test_ui_art.gd`); nenhum elemento é traçado de outro jogo.

### 7.1 Escala e tela lógica
- Escala da UI **inteira**: `floor(altura / 540)` entre 1 e 4 (`DisplayMath`); tela lógica 1280×720 (720p, 1440p) ou 960×540
  (1080p, 4K). Escalas manuais antigas (1,25; 1,5…) arredondam ao passo inteiro.
- Layout em contentores ancorados; o HUD é verificado nas 4 resoluções por `tests/unit/ui/test_hud_layout.gd` e por capturas.

### 7.2 Fonte
- **Old World Pixel**, fonte bitmap original do projeto (BMFont em `assets/ui/fonts/`): ASCII, acentos PT compostos, sinais
  tipográficos (`·`, `—`); tamanhos lógicos 15 (corpo), 30 (título), 45 (herói). Não tem "✓", "•" nem "»" — usar ícones.
- Texto sobre o mundo leva sombra de 1 px (`UISkin.SHADOW`).

### 7.3 Molduras e cores
- Atlas 9-slice `assets/ui/frames.png` (256²): painel de nogueira com placas de canto na cor da civilização, pergaminho, *inset*,
  botões lacados (4 estados), slots (4 estados), barras, fita, separadores. Variações de tema: `ParchmentPanel`, `InsetPanel`,
  `RibbonPanel`, `SlotButton`, `TabButton`, `TitleLabel`, `HeroLabel`, `DimLabel`, `GoldLabel`, `DarkLabel`, `RedBar`/`GreenBar`/`BlueBar`.
- Tintas: claro `#f0e6cc`, apagado `#b8a888`, escuro (sobre pergaminho) `#2a1a10`, ouro `#f2c84b`, vermelho `#ff7a64`, verde `#9ad870`.
  Recursos: comida `#ff9a7a`, madeira `#d8a868`, pedra `#c8c8d0`, ouro `#f2c84b` (iguais no HUD, nos textos flutuantes e no minimapa).

### 7.4 Ícones e retratos
- 56 ícones 16×16 (`icons.png` + `icons.json`) — recursos, ordens, atributos, tecnologias, emblemas — desenhados a ×2 na grelha e ×1 em linha.
- 89 retratos 32×32 (`portraits.png`) recortados da arte do mundo: bustos de unidades (cor de equipa por shader), máquinas e cada edifício
  em cada arquitetura. Nos slots de construção, um emblema 16×16 (`BuildingDef.icon`) distingue edifícios de silhueta parecida.
- Cada tecnologia e era tem `icon` nos dados (`TechDef.icon`); um teste garante que todos existem no atlas.

### 7.5 Componentes
- Slot 36×36 lógico: imagem, atalho no canto superior esquerdo, emblema/contagem no inferior direito, barra de progresso no fundo;
  desativado a 45% de opacidade. Tooltip em cartão de pergaminho: nome · custo com ícones · descrição · motivo (vermelho) · atalho.
- Minimapa em losango (1 px por célula a partir do `map_color` dos dados), edifícios e unidades na cor de equipa, retângulo da câmara, pings.

### 7.6 Animação e feedback
- Curtas e sem *easing* exagerado (`UIAnim`): aparecimento 0,18 s, "pop" 0,22 s, abanão 0,3 s (acaba sempre no repouso), clarão de
  número 0,5 s, clarão de slot 0,18 s; faixa de era 3 s + 0,6 s a desvanecer; textos flutuantes 1,4 s (sobem 18 px, máx. 24, empilham
  quando próximos, à escala da UI qualquer que seja o zoom). O antigo limite de 150 ms foi alargado: abaixo de ~0,2 s o abanão e o
  aparecimento não se notam a 60 Hz; nada disto atrasa uma ação do jogador.
- Notificações: até 5 linhas, 6 s, entram a deslizar e desvanecem.

### 7.x Ícone do jogo e ecrã inicial (F11)
- **Ícone:** torre de vigia em pixel art 32×32 (janelas acesas, estandarte vermelho com emblema dourado, relva, moldura dourada,
  luz de cima à esquerda) desenhada por `UIReleaseArt.build_icon_base()`; ampliado sem filtro para 16, 24, 32, 48, 64, 128 e 256 px.
  `assets/icon.png` (256) é o ícone do projeto e da janela; `assets/icon.ico` (7 tamanhos, entradas PNG) é embutido no `.exe`.
- **Ecrã inicial:** o logótipo da interface ×4 (528×272) sobre o fundo `#14141A`, sem filtro (`boot_splash/use_filter=false`).
- Gerados por `tools/generate_ui_art.sh` com o resto da interface; o teste `test_ui_art.gd` falha se os ficheiros divergirem do gerador.

## 8. Identidade arquitetónica por civilização

| Civ. | Materiais | Formas | Detalhes distintivos |
|---|---|---|---|
| Bizantina | Pedra clara, tijolo alternado, telha | Cúpulas baixas, arcos, colunatas | Mosaicos dourados, cruzes, estandartes púrpura |
| Viking | Madeira escura, turfa, pedra seca | Casas compridas, telhados íngremes | Cabeças de dragão entalhadas, escudos redondos nas paredes |
| Mongol | Feltro, madeira leve, couro | *Ger* circulares, tendas, paliçadas de estacas | Estandartes de crina (*tug*), padrões geométricos |
| Chinesa | Madeira lacada, telha cinzenta, taipa | Telhados com beiral curvo, plataformas | Colunas vermelhas, telhas vidradas verdes nos edifícios nobres |

- Edifícios genéricos têm a mesma **footprint e silhueta funcional** em todas as civilizações (o jogador reconhece um Quartel de qualquer civ.).
- Centro Urbano e Casas têm variações por era (4) — restantes edifícios: 1 variação. *(F6: ainda sem variação por era — CIVILIZATIONS §10.)*
- Unidades genéricas: **corpo base partilhado + variantes de cabeça/escudo/padrão por civilização** (custo controlado); unidades únicas e heróis são exclusivos.
- Rigor histórico visual: ver HISTORICAL_REFERENCE.md §7 (ex.: nada de capacetes com chifres).

### 8.1 Placeholders por arquitetura (F6, ADR-047)
- Um atlas de edifícios por arquitetura (`assets/placeholders/buildings_<arquitetura>.png`) com **a mesma grelha** (1024×2464, 4 etapas
  por linha) que o atlas genérico `buildings.png`: âncoras, footprints e ordenação iso são idênticos; muda a silhueta do telhado e a paleta.
- Gerados por `BuildingPlaceholderArt.build_atlas(arquitetura)` + `ArchitectureArt` (`tools/generate_placeholders.sh`); o teste
  `test_architecture_atlases_match_committed_pngs` garante que os PNG versionados correspondem ao gerador (ADR-018).

| Arquitetura | Paredes | Telhado (`ArchitectureArt.draw_roof`) | Notas |
|---|---|---|---|
| Genérica (sem civ.) | Pedra/reboco | Quatro águas | Atlas `buildings.png` |
| Bizantina | Reboco claro | Telha terracota + **cúpula** baixa | |
| Viking | Madeira escura | **Empena** íngreme de colmo verde | |
| Mongol | Feltro branco | **Tenda circular** (16 lados) com faixa de equipa no beiral | |
| Chinesa | Parede vermelha | **Pagode** em dois níveis, telha verde-escura, beirais curvos | |

- Os edifícios exclusivos desenham-se sempre na arquitetura da sua civilização (`BuildingDef.civ`); os comuns na do dono.
- A cor de equipa continua a vir do shader de paleta (bandeira/faixa azul na arte, ADR-038) — não da paleta da arquitetura.
- Unidades exclusivas (Escutato, Ulfhednar, Cavaleiro da estepe, Alabardeiro ji): atlas próprios em `MilitaryPlaceholderArt`
  (escudo grande e lança; pele de lobo e machado; gorro de pele e arco a cavalo; haste com lâmina lateral).

## 9. Inventário de assets

### 9.1 MVP (M2) — placeholders gerados
Formas geométricas iso geradas por ferramenta (`scripts/tools/generate_placeholders.gd`): losangos de terreno por tipo,
cápsulas de unidades com cor de equipa e letra da classe, blocos de edifícios com footprint correto, ícones de texto.
Coerentes entre si, nunca misturados com arte final, removidos antes do Vertical Slice.

### 9.2 Contagem estimada para a v1.0

| Categoria | Quantidade | Notas |
|---|---|---|
| Tiles de terreno | 8 tipos × 4 variantes + 6 transições × 16 ≈ **130 tiles** | |
| Decoração / recursos | ~40 sprites | árvores (4 biomas × 3), arbustos, jazidas, rochas, flores, ruínas |
| Unidades genéricas | 13 tipos × (base + 4 variantes civ.) | ~8 animações × 8 direções cada |
| Unidades únicas + especiais | 8 | |
| Heróis de campanha | ~8 | |
| Edifícios | 17 genéricos × 4 civs + 4 únicos + variações de era (TC, Casa) ≈ **100 sprites** | + 4 estágios de construção |
| Muralhas/portões | 4 civs × 16 variantes + portões | |
| Projéteis e VFX | ~25 | flechas, pedras, fogo, fumo, poeira, impacto, pólvora |
| Retratos | ~30 | unidades + personagens (2–3 expressões) |
| Ícones UI | ~150 | comandos, tecnologias, recursos, estados |
| Ilustrações de campanha | ~25 | intro/epílogo, mapas de campanha |

## 10. Pipeline de produção

| Opção | Uso recomendado | Prós | Contras |
|---|---|---|---|
| **A. Pixel art manual (Aseprite)** | Terreno, edifícios, UI, retratos, ícones | Qualidade máxima, controlo de estilo | Lento para unidades em 8 direções |
| **B. 3D → pixel (Blender)** | **Unidades e cerco** | Rotações e animações consistentes em 8 direções; mudanças baratas | Exige limpeza manual pós-render (paleta, contornos, legibilidade) |
| C. IA generativa | Apenas concept/moodboards | Exploração rápida | Inconsistência, sem grelha de píxeis, incerteza de licença — **proibida em assets finais** |
| D. Packs CC0/CC-BY | Só sons/placeholders | Custo zero | Mistura de estilos — **proibida em arte final** |

**Recomendação:** híbrido A + B. Pipeline B: modelo *low-poly* → câmara ortográfica a 30°/45° (equivale a 2:1) → render 8 direções a 2–4× →
redução para 1× com quantização para a paleta mestra → limpeza manual em Aseprite (contornos, cor de equipa, frame de impacto) → export.

Ferramentas: Aseprite (autoria), Blender (pipeline B), importação em Godot por script/plugin a partir do JSON do Aseprite
(gera `SpriteFrames` e metadados), `validate_palette.gd`, script de corte de edifícios em fatias (ISOMETRIC.md §5.3).

**Recursos humanos:** a arte é o maior custo e o maior risco de calendário. Proposta: 1 artista principal define o *style guide*
vivo no Vertical Slice (uma civilização completa) antes de escalar para as restantes; ver ROADMAP.md riscos R-05.

## 11. Áudio (orientação)
- SFX de estilo retro híbrido (sintetizado + gravações processadas, ex.: síntese tipo *sfxr* para UI, *foley* para combate).
- Música: composição original com instrumentação de cada cultura (lira bizantina, *tagelharpa*, *morin khuur*, *guzheng*) num registo 16-bit (chiptune com amostras) — a definir na M4.
- Fontes CC0/CC-BY só com registo em `CREDITS.md`.

## 12. Critérios de aceitação de qualquer asset
- [ ] Dentro da paleta (validação automática)
- [ ] Dimensões de canvas e âncora (pés/centro do footprint) conforme §3
- [ ] Luz do alto-esquerda; sombra em sprite separado
- [ ] Rampa de cor de equipa presente (unidades/edifícios)
- [ ] Silhueta legível a 1× contra 3 terrenos (erva, areia, neve)
- [ ] Metadados (impact_frame, hit rect, fatias) preenchidos
- [ ] Ficheiro fonte em `art_source/` e licença registada (se aplicável)
- [ ] Checklist de originalidade (`.claude/rules/ip-originality.md`)
