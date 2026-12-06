---
paths:
  - "scripts/presentation/**"
  - "scripts/selection/**"
  - "scenes/**"
  - "assets/**"
---
# Isométrico

Referência: `docs/systems/ISOMETRIC.md`.

- A lógica é **cartesiana** (células `Vector2i`, posições lógicas `Vector2` em células). O isométrico existe só na apresentação.
- **Toda** a conversão lógico ↔ iso ↔ ecrã passa por `IsoMath` (`scripts/presentation/iso_math.gd`). Proibido duplicar fórmulas.
- Tile 64×32 (2:1), `TileSet` ISOMETRIC + DIAMOND_DOWN; `map_to_local` tem de coincidir com `IsoMath` (teste existente).
- Origem dos nós de entidades nos **pés**/centro do footprint; entidades num nó com `y_sort_enabled`.
- Edifícios multi-célula usam fatias verticais (ADR-008); não introduzir `z_index` ad hoc para "corrigir" ordenação sem rever o ADR.
- Pixel-perfect: zoom inteiro, filtro Nearest, posição de vistas arredondada ao pixel ao desenhar; interpolação em float só nos dados.
- Direção do sprite calculada a partir da velocidade **projetada no ecrã** (8 direções; 3 espelhadas quando simétrico).
- Indicadores de alcance/área desenhados como elipses 2:1.
- Qualquer mudança de ordenação/projeção exige capturas de verificação nas 4 resoluções de referência.
