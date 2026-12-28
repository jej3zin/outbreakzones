# C02c R7d — Compartilhamento autônomo de conhecimento (homologada)

Base: R7c homologada em 22/12/2026, PR #137, merge `356378c157a6955f5c22bba3d1c28283a3752151`. Esta etapa conserva a exploração individual, a fisiologia, o trabalho automático, os limites das expedições R7c e a conservação de recursos. Nenhuma dependência de IA externa.

## Política de comunicação

- Residentes vivos, ativos, de rotina, vinculados à **mesma base reivindicada**, no térreo e fisicamente dentro da base podem trocar relatos. O ciclo é automático, a cada 60 ticks (um segundo real de simulação), após as decisões de ameaça. A disponibilidade fisiológica e as ordens/companhia seguem as políticas anteriores.
- Requer proximidade de até 48 pixels e percepção real sem barreira fechada, usando a mesma geometria de percepção do jogo. Não há difusão por toda a base, teleporte, deslocamento forçado, comunicação remota, compartilhamento entre bases ou com o inventário/mapa do jogador.
- Um contato bem-sucedido por NPC no ciclo, até quatro registros por direção, perigo antes de fontes; candidatos rotacionados deterministicamente, até três tentativas de contato visível por iniciador. Não ocupa um slot de trabalho nem substitui tarefas de sobrevivência.
- Somente testemunhos próprios de fontes e de perigos percebidos são comunicáveis. Um relato guarda o ID da testemunha, posição, hora original da observação e hora do recebimento. Não cria visitas, objetivos, experiência de exploração, créditos ou testemunhos de primeira mão no destinatário. Relatos recebidos não podem ser retransmitidos como observações originais.
- Relatos sobre fontes são indícios de navegação, incluindo informação de fonte esgotada. Uma observação mais recente vence; em empate prevalece a observação direta. Conhecimento de risco afeta a exploração e expedições pela função existente de segurança, não substitui detecção imediata, fuga, atendimento, ordens e retorno. O estoque atual não é conhecido à distância; coleta continua exigindo percepção/acesso/débito físico e entrega válida.
- Perigos perdem utilidade após 1.800 ticks desde a observação e fontes após 7.200 ticks, como R7b. Um contato repetido não renova a idade. Até 16 perigos e 64 fontes relatados por residente, além da memória direta já limitada; descarte determinístico dos mais antigos. F4 OFF bloqueia novas trocas e conserva o que foi aprendido. Desvinculação impede novas trocas, sem apagar conhecimento histórico.

## Persistência

Schema 29 envolve o schema 27 (memória) ou 28 (expedições) quando há relatos. Sem relato, salva no esquema anterior, sem fabricar informação. Linhas binárias de 44 bytes, ordem determinística, limites, digest e validação atômica de identidade de ambos, tipo, posição, IDs de fonte, máscara, timestamps, duplicatas e precedência da observação direta. Uma testemunha que posteriormente morreu continua sendo fonte histórica de um relato válido. O replay não depende de um relógio real; usa o relógio salvo do mundo. Backup anterior ao schema 29 necessário para rollback do leitor.

## Roteiro visual e aceite

```bash
bash scripts/play_npc_c02c_r7d_demo_linux.sh
bash scripts/accept_npc_c02c_r7d_linux.sh --play
```

A demonstração isolada prepara dois residentes reais. O primeiro descobriu uma fonte pela exploração autônoma e percebeu uma ameaça de teste real, removida antes da demonstração; ele percorreu um caminho legal de volta como preparação do cenário. O receptor não estava em alcance da fonte quando vinculado. A conversa acontece pela IA normal quando os dois estão fisicamente próximos, não por injeção de relatos. O HUD mostra a testemunha, o receptor, o estado da troca e os relatos ativos. F9 restaura a situação anterior à conversa e permite observar novamente; F6 abre a comunidade. O texto do residente no jogo normal diferencia visitas/fontes/riscos diretos de fontes e riscos relatados. Os lançadores fazem importação/testes em XDG isolado, sem instalar programas ou modificar saves do jogador.

Critérios manuais: (1) o receptor obtém de modo automático os dois tipos de relato após o contato, (2) a origem/testemunha e os contadores ficam visíveis, (3) F9 restaura a situação inicial e a troca ocorre novamente. O teste automatizado cobre também a barreira fechada/aberta, distância excessiva, ausência de vínculo, região inativa, fuga, F4, expiração, relato antigo, fonte esgotada, limite de registros, ausência de retransmissão, persistência e determinismo.

## Limites DEV

Sem sistema de linguagem natural, agendas de reunião, confiança/reputação variável, ensino completo, retransmissão de rumores, rádio, viagem entre regiões, expedições coletivas ou multiandar. As distâncias e frequências são parâmetros provisórios do protótipo. Não há garantia de troca caso os NPCs nunca se encontrem durante um ciclo elegível. Não há benchmark de grande escala de muitas comunidades; a política é limitada pelo número de atores ativos, uma troca bem-sucedida por residente e máximo de quatro informações por sentido. Homologação gráfica confirmada pelo proprietário em 22/12/2026.

## Evidências executadas

- Godot 4.8 stable oficial: importação sem erros, regressão completa **84/84** scripts `test_*.gd` PASS, sem `SCRIPT ERROR` ou `ERROR`. Suíte `test_scout_reports`: **85/85** verificações, incluindo cenário de barreira real construída, comunicação somente após remoção, proveniência, fontes esgotadas, limites e save/load atômico.
- Aceite Linux `accept_npc_c02c_r7d_linux.sh`: **17/17** suítes PASS. Probe da demonstração `play_npc_c02c_r7d_demo_linux.sh --probe`: **22/22** verificações PASS, incluindo troca automática no runtime e repetição após F9. Boot headless de Shelter e Outbreak por 120 frames sem erro.
- Nenhuma alteração de launcher, mapas, história, distribuição, dependências ou política integrada de R7c. Desempenho de muitas comunidades não medido. A homologação física foi confirmada pelo proprietário em 22/12/2026 com o retorno: “Funcionando como esperado.” A integração segue condicionada a autorização e checks verdes do head final.

A homologação física corresponde ao commit de implementação `dd486261f99c8ee828d930ae94cc52bb4da9ace0`, com os sete workflows de PR concluídos com sucesso antes deste registro documental.
