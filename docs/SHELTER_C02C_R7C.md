# C02c R7c — Expedições autônomas (homologado)

Continuação da R7b homologada pelo proprietário, PR #136; base de desenvolvimento 681acc07104eb3197855e0ad33c382760926fed8 (a única alteração após a revisão física 91bec9218ba0b48fd1a194485ccac992c4cecbd5 foi o registro de homologação). R7c modifica somente o runtime Shelter, aceites e documentação, sem mudanças em launcher, cânone, mapas globais ou distribuição.

## Política de partida

- Autonomia comunitária continua ativa por padrão após vínculo. Depois de percorrer pelo menos três dos oito pontos locais próximos de R7b, um residente ocioso **dentro da base** pode sair em missão mais distante. Não exige seleção de tarefa pelo jogador.
- O NPC não sai com carga anterior, ferimentos que impeçam trabalho, ameaça percebida, ordem manual, escolta, necessidades urgentes ou tarefa local prioritária. Reserva DEV de partida: vida >=90, fome e sede abaixo de 50%, energia >=70%, vigor >=60%; condição mínima de trabalho anterior também válida.
- Uma missão por base, no máximo quatro missões simultâneas (inclusive suspensas fora da região ativa). Ao concluir ou cancelar uma missão, próxima partida espera 1.200 ticks (20 segundos reais de jogo). Não se impõe partida a toda a comunidade.
- Alvos: fontes realmente conhecidas e ainda relevantes para necessidades de estoque além da margem local, ou pontos geométricos inéditos de exploração a +224 e +320 pixels do perímetro da base. Sem onisciência: quantidade das fontes não observadas permanece desconhecida. Margem de trabalho limitada a 448 pixels **somente para o residente em missão**, contra 128 da rotina local anterior. Rotas no térreo e regiões ativas; até três tentativas de início e 160 expansões por busca de caminho.
- A fase de saída dura no máximo 900 ticks (15 s reais; 12 min no relógio do jogo). É um prazo para iniciar retorno, não uma promessa de chegada. Durante a missão, percepção, memória e recursos usam os domínios R7b/R6c de verdade. Débito unitário físico, carga persistente e crédito somente na base original, sem acesso ao inventário do jogador.

## Retorno e interrupções

- Recolhe após atingir o destino, encontrar rota inválida ou risco observado, carregar um recurso, prazo de saída, perda de reserva (vida <=80, fome/sede >=75%, energia <=55%, vigor <=40%, ou qualquer condição impeditiva de trabalho), perigo imediato, ou F4 OFF. A medicina, fuga, necessidades pessoais e ordens explícitas continuam superiores à exploração. Retorno pode navegar dentro da margem de emergência de 640 pixels; essa margem não permite começar novas coletas de estoque. Uma carga comprometida anteriormente é entregue se houver capacidade.
- Se o jogador solicita plantio manual F10 enquanto o residente está fora em expedição, o pedido é recusado com retorno solicitado; é possível atribuir a ordem ao chegar, evitando travar a missão em tarefa inacessível. Dentro da base, ordem aceita encerra a missão; ordem inválida não altera a política.
- F4 desativa novas tarefas e solicita retorno em vez de deixar o trabalhador parado longe. F9 mantém fase, posição, carga e destino. Uma pausa não apaga conhecimento. Abandono, desvinculação, morte/transformação encerram a missão e liberam o limite, sem teleporte nem depósito remoto. Cargo inacessível segue a regra anterior.
- A região inativa pausa movimento e reposição física; o prazo continua a avançar e o retorno é tentado quando o NPC reativar. Se a rota ficar bloqueada ou a fuga retirar o residente da margem de emergência, não se garante retorno: espera/replaneja sem atravessar paredes ou outras reivindicações. Não há simulação de expedição remota/global ou viagem entre pavimentos.
- Indicador normal do residente mostra expedição/retorno. A câmera de acompanhamento é exclusiva da demonstração, sem mover o jogador, mudar o centro da simulação ou criar conhecimento de mapa.

## Persistência e segurança

Schema 28 envolve integralmente o schema 27 de memória. Uma linha por base inicializada: base, trabalhador, fase (0 cooldown, 1 saída, 2 retorno), destino e timestamp int64. Validação atômica de pertencimento real, identidade, limites de bases e missões, localização, tipo, tempo, ordem, duplicatas, consistência de pausa/carga durante a saída e digest. Saves R7a/R7b anteriores carregam normalmente sem inventar missão; memória antiga legítima pode permitir uma nova missão se os demais requisitos forem satisfeitos. Em rollback usar backup anterior ao schema 28 e preservar saves mais recentes.

## Homologação Linux

```bash
bash scripts/play_npc_c02c_r7c_demo_linux.sh
bash scripts/play_npc_c02c_r7c_demo_linux.sh --cargo
```

O cenário prepara a missão pela execução real da IA local; o NPC já está vinculado, não é preciso F7/F8. No primeiro, observe o NPC ultrapassar o antigo limite local, chegar ao objetivo e retornar. No segundo, a preparação avança até um recolhimento distante verdadeiro; observe o portador voltar e aumentar o estoque em exatamente uma unidade, sem novo débito da fonte. A câmera acompanha a região entre residente e base; o HUD informa se já ultrapassou o raio local e a fase/carga. F6 abre comunidade se estiver fechada e F4 solicita retorno; F9 restaura a missão preparada. Não pressionar F5 se quiser manter o ponto inicial do cenário.

```bash
bash scripts/accept_npc_c02c_r7c_linux.sh --play
```

Os dois lançadores realizam testes headless isolados, não modificam saves reais, não instalam software. A preparação pode levar alguns segundos. O roteiro visual não é o jogo normal.

## Limites

Expedições individuais dentro da região ativa atual, uma unidade de recurso estável por viagem, sem mochila de rações portátil completa, comboios/grupos, veículos, compartilhamento de memória ou expedições atravessando regiões inativas. A margem é provisória em pixels DEV, não distância canônica em quilômetros. Teste gráfico real no hardware do proprietário confirmado para os três cenários de aceite abaixo. Carga com muitas comunidades simultâneas e benchmark de grande escala ainda pendentes.

## Evidências executadas

- Godot 4.8 stable oficial, execução headless e XDG isolado. Regressão final 83/83 scripts test_*.gd PASS sem SCRIPT ERROR/ERROR. Suíte test_expedition 64/64 verificações: saída autônoma após exploração local real, reparo prioritário, travessia do limite anterior, retorno físico, cooldown, conservação de carga distante, pausa/recall, perigo, reserva baixa, inatividade, morte, revogação de base, ordem F10 e revalidação de dados, F5/F9, corrupção e replay determinístico.
- Probes dos dois cenários isolados: 16/16 expedição e 16/16 carga distante. Ambos os modos normais iniciaram headless por 120 frames sem erros. Importação, sintaxe dos lançadores e execução do aceite Linux: 16/16 suítes PASS.
- Os cinco arquivos existentes alterados foram conferidos contra os blobs da revisão R7b homologada. Homologação visual R7c confirmada explicitamente pelo proprietário em 22/12/2026 para os três critérios: saída autônoma para exploração, retorno à base e coleta distante com entrega de recursos. Revisão física: `ec10d562f7ff70d2c0e6d109ebad911f1e414d80`. Integração autorizada após aprovação de todos os checks do GitHub.
