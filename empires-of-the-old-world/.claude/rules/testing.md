---
paths:
  - "tests/**"
---
# Testes

Referência: `docs/TESTING_STRATEGY.md`.

- Framework GUT; ficheiros `test_<unidade>.gd` na pasta do nível certo (unit, integration, scenario, save_compat, ai_soak, performance).
- Nomes descrevem comportamento: `test_villager_stops_when_population_capped`.
- Simulação testada headless: criar `World`, aplicar comandos, avançar `tick()` manualmente. Sem `await` de tempo real, sem cenas quando não são necessárias.
- Sementes fixas; asserções reprodutíveis. Testes *flaky* são bugs — corrigir, não repetir.
- Fixtures próprias em `tests/fixtures/` para lógica; testes marcados `balance` usam dados reais.
- Cada bug corrigido → teste de regressão.
- Uma fase só fecha com `run_tests.sh` verde e `check_console.sh` sem ERROR/WARNING/fugas. Reportar sempre o output real; nunca declarar sucesso sem ter executado.
- Nunca desativar, saltar ou enfraquecer um teste para ficar verde sem autorização explícita.
