# Outbreak 0.3.0 — plano de execução R1 (14/12/2026)

Base estável: ffa8bc32e4234458101ca64f3e4e36f030717b48, PR #41, CI pós-merge 6/6 PASS. PR #43 trata da documentação factual em separado. Escopo aprovado: GDD §§2–3, 6, 8, TDD §§3–8, ROADMAP 0.3.0. Parâmetros abaixo são propostas DEV, não balanceamento homologado. Não alterar a World ou os tags de distribuição. Distribuição da Foundation/World permanece sujeita aos gates próprios; planejamento Outbreak não implica autorização de merge ou publicação.

## Recorte vertical e ordem de implementação

| ID | Entrega | Aceite verificável |
|---|---|---|
| O01 | Estado fictício de infecção (0 saudável, 1 exposto, 2 infectado, 3 sintomático, 4 crítico, 5 transformação); relógio discreto e RNG separado | exposição não transforma imediatamente; transições válidas, rejeição de estado inválido, repetição determinística, limites de tick |
| O02 | Entidades civis mínimas, IDs estáveis e estado por região/andar | sem duplicatas ao ativar/desativar chunks; rotina simples e fuga; morte e transformação preservam identidade; orçamento ativo explícito |
| O03 | Percepção fictícia de som/visão e FSM dos infectados | obstáculos e andares impedem percepção indevida; investigação, perseguição, perda do alvo, ataque/dormência com transições testadas |
| O04 | Combate abstrato corpo a corpo, dano e morte | alcance, cooldown e colisão validados; sem dano através de parede/andar; morte única; feedback mínimo; sem inventário complexo antecipado |
| O05 | Surto regional e agrupamento de infectados | normalidade → infecção → colapso/sobrevivência no bairro; progressão por estado regional, não relógio global forçado; hordas sem duplicar entidades |
| O06 | Persistência e compatibilidade | perfil Outbreak separado; IDs, estado, relógio e RNG registrados; schema versionado, recuperação de geração, rejeição de corrupção; saves World 1/2 intactos |
| O07 | Preview integrado, diagnóstico e performance | modo opt-in, logs estruturados, benchmark de carga ativo/streaming, export e lifecycle nativo Linux/Windows; homologação Linux, Windows experimental OZ-D22 |

## Limites e arquitetura

- Usar GDScript e Godot fixado pela base; sem serviços externos, addons, modelos de IA ou dependências novas sem justificativa.
- Começar por domínio puro, sem dependência de cena. Relógio World fornece ticks; não usar tempo de parede ou FPS para progressão. Modelos de infecção são inteiramente ficcionais, abstratos e configuráveis; não modelar agentes reais. Sem probabilidades, duração ou cura definitivas nesta fase.
- Cena de preview explicitamente opt-in; Foundation e World conservam comportamento, formatos de save e slots. Não oferecer modo no launcher até contrato de pacote e testes correspondentes.
- IDs estáveis, estado autoritativo único; física detalhada apenas em entidades relevantes. Separar percepção, FSM e apresentação. Evitar GOAP/Utility AI complexos e cidade inteira antes do recorte mínimo.
- Priorizar protótipos pequenos, medir custo por entidade, limites de filas/eventos e trabalho por tick. Meta 60 FPS FHD de saída com viewport 640x360 é referência, não garantia. Comparar com baseline R14 sem transferir resultados para versão nova.
- Persistência versionada em diretório novo; nunca converter saves reais automaticamente. Testar restauração, lock, corrupção e round-trip antes de habilitar.

## Gates de cada incremento

1. Testes headless explícitos e obrigatórios na CI; nenhum skip silencioso.
2. Regressões Foundation/World, limites e estados inválidos, determinismo dentro do ambiente de teste.
3. Revisão de código, compatibilidade e riscos; logs vinculados ao SHA.
4. Preview somente após testes e export verificável; homologação antes de merge.
5. Integração final: Linux real e Windows automatizado; licença/assinatura/publicação permanecem processos separados.

## Fora do escopo

Economia completa, inventário/crafting avançados, sociedades autônomas complexas, veículos, multiplayer, modding executável, cura definitiva, conteúdo narrativo final. Seguir os marcos posteriores aprovados.

## Estado

R1: planejamento apenas. O01–O07 não implementados. Próximo incremento O01, em branch isolada, depois da revisão deste plano. Não confundir documentação com funcionalidade entregue.
