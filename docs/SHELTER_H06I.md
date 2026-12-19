# H06i — Captação de chuva e irrigação DEV

Continuação de H06h, com autonomia hídrica limitada e sem produzir, duplicar ou converter água potável.

## Mecânica
- Z instala um captador abstrato por base, com custo de 2 madeiras, 1 pedra e 1 tecido do estoque local. O captador não é um móvel visual/posicionável; não modela filtros, tubulação ou fabricação real.
- A reserva contém até 12 unidades abstratas exclusivas para irrigação. Não entra em mochila, estoques ou fontes e não pode ser bebida. O sistema não exige eletricidade.
- Na virada do dia, apenas o dia anterior completo depois da instalação é contabilizado. Cada intervalo de quatro horas que teve chuva no modelo climático determinístico acrescenta 1 unidade, limitada pela capacidade. Excedente é descartado. Não há crédito no dia da instalação.
- X solicita ligar/desligar a irrigação automática; a alteração vale para o próximo dia completo. A irrigação automática avalia os canteiros elegíveis após a chuva direta, na ordem de piso, linha e coluna. Se a umidade está abaixo do mínimo da variedade, utiliza 1 unidade do reservatório para acrescentar 2 pontos de umidade, até o limite de 4. Nunca usa água potável automaticamente. Não há irrigação no dia de plantio, nem em base abandonada; a chuva passiva pode continuar enchendo o reservatório.
- K rega manualmente, usando primeiro a reserva (se houver), senão 1 água do estoque conforme as regras antigas. Plantio continua usando a receita existente. Nenhuma alteração de parâmetros de H06h.
- A interface indica capacidade, reserva e solicitação pendente. Regras e custos são provisórios, não orientação agrícola ou de tratamento de água reais.

## Persistência e segurança da simulação
- Topologia 6, checkpoint 15, agricultura interna schema 3. Registros de captador fixos de 24 bytes, no máximo 32; identificadores ordenados, limites de reserva, idade, flags e dados históricos validados.
- O payload anterior schema 14 é preservado, inclusive refrigeração e lotes térmicos. Migração de schemas 5–14 sem conceder captadores ou água grátis. Não permite escrita de geração nova por codec antigo; mesmo diretório e recuperação segura.
- Verificações dedicadas de chuva/seca, limites, débitos, ausência de duplicação de água, comandos, desligamento, abandono, migração, corrupção, F5/F9 e morte. Testes de cena usam comandos físicos enfileirados, e não apenas API de domínio.
- Homologação de jogabilidade gráfica e desempenho no hardware do usuário continua pendente.
