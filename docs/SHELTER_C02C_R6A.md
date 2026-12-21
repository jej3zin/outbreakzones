# C02c R6a — Trabalho agrícola comunitário autônomo (DEV)

PR #135 / issue #134. Primeiro recorte do trabalho comunitário: ciclo agrícola; não substitui ordens manuais nem conclui manutenção e abastecimento comunitário.

## Autorizações e interface

- Dentro da base reivindicada, abrir F6, escolher a variedade com C e apontar para uma célula de solo agrícola. F11 autoriza o ciclo automático naquela célula; F11 novamente remove a autorização. Não exige selecionar um trabalhador. Cada marca conserva o ID territorial, célula e semente para replantio. Contorno amarelo no painel F6 e contador indicam autorizações.
- Apenas áreas explicitamente marcadas podem receber trabalho automático. Uma marca não cria plantação, não debita material, não reserva item, não proíbe trabalho manual nem concede acesso remoto do jogador. Construções ou outras obstruções incompatíveis impedem trabalho naquela célula. Limite de 16 marcas por base e 128 no mundo, igual aos limites agrícolas existentes.
- F7/F8 selecionam e vinculam residentes; F10 continua criando ordem manual. Se o quadro de plantio já possui ordem pendente para uma célula ou o trabalhador está ocupado, não há nova ação autônoma concorrente. Remover marca não destrói plantio existente. Abandonar base revoga suas marcas; reivindicar novamente não as reativa.
- Trabalhadores do grupo em escolta/conversa não são desviados. Apenas residentes ativos, em rotina e fisicamente dentro de sua base podem trabalhar. Fome/sede críticas, energia até 35%, resistência até 10%, vida até 50% ou sangramento ativo impedem novo trabalho. Fuga, atendimento, repouso e rações precedem tarefas. Limites provisórios de DEV; distribuição definitiva por profissão/habilidade ainda não implementada.

## Ciclo real de trabalho

- Ordem de seleção: colheita madura com capacidade de estoque, rega necessária, plantio em célula vazia. Para mesma necessidade escolhe alvo mais próximo e desempate de coordenadas. Trabalhadores em ID estável assumem até uma célula por ciclo; conflitos entre trabalhadores são evitados por reserva transitória da célula e revalidação do estado antes do débito. Não introduz registros no histórico de ordens F10.
- O trabalhador anda até alcance legal pela mesma geometria física: rota cardinal limitada a 160 expansões, até três alvos por ciclo, sem sair da reivindicação, sem teleporte. Um ciclo de deslocamento não planta na chegada; uma ação de trabalho só é liquidada após nova seleção em alcance e rechecagem pós-combate, assistência e fisiologia.
- Plantio consume uma semente autorizada e uma unidade de água de estoque, preservando a última água potável para sobrevivência. Usa a mesma criação de parcela e evolução por clima/dia da agricultura existente. A semente final pode ser plantada se explicitamente autorizada e houver água excedente.
- Rega apenas quando umidade está abaixo do mínimo da variedade; usa primeiro a reserva não potável se o coletor estiver com irrigação habilitada (estado efetivo), senão água de estoque excedente à reserva de 1. Não produz água potável. Respeita a opção de irrigação desabilitada e não duplica a coleta passiva do calendário.
- Colheita exige maturidade real e capacidade do inventário de base; mesma receita de rendimento, lotes perecíveis e sementes do jogador. A parcela só desaparece depois de crédito bem-sucedido. O residente pode replantar a semente designada quando houver insumos, inclusive com o jogador fora da base (desde que a área permaneça ativa). Nenhum item é concedido ou retirado da mochila do jogador.

## Persistência e rollback

Schema 23 envolve integralmente schema 20, 21 ou 22 e guarda marcas ordenadas por célula, base e variedade, com digest/limites/validação de solo, vínculo territorial e duplicatas. Não persiste busca transitória ou ação para repetição após F9. Ativa-se apenas na primeira autorização e não retrocede ao remover todas as marcas. Saves anteriores mantêm os plantios e ordens originais, sem ganhar marcas fictícias. Em rollback para R5b, usar backup de geração anterior ao schema 23; o leitor antigo não interpreta saves novos. Não apagar gerações recentes.

## Testes e homologação

Godot 4.8 stable headless em XDG isolado, importação sem erros.
- test_auto_farm.gd: 67 verificações, 0 falhas. F11, solo/território, vinculação, prioridade manual, exclusão de estranho, caminhada real, plantio/rega/colheita/replantio, reserva hídrica, coletor habilitado/desabilitado, competição por insumos, ausência do jogador, perigo e necessidades, ordens de escolta, F5/F9 determinístico, corrupção, migração, remoção e abandono. O estado seco/maduro foi preparado via fixture válida do save, sem inventar crescimento retroativo; os testes de calendário e agricultura anteriores verificam maturação real.
- Regressão completa: 77/77 scripts PASS, sem falhas ou erros nos logs.

Aceite físico em checkout da PR no Linux:

```bash
bash scripts/accept_npc_c02c_r6a_linux.sh --play
```

O modo gráfico ainda não foi executado aqui. No jogo, usar B para criar base (Shift+B no F6 para ampliar), depositar sementes/água com 7/8, vincular dois residentes via F7/F8 e marcar solo livre com F11. Verificar visualmente deslocamento e plantio apenas em células marcadas, consumo de estoque, remoção da marca e F5/F9. Testar F10 separadamente para completar homologação física pendente do plantio delegado C01e. O script usa Godot instalado e um XDG separado; não modifica os saves reais.

Limitações: somente agricultura no térreo e na região ativa; não há resgate de rotas complexas ilimitado, escalas por profissão/habilidade, criação autônoma de base, manutenção autônoma de estruturas, entrega de materiais, inventário NPC ou abastecimento externo comunitário. A maturação continua sujeita a clima, água e dias de crescimento. Sem benchmark comparativo no hardware-alvo.

- Lançador Linux: execução real sem `--play`, 7/7 suítes PASS; `bash -n` PASS. Modo gráfico `--play` não executado.
