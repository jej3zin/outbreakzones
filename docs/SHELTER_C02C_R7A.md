# C02c R7a — Autonomia comunitária por padrão (DEV)

PR #135, issue #134. R6c (coleta física) confirmado pelo proprietário. Solicitação subsequente: não exigir comandos individuais para coletar, reparar e explorar.

## Comportamento

- Na primeira vinculação de um residente por F8, a base ativa automaticamente R6b (reparos), R6c (todas as dez categorias de recursos estáveis) e a exploração local R7a. Os demais residentes usam a mesma política. F3 e F12 continuam disponíveis como ajustes finos; não são requisitos para iniciar o trabalho.
- Para uma base de save anterior que já tem residentes, F6 → F4 ativa tudo de uma vez; não se altera silenciosamente a política antiga. F4 alterna AUTO → OFF; OFF/PARCIAL → AUTO. A pausa mantém necessidades individuais, ordens expressas e cultivo de áreas designadas; uma carga já recolhida pode ser entregue conforme R6c.
- O modo OFF persiste mesmo ao desvincular/revincular moradores ou abandonar/reivindicar novamente uma base configurada. F11 continua marcando explicitamente áreas de solo cultiváveis para evitar ocupação imprevista. Uma vez marcadas, as tarefas agrícolas seguem a autonomia existente.
- A exploração é a opção de menor prioridade. Em ciclos de 600 ticks (360 de saída/observação e 240 de retorno), derivados do relógio salvo e do ID do residente, o NPC procura um ponto fora do perímetro (+48 pixels), tenta até três direções, caminha legalmente e observa. Não atravessa outras reivindicações, muros nem teleporta. Ao regressar, procura o ponto acessível de estoque. Rotas limitadas: 160 expansões por busca, margem de 128 pixels. O tempo de retorno é uma janela alvo, não garantia de chegada se houver obstáculos.
- A exploração não revela o mapa, não registra memória de regiões, não cria recursos e não pesquisa o mundo inteiro: é patrulha/exploração local física. Não há expansão automática de território.
- Perigo, escolta e ordens explícitas, assistência médica, repouso e necessidades pessoais dominam. Em seguida, entrega de carga já existente, reparo, agricultura autorizada, coleta nova, exploração, retorno/rotina. Um NPC ferido ou sem energia não explora. Fonte e materiais reais, metas e limites R6b/R6c permanecem.

## Persistência

Schema 26 contém o envelope anterior necessário (20–25), IDs ordenados de bases inicializadas e subconjunto de bases com exploração ativa. A política não duplica permissões ou cargas (schemas 24/25). Validação de referências, ordem, duplicatas, contagens, digest e tamanho antes de restauração. A política pausada permanece em schema 26; saves anteriores sem configuração não são reescritos para ativar uma política. A exploração não precisa salvar rota ou evento transitório, uma vez derivada da posição e relógio persistentes. Para rollback, usar backup anterior ao schema 26; preservar saves posteriores.

## Homologação visual no Linux

```bash
bash scripts/play_npc_c02c_r7a_demo_linux.sh
bash scripts/play_npc_c02c_r7a_demo_linux.sh --repair
```

Cada comando abre uma cena isolada (primeira água; segunda reparo/exploração). F6, F7, F8 vinculam o residente. Depois observar, sem F3/F12: a coleta reduz a fonte de água 3→0 e entrega 0→3 no estoque; a barreira avariada passa de 30→80 HP, consumindo duas madeiras, e o trabalhador explora os arredores livres/retorna. F4 interrompe novas tarefas comunitárias de coleta, reparo e exploração; F4 novamente retoma. F9 restaura cenário inicial e requer novo vínculo. Não usar F5 para preservar esse ponto inicial.

```bash
bash scripts/accept_npc_c02c_r7a_linux.sh --play
```

Executa o aceite headless e abre o Shelter normal. Nenhum dos scripts modifica saves pessoais ou instala software.

## Limites

Região ativa, térreo, fontes estáticas próximas/visíveis, cargas estáveis unitárias, metas fixas, reparos condicionados a materiais reais e limiar R6b. NPCs não vinculados não recebem trabalho comunitário. A exploração local não é navegação de mundo aberto, levantamento cartográfico ou sistema de memória espacial. Sem alteração da agricultura designada. Desempenho com muitos NPCs no hardware do proprietário ainda não aferido; sem merge automático.

## Evidências executadas

- Godot 4.8 stable oficial, headless, diretórios XDG isolados; importação sem erros.
- Regressão completa dos 81 scripts test_*.gd: 81/81 PASS, sem SCRIPT ERROR/ERROR. Nova suíte test_auto_resident: 74 verificações, zero falhas; test_shelter_treatment_scene: 200 verificações, zero falhas; test_auto_supply: 88 verificações, zero falhas.
- Cenários de homologação: probes 15/15 (coleta) e 16/16 (reparo/exploração), incluindo F8, F4, F9, conservação e retorno. Ambos os cenários inicializados em modo headless por 120 frames sem erros. Lançadores Linux: sintaxe PASS e execução de aceite 14/14 PASS.
- Quatro arquivos existentes conferidos pelos SHA dos blobs da revisão R6c ff2c678059d15dea5719a6c464b75e9b0574bcc7. Nenhuma modificação de main. **Homologação visual do R7a: PASS, confirmada pelo proprietário em 21/12/2026** ("Pass! Tudo funcionando."). A confirmação é referente aos cenários entregues na revisão 1f734cdbb9356ef121488484b1ff0913d27af198; não é evidência de benchmark de grande escala.
