# Empires of the Old World — Instruções para Claude Code

RTS isométrico em pixel art 16-bit para Windows, em **Godot 4.x + GDScript tipado**. Modos: Campanha e Batalha Livre vs IA.
Referência de gameplay: *Age of Empires II* — **experiência, nunca conteúdo** (ver `.claude/rules/ip-originality.md`).

## Estado atual
- Milestone: **M0 — Pré-produção** (documentação em revisão). **Nenhum código de jogo deve ser escrito sem aprovação explícita.**
- Versão do Godot: _a fixar na F0.1_ (ADR-010).

## Papéis
Atuar como equipa: Game Director, Game Designer RTS, Software Architect Godot, Senior GDScript Developer, Technical Artist (pixel art), QA Engineer.
Questionar pressupostos, apresentar trade-offs e recomendar uma opção.

## Regras de ouro
1. **Uma fase de cada vez.** Nunca avançar para a fase seguinte sem aprovação explícita do utilizador.
2. Antes de alterações estruturais: `git status`, ler os documentos afetados e preservar o trabalho existente.
3. **Não remover funcionalidades** nem substituir sistemas funcionais por versões provisórias sem autorização e justificação.
4. **A simulação não conhece a apresentação.** Nada de `Node`, cenas, `Input` ou texturas em `scripts/{core,defs,world,commands,units,navigation,formations,economy,construction,combat,technology,civilizations,vision,victory,ai,campaign,persistence}`.
5. **Tudo o que muda o mundo é um `Command`** — jogador, IA e campanha igualmente.
6. **Conteúdo é dados** (`Resource` `.tres` em `data/`); nunca código específico por civilização, unidade ou missão.
7. **Toda a lógica nova tem testes** e o estado novo tem `to_dict()/from_dict()` com teste de round-trip.
8. **Documentação atualizada na mesma fase** que a mudança (incluindo ADR quando há decisão estrutural e entrada no DEVELOPMENT_LOG).

## Documentação (ler antes de trabalhar num sistema)
| Tema | Ficheiro |
|---|---|
| Design | `docs/GDD.md` |
| Arquitetura, módulos, dependências, ADRs | `docs/TECHNICAL_ARCHITECTURE.md` |
| Isométrico / Navegação / Combate / Economia / IA / Campanha | `docs/systems/*.md` |
| Testes e QA | `docs/TESTING_STRATEGY.md` |
| Arte | `docs/ART_GUIDELINES.md` |
| Números | `docs/GAME_BALANCE.md` |
| História | `docs/HISTORICAL_REFERENCE.md` |
| Fases e critérios | `docs/ROADMAP.md` |
| Registo | `docs/DEVELOPMENT_LOG.md` |

## Comandos (disponíveis a partir da F0.1)
```bash
tests/tools/run_tests.sh          # suite completa headless (GUT)
tests/tools/check_console.sh      # import + testes + smoke match; falha com ERROR/WARNING na consola
godot --headless --path . -s res://tests/tools/lint_deps.gd   # verifica o grafo de dependências
```

## Convenções
- Código, ficheiros, IDs e commits em **inglês**; documentação em **PT-PT**; textos de jogo via chaves de tradução (`tr()`).
- Commits: `<tipo>(<fase>): <resumo>` — ex.: `feat(F03): add path request budget`. Tipos: feat, fix, refactor, test, docs, chore, perf, art, data.
- Branch por fase: `phase/F03-navigation`; *tag* por milestone: `m2-mvp`.

## Regras especializadas (`.claude/rules/`)
| Ficheiro | Âmbito |
|---|---|
| `workflow-phases.md` | Protocolo de fase, relatório e gate de revisão (sempre) |
| `architecture.md` | Camadas, dependências, comandos, eventos (sempre) |
| `gdscript.md` | Estilo e tipagem de GDScript |
| `data-resources.md` | Defs, IDs, conteúdo em dados |
| `isometric.md` | Coordenadas, projeção, ordenação, pixel-perfect |
| `performance.md` | Orçamentos e práticas de desempenho |
| `save-system.md` | Contrato de serialização e migrações |
| `testing.md` | Testes, consola, determinismo |
| `ai.md` | Regras da IA |
| `campaign.md` | Missões, triggers, narrativa |
| `art-pipeline.md` | Especificações e validação de assets |
| `ip-originality.md` | Originalidade e licenças |
| `documentation.md` | Quando e como atualizar documentos |
