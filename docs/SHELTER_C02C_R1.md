# C02c R1 — Fisiologia e intenções dos sobreviventes (DEV)

Branch: dev/c02c-r1-physiology. Escopo: infraestrutura observacional, sem ativar ações autônomas. Recrutamento, escolta, plantio, inventários e combate continuam sob as regras anteriores.

## Contrato

- A fisiologia inteira utiliza os mesmos limites e taxas da sobrevivência do jogador; os NPCs possuem registros individuais, sem contaminar o estado do jogador.
- O observador do Shelter amostra o registro autoritativo a cada seis ticks. Exclui jogador, mortos e transformados; pausa e repetição de um tick não avançam os medidores.
- Deslocamento em amostras consecutivas ativas e no mesmo piso conta como caminhada; demais períodos contam como metabolismo em repouso, não sono. Trata-se de aproximação, não rastreamento de atividade real.
- Intenções são somente dados de diagnóstico: rotina, repouso, comida, água e fuga. A ameaça ativa tem prioridade imediata; necessidades críticas (90%) ultrapassam a histerese e o viés de cautela. Valores são provisórios, não balanceamento homologado.
- Cautela provisória derivada do ID e disponibilidade presumida de tarefa não representam personalidade persistente nem inventário comunitário. Nenhuma intenção movimenta, consome, cura ou cancela ordens nesta revisão.

## Validação e riscos

Godot 4.8 stable, headless, em ambiente isolado; importação do editor sem erros.
- `godot --headless --path OzGame --script res://tests/test_physiology.gd`: 2165 verificações, 0 falhas.
- `godot --headless --fixed-fps 60 --path OzGame --script res://tests/test_npc_observer.gd`: 33 verificações, 0 falhas, incluindo a cena real do Shelter, relógio, jogador excluído, amostra de movimento, ameaça, pausa, morte, transformação, snapshot e validação de entradas.

Regressão: 71/71 scripts `OzGame/tests/test*.gd` passaram com `--headless --fixed-fps 60`, diretórios XDG isolados e sem SCRIPT ERROR; a revisão final do teste do observador (33 verificações) foi executada separadamente.

Os registros são voláteis nesta etapa. O snapshot interno permite validar dados, mas o codec de checkpoint ainda não guarda os medidores/intenções. Carregar jogo reinicializa as necessidades dos NPCs; nenhum schema salvo foi alterado. A amostragem tem custo limitado a 256 registros por ciclo; não há benchmark comparativo nem homologação de desempenho físico desta revisão.

Próximo passo: persistência transacional e migração de saves anteriores; depois arbitragem de ordens e busca/consumo de recursos com reserva e validação de inventário. Abrigo, auxílio, defesa e tarefas automáticas continuam pendentes. Plantio delegado C01e continua sujeito à confirmação física do proprietário, separada dos testes headless.

Rollback: não integrar a branch até a aprovação; se necessário, remover a ligação do observador do runtime (sem migração de dados nesta etapa) ou reverter o commit isolado.
