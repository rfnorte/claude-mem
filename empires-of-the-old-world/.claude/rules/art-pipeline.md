---
paths:
  - "assets/**"
  - "art_source/**"
  - "audio/**"
---
# Pipeline de arte e áudio

Referência: `docs/ART_GUIDELINES.md`.

- Especificações obrigatórias: tile 64×32, canvas por categoria (§3), paleta mestra (validação automática), luz do alto-esquerda, sombra em sprite separado, rampa de cor de equipa, âncora nos pés/footprint.
- Nunca misturar estilos/resoluções nem reescalar sprites em jogo.
- Placeholders só os gerados pela ferramenta (`assets/placeholders/`); nunca packs aleatórios na build do jogo.
- IA generativa apenas para concept/moodboard em `art_source/concept/`, nunca em `assets/`.
- Ficheiro fonte de cada asset em `art_source/`; nomes `snake_case` com civilização e categoria (`byz_house_era2.png`).
- Metadados (impact_frame, hit rect, fatias de edifício) preenchidos na importação.
- Asset de terceiros → licença compatível + entrada em `CREDITS.md` no mesmo commit.
