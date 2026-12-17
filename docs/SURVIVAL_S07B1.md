# S07b.1 — persistência binária Survival (16/12/2026)

Base S07a ba653356c295fea2625349c6fda0c2fd445ad01b, core CI PASS.

- Novo envelope binário schema 4, contém checkpoint Outbreak schema 3 integral + 31 int32 de Survival e SHA-256. Sem serialização de objetos, tamanho máximo explícito, versão de topologia, geração e validação completa. Cursor e IDs derivados do mesmo checkpoint; nenhuma duplicação independente de clock/registry no disco.
- Topologia DEV v1 confiável: duas fontes fixas e mochila com limites de 5000 g/ml, catálogo ordenado explícito. Saves não podem definir posições ou políticas. A carga reconstrói o mundo e todos os módulos em candidatos antes de exposição ao chamador. Somente checkpoints vivos; morte não sobrescreve a geração anterior.
- Store existente recebe codec opcional (padrão inalterado), reutilizando lock, arquivo temporário, leitura de verificação, publicação imutável e recuperação da última geração íntegra. Perfil Survival deve ser separado; migração de saves anteriores não automática. Hash detecta corrupção, não autentica adulteração intencional.
- Teste headless de roundtrip, estoque real, corrupção, geração, restauração e continuidade; schema 3 preservado. S07b.2 ainda deve integrar scheduler, cena, inputs, HUD, perfil separado e F5/F9 nativos. Sem merge/publicação.
