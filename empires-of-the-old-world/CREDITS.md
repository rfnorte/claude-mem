# Créditos e licenças de terceiros

Todo o código, arte, áudio e texto do jogo são originais deste projeto, salvo o indicado abaixo.
Regras: `.claude/rules/ip-originality.md` (só licenças MIT, BSD, Apache-2.0, Zlib ou CC0).

| Componente | Versão | Licença | Uso | Incluído na build? |
|---|---|---|---|---|
| [Godot Engine](https://godotengine.org) | 4.7.2-stable | MIT (© Juan Linietsky, Ariel Manzur e contribuidores) | Motor | Sim (templates de export) |
| [GUT — Godot Unit Test](https://github.com/bitwes/Gut) | 9.7.1 | MIT (© Tom "Butch" Wesley) — `addons/gut/LICENSE.md` | Framework de testes | **Não** (excluído no `export_presets.cfg`) |

A fonte **Old World Pixel** (`assets/ui/fonts/`), as molduras, ícones, retratos, fundo e logótipo da interface (F8) são originais deste
projeto, gerados por `tools/generate_ui_art.sh`; não derivam de fontes nem de arte de terceiros.

Os avisos de licença das bibliotecas de terceiros incluídas no Godot (FreeType, ENet, mbedTLS, etc.) estão em
`Engine.get_license_info()` / `Engine.get_copyright_info()` e serão apresentados num ecrã "Créditos" antes do M7.
