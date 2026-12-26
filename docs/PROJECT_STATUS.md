# Estado da candidata Shelter 0.5.0 DEV — 26/12/2026

Reconciliação da PR #138 com main incluindo R7d (#140 integrada e fisicamente homologada). Schema 29, 16 suítes comunitárias obrigatórias na CI, metadados 0.5.0 preservados. Living World #139 permanece isolada. A candidata requer nova CI completa, pacote nativo, aceite físico Linux, benchmark e clearance de distribuição; nenhuma publicação autorizada automaticamente. Consulte [roteiro de aceite](SHELTER_RC_0_5_0.md).

## Registro histórico (21/12/2026)

# Estado da candidata Shelter 0.5.0 DEV — 21/12/2026

A candidata H07c/H07d parte da R7c homologada na PR #137 (886de5da189a75514e26bfdcd5e418a5baff6bcd; revisão física anterior ec10d562f7ff70d2c0e6d109ebad911f1e414d80). Inclui o empacotamento 0.5.0, auditoria de CI comunitária e otimizações sem alterar regras ou schema 28. Ver [matriz de aceite, evidências e rollback](SHELTER_RC_0_5_0.md). Nova CI, homologação do pacote Linux e benchmark de hardware ainda são necessários; não afirma publicação nem bug zero.

## Registro histórico (estado em 20/12/2026)

# Estado do projeto — Shelter DEV (20/12/2026)

H07a e H07b integrados. O merge [#126](https://github.com/jej3zin/outbreakzones/pull/126) preservou os quatro commits de #123–#126. O GitHub marcou as quatro PRs como integradas. A comparação entre a ponta `fbaad900c32822ac7e1600da589b825dc78e2242` e o merge `d5cac8f84f9935d3cf7466b483dfcd64dedecf30` não apresentou diferenças de arquivos.

A candidata passou nos oito fluxos de PR. A [execução nativa](https://github.com/jej3zin/outbreakzones/actions/runs/50636650998) verificou os cinco modos, reparo de uma cópia do PCK, retorno após falha simulada e bloqueio durante sessão em Linux e Windows. No EndeavourOS o proprietário confirmou diagnóstico, recusa antes do reparo, reparo gráfico, abertura, movimento e F5/F9. O roteiro retornou `OZ_H07B_R5_FILES_PASS`. Revisão dos artefatos de teste `f002b3a313b5ce1897e763afeb85d0232db69250`. Windows gráfico permanece experimental.

Seis fluxos de push aprovados no merge: [estrutura](https://github.com/jej3zin/outbreakzones/actions/runs/50638606270), [ferramentas](https://github.com/jej3zin/outbreakzones/actions/runs/50638605984), [licenças](https://github.com/jej3zin/outbreakzones/actions/runs/50638606011), [núcleo](https://github.com/jej3zin/outbreakzones/actions/runs/50638606030), [Launcher](https://github.com/jej3zin/outbreakzones/actions/runs/50638606002), [exportação](https://github.com/jej3zin/outbreakzones/actions/runs/50638605991).

O diagnóstico atende aos cinco modos, com inspeção estrutural no Foundation. O [reparo local](SHELTER_H07B_R3.md) atende apenas Shelter DEV com referência independente. A publicação continua na v0.4.0. O [merge #132](https://github.com/jej3zin/outbreakzones/pull/132) integrou as PRs #127–#132 em `1e3cd4428f0da1abe644470a6af087bc1f0b8517`. O proprietário confirmou o acompanhamento individual C02a no Linux. O [plantio C01e](SHELTER_COMMUNITY_C01.md) ainda requer confirmação física do ciclo completo. [C02b](SHELTER_C02.md) está em teste. A distribuição e a homologação geral da v0.5.0 permanecem pendentes.

## Registro histórico anterior

# Estado do projeto — Shelter DEV (19/12/2026)

Main: `11a7bc04937aef4af3b558393433f9c43bbfebfe` (PR #119 integrada); fonte R4 `49153363037a9619d14e2cf8279088534d6e6c15`. H01–H06, schema 16. CI pós-merge 5/5 workflows; Core 69 suítes / 102.748 verificações / zero falhas. Benchmark nativo RTX 2050 1920×1080 cap 60 FPS VSync off: 3/3 PASS, 1% low 46,187 / 46,111 / 46,019, zero stalls ≥100 ms; início/fechamento, movimento/colisões e F5/F9 confirmados. 29/29 heads e branches #90–#118 preservados; #90 merged, #91–#118 fechadas como incorporadas. [Auditoria PR #119](https://github.com/jej3zin/outbreakzones/pull/119#issuecomment-7867631884).

Release mais recente: [v0.4.0 Survival DEV](https://github.com/jej3zin/outbreakzones/releases/tag/v0.4.0), publicada; Windows gráfico experimental (OZ-D22). Shelter 0.5.0 não publicada: o pipeline ainda usa 0.4.0, Launcher tem quatro modos, sem modo Shelter/reparo; automação comunitária de NPCs e homologação física específica dos sistemas ainda não demonstradas. Próximo trabalho: H07 e complemento comunitário, conforme [matriz de saída e gates de distribuição](SHELTER_RELEASE_0_5_0.md). Não autoriza tag, assinatura, merge de nova candidata ou publicação.

## Histórico anterior (preservado; afirmações de estado são da data original)

# Estado do projeto — Survival 0.4.0 (17/12/2026)

Candidata de distribuição DEV baseada na PR #88, head `99c2735d784ac9164b96897f6ce644347d139bae`, build homologado `fa17dedc2fcbc44263e2e16bef0a6e5f4a7ccf51`. Main de base `cb7c3ab14b10146a4236900176461cb9f8957d81`. 8/8 workflows, 4525 verificações Survival, 34/34 verificações funcionais locais acumuladas (R1/R2 na RC4 original, demais na R2.1). R5.3: 216 amostras de 60 FPS e uma de 61, sem erros, VSync desativado, limite 60, Linux RTX 2050. PASS condicionado à configuração testada; causa gráfica não comprovada. Metadados e pacote em preparação, novo CI e aceite da revisão final pendentes. Distribuição pública bloqueada por clearance, assinatura e aprovação exata. Veja [Survival release](SURVIVAL_RELEASE_0_4_0.md).

## Histórico preservado

# Estado do projeto — RC5 (16/12/2026)

## Outbreak — estado vigente

Candidata DEV consolidada a partir de R6 d3e62b2c3f48ca51efeff23059f284d1a2b22ccd; main permanece ffa8bc32e4234458101ca64f3e4e36f030717b48. Base 35 commits exclusivos/0 atrás, 79 arquivos. CI R6 6/6 PASS; R7 local RTX2050 60 FPS médios, 1%low 43,37, p95 21,735 ms, zero stalls >=100ms com VSync0. Metas de estabilidade pendentes. Candidata direta à main sem merge; smoke integrado e homologação explícita pendentes. Distribuição 0.3.0 bloqueada pela adaptação do pipeline World 0.2.0, revisão de licenças e assinatura. Ver [RC5](OUTBREAK_RC5.md).

## Histórico R10 (14/12/2026)

## Baseline verificável
- Desenvolvimento: jej3zin/outbreakzones. Legado xtaz7c/outbreakzones preservado; nenhuma sincronização de código entre motores.
- main/tag v0.1.1: `0fee8346c9eb4284b644464a2b0f4c5ff65c0888` (PR #36). v0.1.0 publicada sem binários; v0.1.1 tem tag e artefatos, não release pública homologada.
- [Distribuição 48159294414](https://github.com/jej3zin/outbreakzones/actions/runs/48159294414): 12/13 jobs aprovados, inclusive package; publish falhou. Log mostra aprovação do SHA presente, clearance e assinatura vazias. Não contornar gates.
- [Artefato exato 16216636137](https://github.com/jej3zin/outbreakzones/actions/runs/48159294414/artifacts/16216636137): disponível na inspeção, expira 08/03/2027. Revisar SHA256SUMS, avisos e fontes, aceitar runtime Linux/Windows, assinar offline com chave do proprietário e configurar ambiente conforme RELEASE_DISTRIBUTION.md. Reexecutar só publish após evidências e autorização. Não retag, não rebuild para substituir bytes assinados.

## Reconciliação Foundation
PRs #12, #13, #15, #16, #17, #18, #19, #21, #22, #23, #24 e #25: comparação com main comprovou zero commits exclusivos em cada head. São registros históricos de alterações já ancestrais; encerradas em R5 como reconciliadas, sem novo merge e sem apagar branches. Ancestralidade não é homologação funcional. Issues #2–#9 devem refletir critérios pendentes; não fechar sem evidência de aceite.

## World — integração DEV
Head original `81c332b5909ffbee10f79c8bf53851d85bb7fc1b`, base comum `b3a31f98a2f582ff08ea424f48fee1a7ff610c64`: 10 commits exclusivos, 32 commits atrás da main, 38 arquivos alterados. PRs #27–#34 empilhadas. Integração em branch própria com dois pais, sem alteração de tags/main; 37 blobs World preservados e workflow ozgame-core reconciliado (workflow_call da Foundation + testes World). README/ROADMAP atualizam apenas estado factual, sem alterar diretrizes.

| Etapa | PR | Evidência anterior (não substitui CI integrado) |
|---|---|---|
| W01 terreno/chunks | #27 | Core aprovado; launcher cancelado |
| W02 interiores | #28 | CI cancelada |
| W03 iluminação | #29 | CI cancelada |
| W04 clima/estações | #30 | Core/preview aprovados |
| W05 snapshots | #31 | Core/preview aprovados |
| W06 streaming/perf | #32 | Core/preview aprovados |
| W06 R2 recuperação nativa | #33 | Core/preview aprovados |
| W06 R3 guarda de escrita | #34 | Core/preview aprovados |

Gate integrado: CI, export Linux/Windows, preview e regressões passaram no head R5; novo CI obrigatório após endurecimento R6. Análise de FPS/memória real, playtest e revisão de saves pendentes. Andares, integração de instalação/launcher, arte provisória, recuperação de guarda órfã e demais critérios World ainda pendentes. Não declarar V0.2.0 final nem iniciar Outbreak antes dos gates. Não alterar a versão v0.1.1 da main nesta etapa.

## R6 — evidências e gates obrigatórios

Ver [auditoria da integração R6](WORLD_INTEGRATION_R6.md). O head R5 passou os oito workflows; os resultados não são transferidos automaticamente para a revisão R6. As seis suítes World e os smokes são obrigatórios, sem skip por ausência de arquivos. Publicação, homologação local e merge continuam bloqueados.

## Histórico preservado (R4)
# Estado do projeto — R4 (08/12/2026)

A documentação de fundação v1.0 de 07/12/2026 foi publicada byte a byte, sem alterar o conteúdo original. As afirmações de estado do README e do ROADMAP da revisão v1.0 descrevem o momento de sua elaboração; este registro atualiza o estado factual, sem modificar decisões homologadas.

- Repositório de desenvolvimento: jej3zin/outbreakzones (fork de xtaz7c/outbreakzones).
- PR #1: separação estrutural em revisão; não merged.
- Legacy/ e legacy/original: preservação integral da árvore 2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6.
- 21/21 definições conceituais aprovadas; 12 documentos publicados na branch de trabalho. Nenhuma implementação nova comprovada.
- R1: 127 arquivos inventariados, triagem arquitetural.
- R2: 6 defeitos por inspeção, 8 riscos adicionais, 14 regressões planejadas.
- R3: 12 achados/controles de launcher, 23 arquivos de public/ inventariados. 12 WAV com restrição comercial documentada.
- Auditoria estática seletiva, não revisão integral; validação funcional, licenças, CVEs, toolchain, proteção de main e pipeline novo ainda pendentes.
- NEXUS não foi configurado nem executado no PC nesta etapa.

## Referências
[Separação](LEGACY.md) · [R1](LEGACY_AUDIT_R1.md) · [Inventário](LEGACY_INVENTORY.md) · [R2](LEGACY_AUDIT_R2.md) · [Regressões](LEGACY_REGRESSION_PLAN.md) · [R3](LEGACY_AUDIT_R3.md) · [Assets](ASSET_MIGRATION_R3.md) · [Backlog R4](FOUNDATION_BACKLOG.md).

## Proveniência
Pacote original OZ-Documentacao-Fundacao-v1.0.zip, SHA-256 ec1f1982047ee7306f60f60bb2ded8bfc82927bbe0b8c8dbba02b860378ab206.
Todos os 12 blobs foram comparados com os hashes Git calculados sobre os respectivos arquivos do ZIP antes da publicação. A revisão original é mantida; mudanças futuras devem seguir PROTOCOLS e DECISIONS. Não autoriza distribuição de assets antigos nem merge.


## R7–R10 — consolidação da candidata World

R6 #37: nove workflows aprovados; R7 #38: quatro aprovados; R8 #39: cinco workflows originais aprovados (reexecução do launcher ainda em andamento na inspeção R10). R9 #40 `284c976c577d7f03e04554787cdda5e1140f887e`: core push/PR aprovados; launcher e preview ainda em execução no início de R10. Não transferir aprovação para novo head. R10 parte do head R9 preservando a ancestralidade e prepara empacotamento World correto e versões sincronizadas em 0.2.0. Uma PR candidata direta à main, sem merge; manter PRs de origem até homologação. Ver WORLD_R10_CANDIDATE.md. Foundation tag e publicação original continuam pendentes e intocadas.

## R12 — bloqueio de instância

O preview R10 push 49388172290 passou 4/4 jobs, incluindo saves e lifecycle dos dois sistemas. A matriz launcher PR passou, mas push 49388172335 falhou em Linux no teste de liberação do guard; correção e novo teste registrados em WORLD_R10_CANDIDATE.md. Nova revisão da PR #41 exige CI próprio; nenhum resultado anterior equivale a homologação do novo commit. Nenhum merge ou publicação.


## Outbreak RC1 — 15/12/2026

main permanece em `ffa8bc32e4234458101ca64f3e4e36f030717b48`, Foundation/World integradas. Base de candidata `2f56660b81171a64d6990ad7696dbdb3f3ebc99a`: 23 commits exclusivos, zero atrás de main; PRs empilhadas #44–#64. Core da #64 push 49546238735 e PR 49546250799 PASS (8694 checks Outbreak; seis processos fonte; três cargas CPU). Export job de 49546238756 e Windows headless PASS; lifecycle/launcher completos ainda em execução na consulta. Gráfico FHD llvmpipe: 59,9992 FPS, 1% low 41,4091, p95 21,508 ms, p99 23,752 ms, máximo 26,358 ms, 0 stalls >=100ms. Não é homologação de GPU real. A candidata direta à main consolida ancestralidade sem merge, inclui gate nativo em PR main e roteiro local isolado. Artefatos DEV da base verificados por metadados, não executados no PC. Ver [OUTBREAK_RC1.md](OUTBREAK_RC1.md). Versões de distribuição e tags mantidas; não publicar v0.3.0 usando o pipeline World atual.

## RC5 R2 — preparação de distribuição (16/12/2026)

Implementado caminho Outbreak 0.3.0 no pipeline, versões sincronizadas, testes de empacotamento e tag, instruções revisadas. CI do novo head e homologação do pacote final pendentes. Nenhuma publicação, tag, clearance ou merge. Ver OUTBREAK_RC5.md e RELEASE_DISTRIBUTION.md.
