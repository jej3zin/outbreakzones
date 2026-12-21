# C02c R5a — Proteção reativa de aliados (DEV)

PR #135 / issue #134. Continuação de R4; não inclui tratamento médico.

## Comportamento

- NPCs acompanhando o jogador podem proteger o líder e outros companheiros. Residentes vinculados à mesma base reivindicada podem proteger outros residentes enquanto ambos estão dentro de seus limites. Um desconhecido ou outro território não cria vínculo de proteção.
- Só reage contra infectados percebidos que já estejam no alcance de combate tanto do defensor quanto de um aliado visível. Não persegue, não cria ataques à distância, não teleporta, não atravessa barreiras ou pisos. Usa a autoridade de combate original (vida, dano, alcance, recarga, estado e região ativa). Um ataque não garante que o infectado desista do alvo.
- Prioridade determinística: aliado com menor vida, depois ameaça mais próxima do defensor, ID do inimigo e ID do aliado em caso de empate. Se houver mais de um defensor, cada um reavalia os alvos vivos no seu turno.
- Defensores precisam de amostra de necessidades, vida acima de 50, energia e estamina acima de 10%, fome e sede abaixo do limite crítico de 90%, sem recarga. Os limites são provisórios de DEV, não personalidade final. Conversa atual e tarefa delegada excluem a nova reação. Em perigo, NPCs inelegíveis continuam fugindo/buscando cobertura como antes.
- Uma defesa aceita substitui o movimento civil naquele ciclo. O estado FLEE já existente continua impedindo trabalho e escolta durante o perigo; a ordem segue intacta e volta à execução ao cessar a ameaça. O painel F2 exibe “defendendo” após ação aceita nesse intervalo; não confundir com nova ordem persistente.

## Persistência e risco

Nenhum schema novo: HP, recarga, vínculo, medidores, ordem e relógio já são persistidos nos schemas 20/21. O evento de HUD é transitório, não é comando e não é salvo nem repetido ao carregar. A decisão seguinte usa o estado restaurado. A seleção é limitada pela região ativa (32 atores), sem navegação ou inventário adicional.

Rollback: reverter os arquivos do commit R5a e seus testes/documentação. Os saves 20/21 continuam legíveis pelo leitor R4; como em qualquer rollback, recomenda-se preservar um backup anterior para evitar perda do progresso de jogo. Ataques já efetuados permanecem refletidos no HP e na recarga salvos.

## Verificação

Godot 4.8 stable headless, XDG isolado; importação sem erros.
- test_npc_defense.gd: 63 verificações, 0 falhas. Seleção de ferido, alcance, paredes/pisos, ameaça real e dano/recarga, sem movimento extra, estranho inelegível, crítico de necessidades, comunidade e grupo, preservação de tarefa e ordem, continuidade determinística e F5/F9.
- Regressão completa: 75/75 scripts PASS, sem falhas ou erros nos logs.

## Próximas etapas e limitações

R5b: ferimentos próprios dos NPCs e assistência com bandagem fisicamente debitada. O módulo atual do jogador interrompe sangramento, sem restaurar vida automaticamente; R5a não inventa cura ou tratamento. Não há perseguição ofensiva, cobertura tática complexa, animação específica, formação militar, resgate/carga de feridos, personalidade completa nem coordenação remota. Homologação física do R5a/R4 e do plantio delegado C01e ainda pendente; nenhuma medição comparativa de performance no hardware-alvo.
