# L03c2b1 — descoberta social e memória de relatos (28/12/2026)

Subincremento da PR #139. A L03c2a mantém seu contrato de convite, migração física, reserva e transferência de família.

## Implementação
- A cada 60 ticks sociais, moradores ativos, calmos e seguros podem reconhecer outra comunidade por contato sensorial real de até 64 px com seu líder presente no território. A checagem usa a mesma restrição de piso, chunk e visibilidade da interação anterior; não consulta estoque distante.
- Uma única referência por NPC registra contato direto (positiva) ou relato confiável (negativa). A cada 600 ticks, a rotação de conversas existente pode transmitir um relato aos pares da mesma comunidade, em contato real, com confiança bilateral >=60 e segurança. Apenas a experiência direta pode ser repassada; relato não vira contato direto automaticamente nem sobrescreve lembrança existente. Não há transmissão global.
- A conversa E diferencia a procedência do conhecimento. O campo é separado de `known_base` e não concede convite, estoque, autorização territorial, mudança de vínculo ou deslocamento.
- Schema 36: 76 bytes por pessoa, mais 4 bytes por registro. Leitura dos schemas anteriores mantida; schema 35 inicializa a memória a partir de convite existente (evidência direta anterior), ou zero. Campos inválidos ou bases inexistentes são rejeitados antes de aplicar o save.
- A observação usa as listas ativas e o ciclo social amostrado; nenhuma nova busca de rota ou avaliação por frame. O limite existente é 256 atores e 32 bases. Não é medição de FPS.

## Validação
Godot 4.8 headless, XDG isolado. `godot --headless --path OzGame --script tests/test_living_world.gd -- --oz-outbreak --oz-shelter --oz-living-world`: 300 verificações, 0 falhas. A fixture direcionada usa caminhada legal até o anfitrião para testar descoberta, retorno, informação transmitida, ausência de convite, ausência de transmissão em cadeia, persistência, rejeição de referência inválida e projeção. A regressão também verificou migração conjunta pelo scheduler contínuo (1194 ticks), compatibilidade 29–35 e plano de viagem preservado no schema 35. A revisão de fixtures legadas corrigiu as expectativas do conjunto de campos antigos.

## Limites e próximo passo
A descoberta acontece automaticamente durante encontros reais, inclusive o movimento já existente de reconhecimento e expedição. Este incremento não permite ainda que os NPCs planejem a busca social de longa distância ou iniciem visitas a uma comunidade reportada. Os dois núcleos iniciais distantes não têm encontro autônomo garantido. O cenário direcionado estabelece a visita por passos legais de teste, não representa uma expedição descoberta pelo scheduler. A próxima etapa L03c2b2 deve selecionar pontos públicos de exploração a partir da própria origem, com retorno e memória persistente, sem usar coordenadas desconhecidas como destino.
Sem merge, release ou homologação física nesta etapa; CI oficial pendente.
