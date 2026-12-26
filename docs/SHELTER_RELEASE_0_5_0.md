# Shelter 0.5.0 DEV — auditoria de saída e preparação H07

Data: 19/12/2026. Estado: H01–H06 integrados; H07 e distribuição pendentes.
Base de auditoria: `11a7bc04937aef4af3b558393433f9c43bbfebfe` (merge da [PR #119](https://github.com/jej3zin/outbreakzones/pull/119)). Fonte R4 homologada: `49153363037a9619d14e2cf8279088534d6e6c15`; revisão do build nativo: `51f40bf40afcc94c7f66afb484aae37982ac602f`. A revisão de build não é o commit de merge nem uma futura tag.

## Evidência disponível

- R4 físico: EndeavourOS/X11, RTX 2050, Godot 4.7.2, OpenGL Compatibility, 1920×1080 (viewport 640×360), 60 FPS, VSync off. Três execuções de 1800 intervalos, ~30 s cada, 24 estruturas e pico de 9 entidades ativas. Média ~60 FPS, 1% low 46,187 / 46,111 / 46,019 FPS; p99 21,379 / 21,449 / 21,381 ms; zero stalls ≥100 ms. Alvo provisório ≥40 FPS 1% low aprovado 3/3, sem flexibilizar o gate. Escopo: intervalos do main loop, não tempo de GPU. Identidade do artefato, checksums, início/fechamento, movimento/colisões e F5/F9 confirmados. Não equivale a homologação física individual de todos os equipamentos ou a um teste de distribuição.
- CI pós-merge no commit exato: [Core](https://github.com/jej3zin/outbreakzones/actions/runs/50489119113), [Foundation](https://github.com/jej3zin/outbreakzones/actions/runs/50489119154), [preflight](https://github.com/jej3zin/outbreakzones/actions/runs/50489119198), [Launcher](https://github.com/jej3zin/outbreakzones/actions/runs/50489119171), [export](https://github.com/jej3zin/outbreakzones/actions/runs/50489119178): 5/5 success. Core 80/80 passos, 69 suítes, 102.748 verificações, zero falhas, incluindo o cenário integrado de 378.001 ticks. Os skips condicionais específicos da plataforma nos jobs nativos não são testes manuais. Essa evidência não prova um quinto modo no Launcher nem o pipeline da v0.5.0.
- Reconciliação: heads #90–#118 ancestrais de main, 29/29 branches e heads preservados; #90 marcada merged pelo GitHub, #91–#118 encerradas como incorporadas. [Auditoria](https://github.com/jej3zin/outbreakzones/pull/119#issuecomment-7867631884).

## Matriz dos critérios de saída (ROADMAP)

| Critério | Evidência da base | Estado |
|---|---|---|
| Construir/reparar com recursos reais | [H01](SHELTER_H01.md), [H02a](SHELTER_H02A.md), [H03a](SHELTER_H03A.md); testes de custo, posição, dano e débito | Implementado / CI aprovada; aceite físico específico ainda não registrado |
| Muros e portões persistentes | [H04a](SHELTER_H04A.md), [H04c3](SHELTER_H04C3.md); testes de save composto, colisões e recuperação | Implementado / CI aprovada; F5/F9 físico geral confirmado, sem prova individual de cada estado |
| Bases livres, manutenção e fortificação | [H05a](SHELTER_H05A.md), [H05c3](SHELTER_H05C3.md) | Recorte DEV implementado / CI aprovada; limites territoriais/recursos provisórios |
| Energia, agricultura, água e conservação | [H06k](SHELTER_H06K.md), schema 16, 378.001 ticks / 22 intervalos energéticos | Recorte integrado / CI aprovada; ciclos físicos específicos ainda não confirmados |
| Automação comunitária básica de NPCs | H06 automatiza processos de base, mas a evidência integrada não demonstra NPC trabalhador com tarefa atribuída, acesso e conservação | Pendente; não confundir automação de equipamentos com trabalho de NPC |
| Verificação e reparo de instalação | Launcher atual verifica hashes SHA-256 de previews existentes, possui quatro modos e declara instalação manual sem reparo; Shelter nativo funciona diretamente | Parcial; quinto modo, verificação específica do slot Shelter e reparo seguro pendentes |
| Distribuição compatível | Workflow atual chama `verify_survival_version.py`, `package_release.py --survival`, exige `v0.4.0` no publish; preview/Launcher de quatro modos | Pendente; sem mudança de tag, versão ou publicação |

Equipamentos/crafting geral, loot dinâmico e backup/configuração completos de Survival permanecem pendentes como registrado no escopo de 0.4.0. A energia, agricultura e água do Shelter não encerram automaticamente esses critérios. O recorte DEV não é uma homologação integral do roadmap; nenhuma exceção nova foi aprovada.

## Sequência H07 proposta

| Etapa | Entrega e aceite mínimo |
|---|---|
| H07a — modo Shelter e integridade | Acrescentar quinto modo independente no Launcher, slot `versions/shelter-dev`, argumentos de modo equivalentes à execução nativa; preservar os quatro slots e saves anteriores. Preview Linux/Windows com identidade exata, verificação de manifesto/arquivos, rejeição de arquivo ausente, adulterado ou de revisão incompatível; log e processo com ciclo completo validado. |
| H07b — reparo seguro | Fonte local previamente verificada e identificada; não prometer autenticidade via checksum isolado. Somente reparar slot alvo com jogo encerrado, paths confinados, staging verificado e troca/rollback seguro; rejeitar origem corrompida, travessia/symlink e falta de espaço; preservar saves, mods, demais slots e última instalação íntegra; testar falha/interrupção e recuperação Linux/Windows. Sem download automático ou atualização silenciosa. Definir confiança de origem e limites antes de implementar. |
| H06 comunitário — complemento | Especificar tarefa inicial de NPC, autoridade do estoque, navegação/acesso, idempotência, custos e persistência; demonstrar atribuição, execução, bloqueio sem recurso/rota, save/restore sem duplicação. Não antecipar facções/continentes de Living World. O desenho da tarefa é proposta, requer revisão. |
| H07c — distribuição candidata | Sincronizar os sete metadados versionados conforme verificador atual; implementar verificador 0.5.0 e teste de tag divergente, preview nativo Shelter Linux/Windows, embalagem das quatro aplicações/OS e notas dos cinco modos, mantendo checksums internos e os três arquivos de revisão de licenças no inventário externo assinado. Exigir todos os jobs obrigatórios e downloads do mesmo run/revisão. Não alterar v0.4.0 publicada. |
| H07d — auditoria e homologação | CI integral no head exato, testes negativos de instalação/reparo e saves isolados; aceite Linux do Launcher nos cinco modos e da candidata empacotada; testar fisicamente construir/reparar/portão, base, energia, água, cultivo e F5/F9 durante ciclo pendente; repetir benchmark R4 nas mesmas condições, ≥40 FPS 1% low e sem stalls ≥100 ms. Windows gráfico experimental pela OZ-D22, testes nativos automatizados obrigatórios. |

As etapas acima organizam trabalho futuro, não são commits de implementação. Branches pequenas, testes de falha e autorização explícita antes do merge de cada candidata. O desenho de automação comunitária e eventual limitação da release DEV não alteram o roadmap sem decisão do proprietário.

## Gates finais de distribuição

A [v0.4.0 Survival DEV](https://github.com/jej3zin/outbreakzones/releases/tag/v0.4.0) está publicada com quatro pacotes, três arquivos de revisão, manifesto SHA-256, assinatura e chave pública (dez assets na consulta). A tag e os bytes existentes ficam intactos.

1. Após H07 e critérios demonstrados (ou escopo DEV explicitamente aceito), revisar a candidata exata, obter CI integral, homologação e aprovação de merge; validar novamente main.
2. Revisar avisos, fontes e obrigações de licença dos componentes realmente distribuídos; documentar a aceitação Linux e os testes Windows conforme [OZ-D22](DECISIONS.md). A liberação de 0.4.0 não se transfere para 0.5.0.
3. Só com autorização explícita, preparar o ambiente protegido e criar uma vez a tag v0.5.0 apontando à revisão aprovada; não modificar tags antigas.
4. Obter o inventário do run da tag (não do PR), conferir SHA256SUMS.txt, assinar offline com chave sob controle do proprietário e verificar usando chave pública confiável. Não enviar chave privada ao repo/chat, não reconstruir bytes após assinatura e não configurar atestações sem evidência.
5. Validar os quatro pacotes portáteis, anexar em draft via publicação protegida, baixar e comparar todos os bytes antes de tornar a release pública. Ver [RELEASE_DISTRIBUTION.md](RELEASE_DISTRIBUTION.md). Nenhuma publicação autorizada por esta auditoria.

## Próximo marco

0.6.0 Living World continua sendo o próximo marco conceitual: comunidades independentes, NPCs, facções, economia, eventos, logística e diplomacia. Iniciar sua implementação depois de fechar ou delimitar explicitamente a candidata Shelter DEV e seus critérios pendentes. Nenhuma regra canônica ou critério de saída foi alterado.

## Adendo — OzLauncher na release conjunta (26/12/2026)

O proprietário aprovou a interface R3 e determinou que OzLauncher seja disponibilizado na mesma release que OzGame. A candidata v0.5.0 deve preservar os quatro pacotes portáteis Linux/Windows, com a nova identidade visual do Launcher, mesma revisão, checksums e inventário assinado. A distribuição Windows segue experimental (OZ-D22). O workflow atual possui empacotamento conjunto, mas sua publicação protegida ainda é específica da v0.4.0; a adaptação à candidata Shelter permanece em H07c. Não publicar parcialmente nem reaproveitar a liberação de licenças ou assinatura anterior.
