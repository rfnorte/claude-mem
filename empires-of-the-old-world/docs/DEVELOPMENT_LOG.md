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
