# Migração de recursos — R3

Base Git: 3f83883fbc424bc16f98b42fa56785f2411ebfff.

Todos os arquivos abaixo permanecem em Legacy/. Não foram copiados para OzAssets. Hashes são IDs de blob Git, não hashes SHA-256 de distribuição. PNG/ICO/WAV não foram visualizados/ouvidos/testados; caminhos, tamanho e proveniência documental são a evidência disponível.

| Recurso relativo a Legacy/ | Bytes | Blob Git | Decisão preliminar |
|---|---:|---|---|
| `public/assets/sprites/characters.svg` | 10270 | `30c1b520afc873cf0090fbf68122ff57a357114a` | Adaptar atlas 32 px à direção artística 64 px; validar procedência |
| `public/assets/tiles/terrain/mission-tiles.svg` | 7891 | `c6ccf5e22bd2d55ca9ebd015e49838a8d0b99531` | Adaptar atlas 32 px à direção artística 64 px; validar procedência |
| `public/audio/effects/infected/infected-groan-01.wav` | 960078 | `baa8cebfb91deb93e42e0101af9288e077e26772` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/infected/infected-groan-02.wav` | 960078 | `0cb27cea686f8d54b403e59a1120db1ff919f32d` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/infected/infected-groan-03.wav` | 960078 | `179d25d3d7b0b308fe902b1769c6d8755daa8751` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/infected/infected-groan-04.wav` | 960078 | `5faeef7ad7871acf60155b1445e68f8fa8bf9849` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/weapons/pistol-shot-01.wav` | 576078 | `fa4c9379bcf363f96bf4c703261ee77196cea719` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/weapons/pistol-shot-02.wav` | 576078 | `bf6c0589a83fc61eeb526780ac8ea7b4dda739ae` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/weapons/pistol-shot-03.wav` | 576078 | `1283401fa7a85326b18414f7af85c3741fc745f7` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/effects/weapons/pistol-shot-04.wav` | 576078 | `c9a7c66bbc382a14438703838a88be1dd68bab16` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/music/ambient-suspense-01.wav` | 4800078 | `776a432d86bd30cbe9fb897484159fb3abb9f663` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/music/ambient-suspense-02.wav` | 4800078 | `69edef7c59efabd2e426448d4f0f2a982ea3005a` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/music/ambient-suspense-03.wav` | 4800078 | `bdb98aab92b83dba66a3949985a64a2b8968dad6` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/audio/music/ambient-suspense-04.wav` | 4800078 | `6e761be41f63855a8838bc31d94dcd9c5bf9c693` | Bloqueado para distribuição comercial; verificar termos e substituir |
| `public/images/icone_game_zumbi.ico` | 35379 | `645356d5b455855a362c409719ad962ee7889790` | Avaliar visual e confirmar procedência antes de migrar |
| `public/images/icone_game_zumbi_512.png` | 12220 | `b3efd145f0c4d140f260eef63caa7aa1a9e7cd72` | Avaliar visual e confirmar procedência antes de migrar |
| `public/images/icone_launcher_zumbi.ico` | 36766 | `2e931a053082db44b5e277cc786a17e1a38c0a2a` | Avaliar visual e confirmar procedência antes de migrar |
| `public/images/icone_launcher_zumbi_512.png` | 12262 | `dd72ec3a860611c3efa609cd931fc2605ab59e84` | Avaliar visual e confirmar procedência antes de migrar |
| `public/images/outbreak-zones-icon.svg` | 3090 | `4b5dabcfa671b0f7b087f036d3118cb826b16946` | Avaliar visual e confirmar procedência antes de migrar |
| `public/images/wallpaper_launcher_cidade_noite_1920x1080.png` | 66744 | `f3f5ba83a3ee1d66329824ca7cef89defbb54540` | Avaliar visual e confirmar procedência antes de migrar |
| `public/images/wallpaper_zumbis_vs_policiais_1920x1080.png` | 70567 | `e986dce9f79e28dab94db164d556f409dd65236c` | Avaliar visual e confirmar procedência antes de migrar |
| `public/maps/mission-01.tmj` | 491747 | `8793414d0ed43d381aa760c296b52c60661281a8` | Converter mapa e validar geometria, licença e colisões |
| `public/maps/sector-04.tmj` | 258008 | `c3c6003e23f6843070d33387e5e9dc203030df3d` | Converter mapa e validar geometria, licença e colisões |

## Proveniência e critérios
- Legacy/docs/ASSET_LICENSES.md registra 12 WAV gerados no ElevenLabs Free; não presumir licença comercial ou retroatividade de assinatura. Verificar direitos também para compartilhamento não comercial.
- O mesmo registro atribui ao ChatGPT o ícone SVG, sprites, tiles e mission-01.tmj; caminhos antigos dos atlas divergem dos atuais. Conferir vínculo exato. Os outros ícones, wallpapers e sector-04 não têm proveniência individual explicitada nesse registro.
- Novo catálogo deverá guardar ID, origem, autor/ferramenta, licença/termos, data, comprovante, alterações, destino, tamanho/hash e autorização de uso/distribuição.
- Atlas de personagens antigo 192×96, 6×3 frames de 32×32 confirmados pela documentação e BootScene. Tile atlas 128×160, 32 px; validar IDs, colisão, pivôs, profundidade, animações e oito direções. Mapas 120×90 e 100×70, ortogonais; converter sem presumir tile size novo como requisito fechado.
- Avaliar paleta anterior e identidade de ícones separadamente. Não aprovar arte automaticamente.
- Novo build deve empacotar somente recursos explicitamente aprovados, com manifesto de assets e lista de exclusão. Não distribuir Legacy como parte de OzGame/OzLauncher.

## Nota de escopo
Este inventário cobre public/ (23 arquivos). O SVG de ícone em src-tauri/icons/ também requer revisão individual; não integra a contagem acima. Não se trata de análise jurídica.
