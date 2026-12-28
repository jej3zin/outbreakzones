# Shelter 0.5.0 DEV — H07c candidata e H07d aceite

## R9 — candidata unificada (26/12/2026)

Autorizada pelo proprietário: reconciliar PR #138 (R8 `922b0e248e1f47232016c28d3d732d2d8f9f2511`) com PR #141 (Entardecer R3 `4516e81bbb08170e0ab00b6f892ab82e8f87b64d`) na branch candidata, sem merge à main nem publicação. As duas CIs individuais passaram 8/8. Preservados os assets HD, registro Linux opt-in, controles de jogo/diagnóstico/reparo, guarda não bloqueante e teste R8; merges de `App.tsx` e `main.rs` revisados. Nenhuma mudança no código de OzGame, formatos de save ou branch 0.6.0.

R8 física inconclusiva: proprietário confirmou integridade do ZIP e save; Launcher fechou sem `launcher-events.log` e o teste parou antes da validação. R9 acrescenta eventos `launcher_ready`, `select_mode_ok/failed` e estado de operação visível mesmo com ferramentas fechadas (somente durante atividade). Não é prova de correção do travamento. Novo CI integral e nova homologação física: abrir interface, engrenagem, escolher Shelter DEV, Verificar arquivos (deve rejeitar PCK alterado), confirmar reparo com referência independente, verificar novamente, iniciar/F9 e verificar save, histórico e slots. Não repetir benchmarks antes de destravar reparo; revisão final exige gates de identidade, desempenho e integração, licenças, assinatura e aprovação explícita.

## R8 — bloqueio do Launcher (26/12/2026)

Revisão física anterior `a2028d654acc73338eccef7d80e98fd9896cfe5b`: 7/7 funcionais e gate gráfico 3/3 na rodada complementar (1% low 46,803 / 46,915 / 46,799 FPS, nenhum stall ≥100 ms). Primeira rodada reprovada segue no histórico. Recuperação física FAIL: o PCK isolado permaneceu corrompido; save íntegro, sessão limpa, nenhuma preparação/histórico observados. Launcher não respondeu à etapa de verificação. Causa física não estabelecida.

R8 elimina a espera pelo mutex nos callbacks síncronos da interface e de fechamento; mantém exclusão de operações, recusa fechar durante trabalho ativo, clona a referência ao estado antes do worker, registra `diagnose_begin/ok/failed` e `repair_begin/ok/failed`, mostra espera/atividade e aviso de demora sem liberar o gate nem cancelar a transação. Não altera algoritmo de reparo, inventário, SHA-256, saves ou código de jogo. Teste novo verifica aquisição não bloqueante sob contenção. Build nativo e CI Linux/Windows obrigatórios; aguardar nova homologação gráfica focada, correlacionar eventos e confirmar a restauração do PCK, histórico, integridade do save e demais slots. A evidência anterior não é aceite automático de artefato novo; revisar a identidade da exportação e revalidar os gates da revisão final. Nenhum merge/tag/release autorizado.

## Reconciliação R7d — 26/12/2026

A candidata incorpora a main `4768788bc4fd37267205273da5f04438f0de0305` (PR #140, R7d homologada fisicamente em 22/12), mantendo a ancestralidade da candidata `18616cea090b68970e09420d33b1d02ec69be234`. O merge de três arquivos compartilhados preserva a otimização e os relatos autônomos; agora a CI exige 16 suítes comunitárias, incluindo `test_scout_reports.gd`. O formato Shelter final é schema 29; preservar também a migração de saves R7c/schema 28. O teste histórico de metadados 0.4.0 agora valida seu contrato fixo; a árvore real é verificada pelo teste 0.5.0 e pelo gate de tag exata.

Living World PR #139 permanece em sua própria branch, sem seus commits na candidata. Nenhum tag ou release foi publicado. Os resultados H07c abaixo são históricos: não transferir aprovação para o novo merge. A homologação final deve incluir comunicação entre NPCs (relatos de fonte/perigo, barreiras, pausa e persistência F5/F9), além das verificações anteriores. Confira o SHA do artefato do run exato; no evento pull_request ele pode ser o SHA de merge de teste e não o head. A publicação exige novamente CI, identidade do build final, aceite físico, licenças e assinatura do manifesto da execução da tag. O aceite Windows gráfico permanece experimental conforme OZ-D22.


Data: 21/12/2026. Base: R7c homologada na PR #137, revisão de documentação `886de5da189a75514e26bfdcd5e418a5baff6bcd`. O proprietário autorizou continuar desenvolvimento e testes automatizados sem aguardar teste físico a cada revisão, com arte/teclas provisórias permitidas. Não é aprovação de release, integração de nova PR ou licenças. A v0.4.0 publicada permanece intocada.

## Escopo fechado para a candidata DEV

- H01–H06, H07a/b, C01/C02 e R7a–R7c: bases, estruturas, energia, água, agricultura, sobrevivência, ordens, assistência, reparo, coleta, memória e expedição comunitária no recorte já desenvolvido.
- Sete metadados 0.5.0. Distribuição de quatro pacotes (jogo/launcher × Linux/Windows) exclusivamente por artefatos da mesma execução/revisão. Inventários Shelter 6 arquivos e demais modos 5 arquivos não se misturam; ambos contêm os mesmos binários verificados. Manifests do Launcher preservados.
- CI: mantém 69 suítes anteriores e acrescenta 15 obrigatórias: 14 de NPCs já existentes que não estavam no workflow e uma de equivalência da memória. Verifica exit code, resumo com zero falhas, erros Godot e timeout.
- Otimização sem novo schema: busca de última visita reutiliza chaves espaciais do próprio mapa de memória (até nove células em vez de 64 entradas por consulta, quando a memória é maior); primeira visita não aloca resumo de perigo. Lista ordenada de infectados por ciclo evita percorrer civis não infectados na percepção de cada civil. Checagem viva e desempate preservados.
- Nenhuma implementação de Living World, veículos, sprites definitivos, novos controles, mudanças canônicas ou alterações de ferramentas/dependências. Não declarar eliminação total de bugs.

## Evidências locais

Ambiente de desenvolvimento Linux x86_64, Godot 4.8.stable.official.6b1d9928d. A CI mantém Godot 4.7.2 pinado; resultados locais não substituem a CI oficial. Rust/toolchain do Launcher e export templates não disponíveis neste ambiente. Native Windows e hardware RTX 2050 independem deste teste headless.

- Base R7c: 83/83 scripts `test_*.gd` sem erros/timeout.
- Candidata: importação e boot headless isolado nos cinco modos, sem erros. Regressão integral 84/84 scripts test_*.gd aprovados após as otimizações, sem erros/timeout.
- Empacotamento e aceitação com fixtures: 29/29 testes; identidade/versão 4/4; preview Shelter 13/13; sete metadados verificados. Não são executáveis nativos, portanto CI de export e homologação permanecem obrigatórias.
- Equivalência de memória: 5.221 checks, zero falhas; 20.000 consultas com memória cheia, mesmo checksum. Em uma medição headless, consulta anterior 129.821 µs e nova 34.266 µs (~3,8× mais rápida nesse microcenário); a comparação com referência na mesma execução deu 157.873 µs contra 34.266 µs. Não é ganho de FPS.
- Benchmark CPU Outbreak, três execuções por revisão, mediana das medidas p95 (ms), não é benchmark de Shelter com residentes em expedição:

| Registros | p95 AI antes | p95 AI depois | p95 geral antes | p95 geral depois |
|---:|---:|---:|---:|---:|
| 8 | 0,274 | 0,241 | 0,231 | 0,226 |
| 32 | 1,959 | 1,866 | 1,668 | 1,631 |
| 256 | 1,910 | 1,987 | 1,811 | 1,755 |

Os três cenários passaram o replay determinístico em cada uma das seis execuções; p95 de AI com 256 registros aumentou ~4%, dentro da variabilidade e abaixo do limiar proposto de 10%, sem evidência de ganho global na GPU.

## Roteiro de homologação (Linux, após CI integral aprovada)

1. Usar artefato `OZ-release-assets-<SHA>` **do run exato da candidata**, ainda unsigned DEV. Obter revisão e SHA-256 do manifesto externo por referência confiável; não tratar checksum isolado como autenticidade. Conferir os 7 arquivos do manifesto; nunca extrair um arquivo não verificado em diretório de jogos real.
2. No checkout da candidata executar:

```bash
python3 scripts/accept_shelter_rc_linux.py /caminho/artefato REVISAO_COMPLETA SHA256_MANIFEST --play
```

A ferramenta exige revisão e hash exatos, inventário fechado, arquivos regulares, recusa links/travessia, valida arquivos internos e prepara um novo perfil `~/OZ-05-RC-*`. Faz 5 boots nativos headless e abre o Launcher opcionalmente. Usa HOME e XDG isolados; não instala nem modifica save real. O run imprime caminho e referência SHA para reparo. O teste fixture cobre preparação, corrupção do outer, link e travessia; execução nativa aguarda artefato de CI.

3. Launcher: iniciar/fechar cada um dos cinco modos; movimento, zoom, escadas e F5/F9; proteção de segunda instância. Em Shelter confirmar construção/portão, manutenção/reparo, estoque, energia, tratamento de água, plantio delegado até colheita e reposição, sobrevivência e autonomia de NPC incluindo expedição, retorno e persistência durante ciclo pendente. Confirmar recuperação de uma **cópia** adulterada do PCK pela referência independente, preservando saves e demais slots; não alterar instalações reais.
4. Repetir benchmark R4 três vezes usando pasta `game/shelter` do perfil, 1920x1080, 60 FPS, VSync desativado, GPU dedicada:

```bash
for i in 1 2 3; do
  run="$(mktemp -d "$HOME/OZ-05-BENCH-XXXXXXXX")"
  env XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache" \
      __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia \
      ./OzGame --fullscreen --resolution 1920x1080 --disable-vsync --max-fps 60 -- \
      --oz-outbreak --oz-shelter --oz-shelter-perf | tee "$run/benchmark.log"
done
```

Gate: cada execução com 1% low >=40 FPS, zero stalls >=100ms, 1800 amostras e 24 estruturas, sem erros. Não confundir benchmark de 24 estruturas com escala mundial. Só marcar PASS após resultados reais.

## Distribuição e rollback

CI integral no head/revisão sintética exata, artefatos reais, aceite físico e benchmark, aprovação de integração, revisão pós-merge, licenças e assinatura de tag são bloqueios separados. Não publicar antes de liberação explícita. A tag v0.5.0 não existe por força desta candidata. Reversão de código por descartar branch/reverter commit; salvar backups antes de testar. Preservar saves schema 28, que não devem ser lidos por versões mais antigas; restaurar backup compatível para rollback. Nenhuma alteração no perfil real do jogador é necessária.
