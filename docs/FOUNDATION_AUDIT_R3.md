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
