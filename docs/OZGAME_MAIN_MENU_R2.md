# OzGame — Menu principal R2 (V1.1 Interface)

Conceito aprovado pelo proprietário em 26/12/2026. Composição reproduz a residência de Kart Norberg (planta R5), barraca de Sarah, garagem dupla, SUV preto fora da garagem, portões separados e Shiba preto/caramelo conforme as referências oficiais. Paisagem ilustrativa, não planta em escala. O asset é a arte aprovada com os cinco rótulos removidos para evitar botões falsos; título e fundo permanecem no wallpaper WebP lossless de 1672 × 941.

## Escopo

- Cena nativa Godot, canvas de alta resolução separado do viewport pixelado 640 × 360 do jogo. Tela cheia por padrão; `--windowed` preserva modo janela inicial. Teclado e mouse usam botões reais com estados de foco, hover e desabilitado; seleção inicial Novo Jogo.
- Entrada opt-in `--oz-menu` (após `--`); outros modos de lançamento/benchmark e Foundation sem flags preservados. A integração definitiva com OzLauncher fica para o gate de distribuição conjunta.
- Novo jogo inicia Shelter DEV sem gravar/apagar saves. Se existir save válido, confirmação antes de iniciar; F5 grava nova geração no perfil único já existente. Continuar e Carregar Jogo usam o último save validado pelo codec oficial; Carregar exibe confirmação de geração. Não há seletor de slots ou navegação histórica. Carga inválida desabilita opções ou retorna ao menu sem gravar dados.
- Configurações: alternância de tela cheia durante a sessão; persistência, demais opções e pausa ficam para próximas etapas. Sair encerra o processo.
- HUD R3.1, save/load F5/F9, simulação e versão preservados. Branch sobre a candidata HUD #142 (não sobre uma main que ainda não inclui o HUD).

## Teste

`GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play`

Script executa testes em perfil XDG isolado, inicia o jogo em perfil novo distinto dos testes. Verificar layout 1920×1080, teclado/hover, Novo Jogo, F5, reiniciar menu com o mesmo XDG de play para Continuar/Carregar, fullscreen e modo janela. Para repetição manual, preservar os caminhos XDG impressos pelo script ou executar o jogo diretamente; execução normal usa dados do jogador.

Validação local Godot 4.8: 17/17 testes de menu e checkpoint, importação e smoke headless. Sem display gráfico disponível, logo não há aceite visual/medição FPS. Fonte de menu usa SystemFont com fallback sem empacotar fonte; tipografia pode variar por sistema. Não publicar ou integrar automaticamente.
