# H06j — Tratamento de água e reserva potável DEV

Continuação de H06i, com um ciclo de produção de jogo limitado, conservado e persistente.

## Mecânica
- Q instala uma estação abstrata por base com captador existente. Custo provisório: 1 madeira e 1 pedra do estoque local. A instalação não concede água, não usa eletricidade e não representa um equipamento visual posicionável.
- 0 inicia o tratamento quando a estação está livre, consumindo 2 unidades da reserva não potável e 1 madeira como custo abstrato. Uma única produção por estação pode estar em andamento/aguardando retirada. Não há crédito antecipado nem novo lote simultâneo.
- O prazo exato é 18.000 ticks da simulação (quatro horas no calendário fictício), não tempo de parede. Pausa e saves preservam o saldo e o prazo; não avançam a simulação.
- Após o prazo, 0 retira a única unidade tratada para o estoque regular da base. A unidade usa a mesma identificação de água potável, limite de 20 unidades, capacidade de massa/volume, transferência e consumo existentes. Não existe depósito potável ilimitado ou separado.
- Se o estoque estiver cheio, o lote concluído permanece retido e pode ser retirado quando houver espaço. O jogador deve estar vivo, apto e fisicamente em base ocupada. Abandono preserva o lote; retirada depende da retomada da base. Os recursos pagos não são reembolsados nem duplicados.
- O HUD situa a estação como ausente, livre, tratando ou pronta. O tratamento e os custos são parâmetros ficcionais de balanceamento, não um método de potabilização real.

## Persistência
- Topologia 7, checkpoint 16, agricultura interna schema 4. Cada estação usa registro de 20 bytes (ID e dois ticks de 64 bits), ordenado e limitado a 32 bases existentes com captador. Prazo absoluto validado contra o calendário, instalação e idade do captador.
- Preserva exatamente o payload schema 15 (incluindo reservas, irrigação, rede elétrica e lotes térmicos). Migração de schemas 5–15 sem conceder estações ou lotes gratuitos, e proteção de downgrade/recuperação.
- Testes de domínio percorrem os 18.000 ticks reais, incluindo um tick antes, pausa, falta de insumos, abandono, estoque cheio, consumo normal, calendário com ticks acima de 32 bits e recuperação de save. Teste de cena cobre os comandos físicos Q/0, HUD, débito, conclusão, F5/F9 e morte.
- Homologação gráfica e desempenho no hardware do usuário ainda separados dos testes automatizados.
