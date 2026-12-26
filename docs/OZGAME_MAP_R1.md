# OzGame — V1.1 Interface / Map R1

Mapa local nativo de estilo industrial, compartilhando paleta/fonte da interface aprovada. O terreno demonstrado é a geometria real do protótipo Shelter DEV: 8×8 chunks de 512 pixels, 64 regiões, não o mapa canônico futuro de Boa Vista, Distrito 3 ou demais cidades.

## Implementado

- Cartografia raster de 256×256 amostras, gerada da mesma função de terreno determinístico e dos mesmos descritores de edifícios que o mundo. Nenhuma geração de chunks adicionais ou consulta de NPCs/loot/infecção. Textura reconstruída apenas quando a revisão de exploração muda e o mapa é aberto; rastreio de chunk em O(1) por tick, sem processamento em benchmarks e fixtures.
- Um chunk é conhecido ao entrar nele (inclui o chunk inicial); somente chunks descobertos têm mapa. Não é campo de visão por célula e não revela entidades dinâmicas.
- Posição real do jogador, região e pavimento atual. Base ativa própria marcada somente se seu centro for conhecido. Norte significa eixo -Y da geometria DEV.
- Zoom 1×/2×/4× por botões ou roda, deslocamento pelos botões de direção limitado aos limites do mundo, centralizar no jogador.
- Marcador clicável restrito a regiões conhecidas; distância em células em linha reta, não rota ou estimativa em metros. Não possui pathfinding, GPS/autopiloto, navegação viária ou rastreio de inimigos.
- F4 abre/fecha fora de contextos comunitários; a função F4 da comunidade continua prioritária. M continua colheita. Esc fecha mapa, sem abrir menu de pausa no mesmo evento.
- Pausa local do SceneTree enquanto aberto nesta prévia singleplayer (decisão provisória, como inventário). Contextos de inventário/pausa/conversa/grupo/comunidade, sono, morte e operações pendentes são preservados.
- Descobertas e marcador permanecem na sessão enquanto o mapa é fechado; resetam ao carregar checkpoint ou reiniciar a sessão. Não altera o esquema de save, a física, as regras de exploração, a câmera do jogo ou o sistema de comunidades.

## Aceite

`GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play`, com perfil isolado. Inicie Shelter DEV, F4, teste zoom e deslocamento, marque região descoberta, tente região desconhecida, feche/abra e ande até outro chunk. Teste F4 na comunidade, Tab e Esc. Verifique legibilidade em 1080p. Testes headless verificam projeção, coordenadas, prevenção de sobreposição e conservação do save; não substituem homologação gráfica. Persistência das descobertas e marcadores entre sessões, minimapa, rotas e cartografia canônica são expansões futuras, sem aprovação implícita. Sem merge/release automático.
