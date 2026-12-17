# Shelter 0.5.0 — H01 (17/12/2026)

Base: v0.4.0 / 23de94a8e55cc6fc5d2283538f3c20f36531dd27. Survival DEV publicada como pré-release: https://github.com/jej3zin/outbreakzones/releases/tag/v0.4.0. Run 50048581953, publish 154320417108: 21/21 jobs success, hashes, assinatura Ed25519, comparação dos assets baixados e publicação concluídos. Atestação de distribuição pelo proprietário registrada na PR #89. Windows gráfico experimental. Não alterar a tag, a release ou os arquivos assinados.

## H01 — contrato inicial
Registro limitado de construção com política de células permitidas fornecida por futuro adaptador confiável do mundo. Coordenadas Vector3i (x,y,andar), sem sobreposição por célula/andar. Limites 4096 células e 512 construções por instância, provisórios. Receitas DEV: barricada 2 madeira + 1 sucata; muro 3 madeira + 2 pedra; portão 3 madeira + 2 sucata. Consome inventário Survival existente em uma transação; toda validação de posição e receita precede débito; sem callbacks/awaits no commit. Falhas não alteram estoque nem registro. Snapshot destacado para inspeção, não save persistente.

## Sequência proposta
- H01 núcleo de construção e conservação; CI headless.
- H02 adaptador de terreno, alcance, andar, ocupação de atores e geometria; projeção e colisões.
- H03 durabilidade, dano, reparo, portões e acesso; navegação dinâmica.
- H04 persistência composta nova e isolamento de saves; nenhuma mudança silenciosa do schema 4 Survival.
- H05 bases livres/múltiplas, ocupação e abandono; manutenção condicionada aos recursos.
- H06 energia, agricultura e tarefas comunitárias básicas; sem simulação mundial antecipada.
- H07 verificação/reparo de instalação, regressão, benchmark e homologação nativa.
- Equipamentos, crafting geral, backup/configuração e loot dinâmico de Survival ainda não entregues; reconciliar antes de fechar os critérios integrados, sem declará-los homologados.

Sem integração de gameplay, colisões, save em disco, modo Shelter no launcher ou mudança de versão/tag nesta revisão. Custos e limites são propostas de balanceamento DEV. Não permitir dados de UI como política de células. A aprovação H01 depende do CI; não constitui homologação local.
