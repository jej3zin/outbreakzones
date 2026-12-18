# Shelter H06c — Agricultura (domínio DEV)

## Escopo
- Uma autoridade de parcelas vinculada por identidade ao relógio, atores, território, construção e manutenção. Até 16 parcelas por base, 128 no mundo. Gramado/terra no térreo; sem estrutura, construção civil ou contêiner estático, inclusive vazio.
- Plantio exige proprietário vivo dentro da base reivindicada, alcance e caminho livre, espaço e recursos. Rega e colheita exigem interação local; outras bases e bases abandonadas não permitem comandos. Parcelas abandonadas continuam seguindo o clima.
- Receita provisória: 1 alimento (proxy abstrato de material vegetal) + 1 água do estoque. Não representa que qualquer alimento real seja semente. Catálogo de sementes e formatos de inventário ainda não migrados. Rega usa 1 água para +2 umidade, máximo 4.
- Na meia-noite, após manutenção, processa exatamente um dia completo. Dia do plantio não gera crescimento. Amostras determinísticas de seis intervalos de chuva e temperatura do meio-dia; uma unidade de chuva por intervalo, evaporação de 1 ou 2 em temperatura >=25 °C, crescimento entre 12–30 °C com umidade, maturidade após 3 dias favoráveis; três dias seguidos sem umidade efetiva destroem a parcela, inclusive madura. Política DEV, não agronomia real nem balanceamento final.
- Colheita credita exatamente 3 alimentos no estoque real somente se houver capacidade. Parcela permanece em caso de falha; sucesso remove a parcela. Nunca disponibilizar a função interna de crédito ao usuário.
- Snapshot schema interno 1: células ordenadas, identidades, limites, idade e valores validados; restauração candidata atômica e sem créditos. Não é o schema persistente do jogo.

## Evidências
Godot 4.8 headless: 111 verificações agrícolas, 0 falhas; regressão de 24 suítes (21 Shelter + Survival Session/Scene e Outbreak Simulation), 1953 verificações, 0 falhas. Código-base verificado por hashes Git. Sete PNGs indisponíveis no conector privado foram substituídos somente por placeholders temporários na cópia de teste; nenhum asset foi alterado no commit. CI oficial usa Godot 4.7.2 e deve validar o commit real com os assets originais.
Cenários: conservação de materiais, negação de acesso, terreno/estrutura/contêiner, bloqueio por ator, alcance, pausa, limites, maturidade, clima e frio, seca, abandono, capacidade de estoque, colheita única, restauração atômica, determinismo e recusa de dia atrasado.

## H06d — próximo passo
Integração do domínio único à sessão/simulação, comandos de plantio/rega/colheita e indicação visual, veto de construção sobre parcelas, migração compatível de save (schema 10 proposto), F5/F9 e regressão de runtime. Nesta fase isolada nenhum scheduler, cena, save, asset, main ou tag é alterado; portanto ainda não há agricultura jogável. Homologação gráfica/física no RTX 2050 continua pendente.
