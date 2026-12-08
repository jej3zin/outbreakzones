# Registro de separação do legado

Origem: `xtaz7c/outbreakzones`; fork de trabalho: `jej3zin/outbreakzones`.

- Commit-base do fork: `3f83883fbc424bc16f98b42fa56785f2411ebfff`.
- Árvore original: `2e9eb5d0cea139022b13a4c1aa01fd2d31e9d6f6`.
- Referência de preservação: `legacy/original`.
- Snapshot integral: `Legacy/`, com os mesmos objetos Git da árvore original.

## Regras

1. Não modificar ou excluir o snapshot como parte da implementação nova.
2. Auditar código, recursos, documentação, dependências e licenças antes de reaproveitar.
3. Registrar origem, destino, justificativa e testes de cada migração.
4. Manter builds, testes, empacotamento e workflows novos independentes; não executar automaticamente scripts antigos.
5. A presença de um arquivo legado não comprova seu funcionamento nem sua adequação à nova arquitetura.
6. Para reproduzir o ambiente antigo, usar checkout isolado de `legacy/original`, nunca a raiz da Foundation.

As pastas novas são reservadas; não constituem uma implementação funcional. A documentação oficial completa e a auditoria funcional serão entregues em etapas próprias.
