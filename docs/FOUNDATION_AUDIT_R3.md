# Foundation R3 — Evidência de dependências

Auditoria do artefato R1 efetivamente indicado para o teste local: run 48065323844, Linux 16170666267, Windows 16168624963, commit 52814bb3f05d69829ae15e42b210e6a1144419fd. Ambos ZIPs recuperados e testados quanto a integridade ZIP; Cargo.lock é idêntico entre plataformas. package-lock.json difere em bytes, porém os objetos JSON completos são equivalentes, incluindo todas as entradas e metadados. Escolhida cópia Linux como referência canônica, sem alterar versões.

| Arquivo | SHA-256 (Linux) | Git blob esperado |
|---|---|---|
| Cargo.lock | 1b4fa5bda259ee828a8441211e127625071b6ee4d103a22410de38d07b9ee70a | 2dcad1ad43f41a5a7b33e041ef5c1e28c621970e |
| package-lock.json | ceac07bd262314ced5eb4751147bcb189c74789d4cdb14cbf73baa79cdf9081c | acf02841463648af4c412ef92e7134d7f52e2b28 |

Análise local dos arquivos: 62 entradas npm não-root, todas com integridade; fsevents registra install script. Cargo.lock v4 possui 406 registros (405 registry, todos com checksum, e o pacote local). Tauri 2.13.0, runtime e wry 2.13.0, build/macros/codegen 2.8.0, utils 2.11.0. Não há fonte Git no lock Rust. Esses fatos não substituem auditoria de segurança/licenças.

O workflow temporário OZ Dependency evidence R3 recupera o artefato com token somente leitura, verifica hashes conhecidos, transporta exclusivamente os dois lockfiles públicos por marcadores em logs, executa npm audit sem instalação e cargo-audit 0.23.0 com digest fixado, e preserva relatórios. O resultado é pendente; código do executável recuperado nunca é executado. Uma vez importados os blobs e conferidos seus SHA esperados, substituir geração de locks por npm ci e cargo --locked, remover o transporte temporário e verificar ambos os alvos. Nenhum resultado de scanner foi presumido. Auditoria de licenças ainda pendente. A branch original R2 não foi alterada. Sem merge/release.

Limitação: checksum confere integridade relativa ao artefato indicado; não há assinatura independente de distribuição.

### R3.1 — correção do transporte
Run 48071839567 falhou antes dos scanners: download aprovado, mas os dois lockfiles não estavam diretamente na raiz de extração. Configurado merge-multiple e busca de um único Cargo.lock; o package-lock deve estar na mesma pasta. Mantidos hashes fixos; ausência/duplicidade/hash divergente bloqueiam. Nenhuma conclusão de segurança nesse run.

### R3.2 — resultado e congelamento
Run 48072127141, job 147497429821: recuperação e hashes PASS; npm audit reportou 0 vulnerabilidades em todas as severidades; RustSec reportou 0 vulnerabilidades e 1 aviso de manutenção: chrono 0.4.45, RUSTSEC-2026-0543 (unmaintained, não CVE). Base RustSec: 1629 advisories, commit 35cac1c5054654c38bccc4e77818412dd03f1f3d, atualização 2026-12-08T12:47:55+01:00. A ausência de avisos de vulnerabilidade neste scan não demonstra segurança geral ou futura. Rastrear dependentes de chrono e avaliar substituição ou atualização upstream sem quebrar o Tauri. Não ignorar aviso silenciosamente. Revisão de licenças: npm metadados declarados MIT 33, Apache-2.0 OR MIT 13, MPL-2.0 12, Apache-2.0 2, ISC 1, BSD-3-Clause 1; 62/62 com campo licença. Revisão de textos, obrigações, fontes e redistribuição ainda pendente; Cargo.lock não contém licenças dos 405 crates.

Os blobs Git exatos foram recuperados dos logs, com SHA correspondentes ao ZIP local, e vinculados à árvore: Cargo.lock 2dcad1ad43f41a5a7b33e041ef5c1e28c621970e, package-lock.json acf02841463648af4c412ef92e7134d7f52e2b28. CI usa npm ci e cargo --locked sem regenerar locks, com gate git diff. Removido workflow temporário de transporte para evitar dependência permanente de artefato expirável. Relatórios preservados no run original. Compilação com locks versionados precisa passar em Linux e Windows. Não publicar release nem fazer merge automaticamente.
