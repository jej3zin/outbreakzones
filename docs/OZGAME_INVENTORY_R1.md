# OzGame — V1.1 Interface / Inventory R1

Painel industrial nativo no Shelter DEV interativo, proporcional ao viewport lógico 640×360, em PT-BR. Tab abre/fecha; Esc fecha. O mundo permanece visível ao fundo. A interface usa a textura provisória do jogador já existente (não substitui a skin oficial de Kohn).

## Implementação

- Grade de recursos efetivamente presentes na carga; até 14 tipos do catálogo existente, sem inventar limite por slots.
- Filtros Todos, Comida/bebida, Medicina, Materiais e Sementes.
- Quantidades, peso e volume unitários, somatórios e limites originais (12 kg / 16 L no Shelter DEV).
- Alimentos perecíveis mostram a validade do lote mais antigo, de acordo com o perfil de frescor existente. Ícones de alimentos adicionais usam o ícone genérico do jogo e sementes usam marcador provisório.
- Comer o alimento selecionado, beber água e usar bandagem passam exclusivamente pelos comandos de SurvivalSession. Autoridade de necessidades e ferimentos decide se o consumo é possível. Sem débito se recusado.
- Pausa local do SceneTree enquanto aberto nesta prévia singleplayer; nenhum tick do mundo ou movimento durante a navegação. A decisão de pausar neste R1 é provisória para homologação. Outros contextos de conversa/grupo/comunidade, sono, morte e operações pendentes preservam prioridade. Menu de pausa e inventário não podem sobrepor suas pausas.
- Informações de equipamentos correspondem ao estado atual (desarmado); não cria objetos, armas, munições ou durabilidade arbitrários. Não altera inventário, save schema, catálogo, movimentação ou as regras do combate.
- Sem execução nos benchmarks/fixtures; nenhum save implícito.

## Pendências

Slots de vestuário, recipientes equipáveis, armas, munição, condição/durabilidade, troca e descarte/manuseio de objetos, loot de recipientes e crafting por interface exigem integração posterior com autoridade de domínio. Não representar estes recursos como funcionais até existirem. Skin canônica e sprites específicos pertencem à etapa de personagens/texturas. 

## Aceite

`GODOT_BIN=/caminho/godot bash scripts/accept_main_menu_linux.sh --play` em perfil isolado. Iniciar Shelter DEV, coletar com G, abrir Tab, selecionar/filtros, testar comida/água/bandagem (ações dependem da necessidade), conferir peso, volume, retorno e HUD. Esc no inventário só fecha, Esc novamente abre a pausa. Confirmar legibilidade a 1080p. Testes headless validam integração, conservação e pausa, não o compositor/visual físico. Sem merge/release automático.
