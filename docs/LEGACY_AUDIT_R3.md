# Auditoria R3 — OzLauncher, segurança, dependências e distribuição

Base: 3f83883fbc424bc16f98b42fa56785f2411ebfff. Inspeção estática do launcher Rust/Tauri, JS, configurações, lockfile, três workflows, manifesto, documentação e inventário de assets. Não houve instalação, execução de código, varredura de CVEs, validação de assinaturas reais ou testes de ataque. Classificação de prioridade proposta para migração, não laudo de exploração.

## Achados e condições para a nova geração

| ID | Prioridade | Evidência no legado | Ação/critério de aceitação |
|---|---|---|---|
| OZ-S01 | P0 | main.rs:21–22, 116–125, 188–227, 317–346: URLs upstream, hash sem assinatura independente de confiança. | Canal próprio, manifesto assinado, identidade da chave, hash/tamanho/plataforma, política de rotação e rejeição de pacote inválido. |
| OZ-S02 | P0 | main.rs:229–274, 553–563: atualização AppImage usa backup, rollback ignora falhas e setup apaga backup sem teste explícito de saúde completo. | Instalação em staging isolado, confirmação de saúde, retenção de versão anterior, rollback verificado e erro explícito se recuperação falhar. |
| OZ-S03 | P1 | main.rs:349–400: staging determinístico por versão, limpeza e rename sem lock explícito; possíveis concorrências. | Exclusão mútua por instalação/versão, staging único, cancelamento e recuperação. |
| OZ-S04 | P1 | main.rs:201–223, 334–342: download integral em memória antes de conferir tamanho real; manifesto/checksum sem limite explícito de corpo. | Limites por streaming, timeouts, espaço livre, cancelamento, validação de redirecionamentos e remoção segura de temporários. |
| OZ-S05 | P1 | tauri.conf.json: security.csp permite unsafe-inline, unsafe-eval e loopback amplo; withGlobalTauri=true. | Política restritiva, IPC mínimo por janela, revisão de capabilities, sem scripts inline/eval desnecessários. |
| OZ-S06 | P1 | main.rs:405–512, 528–550: servidor loopback e endpoint compartilhado de saves sem autenticação explícita no handler; thread sem encerramento explícito vinculado à janela. | OzGame nativo independente; evitar servidor HTTP. Se houver IPC local, autenticar sessões, restringir permissões, limitar ciclo de vida e testar isolamento. |
| OZ-S07 | P1 | main.rs:255–264: instalação .deb usa arquivo temporário previsível e pkexec; ramo Unix (PermissionsExt) sem proteção de compilação Windows visível. | Usar mecanismo nativo/autorizado por plataforma, arquivo exclusivo em diretório privado, assinatura e revisão de privilégio; jamais pedir elevação para rodar o jogo. |
| OZ-S08 | P2 | main.rs:110–114 grava settings.json diretamente; save_recovery.rs:33–67, 110–132 usa backups e rename, sem sincronização durável explícita. | Configuração atômica, recuperação após interrupção, bloqueio de concorrência e testes de corrupção. |
| OZ-S09 | P2 | launcher.js:9–21 compara segmentos por locale; main.rs:298 usa ordenação textual. 1.10.0 vs 1.9.0 no Rust e prereleases/metadados no JS podem divergir de SemVer. | Uma implementação semver canônica e testes de precedência, prerelease, build metadata e política de downgrade. |
| OZ-S10 | P1 | main.rs:187–190 consulta a versão mais recente de novo após confirmação da UI (launcher.js:167–180). | Vincular autorização ao artefato/version/hash apresentado; exigir nova confirmação se mudar. |
| OZ-S11 | P1 | main.rs:281–299 e 528–535 confiam em existência de game.html/metadados; não há verificação de todos os arquivos instalados no fluxo de launch inspecionado. | Verificação de instalação, reparo e integridade, caminhos controlados, metadados vinculados a pacote assinado. |
| OZ-S12 | P1 | main.rs:365–386 limita tamanho declarado expandido e verifica enclosed_name; faltam contratos explícitos de número de arquivos, caminhos duplicados e colisões de plataforma. | Testar arquivos malformados em ambiente isolado, limites reais de saída, paths canônicos, nomes duplicados, links e cancelamento. |

Preservar princípios úteis: SHA-256, validação SemVer no backend, staging antes de promover pacote, limites de expansão, canonicalização do arquivo servido, rotação/validação de backup e confirmação pelo usuário. Os controles existentes não comprovam segurança de ponta a ponta.

## Dependências

package-lock.json: lockfileVersion=3; 203 entradas não raiz, todas com integrity (excluídos links). Versões travadas: Phaser 3.90.0, TypeScript 5.6.3, Vite 5.4.21, Vitest 2.1.9. Dependências com hasInstallScript: esbuild 0.21.5 e fsevents 2.3.3. Cargo.toml declara Tauri 2, reqwest 0.12, zip 2, serde, sha2, semver e tiny_http; não consta Cargo.lock no inventário original. A existência de integrity não atesta segurança, e a ausência de Cargo.lock limita reprodutibilidade. Não atualizar dependências do snapshot. Gerar lockfiles novos, fixar toolchains e executar auditoria de vulnerabilidades/licenças em etapa autorizada; SBOM e evidências por release.

## CI/CD e fork

- ci-validation.yml: push em todas as branches; npm ci/test/lint/build na raiz.
- ci.yml: PR para main, validação web e build Linux. Não serve à raiz nova sem package.json; adaptar para jobs específicos.
- linux-desktop.yml: workflow_dispatch e tags v*/launcher-v*, permissões contents:write, publicação de releases e push automático a main. Não executar no novo canal.
- Netlify usa npm run build e dist, Node 20; não deve ser tratado como pipeline novo.
- Consulta do fork: rulesets retornou lista vazia; consulta de proteção de main retornou 403; listagem de workflows não permitida pelo conector. Consultas de releases e runs retornaram listas vazias naquele momento. Não concluir que Actions está desativado nem que main não tem proteção.
- A PR de separação mantém workflows antigos sob Legacy/. GitHub Actions só descobre workflows na raiz .github/workflows; enquanto main não mudar, suas configurações antigas continuam presentes na main. Tags em commits antigos também podem referenciar workflows antigos. Não publicar tags nem executar workflow manual legado. Antes do merge verificar configurações de Actions e deploy com o proprietário.
- Pipeline novo: jobs de validação com contents:read, sem publicação, sem execução de Legacy. Releases separados para OzGame/OzLauncher, somente artefatos aprovados, sem auto-merge e sem escrita em main no CI. Fixar actions por SHA verificado e ferramentas por versão. Assinatura em fluxo protegido com autorização; segredos fora do código. Não foi criado workflow nesta R3.

## Recursos gráficos e sonoros

Inventário de 23 arquivos em public/ no documento ASSET_MIGRATION_R3.md; 12 WAV sem autorização comercial documentada. Licenças e proveniência devem ser analisadas antes de qualquer distribuição, inclusive pública não comercial, conforme termos aplicáveis. Legado permanece preservado, não copiar para OzAssets automaticamente. Sem análise visual de PNG/ICO e sem audição ou validação de arquivos binários. BootScene.ts:140–143 confirma sprite frames 32×32; novo projeto deve redesenhar ou converter com revisão artística 64×64, não apenas ampliar para parecer mais detalhado.

## Gates antes da homologação
- Validar todos os controles S01–S12 com testes negativos e positivos; simular falhas de rede, disco e atualização.
- Confirmar baseline local do legado, scanner de dependências, pipeline novo e ausência de Legacy nos pacotes.
- Aprovar recursos por origem, licença e visual; substituir áudio bloqueado ou comprovar direitos.
- Preservar arquivos antigos; correções e implementação só no código novo.
- Publicar documentação homologada em etapa seguinte. R3 não constitui auditoria funcional completa nem autorização de release.
