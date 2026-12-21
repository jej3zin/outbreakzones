# C02c R5b — Ferimentos, sangramento e assistência autônoma (DEV)

PR #135 / issue #134. Continuação de R5a. Não confundir validação automatizada com homologação física.

## Domínio médico

- Em Shelter, um ataque infectado confirmado e não letal contra um civil emite o evento da autoridade de HP. O registro de ferimentos é individual e esparso; jogador e infectados ficam fora desse módulo. Dano de sangramento jamais é interpretado como um novo ferimento.
- Mesma aritmética de jogo do módulo do jogador: cada ponto de dano aumenta a carga de ferimento em 600 unidades; gravidade leve/moderada/grave com limiares de 10 e 25 pontos de carga e sangramento proporcional à gravidade. Acumula a fração em unidades inteiras (600 unidades = 1 HP). O relógio avança uma só vez; pausa não concede dano ou recuperação. Ferimentos existentes continuam evoluindo fora da região ativa; morte é terminal e limpa o registro.
- Uma bandagem paga interrompe sangramento e zera a fração, mas NÃO repõe HP nem remove instantaneamente a carga. Ferimentos posteriores reabrem sangramento. A carga não sangrante diminui à taxa já usada pelo jogador, apenas quando o residente efetivamente passa por uma janela estacionária de sono segura da R4. Sangramento impede sono e defesa nova; receber/tratar impede recuperação na mesma janela.
- Todos os NPCs do Shelter podem se ferir. A assistência autônoma é restrita a membros do grupo ou residentes vinculados; estranhos conservam ferimentos, sem acesso gratuito aos recursos.

## Autonomia, recursos e prioridades

- Perigo vence tratamento; checagem antes de movimento e depois do combate. Um residente ocioso sangrando procura ponto de estoque da base ou cache local visível com bandagem, por rota limitada da R3. Um residente apto também pode aproximar-se de uma fonte que um aliado ferido visível já alcançou. Auxílio quando disponível tem precedência sobre autotratamento.
- Um acompanhante não abandona a ordem de escolta para caçar remédios: pode tratar a si ou companheiro quando já está ao alcance de uma fonte acessível. Na mesma ação, não executa um passo extra de escolta; ordem é preservada. Paciente pode receber ajuda passiva; auxiliar em tarefa delegada ou conversa ativa não inicia tratamento.
- Fonte deve existir no momento da transação: ambos personagens no térreo e a até 16 px da mesma fonte, com linha de visão e até 32 px entre si. Revalida vínculo, região, segurança e território. Recurso vem de estoque comunitário válido ou cache visível (sem atravessar outra reivindicação). Grupo não vinculado pode usar cache não reivindicado ou estoque local de uma base reivindicada onde está presente. Não há inventário próprio, teleentrega, empréstimo da mochila do jogador ou reserva fictícia.
- Triagem determinística: sangramento maior, vida menor, ID menor; auxiliares em ordem estável, depois autotratamento. Um auxiliar e um paciente participam de no máximo uma transação por ciclo de IA (6 ticks). Emergência pode consumir a última bandagem; não repete tratamento quando não há sangramento. Auxiliar precisa estar sem sangramento, vida >50%, energia e resistência >10%, fome/sede abaixo de 90%; autotratamento não exige esses limiares. Políticas provisórias de DEV.
- F2 mostra o estado de cuidado/sangramento dos acompanhantes; F6 mostra sangramento do civil selecionado. Sem alterações nos comandos do jogador.

## Persistência e rollback

Schema 22 preserva o schema 20 ou 21 inteiro, com relógio int64 e lista ordenada de registros de ferimento (ID, carga, sangramento, fração). Valida tamanho, geração, digest, tipos, ID vivo distinto do jogador, gravidade e carga compatíveis com HP, limites e cursor. Só ativa após ferimento real; não regride quando todos os registros desaparecem. Saves antigos retêm HP e iniciam sem sangramento retrospectivo impossível de reconstruir. Decisões de rota/tratamento e mensagens de HUD são transitórias, não comandos para reexecutar após F9.

Rollback: reverter a revisão e usar backup/generation anterior ao schema 22; leitor R4/R5a não interpreta schema 22. Não apagar saves mais novos para tentar obter compatibilidade. A PR permanece rascunho até autorização.

## Testes

Godot 4.8 stable headless com XDG isolado; importação sem erros.
- test_npc_injuries.gd: 82 verificações, 0 falhas. Dano confirmado, frações, pausa, morte distante, sem cura, limites, F5/F9 real, compatibilidade antiga, digest/validação adversarial, perigo, assistência em grupo, triagem com estoque escasso, fonte física, autotratamento, exclusão de estranho e recuperação sob cobertura.
- test_npc_defense.gd: 63 verificações, 0 falhas; atualizado somente para o schema 22 gerado pelos ferimentos reais.
- Regressão completa: 76/76 scripts PASS, sem falhas ou erros nos logs.
- Lançador Linux: execução real sem --play, 6/6 suítes PASS; bash -n PASS. O modo gráfico --play não foi executado neste ambiente.

## Aceite no Linux

Em uma cópia do repositório na revisão da PR, executar:

```bash
bash scripts/accept_npc_c02c_r5b_linux.sh --play
```

O script usa Godot já instalado, realiza seis suítes de aceite e abre Shelter DEV com XDG temporário independente; não usa os saves reais. O proprietário pode verificar fisicamente:
1. Recrutar membros com E / 1; F2 controla o grupo. Deixar um infectado causar dano a um NPC e sair do perigo. Verificar redução de HP, indicação de sangramento e defesa dos demais.
2. Perto de cache com bandagens ou estoque da base, garantir que auxiliar e ferido estejam próximos da fonte. Confirmar consumo de uma bandagem, fim do sangramento e ausência de aumento automático de vida.
3. Criar/vincular base (F6/F8), depositar bandagem (7/8), liberar residente sem tarefa e verificar deslocamento até o estoque e autotratamento. Sem bandagens, o sangramento não cessa sozinho.
4. F5/F9 antes e depois de tratamento, verificar continuidade. Confirmar plantio delegado C01e separadamente com F10 (sem alegar PASS físico a partir dos testes headless).

Limitações: sem transporte de feridos, inventário individual, medicina avançada, ferimento anatômico, infecção/contágio médico adicional, uso de camas, tratamento à distância, movimento médico de escoltas fora de fontes, cura de HP ou medicina de NPCs remotos. Sem benchmark comparativo no hardware do proprietário. Godot 4.7.2/EndeavourOS e plantio físico ainda precisam de homologação.
