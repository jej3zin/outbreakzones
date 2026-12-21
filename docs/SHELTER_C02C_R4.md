# C02c R4 — Abrigo físico e recuperação por descanso (DEV)

Continuação da PR #135 / issue #134. Sem integração automática.

## Comportamento

- Restringe a nova autonomia aos residentes vinculados por F8, ativos, sem tarefa delegada, escolta ou conversa atual. Os demais mantêm os comportamentos anteriores.
- Energia de até 35% inicia procura de cobertura/repouso; uma sessão de descanso já iniciada continua até 75%. Fome/sede críticas (limite da R2), perigo, nova ordem, perda de elegibilidade ou movimento interrompem/impedem recuperação. Valores são política DEV provisória.
- Busca edifício estático do chunk atual, com chegada pela lateral e porta real. A rota reutiliza a navegação limitada, barreiras, território da base e perímetro de 128 px. Não atravessa outra base, não teleporta, não muda de piso e não cria cobertura nova.
- Se um infectado for percebido, o residente elegível pode tentar alcançar cobertura; um passo que diminua distância de qualquer ameaça atualmente percebida é recusado e retorna ao comportamento de fuga existente. A cobertura não garante segurança: portas abertas, paredes e infectados continuam simulados.
- Repouso exige interior coberto no piso térreo, longe do limiar da porta, presença na região ativa, ator vivo em rotina, sem ameaça perceptível (inclusive reavaliação pós-IA) e sem dano durante o ciclo de decisão. Não equivale a fortificação segura, cama, recuperação de ferimentos ou sono narrativo.
- A primeira amostra apenas inicia o descanso. Uma janela de seis ticks só recebe as taxas SLEEP da fisiologia compartilhada quando o descanso foi aprovado em duas amostras consecutivas e o ator permaneceu no mesmo pixel/piso. A aproximação por amostragem é conservadora para interrupções, pausas, lacunas maiores e região distante (não concede sono nesses casos). Alimentação e hidratação continuam envelhecendo.

## Persistência

Schema 21 envolve integralmente o schema 20 e registra os IDs ordenados dos residentes efetivamente em descanso na última amostra. Só é ativado ao iniciar descanso; antes disso, o formato 20 permanece intacto. Depois de ativado, mesmo sem residentes descansando, não regride o formato. O codec valida tamanho, digest, geração, IDs únicos e correspondência com amostra coberta, ativa, medidores e limites de energia. Estado anterior ao ciclo pode ficar obsoleto entre amostras; a elegibilidade é revalidada antes de conceder qualquer recuperação. F5/F9 continua determinístico sem salvar buscas de rota transitórias.

Rollback: manter o rascunho ou reverter R4 e usar uma geração de save anterior ao schema 21/backup. O leitor R3 não interpreta novos saves 21; nunca excluir gerações novas para tentar recuperar compatibilidade.

## Verificação

Godot 4.8 stable, headless, XDG isolado. Importação do projeto sem erros.
Regressão completa: 74/74 scripts passaram. O teste final de descanso foi ampliado para 52 verificações e repetido separadamente.
- test_npc_rest.gd: 52 verificações finais, sem falhas. Deslocamento real até cobertura, início sem crédito gratuito, ganhos das taxas compartilhadas, F5/F9 real, continuidade determinística, migração, digest e IDs inválidos, despertar, interrupção por ordem/fome/sede/perigo, ameaça à entrada e ausência de recuperação offscreen/pausa/lacuna.
- test_npc_foraging.gd: 45 verificações, 0 falhas.
- test_npc_checkpoint.gd: 51 verificações, 0 falhas.
- test_npc_observer.gd: 33 verificações, 0 falhas.
- test_physiology.gd: 2165 verificações, 0 falhas.

Limitações: não há cama, animação/indicador próprio de sono, avaliação estrutural integral de segurança, construção de teto, conhecimento persistente de abrigos, procura inter-regional, tratamento/defesa ou tarefas autônomas. Necessidades não causam diretamente morte dos NPCs nesta revisão. Sem benchmark comparativo no hardware-alvo. Homologação física no EndeavourOS e C01e plantio delegado ainda pendentes.
