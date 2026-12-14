# World — auditoria de integração R6 (14/12/2026)

Base R5: `691e43b172257357dd631f5cb73da09864023910`, PR #37. main/tag v0.1.1 permanecem `0fee8346c9eb4284b644464a2b0f4c5ff65c0888`. Sem alteração de runtime, saves, formatos, versão, tags ou autorização de publicação nesta revisão.

## Evidências R5 verificadas via GitHub Actions
- [Core PR](https://github.com/jej3zin/outbreakzones/actions/runs/49380825259) e [core push](https://github.com/jej3zin/outbreakzones/actions/runs/49380783421): todos os passos World executados e aprovados; não apenas conclusão agregada.
- [Estrutura](https://github.com/jej3zin/outbreakzones/actions/runs/49380825400), [toolchain](https://github.com/jej3zin/outbreakzones/actions/runs/49380825463), [launcher](https://github.com/jej3zin/outbreakzones/actions/runs/49380825415), [exports](https://github.com/jej3zin/outbreakzones/actions/runs/49380825266): success.
- [Distribuição DEV](https://github.com/jej3zin/outbreakzones/actions/runs/49380825228): 12 jobs success, publish skipped por ser PR. Não é distribuição oficial; não assinar artefato do merge-test SHA como v0.1.1.
- [World preview](https://github.com/jej3zin/outbreakzones/actions/runs/49380783446): dois jobs success, export e smoke gráfico Linux (dia/noite/chuva), smoke headless Windows e recuperação de saves nativa. Em ambos os sistemas: write, blocked, read, recover PASS. Não é teste de perda de energia ou corrida simultânea real.

### Benchmark gráfico R5
Linux X11 llvmpipe, compatibilidade GL, janela 1920x1080, viewport lógico 640x360, limite 60 FPS, 120 warmup, 1800 intervalos, 29.998838 s; relocação sintética de 64 regiões. Média 60.002 FPS, 1% low 53.947 FPS, p50 16.668 ms, p95 17.168 ms, p99 18.223 ms, máximo 19.953 ms, zero stalls >=100 ms. Sincronização p50 1.124 ms, p95 1.837 ms, máximo 3.44 ms, pico 25 chunks e 16 edifícios. Não mede GPU, caminhada real, consumo de memória ou sessões longas; sem baseline comparável para afirmar ganho percentual.

## Achado R6: falso verde por teste ausente
O core integrado condicionava nove passos World à existência de arquivos. Isso era útil nas branches empilhadas W01–W06, mas permitiria aprovação silenciosa se arquivos fossem removidos na integração. Remover essas condições somente nesta branch integrada, exigir inventário de seis suítes e cinco arquivos de runtime e manter todos os marcadores PASS. Preservar workflow_call e os testes Foundation. Adicionar o workflow core aos paths que disparam preview nativo em push World. CI nova exigida; não declarar PASS antecipado. Não modificar branches históricas.

## Limites e próxima homologação
- Arte provisória, andares, instalação/seleção World no launcher, persistência de mutações, recuperação de lock órfão, durabilidade e benchmark em hardware real continuam pendentes. Guarda de escritor é cooperativa, sem apagar locks automaticamente. Cap de 128 gerações é limite DEV, não persistência final.
- [Preview Linux R5](https://github.com/jej3zin/outbreakzones/actions/runs/49380783446/artifacts/16804810968) e [Windows R5](https://github.com/jej3zin/outbreakzones/actions/runs/49380783446/artifacts/16803178411) são DEV, não release. Verificar SHA256SUMS e DEV-REVISION; extrair separadamente; executar --oz-world com perfil isolado. Não misturar com Foundation; renovar os artefatos para o head final se necessário.
- Aceite local: movimento, corrida/agachamento, zoom, interior/telhado, atravessar regiões, chuva/abrigo, F5/F9, reiniciar e F9, dia/noite, fechar sem erro. Registrar hardware/OS, revisão, resultado e logs. Windows gráfico exige Windows ou VM; CI headless não prova GUI. Não usar saves reais.
- Foundation v0.1.1: usar exclusivamente run 48159294414/artifact 16216636137 para homologação da distribuição original; revisar avisos/fontes e assinar inventário original offline, sem reexecutar builds. Ver RELEASE_DISTRIBUTION.md. R6 não altera essa tag.

## Status
Auditoria seletiva dos contratos core, streaming, save e pipeline; não auditoria integral. Novo CI pendente, sem merge/release. Próxima etapa: registrar resultados R6, corrigir falhas se existirem, homologar e implementar pendências World em escopo separado.
