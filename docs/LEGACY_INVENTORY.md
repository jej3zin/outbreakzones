# Inventário de migração do legado — R1

Base: `3f83883fbc424bc16f98b42fa56785f2411ebfff`. Árvore: `2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6`.

Classificação **preliminar por componente**, não aprovação de reutilização: R = referência/preservação; A = adaptar/portar; I = integração incompatível; O = obsoleto na nova arquitetura; B = bloqueado para distribuição comercial. A classificação por caminho não equivale à leitura integral de cada arquivo. Todos permanecem preservados.

- A: 82
- R: 12
- O: 14
- B: 12
- I: 7

| Caminho relativo a Legacy/ | Bytes | Classe | Ação |
|---|---:|:---:|---|
| `.github/ISSUE_TEMPLATE/config.yml` | 28 | A | Adaptar automação e critérios; manter workflows antigos inativos |
| `.github/ISSUE_TEMPLATE/work-item.yml` | 2306 | A | Adaptar automação e critérios; manter workflows antigos inativos |
| `.github/workflows/ci-validation.yml` | 537 | A | Adaptar automação e critérios; manter workflows antigos inativos |
| `.github/workflows/ci.yml` | 2040 | A | Adaptar automação e critérios; manter workflows antigos inativos |
| `.github/workflows/linux-desktop.yml` | 8875 | A | Adaptar automação e critérios; manter workflows antigos inativos |
| `.gitignore` | 319 | A | Revisar configuração; gerar dependências novas e validar |
| `.prettierrc` | 106 | A | Revisar configuração; gerar dependências novas e validar |
| `LICENSE` | 1084 | R | Preservar licença do código |
| `README.md` | 5537 | R | Referência histórica, não autoridade de design nova |
| `TASKLIST.md` | 32152 | R | Referência histórica, não autoridade de design nova |
| `docs/ARCHITECTURE.md` | 7234 | R | Referência histórica, não autoridade de design nova |
| `docs/ART_DIRECTION.md` | 3990 | R | Referência histórica, não autoridade de design nova |
| `docs/ASSET_LICENSES.md` | 3339 | R | Referência histórica, não autoridade de design nova |
| `docs/AUTOSAVE_BACKUPS.md` | 1140 | R | Referência histórica, não autoridade de design nova |
| `docs/CONTRIBUTING.md` | 3296 | R | Referência histórica, não autoridade de design nova |
| `docs/FOLDER_STRUCTURE.md` | 2357 | R | Referência histórica, não autoridade de design nova |
| `docs/INSTALL_LINUX.md` | 4696 | R | Referência histórica, não autoridade de design nova |
| `docs/MVP_RELEASE_CHECKLIST.md` | 6896 | R | Referência histórica, não autoridade de design nova |
| `docs/VERSION_MANAGER.md` | 2957 | R | Referência histórica, não autoridade de design nova |
| `eslint.config.js` | 582 | A | Revisar configuração; gerar dependências novas e validar |
| `game.html` | 6320 | O | Arquitetura web antiga; não integrar como componente novo |
| `index.html` | 29231 | O | Arquitetura web antiga; não integrar como componente novo |
| `launcher.html` | 14585 | A | Reaproveitar fluxos e referências; recriar interface React |
| `launcher.js` | 16012 | A | Reaproveitar fluxos e referências; recriar interface React |
| `netlify.toml` | 139 | O | Arquitetura web antiga; não integrar como componente novo |
| `package-lock.json` | 101044 | A | Revisar configuração; gerar dependências novas e validar |
| `package.json` | 725 | A | Revisar configuração; gerar dependências novas e validar |
| `public/assets/sprites/characters.svg` | 10270 | A | Converter e validar arte/mapa no Godot; conferir escala e licença |
| `public/assets/tiles/terrain/mission-tiles.svg` | 7891 | A | Converter e validar arte/mapa no Godot; conferir escala e licença |
| `public/audio/effects/infected/infected-groan-01.wav` | 960078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/infected/infected-groan-02.wav` | 960078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/infected/infected-groan-03.wav` | 960078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/infected/infected-groan-04.wav` | 960078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/weapons/pistol-shot-01.wav` | 576078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/weapons/pistol-shot-02.wav` | 576078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/weapons/pistol-shot-03.wav` | 576078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/effects/weapons/pistol-shot-04.wav` | 576078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/music/ambient-suspense-01.wav` | 4800078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/music/ambient-suspense-02.wav` | 4800078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/music/ambient-suspense-03.wav` | 4800078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/audio/music/ambient-suspense-04.wav` | 4800078 | B | Licença comercial não liberada; substituir ou comprovar direitos |
| `public/images/icone_game_zumbi.ico` | 35379 | A | Avaliar identidade visual, resolução e proveniência |
| `public/images/icone_game_zumbi_512.png` | 12220 | A | Avaliar identidade visual, resolução e proveniência |
| `public/images/icone_launcher_zumbi.ico` | 36766 | A | Avaliar identidade visual, resolução e proveniência |
| `public/images/icone_launcher_zumbi_512.png` | 12262 | A | Avaliar identidade visual, resolução e proveniência |
| `public/images/outbreak-zones-icon.svg` | 3090 | A | Avaliar identidade visual, resolução e proveniência |
| `public/images/wallpaper_launcher_cidade_noite_1920x1080.png` | 66744 | A | Avaliar identidade visual, resolução e proveniência |
| `public/images/wallpaper_zumbis_vs_policiais_1920x1080.png` | 70567 | A | Avaliar identidade visual, resolução e proveniência |
| `public/maps/mission-01.tmj` | 491747 | A | Converter e validar arte/mapa no Godot; conferir escala e licença |
| `public/maps/sector-04.tmj` | 258008 | A | Converter e validar arte/mapa no Godot; conferir escala e licença |
| `releases/manifest.json` | 376 | O | Arquitetura web antiga; não integrar como componente novo |
| `scripts/generate-linux-icon.sh` | 490 | A | Adaptar automação e critérios; manter workflows antigos inativos |
| `src-tauri/Cargo.toml` | 671 | A | Revisar partes Tauri/Rust; reimplementar integração com jogo nativo |
| `src-tauri/build.rs` | 760 | A | Revisar partes Tauri/Rust; reimplementar integração com jogo nativo |
| `src-tauri/capabilities/default.json` | 219 | A | Revisar partes Tauri/Rust; reimplementar integração com jogo nativo |
| `src-tauri/icons/outbreak-zones.svg` | 778 | A | Revisar partes Tauri/Rust; reimplementar integração com jogo nativo |
| `src-tauri/src/main.rs` | 28900 | A | Revisar partes Tauri/Rust; reimplementar integração com jogo nativo |
| `src-tauri/src/save_recovery.rs` | 8759 | A | Candidato Rust; adequar a novo formato e recuperação |
| `src-tauri/tauri.conf.json` | 1343 | A | Revisar partes Tauri/Rust; reimplementar integração com jogo nativo |
| `src/buildInfo.ts` | 224 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/game/CampaignSave.test.ts` | 2529 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/game/CampaignSave.ts` | 3290 | A | Referência de contratos e validação; novo formato de mundo |
| `src/game/HudScale.test.ts` | 771 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/game/HudScale.ts` | 581 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/game/MissionProgression.test.ts` | 1990 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/game/MissionProgression.ts` | 1942 | A | Referência de contratos e validação; novo formato de mundo |
| `src/game/MissionText.test.ts` | 548 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/game/MissionText.ts` | 268 | A | Referência de contratos e validação; novo formato de mundo |
| `src/game/audio/AudioManager.ts` | 2052 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/game/config.ts` | 662 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/game/presentation/hudTheme.ts` | 290 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/game/scenes/BootScene.ts` | 8499 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/game/scenes/MissionScene.ts` | 72606 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/game/world/MinimapRenderer.ts` | 3092 | I | Integração/apresentação antiga; reimplementar no Godot, extrair conceitos úteis |
| `src/home.css` | 15442 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/main.ts` | 5967 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/persistence/GamePersistence.ts` | 3984 | A | Referência de contratos e validação; novo formato de mundo |
| `src/persistence/SaveBackup.test.ts` | 3414 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/persistence/SaveBackup.ts` | 3894 | A | Referência de contratos e validação; novo formato de mundo |
| `src/simulation/Simulation.test.ts` | 20059 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/Simulation.ts` | 21162 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/entities/Civilian.awareness.scaling.benchmark.test.ts` | 4187 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Civilian.benchmark.test.ts` | 1682 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Civilian.test.ts` | 5227 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Civilian.ts` | 14258 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/entities/HumanTarget.ts` | 309 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/entities/Infected.perception.benchmark.test.ts` | 2752 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Infected.perception.long-range.benchmark.test.ts` | 2307 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Infected.perception.tiles.benchmark.test.ts` | 2368 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Infected.scaling.diagnostic.benchmark.test.ts` | 4507 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Infected.test.ts` | 8338 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/Infected.ts` | 21442 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/entities/PoliceOfficer.test.ts` | 5275 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/entities/PoliceOfficer.ts` | 8410 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/systems/CombatSystem.test.ts` | 6437 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/CombatSystem.ts` | 7978 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/systems/WaveSystem.test.ts` | 2425 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/WaveSystem.ts` | 4221 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/systems/buildings/BuildingMaintenanceSystem.test.ts` | 9866 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/buildings/BuildingMaintenanceSystem.ts` | 7142 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/systems/buildings/BuildingSystem.test.ts` | 6487 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/buildings/BuildingSystem.ts` | 15997 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/systems/buildings/DeployableStructureSystem.test.ts` | 4575 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/buildings/DeployableStructureSystem.ts` | 11533 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/systems/navigation/Pathfinder.benchmark.test.ts` | 2098 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/navigation/Pathfinder.test.ts` | 8359 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/systems/navigation/Pathfinder.ts` | 7546 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/world/GridMap.ts` | 1839 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/world/MissionEntryPoints.ts` | 1679 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/world/MissionMap.test.ts` | 3329 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/world/TutorialMapCollision.test.ts` | 6615 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/world/WorldConfig.test.ts` | 2544 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/world/WorldConfig.ts` | 2145 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/simulation/world/WorldMapLoader.test.ts` | 1914 | A | Portar cenários e benchmarks, não executar como teste Godot |
| `src/simulation/world/WorldMapLoader.ts` | 1752 | A | Portar regras de domínio e testar equivalência; desacoplar regras RTS |
| `src/styles/base.css` | 377 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/styles/dialogs.css` | 1275 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/styles/game-shell.css` | 168 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/styles/index.css` | 145 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/styles/loading.css` | 599 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/styles/menu.css` | 8863 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/styles/tokens.css` | 545 | O | Arquitetura web antiga; não integrar como componente novo |
| `src/vite-env.d.ts` | 101 | A | Revisar configuração; gerar dependências novas e validar |
| `tsconfig.json` | 672 | A | Revisar configuração; gerar dependências novas e validar |
| `tsconfig.node.json` | 498 | A | Revisar configuração; gerar dependências novas e validar |
| `vite.config.ts` | 801 | A | Revisar configuração; gerar dependências novas e validar |
| `vitest.config.ts` | 274 | A | Revisar configuração; gerar dependências novas e validar |
