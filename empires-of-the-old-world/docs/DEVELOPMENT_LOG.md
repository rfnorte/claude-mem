# Development Log — Empires of the Old World

Registo cronológico de fases, decisões, resultados e problemas. Entradas mais recentes no topo.
Cada fase concluída **tem** de ter uma entrada (ver `.claude/rules/documentation.md`).

## Modelo de entrada
```
## AAAA-MM-DD — <Fase/ID> <título>
**Estado:** Proposta | Em curso | Em revisão | Aprovada | Rejeitada
**Objetivo:**
**Âmbito executado:**
**Ficheiros criados/alterados:**
**Testes:** (comando, resultado, nº de testes, duração)
**Consola Godot:** (erros/avisos)
**Métricas:** (desempenho, se aplicável)
**Decisões (ADR/D/T):**
**Limitações e riscos:**
**Próximo passo proposto:**
**Aprovação:** (quem/quando)
```

---

## 2026-12-06 — F0.1 Fundação Godot (brief "Fase 1 — Godot Foundation")
**Estado:** Em revisão (aguarda aprovação explícita)

**Objetivo:** projeto Godot 4 configurado para Windows, com arranque, gestor central de estados, settings, eventos, logging/diagnóstico,
escala pixel-art, menu principal temporário e base de testes automáticos — sem economia, combate nem IA.

**Âmbito executado:**
- Godot **4.7.2-stable** fixado (ADR-010); renderer Compatibility (ADR-012); avisos de tipagem como erro; filtro *nearest* + *snap* ao pixel; `stretch = disabled`.
- Estrutura de pastas definitiva (TECHNICAL_ARCHITECTURE §4) + novo módulo `scripts/app/` (ADR-011).
- Autoloads: `Log` → `EventBus` → `Settings` → `GameManager`.
- `GameStateMachine` pura: BOOT, MAIN_MENU, LOADING, IN_MATCH, PAUSED, GAME_OVER, QUITTING, com transições validadas e histórico.
- `GameManager`: ciclo de vida da sessão (nova, pausa, suspender/continuar em memória — ADR-013, vitória/derrota/rendição, reiniciar, sair), pausa global da árvore, fecho de janela.
- `Settings`: modelo `SettingsData` validado (tipos, intervalos, listas permitidas, *schema_version*), gravação atómica em `user://settings.cfg`, aplicação a janela/vsync/FPS/áudio/idioma/log; `--settings=` para corridas automáticas.
- `Log`: consola + ficheiro rotativo (`user://logs/`, 10 ficheiros) + *buffer* circular; captura de erros/avisos do motor (`OS.add_logger`); `--log-level=`.
- Overlay de diagnóstico (F12): FPS, memória, objetos/nós/órfãos, *draw calls*, estado, contadores de log, últimas linhas.
- Resolução/escala: presets 720p–4K, janela/ecrã inteiro/exclusivo, escala de UI automática ou 100–200% via `UIRoot`; zoom inteiro do mundo definido em `DisplayMath`.
- UI temporária localizada (pt_PT/en, 40 chaves): menu principal, opções, pausa, fim de partida, HUD *placeholder*.
- Testes: GUT 9.7.1, 74 testes (unitários, configuração do projeto, linter, integração do fluxo real); `SmokeTest` em jogo; `DependencyLinter`; scripts `run_tests.sh`, `check_console.sh`, `tools/export.sh`; presets de export Windows/Linux; CI escrito.

**Ficheiros criados/alterados:** `project.godot`, `export_presets.cfg`, `.gutconfig.json`, `.gitignore`, `.gitattributes`, `CREDITS.md`,
`.github/workflows/ci.yml`, `scripts/{core,app,presentation,tools}/*.gd`, `ui/{scenes,scripts,themes}/*`, `scenes/{boot,game}/*.tscn`,
`localization/ui.csv`, `audio/default_bus_layout.tres`, `assets/icon.svg`, `addons/gut/`, `tests/{unit,integration,tools}/*`,
`tools/export.sh`, documentação (TECHNICAL_ARCHITECTURE, ROADMAP, TESTING_STRATEGY, README, CLAUDE.md).

**Testes:**
- `tests/tools/run_tests.sh` → 74/74 verdes, 298 asserções, 8 ficheiros, ~0,6 s.
- `tests/tools/check_console.sh` → import, lint (0 violações), testes e smoke limpos; ~10 s.
- Smoke (28 verificações) verde em: editor headless, build Linux exportada, PCK da build Windows (debug e release) via `--main-pack`.

**Consola Godot:** 0 erros, 0 avisos (import, testes, smoke).

**Métricas:** arranque até ao menu ≈ 0,05 s (headless); smoke completo 0,5–0,7 s; pico de memória do processo 107 MB (headless);
`.exe` Windows ≈ 99 MB debug / 104 MB release (template do motor; PCK do jogo < 1 MB); 26 scripts (2 004 linhas, máx. 252) + 739 linhas de testes.

**Decisões (ADR/D/T):** ADR-007 e ADR-010 aceites; novos ADR-011 (App Shell), ADR-012 (Compatibility), ADR-013 (Continuar em memória);
T-01 e T-07 resolvidos; T-08 e T-10 atualizados; risco R-14 criado.

**Limitações e riscos:**
- O `.exe` não foi executado em Windows: o Wine 9.0 do contentor falha no próprio `wineboot`. O PCK embebido foi validado com o motor Linux (R-14).
- CI e `.claude/rules/` inativos enquanto o projeto estiver numa subpasta do `claude-mem` (R-13).
- "Continuar" só retoma partidas suspensas na sessão atual (sem gravação em disco até ao Save System).
- Tema e fonte da UI provisórios (fonte do motor); sem ícone `.ico` no executável (`modify_resources=false`).
- `gdlint`/`gdformat` (gdtoolkit) ainda não integrados no gate.

**Próximo passo proposto:** F0.2 — Spikes técnicos (S1–S5), após aprovação desta fase.

**Aprovação:** pendente.

---

## 2026-12-06 — M0 Pré-produção: proposta de design e arquitetura
**Estado:** Em revisão (aguarda aprovação explícita)

**Objetivo:** analisar o conceito, avaliar a viabilidade em Godot 4 e produzir a documentação base, sem implementar mecânicas.

**Âmbito executado:**
- GDD completo (modos Campanha e Batalha Livre, 4 civilizações, eras, economia, combate, IA, UI).
- Arquitetura técnica com módulos, camadas, grafo de dependências, modelo de dados, gravação, desempenho e ADRs.
- Planos de sistema: isométrico, navegação/formações, combate, economia, IA, campanha.
- Estratégia de testes, guidelines visuais, balanceamento v0, referência histórica, roadmap por milestones.
- `CLAUDE.md` e regras em `.claude/rules/`.

**Ficheiros criados:** `README.md`, `CLAUDE.md`, `.claude/rules/*.md`, `docs/*.md`, `docs/systems/*.md`.

**Histórico da etapa:** um primeiro brief (vista top-down/isométrica em aberto, sem campanha) foi substituído pelo brief
"Master Project Initialization V1.0" (isométrico fechado, campanha, gravações, novos documentos obrigatórios). O rascunho
`GAME_DESIGN_DOCUMENT.md`, ainda sem commit, foi reescrito como `docs/GDD.md` segundo o novo brief.

**Testes / Consola:** não aplicável (sem código).

**Decisões propostas:** ADR-001 a ADR-010 (TECHNICAL_ARCHITECTURE §14); decisões de design D-01 a D-10 (GDD §17);
questões técnicas T-01 a T-09 (TECHNICAL_ARCHITECTURE §15).

**Limitações e riscos identificados:**
- O ambiente cloud desta sessão não tem Godot e bloqueia downloads do GitHub (T-07 / R-11).
- O projeto está alojado numa subpasta do repositório `claude-mem` (R-13); `.claude/rules/` só é carregado automaticamente quando esta pasta for a raiz do projeto aberto no Claude Code.
- Valores de balanceamento são v0 e não validados.

**Próximo passo proposto:** aprovação de M0 → F0.1 (repositório e projeto base), após resolver T-07 e R-13.

**Aprovação:** pendente.
