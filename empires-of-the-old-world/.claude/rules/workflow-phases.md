# Protocolo de fases (aplica-se sempre)

## Antes de começar uma fase
1. Confirmar que a fase foi **aprovada explicitamente** pelo utilizador. Sem aprovação → parar e perguntar.
2. `git status` limpo; criar branch `phase/<ID>-<nome>` a partir da branch principal atualizada.
3. Ler a secção da fase em `docs/ROADMAP.md` e os documentos de sistema afetados.
4. Apresentar: objetivo, âmbito (o que entra e o que NÃO entra), ficheiros a criar/alterar, critérios de aceitação, testes previstos.

## Durante a fase
- Implementar **apenas** o âmbito aprovado. Ideias fora de âmbito vão para "Próximo passo" ou para o backlog no relatório.
- Não remover nem simplificar funcionalidades existentes sem autorização; se for inevitável, parar e explicar porquê.
- Commits pequenos e coerentes: `<tipo>(<ID>): <resumo>` (ex.: `feat(F04): add gather state machine`).

## Gate de revisão técnica (obrigatório antes de declarar concluída)
- [ ] Cada critério de aceitação verificado com evidência (output de testes, métricas, capturas)
- [ ] `tests/tools/run_tests.sh` verde e `tests/tools/check_console.sh` sem ERROR/WARNING
- [ ] Lint de dependências sem violações; nenhum script > 400 linhas sem justificação
- [ ] Estado novo serializável com teste de round-trip
- [ ] Documentação atualizada (ver `documentation.md`), incluindo DEVELOPMENT_LOG
- [ ] Autorrevisão do diff completo (bugs, nomes, código morto, TODOs sem dono)

## Relatório de fim de fase (formato fixo)
1. Objetivo · 2. O que foi feito · 3. Ficheiros · 4. Resultados de testes e consola · 5. Métricas ·
6. Limitações e riscos · 7. Decisões tomadas/pendentes · 8. Próximo passo proposto.
**Terminar aí. Não iniciar a fase seguinte.**
