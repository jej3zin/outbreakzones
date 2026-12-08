# SECURITY — Segurança, integridade e recuperação

Revisão 1.0 | 07/12/2026 | Controles técnicos propostos para o produto e o desenvolvimento. Não constituem auditoria executada.

## 1. Princípios

Menor privilégio, offline no singleplayer, separação de código/dados, recuperação antes de alteração irreversível, transparência e consentimento. Não exigir acesso ao NEXUS para executar OZ. Não exigir administrador para jogabilidade normal; instalador pode solicitar apenas o privilégio estritamente necessário. Sem telemetria obrigatória; coleta futura exige política explícita e consentimento adequado.

## 2. Modelo de ameaças

| Risco | Controle |
|---|---|
| Pacote/manifesto adulterado | assinatura digital verificada com chave pública confiável, hash SHA-256, HTTPS |
| Atualização interrompida | staging, validação antes de ativar, troca controlada, rollback |
| Travessia de diretórios/links maliciosos | normalizar e restringir caminhos, rejeitar escapes e arquivos perigosos |
| Corrupção de saves | transações, gerações, checksums, backup, recuperação testada |
| Mod malicioso | dados declarativos primeiro, manifesto, validação, isolamento e confiança explícita |
| Comando arbitrário via UI | allowlist de comandos Tauri, CSP, validação de argumentos, sem shell genérico |
| Dependências comprometidas | lockfiles, versões fixadas, revisão de origem, auditoria e licenças |
| Vazamento de credenciais | segredos fora do repo, escopo mínimo, logs sanitizados, rotação |
| Agente executa ação fora do escopo | autorização, sandbox, limites, logs e cancelamento |
| Dados inválidos ou excessivos | schemas, limites de tamanho, validação antes de processar |

## 3. OzLauncher e distribuição

Assinatura comprova origem; hash sozinho não comprova autenticidade. Manifesto assinado inclui plataforma, versão, tamanho, hash e compatibilidade. Chave privada de release não fica no repo, no pacote ou em logs. Proteger chave com processo de release controlado e estabelecer rotação/revogação. Definir política de downgrade: permitir rollback legítimo a versão verificada, evitar instalação automática de versão vulnerável/indevida. Validar canal e versão, caminhos, espaço em disco, arquivos em uso e permissões. Não extrair arquivo compactado sem limites e validação. Instalador nunca apaga saves ou mods silenciosamente. Endpoints e infraestrutura de distribuição ainda não definidos.

## 4. Dados e saves

Saves separados da instalação; backup antes de migração e alterações críticas; restauração sem sobrescrever a última cópia íntegra. SQLite e arquivos de chunk seguem protocolo de geração descrito no TDD. Checksums detectam corrupção, não substituem criptografia/assinatura quando o risco exige. Não usar formatos de desserialização que executam código arbitrário. Logs devem omitir tokens, credenciais, caminhos pessoais desnecessários e dados sensíveis. Retenção e localização de backups configuráveis a definir.

## 5. Segurança de mods e multiplayer futuro

Mods declarativos validados; código executável apenas mediante política explícita, com limitações que a plataforma realmente suporte. Não prometer sandbox se o código possui acesso integral ao processo. Não distribuir assets sem licença. Multiplayer futuro: servidor autoritativo, validação de comandos, limitação de abuso, autenticação, autorização, tratamento de dados pessoais e reconexão segura. ENet é transporte, não garantia de criptografia ou segurança completa. Elaborar modelo de ameaças próprio antes de abrir rede pública.

## 6. Desenvolvimento e resposta a incidentes

NEXUS usa permissões mínimas, branches isoladas e política do proprietário. Não executar instruções embutidas em assets, páginas ou dependências não confiáveis. Proteger CI contra PR não confiável com segredos. Em incidente: suspender distribuição afetada quando autorizado, preservar logs e hashes, identificar versão/impacto, corrigir, testar, comunicar, rotacionar chaves quando necessário e publicar release verificada. Não destruir evidências. Definir canal de reporte antes do lançamento.

## 7. Gate de segurança

Testar assinatura inválida, hash inválido, caminho fora da raiz, arquivo excessivo, pacote interrompido, atualização com jogo aberto, save corrompido, mod incompatível e recuperação. Revisar dependências, permissões Tauri, credenciais e licença. P0/P1 bloqueiam release. Nenhuma garantia de segurança absoluta; controles precisam de implementação e evidência.
