# OzGame — Nova Partida R1 (V1.1 Interface)

Conceito visual aprovado em 26/12/2026. Mantém a residência Norberg, Shiba oficial, a identidade do menu e o canvas independente de 1672×941. O novo wallpaper WebP lossless preserva o cabeçalho, sem rótulos ou cartões interativos embutidos. Os cartões e botões são controles nativos, com teclado, mouse e estados visuais.

## Decisão aprovada

- História: por enquanto, protagonista fixo Kohn Norberg. Sem criação de personagem. Modo ainda indisponível, explicitamente bloqueado.
- Sandbox: criação de personagem exclusiva deste modo (etapa futura); seleção aprovada "Sobrevivência Livre" inicia apenas o Shelter DEV já existente nesta revisão.
- Demais modos de OZ-D15 permanecem no roadmap, sem alteração ou falsa disponibilidade.

## Fluxo e limites

Novo Jogo abre a seleção de modo; Voltar ou Esc retorna ao menu e restaura o foco. Sandbox selecionado por padrão. Avançar inicia o Shelter DEV existente, com a confirmação anterior caso haja save válido. Continuar e Carregar não passam pela seleção e mantêm a geração real; não gravam nem apagam dados. Nenhuma alteração no HUD, simulação, esquema, modos CLI ou versão.

Configuração do mundo e criação de personagem são próximas etapas de Sandbox, ainda não funcionais; não apresentar controles fictícios. História não pode ser iniciada como substituto do Shelter. Não há merge automático.

## Validação local

Godot 4.8: 26/26 verificações de menu/seleção/checkpoint, 18/18 HUD, 10/10 integração Shelter/HUD. Conversão WebP lossless AE=0. Teste visual, DPI/contraste e teclado físico dependem do EndeavourOS; fonte do sistema e bordas nativas podem variar do conceito. CI oficial a confirmar.

`GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play`

Executar Novo Jogo → Voltar → Novo Jogo → Avançar. Conferir História desativada, Sandbox destacado, navegação por teclado, entrada no Shelter e ausência de alterações aos saves reais (perfil XDG isolado).
