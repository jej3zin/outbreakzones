# L03c2b2 — expedição social autônoma (28/12/2026)

Incremento da PR draft #139, sobre L03c2b1. Não altera main, launcher ou release.

## Contrato

- Decisão amostrada uma vez por fase social de 600 ticks no scheduler existente. Apenas residentes independentes sem família, não fundadores/não líderes, livres, calmos, saudáveis, sem convite direto, com autonomia habilitada, população >=3 e reservas suficientes podem sair. Necessidades, ameaça, cura, sono, ração, carga, expedições de suprimento em curso e reparos precedem a decisão. A inspeção ocupa um residente por comunidade, no máximo quatro simultâneos, com intervalo de 1800 ticks após retorno.
- O destino é um marcador entre oito setores obtidos exclusivamente do centro do próprio território (distâncias em pixels de 544 a 768). Pequenas correções de até 16 px contornam marcadores bloqueados. Nenhum ID, estoque ou centro de comunidade estrangeira é usado para escolher destino. Territórios estrangeiros são obstáculos, mesmo depois de descoberta.
- Caminhada cardinal de até 8 px usando o registro real de atores. Busca limitada, cache descartável por NPC, rechecagem geométrica de cada passo, refinamento de 8 px perto do alvo quando a malha de 32 px não encontra passagem. Região ativa e limite de 896 px a partir da reivindicação de origem. Sem movimentação remota desse plano; fora da região ativa, aguarda reativação. Caminho bloqueado, perigo, necessidades críticas, ordem explícita ou autonomia desabilitada podem interromper a ida. O retorno é físico, pode aguardar rota legal e não possui teleporte de contingência.
- Ao alcançar o marcador, observa por até 600 ticks; a descoberta segue o contato real e seguro de L03c2b1. Reconhecer a comunidade não concede convite, vínculo, estoque ou entrada. O NPC retorna à própria reivindicação e avança o setor persistente. A conversa E mostra Exploração, Observação ou Retorno.
- Schema 37: 92 bytes por pessoa, com fase, setor e tempo (16 bytes adicionais). Leitura dos schemas anteriores mantida. Schema 36 preserva a memória de contato/relato e inicializa missão inativa. Limites de fase, setor, instante e missões simultâneas são validados antes de substituir a sessão. Cache de rota não é serializado.

## Evidência local

Godot 4.8 headless, XDG isolado. `godot --headless --path OzGame --script tests/test_living_world.gd -- --oz-outbreak --oz-shelter --oz-living-world`: **316/316** verificações, 0 falhas. Cenário específico `--oz-survey-only`: 16 verificações. A fixture remove os oito infectados iniciais para isolar o comportamento, não modifica os pontos de origem, destino social, estoque ou posição do explorador. O scheduler despacha NPC 12, passa por (824,616) sem entrar no território estrangeiro, percebe a comunidade 2, regressa à comunidade 1 e conserva a afiliação. Pico de afastamento Manhattan da referência da base: 1184 px. Save binário em trânsito e restauração exata, retomada até o retorno; rejeição de campos inválidos, pausa por conversa, ausência de convite. Regressão de migração familiar: 1194 ticks.

Correções durante revisão: marcador de fronteira sobre parede passou a procurar alternativa pública próxima; refinamento local evita abortar rota estreita; respeitar o interruptor de autonomia resolveu regressão do cenário de desligamento de tarefas. Não há promessa de FPS; CI Godot oficial 4.7.2 e teste visual Linux pendentes.

## Homologação e limites
`--oz-survey-only --oz-survey-demo-save` grava um save de demonstração separado (`user://living-world-survey-demo/v1`) no início da expedição, exclusivamente quando solicitado. A fixture não toca perfil normal. O cenário comprova encontro autônomo entre os dois núcleos em condições controladas, não garante encontro em todo mundo ou diante de ameaça; exploração fora da região ativa, grupos de exploradores, rotas de visitas dirigidas por relatos, diplomacia e comércio continuam posteriores. Sem merge ou release.
