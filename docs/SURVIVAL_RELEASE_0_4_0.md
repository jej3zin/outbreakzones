# Survival 0.4.0 — preparação de release DEV

Base homologada: PR #88, 99c2735d784ac9164b96897f6ce644347d139bae. Artefato Linux testado: fa17dedc2fcbc44263e2e16bef0a6e5f4a7ccf51. Registro: https://github.com/jej3zin/outbreakzones/pull/88#issuecomment-7804324398.

## Entregas e evidências
Inventário e recipientes, necessidades, ferimentos e bandagem, sono, exposição e sanidade, recursos visuais, integração com combate e save composto schema 4, modo Survival DEV independente no launcher. CI anterior 8/8, 4525 verificações Survival sem falhas. Homologação local acumulada 34/34 (15 na RC4 original e 19 na revisão visual). R5.3 Linux RTX 2050 OpenGL, limite 60 FPS com VSync desativado: 216 amostras 60, uma 61, zero erros. Não representa 1% low ou frame pacing; VSync continua padrão. A configuração alternativa é `--disable-vsync --max-fps 60` antes de `--`.

## Escopo desta revisão
Metadados, documentação e distribuição, sem alteração de gameplay, topologia, codecs, perfil ou dependências. Quatro modos e slots independentes. Pacotes Linux e Windows, revisão de licenças e assinatura do inventário externo conforme política existente. Windows GUI experimental (OZ-D22); CI nativo obrigatório.

## Pendências e gates
Novo CI obrigatório; aceite Linux da revisão de distribuição; revisão dos avisos e fontes; aprovação explícita de integração/publicação; validação pós-merge e assinatura offline do artefato exato do run da tag. Não configurar attestations sem evidência. Sem merge, tag ou publicação nesta preparação. Equipamentos, crafting, loot dinâmico, backup/configurações completos, balanceamento e interface final não homologados; este recorte não encerra todos os critérios conceituais de Survival. Sem alteração do roadmap normativo.
