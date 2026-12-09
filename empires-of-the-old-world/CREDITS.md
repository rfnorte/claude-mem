# Créditos e licenças de terceiros

Todo o código, arte, áudio e texto do jogo são originais deste projeto, salvo o indicado abaixo.
Regras: `.claude/rules/ip-originality.md` (só licenças MIT, BSD, Apache-2.0, Zlib ou CC0).

| Componente | Versão | Licença | Uso | Incluído na build? |
|---|---|---|---|---|
| [Godot Engine](https://godotengine.org) | 4.7.2-stable | MIT (© Juan Linietsky, Ariel Manzur e contribuidores) | Motor | Sim (templates de export) |
| [GUT — Godot Unit Test](https://github.com/bitwes/Gut) | 9.7.1 | MIT (© Tom "Butch" Wesley) — `addons/gut/LICENSE.md` | Framework de testes | **Não** (excluído no `export_presets.cfg`) |

A fonte **Old World Pixel** (`assets/ui/fonts/`), as molduras, ícones, retratos, fundo e logótipo da interface (F8), e o ícone do jogo
(`assets/icon.png`/`icon.ico`) e o ecrã inicial (`assets/ui/splash.png`) (F11) são originais deste projeto, gerados por
`tools/generate_ui_art.sh`; não derivam de fontes nem de arte de terceiros. A arte de terreno, unidades e edifícios é provisória e
igualmente original (`tools/generate_placeholders.sh`). O jogo não tem áudio nesta versão.

Os avisos de licença das bibliotecas de terceiros incluídas no Godot (FreeType, ENet, mbedTLS, etc.) vêm de
`Engine.get_license_text()` / `get_copyright_info()` / `get_license_info()` (`LicenseNotices`) e são apresentados no ecrã
"Créditos" do menu principal (F11) e no ficheiro `THIRD_PARTY_LICENSES.txt` do pacote Windows (`tools/package_windows.sh`), sempre
gerados a partir do próprio motor exportado.
