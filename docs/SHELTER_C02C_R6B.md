# C02c R6b — Reparos estruturais autônomos (DEV)

PR #135 / issue #134. Continuação da autonomia comunitária R6a. O jogador autoriza reparos; residentes elegíveis trabalham efetivamente com materiais do estoque de sua base.

## Interface e política

- Dentro de uma base reivindicada, F6 abre o painel comunitário; F12 alterna reparos autônomos para aquela base. O painel indica autorização ou desativação. A política é desligada por padrão, inclusive em saves antigos.
- Apenas residentes vinculados (F7/F8), ativos e dentro de sua base podem trabalhar. Não há criação de estruturas, ressurreição de uma estrutura destruída, acesso a outra base ou retirada da mochila do jogador. Abandonar a reivindicação revoga a autorização.
- Ameaça, escolta/conversa, ordem de plantio manual F10, assistência médica, descanso e necessidades fisiológicas têm prioridade. Reparos precedem agricultura autônoma F11. As mesmas exigências de saúde/energia do trabalho agrícola R6a valem para reparo. O residente pode trabalhar com o jogador fora da base enquanto a região estiver ativa.
- A prioridade é menor integridade relativa (%HP), seguida de distância e coordenadas estáveis. Uma estrutura precisa ter perdido pelo menos 25 HP. Cada operação usa 1 madeira (barricada), 1 pedra (parede) ou 1 sucata (portão) para recuperar 25 HP, sem sobrecura. A última unidade de material de reparo pode ser utilizada; não há reserva mínima configurável nesta versão. Valores DEV sujeitos a balanceamento.
- O trabalhador utiliza deslocamento cardinal autorizado pelo mesmo registro de colisão, com rota limitada e alcance físico. A chegada não concede reparo no mesmo passo. Há reserva transitória do alvo por ciclo para evitar concorrência. Antes do débito e restauração de HP, são revalidados vínculo, território, atividade, material, integridade, alcance e prioridades. Sem recurso, não há reparo.
- A manutenção diária existente continua independente; F12 habilita trabalho presencial dos residentes, não substitui nem desabilita o calendário anterior.

## Persistência e rollback

Schema 24 envolve schema 20–23 e conserva os IDs ordenados das reivindicações autorizadas. A lista é validada, sem duplicatas e somente com reivindicações ativas; registro binário com digest e limites. Ao desligar todas as permissões F12, o save volta ao envelope anterior apropriado (se houver F11, schema 23 permanece). Não há registro de ação pendente para reaplicar após F9. Saves anteriores abrem sem inventar permissões. Para voltar à R6a, use um backup anterior ao schema 24; não apague saves novos.

## Testes

Godot 4.8 stable, headless, XDG isolado. Implantação validada em cópia de R6a atualizada com os arquivos da ponta da PR #135 (5823c023ddd8738291ce5a5f38d5beafd1274566); os GDScripts alterados na PR foram conferidos com seus blobs remotos. As duas novas suítes foram executadas nessa cópia.

- test_auto_repair_policy.gd: 28 verificações, 0 falhas. F12, opt-in por base, schema 24, digest, validação atômica, migração antiga, restauração e abandono.
- test_auto_repair_behavior.gd: 61 verificações, 0 falhas. Construção com materiais reais, dano localizado, deslocamento legal e alcance, débito e HP exatos, ausência do jogador, exclusão de estranhos, concorrência, integridade relativa, prioridade sobre F11, F10, escolta, perigo e fome, revogação, F5/F9 e replay determinístico, schema 23/24 combinado, abandono e destruição.
- Regressão: 79/79 scripts test_*.gd PASS, sem SCRIPT ERROR ou ERROR nos logs.
- Lançador Linux: bash -n PASS; execução isolada real 11/11 suítes PASS. Modo gráfico --play ainda não executado.

## Homologação física

Em checkout da PR:

```bash
bash scripts/accept_npc_c02c_r6b_linux.sh --play
```

1. Crie/reivindique base e construa barricada. Deposite madeira via 7 (seleção) e 8 (guardar).
2. Vincule NPC residente F7/F8; danifique a estrutura por combate/desgaste. Com F12 desligado, não deve haver trabalho presencial. Autorize F12 e observe o NPC alcançar a estrutura e reparar com material real.
3. Verifique HP, estoque, ausência de débito quando não houver material, prioridade sobre F11 e interrupção por perigo/necessidades. Alterne F12 e teste F5/F9. Teste F10 separadamente para completar a homologação física do plantio delegado C01e.
4. O script isola dados, configurações e cache em diretório temporário; não sobrescreve saves reais.

## Limitações

Sem homologação gráfica/física no hardware do proprietário; sem benchmark comparativo. Somente térreo e região ativa; sem construção autônoma, profissões/especializações, transporte de materiais ou abastecimento comunitário externo. A PR é DEV/draft e não deve ser integrada antes da autorização e homologação.

## Cenário visual preparado (homologação rápida)

Para evitar esperar desgaste ou ataques, execute:

```bash
bash scripts/play_npc_c02c_r6b_demo_linux.sh
```

O cenário separado cria uma base com um residente vinculado, a barricada-alvo marcada em amarelo com 30/100 HP e três madeiras no estoque. F12 começa OFF; pressione F6, F12 e observe o NPC andar até a estrutura. O painel de teste exibe HP e madeira em tempo real. Esperado: 30 → 55 → 80 HP; 3 → 2 → 1 madeira (os 20 HP restantes são inferiores à unidade mínima de reparo). F9 carrega o checkpoint inicial; não use F5 se quiser preservar esse ponto de retorno. Outra barricada com 80 HP não precisa de reparo. Use o lançador normal para iniciar o jogo sem a fixture.

- Script próprio de teste, sem alterações nas regras de produção e com XDG e checkpoint isolados.
- Godot 4.8 stable: 17 verificações PASS no probe, incluindo preparação, F12 desligado/ligado, reparos físicos, débito e F9. Importação e sintaxe do lançador PASS.
- A sessão gráfica física permanece pendente; o probe pode ser repetido com `--probe`.
