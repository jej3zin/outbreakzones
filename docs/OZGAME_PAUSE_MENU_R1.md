# OzGame — Menu de Pausa R1 (V1.1 Interface)

Conceito aprovado pelo proprietário. Implementação nativa no Shelter DEV interativo, incluídos os jogos iniciados pelo menu. Painel carvão compacto central, realce vermelho, HUD e cenário existentes escurecidos em tempo real (sem screenshot ou texto/ações embutidos no fundo). Resolução lógica 640×360 mantida.

- Esc abre e fecha a pausa. Esc primeiro encerra o painel de grupo ou conversa preexistente, quando ativo; depois abre a pausa. Continuar retoma sem avançar a simulação durante a pausa.
- O SceneTree fica pausado e somente o overlay processa entrada. Não se altera o estado de pausa interno do relógio nem o schema; a comparação integral do checkpoint confirma congelamento da simulação. Avisos transitórios que usam tempo de parede podem expirar visualmente.
- Salvar usa a mesma rotina e armazenamento de F5; indisponível se morto ou com ações ainda na fila. Carregar usa o último save real da rotina F9, com confirmação, sem escrever nova geração; sem save válido, a opção fica desativada. Operações executadas sem retomar física. A fila permanece intacta se o usuário cancelar; ações pendentes podem prosseguir após retomar.
- Configurações abre a alternância de fullscreen da sessão, sem persistência. Menu principal exige confirmação do possível descarte de progresso não salvo; não salva implicitamente. A pausa é liberada na saída da cena e a preferência de janela é preservada ao retornar ao menu.
- Perfis Foundation, World, Outbreak/Survival DEV sem Shelter, fixtures e benchmarks não ganham a pausa nesta revisão, para preservar seus fluxos de diagnóstico; a expansão para os demais perfis fica para etapa própria.
- Sem alterações em mecânicas, HUD, versão, armazenamento de saves ou launcher. Fonte, bordas e proporções são nativas e podem variar em relação ao mockup.

## Testes

Godot 4.8 headless local: 54/54 menu e checkpoint, 21/21 pausa (contexto de Esc, congelamento por dez frames de física, checkpoint idêntico, bloqueio de fila, F5/F9, cancelamento, retorno e retomada). Teste de referência usa perfil XDG próprio, sem acesso aos saves reais. CI e homologação física no EndeavourOS pendentes.

`GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play`

Após iniciar Shelter DEV, pressione Esc e teste continuar, salvar, carregar, cancelar, fullscreen e retornar ao menu. Confirmar ausência de movimentos/avanço de tempo e navegação com mouse/teclado em 1080p. Sem merge/release automático.
