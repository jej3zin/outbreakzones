# GDD — Game Design Document

Revisão 1.0 | 07/12/2026 | Escopo conceitual homologado. Valores de balanceamento e detalhes não fixados são propostas ou pendências.

## 1. Modos e início da partida

| Modo | Escopo |
|---|---|
| História | Narrativa e investigação da origem da infecção |
| Sandbox | Era inicial, mundo e regras configuráveis |
| Sobrevivência | Experiência equilibrada |
| Hardcore | Morte permanente do personagem |
| Criativo | Construção e experimentação |
| Cooperativo | Evolução futura, não dependência da V1 |
| Servidores dedicados | Evolução futura |

O personagem pode começar antes, durante ou depois do colapso. A configuração deve indicar como funciona a morte: onde permitido, um novo personagem pode habitar o mesmo mundo persistente, sem ressuscitar o anterior. A regra específica de Hardcore sobre continuidade do mundo fica pendente de balanceamento.

## 2. Eras e transformação regional

| Era | Estado | Atividades e eventos |
|---|---|---|
| I — Civilização | Instituições e serviços operantes | Emprego, comércio, hospital, polícia, relações sociais |
| II — Infecção | Casos iniciais e tensão | Notícias, rádio, quarentenas, desaparecimentos |
| III — Colapso | Ruptura institucional | Pânico, saques, falhas de serviços, expansão da infecção |
| IV — Sobrevivência | Escassez e fragmentação | Abrigos, hordas, facções, busca de recursos |
| V — Reconstrução | Novas organizações sociais | Agricultura, comércio, infraestrutura, recuperação territorial |

As eras são estados regionais, não uma sequência global forçada por relógio. Uma região pode estar funcional enquanto outra entrou em colapso. Proposta técnica: transições avaliadas por pressão infecciosa, disponibilidade de serviços, ordem social, recursos e capacidade comunitária. Limiares, possibilidade de regressão e eventos narrativos específicos dependem de protótipos.

## 3. História e infecção

Origem inicialmente desconhecida; pistas em documentos, rádio, laboratórios, NPCs e eventos. Imunidade, tratamento e cura são mistérios narrativos, não garantias de jogabilidade. Nenhum patógeno real ou causa específica está definido.

Estágios aprovados: 0 saudável; 1 exposto; 2 infectado; 3 sintomático; 4 crítico; 5 transformação. Exposição não equivale automaticamente a transformação. Duração, probabilidades, vias fictícias de transmissão, sintomas, tratamentos e imunidade ficam em tabelas de configuração a definir. O jogador deve receber feedback compatível com o conhecimento do personagem, sem revelar automaticamente toda informação oculta.

Infectados: recém-infectados (rápidos/agressivos), comuns (lentos/persistentes), degradados (enfraquecidos), dormentes (reativos a estímulos). Horda é um comportamento emergente de grupo, não necessariamente uma classe de indivíduo. Percepção por som, movimento, visibilidade e obstáculos; ambiente e tempo de infecção afetam comportamento. Monstros fantasiosos não são prioridade inicial.

## 4. Mundo, exploração e tempo

Mundo contínuo com regiões urbanas, rurais, florestais, industriais, militares e instalações subterrâneas; interiores, subsolos e andares; destruição parcial persistente; zonas de contaminação com riscos e recursos variados. Mapa inicial artesanal, expansão híbrida procedural/manual. Carregamento por chunks deve evitar telas entre regiões comuns. Dimensões, país, nomes e densidades ainda pendentes.

Ciclo oficial: 30 minutos reais = 24h simuladas = 75 segundos reais por hora simulada. A razão é 48:1; mês de 28 dias = 14h reais; ano de 365 dias = 182,5h reais sem pausas. Calendário oficial: Abril, Maio, Junho, Sol, Julho, Agosto, Setembro, Outubro, Novembro, Dezembro, Janeiro, Fevereiro, Março; 28 dias cada (364 dias regulares), seguidos pelo Dia de Ano (Dia Branco), fora dos meses e semanas. Início do ano na primavera. O proprietário indica que o Dia de Ano ocorre após 31 de dezembro no calendário gregoriano correspondente; a data gregoriana exata, época e regra de conversão não foram definidas. Não vincular o relógio simulado ao calendário real. Distribuição sazonal DEV provisória: quatro estações de 91 dias regulares, clima de inverno continua no Dia de Ano. Velocidades e políticas de pausa serão parametrizadas. Clima: chuva, tempestades, neblina, vento, temperaturas, neve onde apropriada e estações. Influencia visibilidade, temperatura, fogo, agricultura e comportamento.

Mundo vivo: crescimento de vegetação, deterioração de construções, perecimento de alimentos, esgotamento de recursos e migração de hordas. Recursos são finitos ou renováveis conforme o tipo; regeneração não deve ser arbitrária. Comunidades distantes continuam a evoluir via simulação simplificada enquanto a partida avança.

## 5. Personagens e sobrevivência

Criação: nome, idade, gênero, aparência, vestuário, profissão, personalidade, habilidades, condição física e histórico/relacionamentos. Progressão principalmente pela prática; profissões dão condições iniciais, não bloqueios de classe. Força, resistência, agilidade e conhecimento afetam resultados. Curvas e limites de atributos ainda não homologados.

Necessidades: saúde, fome, sede, sono, energia, sanidade, temperatura, higiene, resistência, ferimentos, infecção e moral. Interações entre necessidades: falta de sono reduz desempenho; temperatura e esforço influenciam sede e fadiga. Ferimentos localizados, doenças, medicamentos e recuperação. Proposta técnica: distinguir energia metabólica, resistência imediata e sono para evitar indicadores redundantes; calibrar o HUD para não exigir microgestão excessiva.

## 6. NPCs e sociedades

Cada NPC possui identidade, memória, personalidade, necessidades, conhecimentos, objetivos e relações. Rotinas incluem trabalho, amizades, famílias, comércio, conflitos, mentiras, migração, formação de grupos e aprendizagem. IA: FSM + Utility AI + GOAP, conforme custo e complexidade; sem LLM obrigatório por entidade.

Comunidades do jogador e independentes podem criar tarefas, coletar recursos, construir, reparar, defender, produzir, negociar, recrutar, migrar, prosperar, entrar em decadência e desaparecer. Possuem líderes, recursos, políticas, territórios e relações. Sucessão permite substituir líderes mortos ou ausentes. Facções podem manter neutralidade, alianças, comércio ou guerras. Especializações: agrícola, industrial, comercial, militar. Não há criação gratuita de materiais por NPCs.

## 7. Construção, bases e manutenção

### 7.1 Escopo

O jogador pode ocupar, adaptar e fortificar edifícios existentes (casas, apartamentos, hospitais, escolas, supermercados, fábricas, delegacias e instalações militares, entre outros). Base não fixa: mudar, abandonar, retomar, manter múltiplas bases e postos avançados, conectar comunidades e expandir território. Outras facções também ocupam imóveis. Não confundir mobilidade da base administrativa com movimentação física de edifícios.

Estruturas: barricadas em portas/janelas/ruas; torres de vigilância e atiradores; muros; portões; melhorias de edifícios; infraestrutura de energia, armazenamento, agricultura, saneamento e produção. Construção, instalação, reparo, demolição e desmontagem devem respeitar regras de acesso, geometria e suporte estrutural. Incêndio e colapso são riscos sistêmicos.

### 7.2 Materiais e projetos

Progressão conceitual homologada: improvisado, madeira, metal, concreto, reforçado. Nem todo material serve a toda estrutura; resistência depende de projeto, condição e material, não de um multiplicador universal. Requisitos: materiais, ferramentas, conhecimento, mão de obra e tempo. Quantidades, resistências e custos exatos ficam pendentes.

Fluxo proposto: escolher estrutura → visualizar prévia → validar terreno/suporte/ocupação → confirmar projeto → reservar recursos → executar etapas → ativar estrutura → inspecionar/manter. Projetos podem ser feitos pelo jogador ou delegados. Falta de material, trabalhador ou acesso bloqueia a tarefa com motivo visível. Cancelamento deve liberar reservas não consumidas.

### 7.3 Manutenção

Cada edifício, barricada, torre, muro, portão e instalação possui condição. Deterioração depende de clima, tempo, uso, qualidade, incêndio e ataques. Trabalhadores detectam problemas, priorizam e reparam se houver acesso, materiais e habilidade. Manutenção preventiva e corretiva; falha pode reduzir funcionalidade, abrir passagem ou causar colapso quando aplicável. Limiares e frequência ficam a balancear. Estrutura reparada deve conservar seu identificador e histórico pertinente.

### 7.4 Administração comunitária

Políticas configuráveis: construção automática, manutenção automática, coleta, distribuição de alimentos, expansão territorial automática, recrutamento automático, defesa e produção. Configuração padrão ainda pendente. O jogador pode delegar liderança e definir prioridades; grupos externos decidem conforme seus próprios recursos e objetivos. A autonomia não permite executar tarefas impossíveis nem ignorar restrições territoriais.

Funções: líder, construtor, engenheiro, técnico, guarda, atirador, médico, agricultor, mecânico, explorador, comerciante, cozinheiro, transportador e zelador. NPCs podem acumular funções de acordo com habilidades e necessidade. Filas de tarefas devem indicar responsável, prioridade, estado, dependências e motivo de bloqueio. Proposta técnica: estados planejada, reservada, em execução, bloqueada, concluída e cancelada.

Critérios de aceitação: uma comunidade consegue reparar um portão sem comando individual; sem material o reparo aguarda; materiais não são duplicados; uma comunidade distante continua realizando trabalho simplificado; transferência de liderança e abandono de base preservam o estado do mundo.

## 8. Combate e furtividade

Corpo a corpo: socos, chutes, empurrões; armas brancas e de fogo; munição, recuo, precisão e desgaste; bloqueio, esquiva, proteção por vestimenta, ferimentos localizados, obstáculos e cobertura. Furtividade usa iluminação, som e linha de visão. Combate deve permanecer perigoso independentemente da experiência. Valores de dano, alcance, cadência e balanceamento são pendentes. Sem detalhamento de armamentos reais necessário à documentação.

## 9. Inventário, crafting e produção

Inventário considera peso, volume, dimensões, durabilidade e temperatura. Mochilas, bolsos, caixas, armários e veículos são recipientes. Equipamentos por partes do corpo/mãos e atalhos 1–9. Itens perecíveis envelhecem; equipamentos podem ser reparados. Crafting: fabricação, desmontagem e reparação por receitas, ferramentas e conhecimentos; agricultura: plantação, cuidado e colheita. Energia: geradores, baterias, rede e consumo. Água/encanamento e armazenamento fazem parte da infraestrutura.

Proposta técnica: movimentos e consumo de itens são transações; capacidade, acesso e propriedade são verificados antes de confirmar. Produção não pode materializar recursos ausentes. Receitas, categorias, dimensões e rendimentos serão definidos por dados.

## 10. Economia e veículos

Pré-apocalipse: dinheiro, empregos, bancos, comércio, imóveis e indústria. Pós-apocalipse: escambo, serviços, reservas comunitárias, comerciantes, facções, territórios e produção artesanal. Reconstrução: possibilidade de moedas, instituições, leis e mercados novos. Preços e disponibilidade reagem à escassez e à logística; detalhes de modelagem ficam pendentes.

Veículos aprovados: carros, motos, caminhões e embarcações; combustível, bateria, motor, pneus quando aplicáveis, peças, colisões, manutenção e carga. Aeronaves são possibilidade futura, não compromisso. Controle, escala e disponibilidade ficam a prototipar.

## 11. Controles oficiais

Todos remapeáveis. Movimento diagonal deve manter velocidade coerente. Conflitos são resolvidos por contexto; durante construção, combate e atalhos conflitantes não disparam simultaneamente.

| Entrada | Ação normal | Modo construção |
|---|---|---|
| WASD | Movimento em 8 direções | Movimento |
| Shift | Correr | Conforme contexto |
| Ctrl | Agachar | Conforme contexto |
| Espaço | Esquivar | Conforme contexto |
| E | Interagir | Interagir/inspecionar |
| R | Recarregar | Rotacionar |
| F | Lanterna | Lanterna |
| I | Inventário | Inventário |
| M | Mapa | Mapa |
| Tab | Equipamentos | Equipamentos |
| Mouse esquerdo | Atacar | Posicionar projeto |
| Mouse direito | Mirar | Cancelar |
| Scroll | Zoom | Zoom (proposta de manutenção do controle) |
| 1–9 | Atalhos de equipamento | Não disparar ações de combate |
| B | Abrir construção | Alternar modo (detalhe proposto) |
| C | Administração comunitária | Administração comunitária |
| Delete | Sem ação destrutiva global | Solicitar desmontagem |
| Esc | Menu/voltar (proposta) | Sair do modo construção |

## 12. Interface e feedback

HUD minimalista e personalizável; necessidades, relógio, calendário, minimapa opcional, inventário interativo, equipamentos rápidos, ações contextuais, diário e registros. Administração comunitária mostra estrutura, condição, trabalhadores, tarefas, recursos e alertas. PT-BR e inglês desde a fundação; acessibilidade inclui remapeamento, texto legível e redução de efeitos visuais (detalhamentos a validar).

## 13. Regras de integração e balanceamento

A construção consome recursos do inventário; clima afeta manutenção e sobrevivência; economia e logística condicionam comunidades; infecção e mortes alteram força de trabalho; conflitos e ruídos atraem infectados; serviços e reconstrução influenciam as eras. Todo sistema deve produzir feedback e respeitar persistência.

Não fixar antecipadamente tamanho do mapa, densidade de NPCs, velocidade de infecção, custos, taxas de deterioração ou dificuldade. Validar no bairro, medir e registrar decisões em DECISIONS.md. Modding é objetivo aprovado; o contrato de mods e a política de execução serão definidos antes de disponibilizar publicamente.
