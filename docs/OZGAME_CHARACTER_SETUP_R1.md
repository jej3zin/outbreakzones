# OzGame — Criação de Personagem R1 (V1.1 Interface)

Conceito aprovado pelo proprietário em 26/12/2026. Editor Sandbox mantém residência Norberg/Shiba e interface industrial. Wallpaper 1672×941 WebP lossless sem controles embutidos. Controles nativos, nome até 48 caracteres, dois modelos corporais, seis tons de pele, quatro estilos e quatro cores de cabelo, três conjuntos visuais iniciais (casual, trabalho, esportivo), quatro direções. As opções de catálogo são provisórias, sem efeitos em gameplay. A aparência usa um sprite original modular desenhado em tempo real, com canvas real de 64×64 e nearest-neighbor; é simplificação funcional do conceito, não o sprite final CH09. Não modifica os assets canônicos, o sprite de Foundation, nem Kohn.

## Fluxo

Novo Jogo → Sandbox → configuração do mundo → editor de personagem. História e modos não reconhecidos não abrem o editor. Voltar preserva rascunhos de mundo e aparência dentro da sessão; nome vazio impede iniciar. As seleções mudam a imagem efetivamente. Iniciar Partida exige confirmação explícita para testar o Shelter DEV fixo, porque os rascunhos ainda não são aplicados na simulação ou nos saves. Não cria perfis de saves separados, não substitui a skin do jogo, não aplica equipamentos, stats, profissões ou dificuldade. Continuar/Carregar, F5/F9, HUD, CLI e schemas preservados.

## Validação

Godot 4.8 local: 54/54 testes de menu/rascunhos/preview/checkpoints, incluindo quatro imagens distintas, mudanças reais de pixels por controle, bloqueio de História e retorno. WebP AE=0; CI oficial e aceite visual dependem da homologação gráfica. Fonte/bordas e geometria da prévia podem diferir do conceito. `GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play` (XDG isolado).

Sem merge ou publicação automática. Próximo gate: integrar configurações e avatar ao runtime/identidade persistente do Sandbox em etapa própria; não reivindicar criação de personagem jogável até essa integração.
