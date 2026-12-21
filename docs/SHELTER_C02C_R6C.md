# C02c R6c — Abastecimento comunitário externo (DEV)

PR #135 / issue #134. Continuação da R6b, cujo cenário de reparo presencial foi confirmado pelo proprietário. A coleta para estoque comunitário é diferente do consumo individual R3: o recurso precisa viajar com o trabalhador antes de entrar no estoque.

## Controle e escopo

- Na base reivindicada, F6 abre o painel; 7 seleciona o item e F3 alterna autorização de coleta externa **daquele item naquela base**. Várias autorizações independentes podem coexistir. A política inicia desligada e não é presumida em saves anteriores. F7/F8 continuam vinculando residentes, F10 ordem manual, F11 agricultura e F12 reparos.
- Nesta etapa, a coleta é limitada a itens estáveis: água, comida comum (não perecível), bandagem, madeira, pedra, sucata, tecido e três sementes. Os lotes de comida fresca, vegetal e seca com validade ficam excluídos enquanto o inventário transportado não participa da liquidação térmica.
- Metas DEV de estoque (unidades): água 4, comida 4, bandagem 2, madeira 4, pedra 4, sucata 3, tecido 2, cada semente 3. O estoque e as cargas vivas em trânsito contam para a meta. São metas para iniciar novas viagens, não limites rígidos de depósito; cargas já adquiridas podem ser entregues enquanto houver capacidade real. Não há coleta sem autorização.
- Residentes vinculados, ativos no térreo, em condições de trabalhar, procuram fontes estáticas visíveis a até 192 pixels, não reivindicadas, no perímetro de até 128 pixels em torno da base. Nunca saqueiam outra reivindicação (inclusive abandonada). A política não cria recursos nem dá acesso ao inventário do jogador.

## Ciclo físico e prioridades

1. Prioridade de categoria estável (água, comida, assistência, materiais, sementes), distância e ID de fonte. A reserva transitória do recipiente por ciclo impede concorrência imediata; o débito é revalidado.
2. Caminhada cardinal limitada pelo registro de colisão e território, com as mesmas 160 expansões e três tentativas de rota por ciclo. O NPC precisa estar fisicamente fora da reivindicação e ao alcance do recurso; caminhar não debita recursos.
3. Uma única unidade estável é retirada da fonte real e gravada como carga associada ao ID do residente, ID da base, ID da fonte e item. O estoque comunitário permanece intacto.
4. Ao retornar à base vinculada e alcançar seu ponto de estoque, o trabalhador credita exatamente uma unidade e limpa sua carga. Se faltar capacidade, conserva a carga e pode realizar outras tarefas; nunca deposita remotamente. A capacidade normal do estoque continua valendo.
5. Perigo, escolta/conversa, trabalho manual, assistência médica, repouso e necessidades pessoais precedem o abastecimento. A entrega de uma carga existente precede reparos/agricultura automática; iniciar uma nova coleta vem depois de reparos e agricultura. Todas as ações são revalidadas após combate e necessidades e são síncronas.
6. Desautorizar F3 impede novas retiradas, mas permite entrega de uma carga já adquirida na base original; abandonar a base revoga as marcas e impede entrega enquanto a base não for reivindicada. Um residente desvinculado ou transferido a outra base conserva a carga sem entrega até retornar ao vínculo original. Inatividade regional pausa o trabalho. Morte ou transformação deixa carga inacessível associada ao antigo portador, sem crédito, sem reserva futura da meta e sem duplicação. Recuperação de itens de cadáveres ainda não existe.

## Persistência

Schema 25 envolve integralmente o schema anterior adequado (20–24), com pares (base,item) ordenados e registros de carga ordenados por trabalhador. Limites explícitos, checagem de tipos, referências, duplicatas, digest e tamanho; o save inclui os débitos de recipientes e créditos de estoque em seus domínios originais. F9 no meio da viagem repõe a posição, a carga e os recursos sem duplicar ou perder o débito. Seleções, reservas por ciclo e eventos não persistem.

Se não restarem marcas nem cargas, o save retorna ao envelope anterior adequado. Um save com carga residual mantém schema 25 mesmo quando todas as permissões estão desligadas. Saves antigos migram sem trabalho/carga fictícios. Em rollback para R6b, utilizar backup anterior ao schema 25 e preservar as gerações posteriores.

## Evidências

Godot 4.8 stable, headless, XDG isolado. Desenvolvimento feito em cópia da revisão de reparo presencial homologada (4e36a26cc36f0f53f0886ea6625b714beefceeec), com os cinco arquivos existentes alterados conferidos com os blobs originais dessa revisão.

- test_auto_supply.gd: 88 verificações, 0 falhas. Política por item, rejeição de fontes locais/estrangeiras, caminhada, retirada física, carga, retorno, entrega, débito/estoque exatos, ausência do proprietário, dois trabalhadores, metas, capacidade, perigo/escolta/fome, revogação, morte/abandono, alimento e água em paralelo, F5/F9 no transporte, replay determinístico, corrupção, validação e migração de schema 20/24/25.
- Regressão completa: 80/80 scripts test_*.gd PASS, sem SCRIPT ERROR/ERROR.
- Cenário visual: probe 15 verificações, 0 falhas. Inicia fonte com 3 águas, estoque vazio, NPC já vinculado; a fonte perde uma água ainda sem depósito, o NPC carrega uma unidade e somente depois a base recebe. Três viagens conservam três águas; F9 restaura.
- Importações e sintaxe dos dois lançadores PASS; execução real do lançador de aceite: 12/12 suítes PASS. Execução headless do cenário normal da demonstração por 120 frames sem erros.
- Teste gráfico/físico não executado neste ambiente; precisa de confirmação do proprietário.

## Homologação física

Em checkout atualizado da PR:

```bash
bash scripts/play_npc_c02c_r6c_demo_linux.sh
```

A demonstração testa o mesmo código de jogo, mas em cena isolada. Água já selecionada; pressione F6 e depois F3. Observe fonte azul, NPC com carga (amarelo) e ponto da base verde, junto ao indicador inferior. Esperado: fonte 3 → 2 → 1 → 0; uma unidade em trânsito por trabalhador; base 0 → 1 → 2 → 3. F9 carrega o ponto inicial e F3 volta a OFF; não pressione F5 se quiser preservar o ponto inicial.

Para repetir toda a suíte de aceite e abrir o jogo normal:

```bash
bash scripts/accept_npc_c02c_r6c_linux.sh --play
```

Ambos os lançadores usam XDG separado, não alteram dados reais ou reinstalam Godot. O cenário DEMO não é ativado no jogo normal.

## Limitações / próximo ciclo

Apenas fontes estáticas próximas, região ativa e térreo, sem busca global, exploração não revelada, navegação entre pavimentos, inventário NPC completo, validade de alimentos transportados ou recolhimento de cadáver. Sem carga de múltiplas unidades por viagem nem metas ajustáveis, sem benchmark de hardware-alvo. O abastecimento para sobrevivência pessoal R3 continua independente e não retira do inventário do jogador. As duas políticas poderão ser expandidas sem confundir consumo pessoal com estoque comunitário. PR continua DEV/draft sem merge até homologação e autorização explícitas.
