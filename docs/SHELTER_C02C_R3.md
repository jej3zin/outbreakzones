# C02c R3 — Busca física de rações e reserva mínima (DEV)

Continua PR #135 / issue #134. Nenhuma alteração de schema de save: o schema 20 preserva os medidores, posição, pertença, ordens e inventários necessários. A rota é recalculada deterministicamente a cada ciclo e não possui estado transitório que deva ser salvo.

## Comportamento

- Somente residentes vinculados por F8, ativos, em rotina, sem tarefa de plantio ativa, sem ordem de escolta e sem conversa atual podem buscar rações ao atingir o limiar crítico da R2.
- Primeiro tentam a fonte da própria base, com um ponto lógico de estoque determinado pelo centro caminhável do território; caso o centro esteja bloqueado, escolhe a célula caminhável mais próxima com desempate estável. O ponto não é um novo inventário nem tem sprite/interação independente nesta revisão.
- Se necessário, podem perceber fontes estáticas visíveis no mesmo piso até 192 px, dentro do território da própria base ou até 128 px de sua borda. Não acessam nem atravessam outra base, inclusive abandonada, durante a busca. Não adquirem conhecimento global ou memória de fontes invisíveis.
- A busca usa passos cardinais de até 8 px por ciclo de IA, alcance de interação de 32 px com linha de visão, tentativa direta e A* limitado a 160 expansões. No máximo três destinos de ração por ciclo por residente, mais a tentativa de retorno. Colisão, paredes, portões e territórios são revalidados em cada passo. Uma rota que não encontra caminho dentro do orçamento não autoriza teleporte; pode esperar ou cair na rotina anterior.
- Ameaças, tarefas delegadas, escolta e conversa têm prioridade. A presença de infectado perceptível é reavaliada antes do consumo. Depois do consumo, membros fora da sua base tentam retornar fisicamente.
- Cada fonte preserva pelo menos **uma unidade de água e uma unidade de alimento agregado** contra consumo autônomo. O proprietário ainda pode retirar esse estoque manualmente. A reserva é uma política DEV provisória, não cota por morador ou reserva individual durável em trânsito.
- Rações são debitadas na autoridade do estoque ou cache somente quando o ator chega ao alcance. Débitos revalidam disponibilidade e reserva, com um consumo máximo por ciclo e ordem determinística dos atores. Sem alívio quando não existe débito real; nada é transferido pela mochila do jogador. Lotes perecíveis continuam com consumo por menor validade.

## Validação

Godot 4.8 stable, headless, XDG isolado. Importação sem erros.
Regressão: 73/73 scripts passaram. Após limitar a busca por destino, foram repetidos com sucesso os testes de checkpoint, busca (45 verificações), observador e integração de autonomia Shelter (380 verificações).
- test_npc_foraging.gd: 45 verificações finais, sem falhas; disputa por ração, reserva de alimento/água, busca física na própria base e também no cache externo, retorno, outro território protegido, save/load em movimento, continuidade determinística, parede e portão reais.
- test_npc_checkpoint.gd: 51 verificações, sem falhas; fixture de R2 passa a iniciar dentro do alcance físico.
- test_npc_observer.gd: 33 verificações, sem falhas.
- test_physiology.gd: 2165 verificações, sem falhas.

Limitações: não há reserva durável de itens em trânsito; concorrentes podem caminhar até uma fonte que outro morador esvaziou, sendo o débito recusado/replanejado. Busca fora da faixa local, descoberta persistente, coleta para transportar ao estoque, descanso efetivo, abrigo ativo, tratamento, defesa e tarefas autônomas permanecem pendentes. Sem benchmark comparativo do custo no hardware-alvo; homologação física no EndeavourOS e C01e plantio delegado ainda pendentes.

Rollback: reverter o commit R3 ou manter PR em rascunho; schema e gerações de save continuam compatíveis com R2.
