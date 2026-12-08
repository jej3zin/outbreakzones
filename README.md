# Outbreak Zones (OZ)

Nova geração do jogo de sobrevivência pré e pós-apocalíptico, 2D top-down 3/4, pixel art 64 × 64.

## Organização

- `OzLauncher/` — novo launcher (Tauri 2 / Rust / React / TypeScript).
- `OzGame/` — novo jogo (Godot 4.x / GDScript).
- `OzAssets/` — recursos novos ou homologados.
- `OzTools/` — ferramentas de desenvolvimento.
- `OzTests/` — testes e benchmarks.
- `docs/` — documentação da nova geração.
- `scripts/` — automação da nova geração.
- `Legacy/` — snapshot integral do projeto anterior, para auditoria e migração controlada.

O código novo não deve depender de `Legacy/`. A migração exige análise, verificação de licença, adaptação, testes e registro de origem. O legado não integra builds, releases ou CI novos.

Estado: separação estrutural; Foundation ainda não implementada. Consulte [o registro de separação](docs/LEGACY.md).
