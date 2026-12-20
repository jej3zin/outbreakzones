# Shelter H06 comunitário — C01 · Plantio delegado

Direção aprovada para desenvolvimento após H07b. C01d conecta as ordens à cena Shelter DEV e usa o formato 17 após o primeiro vínculo. Critérios de origem em [H07](SHELTER_RELEASE_0_5_0.md).

## Experiência proposta

Na própria base, o jogador seleciona um civil participante disponível, uma célula livre e uma semente do catálogo. A interface mostra o custo antes da confirmação. O civil caminha até um ponto de interação válido, planta uma vez e volta à rotina. A tarefa continua se o jogador se afastar e o civil continuar ativo. O jogador pode consultar o motivo de uma pausa ou cancelar antes da conclusão.

Exemplo de aceite: com duas sementes e uma água, uma ordem concluída deixa uma semente, zero água e um cultivo novo. Reabrir o save ou repetir a mesma ordem concluída mantém esse resultado. Uma segunda ordem para outro canteiro aguarda reposição de água.

## Acesso e autoridade

- Só aceitar civil com identidade persistente, vínculo explícito com a base, disponibilidade e estado de rotina. O vínculo de trabalho precisa ser modelado. Não alistar transeuntes, usar o jogador como trabalhador ou atribuir automaticamente personagens da história.
- Validar a presença e autorização do jogador na atribuição. Durante a execução, usar o estado real do trabalhador. Hoje `base_registry.gd::can_access_stock` depende de `_player_inside` e o caminho de `base_maintenance.gd::can_work_crop` passa pela autorização do jogador. Separar a validação do ator da lógica comum de plantio. Preservar o caminho manual e nunca trocar o ID ou a posição do jogador.
- Resolver a rota dentro da base até uma posição com piso, alcance e linha de interação válidos. Usar passos validados por `civilian_registry.gd::move_step` com geometria Shelter conectada. Replanejar se o portão fechar. Sem teleporte, passagem por muro ou débito durante deslocamento. Se a rota faltar, exibir o bloqueio e tentar de novo após mudança relevante.
- Um trabalho por civil e por célula. Ordenar concorrência por ID da ordem. Ameaça interrompe o trabalho e prioriza fuga. Saída da região ativa suspende a execução. Morte, perda do vínculo, abandono da base ou ocupação do alvo invalidam a ordem. Nenhum consumo antes da conclusão.

## Operação única e persistência

1. Registrar ID monotônico da ordem, civil, base, célula, semente, estado e motivo. Repetir a requisição com o mesmo ID e conteúdo devolve o estado existente. Recusar o mesmo ID com conteúdo diferente.
2. Revalidar ator, vínculo, base, geometria, disponibilidade da célula, limites agrícolas e estoque na conclusão. A ordem não reserva itens. Se faltarem, aguardar sem consumir. Proibir saldo de outra base, mochila do jogador e água de chuva como substitutos da receita de plantio.
3. Usar a receita do perfil atual de `base_agriculture.gd::plant` com uma semente escolhida e uma água local. Na mesma operação indivisível, aplicar o débito, criar o cultivo com os parâmetros normais e gravar a conclusão. Qualquer falha preserva saldo e canteiro. O crescimento continua com o agendador existente.
4. Persistir a tarefa, a proteção contra repetição e os vínculos junto ao mundo. Recalcular caminhos após carregar. Validar referências e unicidade antes de substituir o estado vivo. Definir versão e migração antes da integração ao codec. Saves de schema 16 devem abrir sem tarefas inventadas. Não reescrever o formato 16 silenciosamente.

## Provas antes da integração

- Comparar o cenário do exemplo com e sem recarga antes da chegada, durante bloqueio e após conclusão. Conferir saldo, identidade da semente, dia de plantio e número de cultivos.
- Com o jogador longe e o civil no alcance, permitir. Com o jogador no alcance e o civil atrás de um muro, bloquear. Fechar e reabrir o portão durante a rota.
- Disputar o último recurso entre duas ordens e com o jogador. Verificar concorrência na mesma célula, base vizinha abastecida, cancelamento, ameaça, morte e abandono.
- Rejeitar pedido duplicado divergente e save inconsistente sem mutar o mundo. Verificar retomada após descarga regional, sem trabalho retroativo.
- Reexecutar o cenário [H06k](SHELTER_H06K.md), F5/F9 e benchmark de referência. Demonstrar a tarefa em execução no jogo antes de declarar o critério comunitário cumprido.

Primeiro incremento sugerido após revisão: regras de atribuição, elegibilidade e transições com testes isolados. Em seguida, integrar navegação, agricultura e persistência. Facções e simulação de comunidades distantes ficam para Living World.

## C01a — domínio e prova com agricultura real

A instância de agricultura do perfil de tratamento cria sob demanda um único quadro de ordens por fazenda. A associação explícita é uma entrada interna de teste. A cena ainda não recruta ninguém. O quadro aceita IDs sequenciais a partir de 1, uma ordem pendente por civil e por célula, sem reservar estoque. Para limitar o histórico em memória, este protótipo recusa a ordem 4097. Revisar a retenção antes da ativação jogável.

Cada avanço explícito reavalia vínculo, ameaça, atividade regional, território, posição física, linha de interação, disponibilidade do terreno, limites e materiais. A execução usa a ordem de IDs e a mesma criação de cultivo do plantio manual. No C01a o teste conduzia os passos do trabalhador. O C01b assume essa função no domínio. A integração ao relógio, comandos de participação e UI continuam pendentes.

Teste no diretório do repositório:

```bash
godot --headless --fixed-fps 60 --path OzGame --script res://tests/test_shelter_autonomy_integration.gd
```

A suíte inclui disputa pela última água, plantio manual concorrente, identidade da variedade, distância do jogador, suspensão regional, ameaça, saída, morte, abandono e repetição de ordens. A prova de schema 16 da mesma suíte continua restrita aos sistemas já integrados.

## C01b — aproximação automática ao canteiro

O quadro escolhe os passos do civil a cada avanço explícito. Quando falta acesso, a busca em largura procura um ponto de trabalho dentro da própria base, no térreo, com alcance e linha de interação livres e fora da área reservada ao canteiro. A validação final do plantio continua com a agricultura e o estoque. Um terceiro ocupando o terreno pode impedir o plantio mesmo após a chegada.

- Ordem determinística de vizinhos: esquerda, cima, direita e baixo. A malha usa o passo de 8 pixels do registro. Uma passagem mais estreita ou desalinhada pode exigir uma malha mais fina em revisões futuras.
- Até 12 expansões por trabalhador a cada avanço. O percurso é mantido em memória, com no máximo um passo por avanço. A geometria valida a aresta e o registro executa o deslocamento. O custo só pode ser aplicado em outro avanço, após a chegada.
- A busca esgotada aguarda mudança de geometria, limites ou origem. Fechar ou abrir um portão invalida a rota. Fuga e descarga descartam o caminho. Fora do território, o trabalhador aguarda o retorno à área. Cancelamento elimina a rota da ordem.
- A rota não integra o save. C01c restaura a ordem e o C01b recalcula a rota no próximo avanço. A cena ainda não agenda trabalho. Medir o custo com vários trabalhadores antes da ativação jogável.

A suíte integrada constrói muro e portão com materiais reais da simulação, testa bloqueio, fechamento durante a caminhada, reabertura, ameaça durante o desvio, cancelamento, saída da base e chegada sem teleporte. O cenário H06k continua separado da prova de navegação.

## C01c — persistência da comunidade

O F5 de Shelter mantém o schema 16 enquanto a fazenda não possuir quadro de ordens. Uma vez criado o quadro, a cena usa o schema 17, inclusive com quadro vazio. A criação é explícita. O F9 aceita os formatos anteriores pelo leitor de tratamento, sem criar participantes. A migração ocorre numa nova geração, preservando o arquivo existente. Carregar uma geração 17 e cancelar ou terminar todas as ordens não rebaixa o schema. O leitor antigo recusa a nova versão.

Formato binário em ordem little-endian com cabeçalho de 24 bytes (magic, schema, geração, tamanho do mundo, quantidade de membros e quantidade de ordens), registro completo de schema 16 da mesma geração, membros em ordem crescente de civil (8 bytes), ordens em ordem de ID (28 bytes) e digest de 32 bytes. Cada ordem contém ID, civil, base, coluna, linha, índice da semente e estado. Somente térreo. Os índices das listas de sementes e estados devem permanecer estáveis. Nenhuma rota, referência de objeto ou comando executável vai para o disco.

A restauração valida o conjunto antes da troca da cena. Vínculos ativos exigem base reivindicada e civil válido. Ordens pendentes precisam de vínculo, alvo livre e exclusividade de trabalhador e célula. Ordens terminais persistem para impedir reaplicação, mesmo após saída do participante ou colheita. A proteção contra repetição vale dentro da geração restaurada. Continua o limite provisório de 4096 ordens por quadro, inclusive as terminais.

Testes em diretórios descartáveis: leitura da geração 16, retomada em caminhada, bloqueio por portão, reposição de água, repetição após conclusão, recusa de dados inválidos, versão futura, arquivo truncado e recuperação da geração anterior. A suíte test_shelter_treatment_scene.gd usa os manipuladores da cena em modo headless para conferir F5/F9 junto de um tratamento em andamento. C01d testa também a população original, a fila de teclado e o agendamento da cena.

## C01d — comunidade na cena Shelter DEV

F6 alterna o painel. A seleção é local e temporária. F7 percorre participantes e civis disponíveis dentro da base. F8 confirma o vínculo de trabalho no protótipo. Não há recrutamento automático ou negociação social. Del desfaz o vínculo e invalida a ordem pendente. C troca a semente. F10 confirma a célula do cursor. Backspace cancela a última ordem pendente do civil selecionado. Fechar o painel não cancela o trabalho.

As quadras iniciais com civis não têm solo cultivável. Com o painel aberto, B cria uma base de 8×4 células incluindo a quadra imediatamente a leste. Sobreposição continua proibida. Com o painel fechado, B mantém a criação de 4×4. Bases existentes preservam seus limites.

A execução no relógio da cena usa um passo a cada seis ticks. A fuga tem prioridade. O destino de rotina fica suspenso durante a tarefa. Entre passos, a cena invalida alvos e vínculos perdidos antes de salvar. O painel mostra a última ordem por trabalhador. O alcance da rota e o estoque são revalidados na execução.

## C01e — aceite físico Linux pendente

1. Em perfil descartável, colete com G perto de (1,1) e (1,2) até ter duas sementes comuns e uma água. Evite os infectados. Use F6 para ver a posição em células.
2. Em (5,2), com F6 aberto, use B. F7 seleciona um civil em rotina e F8 confirma. Aponte para (10,3) ou outra célula cultivável dentro da base. Confirme o custo antes de F10.
3. Sem insumos na base, aguarde a indicação de falta. Salve com F5, cancele com Backspace, restaure com F9. Reabra o painel e selecione o membro com F7. Confira a retomada.
4. Use 7 para selecionar seed e 8 duas vezes para depositar. Selecione water e deposite uma unidade. Confira um canteiro, uma semente e zero água no estoque. Repita F5/F9 e confira que nada duplicou. Del encerra o vínculo.
5. Em outro bloco livre com F6 fechado, confirme que B mantém a base tradicional. Verifique também a legibilidade do painel e os controles no teclado físico.
