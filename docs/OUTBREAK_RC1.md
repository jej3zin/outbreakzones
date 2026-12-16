# Outbreak RC1 — candidata para homologação local

## Escopo e proveniência

Base de código: `2f56660b81171a64d6990ad7696dbdb3f3ebc99a` (#64). Main `ffa8bc32e4234458101ca64f3e4e36f030717b48`, 23 commits à frente/0 atrás na comparação. Candidata direta à main, sem merge. PRs #44–#64 ficam abertas até aceite. RC1 adiciona documentação, helper de preparação Linux e trigger de CI nativo para PR main; nenhum código do jogo ou launcher alterado em relação à base. Não é tag, release ou mudança de versão. O pipeline público existente empacota World 0.2.0; **não usar para publicar Outbreak 0.3.0** sem revisão específica de versões, empacotamento, licenças, autorização e assinatura. Não preencher variáveis de clearance nem movimentar tags.

## Evidência da base

- Core push [49546238735](https://github.com/jej3zin/outbreakzones/actions/runs/49546238735) e PR 49546250799 PASS: 8694 checks Outbreak, seis processos fonte, três benchmarks CPU.
- Export push [49546238756](https://github.com/jej3zin/outbreakzones/actions/runs/49546238756): export e Windows headless PASS; quatro processos schema 3 por plataforma. Lifecycle ainda em andamento na consulta.
- Launcher push [49546238767](https://github.com/jej3zin/outbreakzones/actions/runs/49546238767): Linux job PASS; Windows pendente na consulta.
- FHD llvmpipe, 256 registros/32 ativos/31 sprites: 59,9992 FPS, 1% low 41,4091, p95 21,508 ms, p99 23,752 ms, máximo 26,358 ms, 0 stalls >=100 ms. Meta de estabilidade não homologada. CPU p95 0,590/3,371/3,714 ms para 8/32/256 em Intel Xeon 8573C. Comparação entre runners não pareada.
- Artefatos da base: [jogo Linux](https://github.com/jej3zin/outbreakzones/actions/runs/49546238756/artifacts/16881668503), [launcher Linux](https://github.com/jej3zin/outbreakzones/actions/runs/49546238767/artifacts/16881094630), [jogo Windows](https://github.com/jej3zin/outbreakzones/actions/runs/49546238756/artifacts/16883196213). Metadados disponíveis; nenhum download/execução local independente realizado nesta revisão.

## Preparação local

Helper `scripts/prepare_outbreak_rc1_linux.sh`: requer gh autenticado, Python 3.11+ e ferramentas comuns. Baixa os dois artefatos Linux pelo run/nome exatos; valida inventário, SHA-256 e revisão antes de tornar executável; cria raiz nova no HOME, slots e perfil XDG isolados. Não usa sudo, não sobrescreve instalações/saves e não executa o jogo. Três slots usam o mesmo export integrado verificado, argumentos fixos do launcher selecionam cenas. Hash não autentica o publicador; obter artefatos no repo confiável. Script não foi executado no computador do proprietário. Se falhar, preserve a raiz para diagnóstico.

## Homologação Linux — checklist

1. Fechar instâncias de OzGame/OzLauncher e não rodar build pesado em paralelo. Executar helper e conferir OZ_RC1_ARTIFACTS_PASS e OZ_RC1_PREPARED.
2. Executar run-benchmark.sh sem mover/zoomar o jogador. Confirmar resolução 1920x1080, adapter NVIDIA (se offload indisponível, reportar em vez de trocar driver), 1800 amostras, 256 registros/32 ativos/31 marcadores. Registrar p95, p99, 1% low, stalls, GPU e log. Não confundir média 60 FPS com estabilidade.
3. Executar run-launcher.sh; Foundation inicia/fecha, World inicia/fecha. Selecionar Outbreak; WASD, Shift, Ctrl, zoom, escada E, colisões e profundidade. Confirmar NPCs, transformação após ~8s, perseguição e combate por clique.
4. F5 antes do combate, dano/morte, F9 recupera saúde/posição; F5 em andar superior, fechar/reabrir e F9. Conferir persistência e separação World.
5. Durante partida: troca de modo bloqueada, início duplicado bloqueado, fechamento do launcher bloqueado, cancelar/confirmar encerramento forçado. Após encerramento, reiniciar e carregar. Segunda instância de launcher bloqueada. Registrar erros e logs.
6. Homologação explícita do proprietário após testes; Windows GUI experimental conforme OZ-D22. Se falhar, corrigir e revalidar, sem merge. A preparação usa os binários da base #64, não um rebuild RC1; comparar código e revalidar CI do head candidato. Não declarar equivalência binária entre SHAs.

## Limites

Preview com arte/balanceamento provisórios; IA de visão integrada, som apenas contrato de domínio, sem estímulos sonoros de gameplay. Colapso/reconstrução regional dependem de condições DEV, sem degradação de serviços autônoma completa. Não há sistema completo de infecção do jogador, navegação complexa, transmissão dinâmica, inventário ou comunidade. Homologação de recorte DEV não equivale a entrega de todo GDD. Sem garantia contra adulteração local maliciosa ou perda elétrica. Auditoria de licenças e assinatura pública ainda pendentes. Candidato não altera main.
