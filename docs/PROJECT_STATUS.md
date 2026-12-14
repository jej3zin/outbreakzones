# Estado do projeto — R21 (14/12/2026)

## Estado vigente — precede os registros históricos abaixo

- main validada: `ffa8bc32e4234458101ca64f3e4e36f030717b48`, PR #41 merged; árvore idêntica à candidata consolidada `5a7dcc241901c0ac019e684adb74bf1df84b8fab`.
- CI pós-merge: 6/6 workflows PASS (core 49405633142; estrutura 49405632959; preflight 49405632877; licenças 49405632782; launcher 49405632991; export 49405632793).
- R12 `bc9452ecad2c389267eff98047fabe7ff9fca6fc`: homologação World Linux R14/R15/R15.1; FHD saída 1920x1080, viewport 640x360, RTX 2050, média 60.002 FPS, 1% low 46.722 FPS, 1800 amostras, 0 stalls >=100ms, 64 regiões, 25 chunks ativos. Não é medição de GPU nativa 1080p ou endurance. R13.1: 7/7 saves nativos da R10 PASS; R12 também validada por CI.
- R18: proprietário confirmou 8/8 testes manuais Linux Foundation original `0fee8346c9eb4284b644464a2b0f4c5ff65c0888`.
- PR #42 incorporou OZ-D22 (Windows experimental, testes automatizados obrigatórios); PRs #27–34 e #38–40 encerradas por ancestralidade. Nenhuma branch antiga apagada.
- Publicação: somente v0.1.0 pública, sem binários, na inspeção R21. Foundation v0.1.1 e World 0.2.0 não publicadas. Não declarar clearance jurídico, assinatura, aprovação de tag ou publicação a partir de CI/merge. Outbreak: próxima fase; implementação não iniciada neste registro.

## Histórico R10–R12 (não representa o estado vigente)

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
