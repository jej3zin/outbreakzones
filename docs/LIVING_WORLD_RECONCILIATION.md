# Living World — reconciliação L03b-R (27/12/2026)

## Base e escopo

A PR #139 partiu da candidata Shelter pré-R7d. A base agora é a **0.5.0 publicada**, commit `bc1fb84f7faab04b2d6358ab1ccf2d3847813f07`; a revisão Living World anterior é `12ff75fbef77528652bd3b3e89e5f5fd51c4bb7e`. Mantém-se o histórico de ambas. A interface V1.1, os metadados, distribuição, tags, launcher e saves Shelter não fazem parte desta mudança.

R7d usava schema 29 para relatos indiretos; Living World L01 usava o mesmo número para claims independentes. Seus layouts são distintos. O novo wrapper de claims usa 32 e o social usa 33 (linhas sociais direcionais, idades e confiança no jogador do 31), aninhando o codec Shelter até R7d. Não altera os schemas Shelter 28/29. O caminho de save Living World continua `user://living-world-play/v1`, sem ler diretórios Shelter. Schemas Living World 29/30/31 são legíveis somente pelo layout legado estrito (mundo interno no máximo 28, contagens, IDs, referências e SHA-256); só novas gerações escrevem 33. Não há downgrade automático, nem reescrita de gerações antigas. Schema 32 é o wrapper de claims, não o formato final social. O leitor valida igualmente o wrapper interno esperado, não admite mistura arbitrária de formatos.

R7d permanece físico: relatórios de outros NPCs não viram observações próprias, não propagam como relatos de segunda mão e não autorizam coleta de material. A simulação remota continua restrita ao que L02 implementou; não é uma equivalência total do comportamento físico.

## Evidência local

- Godot 4.8 headless, perfis XDG isolados: **180/180** verificações Living World, incluindo novas migrações, rejeição atômica, R7d em comunidade independente e round-trip conjunto de relações, propriedade, relatos e timestamps.
- **85/85** suítes anteriores (incluindo R7d e índice de memória); nenhuma falha ou erro de script detectado. Rodadas com argumentos das suítes da CI.
- Smoke de inicialização Living World por 180 frames: aprovado.
- Reconstrução exata da árvore OzGame histórica: 294/294 blobs Git verificados. O escritor histórico 29/31 gerou saves reais, restaurados no novo leitor, com nova geração 33, preservando o original; confiança direcional e no jogador mantidas em 31. SHA-256 dos arquivos de teste: 29 `31d84497e9afc0ed84577c50393953b885f551d5d371b1147b4c1afb2066d543`, 31 `15bfba550b74571ee9e9809f8d78ea6b6a7271b8cdf28f0059022de967a9974d`. Schema 30 testado com fixture direta do layout legado no teste permanente.
- CI oficial Godot 4.7.2 e homologação física Linux ainda exigidas; não há novo resultado de FPS, release nem homologação presumida.

## Próxima etapa (histórico)

L03c: vínculo e adesão/saída voluntários, formação de famílias e evolução de comunidades sob regras sociais verificáveis. Permanecem os demais requisitos L03, auditoria L02 de equivalência temporal e carga, e L04–L06. Não autoriza integrar a PR à main nem publicar a 0.6.0.

L03b-R: CI oficial 4.7.2 aprovada, [run 52195822189](https://github.com/jej3zin/outbreakzones/actions/runs/52195822189), 82/82 etapas. L03c1 é descrita em [seu próprio contrato](LIVING_WORLD_L03C1.md), com schema 34.
