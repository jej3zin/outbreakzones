# Outbreak RC5 — candidata DEV consolidada (16/12/2026)

## Proveniência e escopo

Main ffa8bc32e4234458101ca64f3e4e36f030717b48; base integral RC4 R6 d3e62b2c3f48ca51efeff23059f284d1a2b22ccd, comparação GitHub ahead 35, behind 0, 79 arquivos. Esta candidata direta à main preserva todos os commits #44–#72. Alterações da consolidação limitadas a documentação e helper local; nenhum arquivo de jogo, launcher, workflow, dependência, versão ou tag alterado em relação à R6. PRs de origem permanecem abertas até homologação e integração explícitas; verificar ancestralidade após merge antes de reconciliar registros redundantes. CI do novo head e smoke pós-merge obrigatórios.

## Evidências existentes — base R6, não novo head

- Core push 49792533988 / PR 49792547021, native push 49792534070 / PR 49792547064, launcher push 49792533956 / PR 49792547130: seis workflows PASS. Native Linux/Windows save/recovery e lifecycle dos três modos PASS.
- Registro 511, movimento 69895, percepção 8022, combate+perfil 82, play-save 24: 78534 checks nesses grupos, zero falhas. Não é total de todos os testes.
- Homologação Linux anterior RC1: inicialização Foundation/World/Outbreak, movimento/escadas/zoom/colisões, NPC transformação, F5/F9, bloqueio de troca, fechar/reabrir. RC3 R3: cinco itens PASS (alcance, animação, eliminação, esquiva/recuo, save/load), comentário #67 7738351537. Não transferir aceite para todo o binário R6 sem smoke final.
- R6.1 RTX2050 NVIDIA620.85.02 Godot4.7.2, X11, FHD viewport640x360 cap60 VSync0: hashes 4/4, 256 registros, 32 ativos, 31 markers, 1799 ticks, zero dropped. p95 ordinary0,858/AI6,337/regional7,280 ms. 1%low43,195819, p95 21,743, p99 22,874, max24,001 ms. Média60,00318, zero stalls >=100ms.
- R7 mesma revisão sem perfil, cap60: VSync0 1%low43,370881/p95 21,735/p99 22,668/max23,593; VSync1 42,973786/21,730/22,893/23,883. Ambas média60 e zero stalls >=100ms. Sem diferença relevante observada, não isola efeito do limitador. R3->R6 AI p95 -41,98%; RC3->R7 OFF 1%low +24,03%; execuções individuais, não causalidade controlada.
- CI R6 llvmpipe 1%low52,188132, p95 18,459, max19,809, zero stalls. Não equivale à GPU real. Metas propostas AI<=6ms, 1%low>=50fps e frame p95<=16,67ms ainda não atingidas localmente; solicitar aceitação explícita de adiamento para backlog, não declarar PASS dessas metas.

## Preparação local RC5

Helper scripts/prepare_outbreak_rc5_linux.sh usa artefatos R6 exatos, não rebuild RC5: jogo Linux [16996164725](https://github.com/jej3zin/outbreakzones/actions/runs/49792534070/artifacts/16996164725), launcher Linux [16996716007](https://github.com/jej3zin/outbreakzones/actions/runs/49792533956/artifacts/16996716007), ambos disponíveis na inspeção. Windows jogo 16996184695, launcher 16996068159. Verifica inventário estrito, hashes e mesma revisão, prepara os três slots e XDG isolado, sem sudo/instalação/execução. Não confundir validação de hash com autenticação. Benchmark fullscreen, cap60, VSync padrão, perfil separado do launcher. Helper ainda não executado no PC.

Checklist final: iniciar/fechar Foundation, World e Outbreak pelo launcher R6; confirmar bloqueios de instância/troca de modo e cancelamento/encerramento forçado; jogar Outbreak com WASD, sprint, crouch, zoom, escadas e colisões, atacar e eliminar, esquiva/recuo, salvar/carregar F5/F9 (incluindo fechar/reabrir). Conferir saves isolados e ausência de SCRIPT ERROR. Não repetir testes extensivos anteriores se evidência final suficiente, mas exigir smoke integrado. Linux GUI obrigatório; Windows GUI experimental conforme OZ-D22, testes nativos Windows obrigatórios. Aceite final do proprietário, depois merge e pós-merge.

## Distribuição — bloqueada, trabalho separado

O fluxo release-distribution.yml ainda usa World 0.2.0, verify_world_version.py e package_release.py --world. Qualquer pacote gerado por esse workflow nesta candidata é de formato World e não representa distribuição Outbreak 0.3.0. Próxima etapa técnica: sincronizar 7 metadados de versão; empacotamento Outbreak com cinco arquivos originais verificáveis, launcher e instruções corretas dos três slots; ligar os gates native Outbreak ao pacote de mesma revisão e exigir todos os jobs; testes negativos de inventário/tag/manifesto; revisar avisos, fontes MPL e obrigações de terceiros. Preservar tags antigas e gates de assinatura/autorização; não assinar commit sintético de PR. Sem chave, clearance ou publicação. Evidências de licenças anteriores são resultados CI/inspeção de metadados, não auditoria independente dos bytes nem liberação comercial. Não afirmar inspeção manual CRC/readelf/objdump de artefatos que não foram baixados. Legacy preservado; assets restritos não autorizados.

## Limites de escopo

Recorte DEV Outbreak, não todo GDD: arte e balanceamento provisórios, som apenas contrato de domínio, condições regionais DEV, sem infecção completa do jogador/inventário/comunidades. Ver ROADMAP, OUTBREAK_RC1.md e OUTBREAK_RC4_PERFORMANCE.md. A passagem para Survival 0.4.0 depende da homologação e integração deste recorte; distribuição pública é gate separado. Nenhum merge, publicação, modificação de tags ou fechamento de PRs nesta etapa.

## R2 — preparação de distribuição

A revisão R2 sincroniza metadados de versão 0.3.0 e título do launcher, atualiza instruções do export, adiciona modo --outbreak de empacotamento e liga o gate Outbreak native ao workflow de distribuição. Nenhuma alteração de gameplay, saves, IA ou versões de dependências. Os artefatos R6 pinados no helper permanecem evidência histórica/smoke da base, não são os pacotes R2. Validar novo head e executar smoke dos artefatos finais após CI; não reutilizar binário R6 como homologação da distribuição. Licenças, clearance, assinatura e aprovação explícita continuam bloqueadores. Ver RELEASE_DISTRIBUTION.md.
