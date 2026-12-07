# Arquitetura (aplica-se sempre)

Referência: `docs/TECHNICAL_ARCHITECTURE.md` §3–7.

## Camadas
L0 core/defs → L1 world/commands/persistence → L2 sistemas → L3 ai/campaign → L4 presentation/selection → L5 ui.
Uma camada só depende de camadas inferiores, segundo o grafo em TECHNICAL_ARCHITECTURE §5.2.

## Simulação pura
- Pastas de simulação (`scripts/{core,defs,world,commands,units,navigation,formations,economy,construction,production,combat,technology,civilizations,vision,victory,ai,campaign,persistence}`) **não usam** `Node`, `get_tree()`, `Input`, `get_viewport()`, `PackedScene`, `Texture2D`, `AudioStream`.
  Exceção: autoloads de `core/` são `Node` apenas como contentores; a lógica vive em `RefCounted`.
- Estado de jogo em `RefCounted`; nenhum `_process`/`_physics_process` por entidade. Sistemas iteram listas no `World.tick()`.
- Ordem do tick é fixa (TECHNICAL_ARCHITECTURE §7.3). Alterá-la é decisão estrutural (ADR).

## Mutação e comunicação
- O mundo só muda via `Command` processado no tick (jogador, IA, campanha). Nada de "atalhos".
- Novos comandos: classe em `scripts/commands/`, handler registado pelo módulo dono, validação + teste.
- Eventos de simulação: fila do `World`, flush no fim do tick → `EventBus` (sinais tipados). UI/áudio/VFX reagem a eventos.
- Referências entre entidades por **ID inteiro**, nunca por objeto guardado a longo prazo.

## Proibido
- Dependências circulares; `class_name` usado para "furar" camadas.
- Singletons novos sem ADR. Lógica de jogo em scripts de UI ou vistas.
- Código específico de uma civilização/unidade/missão fora de dados (usar `ModifierDef`, `EffectDef`, catálogo de triggers).
