# Foundation — infraestrutura inicial

Issues #2–#9 correspondem a OZ-F01–OZ-F08 do backlog, respectivamente. PR #1 permanece em revisão.

## Validação estrutural
Executar na raiz do checkout: `python3 scripts/validate_foundation.py`.
O script lê somente objetos Git do commit indicado (HEAD por padrão), confere a árvore Legacy original, os documentos/diretórios obrigatórios e ausência dos caminhos web legados na raiz. Não executa código do legado, não instala dependências, não acessa rede e não altera arquivos. Alterações futuras autorizadas na arquitetura devem atualizar o contrato conscientemente. Não é teste funcional ou análise de segurança.

CI proposto: workflow OZ Foundation structure, permissões contents:read, checkout fixado pelo SHA da tag v4.2.2 verificada, sem credenciais persistentes, execução apenas da validação estrutural. Não publica releases. O resultado real do workflow depende de habilitação do Actions e será verificado separadamente.

## Gate PR #1
- [x] Snapshot integral conferido por árvore Git.
- [x] Documentos oficiais publicados.
- [x] Issues #2–#9 criadas.
- [ ] Validar script e resultado do CI.
- [ ] Confirmar proteção da main, checks exigidos e deploy antigo com proprietário (consulta de proteção retornou 403 na R3).
- [ ] Revisão e aceite explícito para merge.

A auditoria funcional do legado (issue #2), toolchain (#4) e implementação do jogo/launcher não são declaradas concluídas. Sem release, sem merge.
