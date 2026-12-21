# C02c R7b — Memória espacial e exploração de áreas desconhecidas (DEV)

Continuação da R7a homologada pelo proprietário em 21/12/2026, PR #135, revisão de referência 4f6e97028134e8f84debe28080c2241e612cebda. Código independente da integração da R7a; a branch de desenvolvimento parte exatamente dessa revisão.

## Comportamento

- A política automática R7a continua ativa ao primeiro vínculo. F4 pausa novas atividades comunitárias, sem apagar o conhecimento adquirido. A memória é individual, por ID persistente do NPC, não uma lista de informações globais.
- O NPC registra a posição realmente percorrida em células de 32 pixels, fontes percebidas por linha de visão (até 192 pixels), itens estáveis vistos na última observação e locais de ameaças efetivamente percebidas (até 80 pixels, conforme a percepção existente). Não conhece posição, conteúdo ou inimigos fora de sua visão; a seleção de novos destinos geométricos não equivale a descoberta.
- Amostragem de fontes na primeira observação e a cada 30 ticks de trabalho elegível. Registra inclusive recipientes vazios vistos; as informações não se atualizam remotamente. Uma fonte lembrada com itens necessários pode orientar uma excursão quando não está à vista, dentro do limite de navegação. Retirada, necessidade, propriedade, estoque e capacidade continuam revalidados pelo sistema anterior quando a fonte é realmente alcançada. A memória nunca cria itens ou permite crédito remoto.
- A ronda prioriza novos destinos e fontes lembradas relevantes. Há oito pontos de exploração por perímetro, em dois anéis (+48 e +112 pixels), ordenados por memória local de visitas e critério determinístico de desempate. O objetivo selecionado permanece durante a fase de saída, salvo rota bloqueada ou risco recente. Retorno utiliza a base, e necessidades/ameaças/ordens continuam dominantes.
- Uma observação de perigo influencia a escolha de destinos e impede o início de passos que entrem em área recente de risco no raio de 48 pixels, salvo quando o NPC já está nessa região; não é garantia de segurança nem algoritmo de evasão global. Marca de perigo expira operacionalmente após 1.800 ticks (cerca de 30 s reais de simulação; 24 min no relógio do jogo). Lembrança de fonte é usada como indício por até 7.200 ticks (120 s reais); não é declaração de estoque atualizado.
- Limites por residente: 64 células de visita, 16 locais de risco, 64 fontes, um objetivo. Evicção determinística do registro mais antigo quando atingir limites. Busca de caminho continua limitada às regiões ativas, térreo e margem de 128 pixels ao redor da base, com até três tentativas de rota de exploração e 160 expansões de cada busca. R7b amplia cobertura do perímetro, não implementa viagem mundial.
- HUD comunitário do NPC selecionado mostra Visit./Fontes/Riscos. A demonstração isolada destaca fontes e riscos observados; no jogo normal não existe ainda um mapa compartilhado de exploração nem transmissão de conhecimento entre NPCs.

## Persistência

Schema 27 envolve integralmente o schema 26, com registros canônicos de memória (ID, tipo, posição, valor, máscara de itens, timestamp de 64 bits). Valida referência de NPC e fonte conhecida, posição estática original de recipiente, base de objetivo, intervalo temporal, limites, ordem e duplicatas. Digest e tamanho são validados antes da restauração. A fonte pode ter mudado de conteúdo desde a observação; a restauração não consulta estoque atual para invalidar informação legítima antiga. Saves legados carregam sem inventar lembranças. NPCs mortos conservam memória inacessível ao trabalhador vivo; não há troca de IDs. Para rollback, preservar saves 27 e carregar backup anterior.

## Homologação

```bash
bash scripts/play_npc_c02c_r7b_demo_linux.sh
bash scripts/play_npc_c02c_r7b_demo_linux.sh --danger
```

Nos dois casos pressione F6, F7, F8. Aguarde o NPC explorar fisicamente; a fonte #3 inicia fora do campo de visão e só aparece marcada depois de observada. O painel conta áreas visitadas, fontes e riscos. No cenário --danger, uma ameaça de teste é introduzida apenas em ambiente isolado depois da descoberta; ela usa o controlador normal e registra risco ao ser percebida. F9 restaura a situação inicial, sem marcas; F4 interrompe novas tarefas.

```bash
bash scripts/accept_npc_c02c_r7b_linux.sh --play
```

O lançador executa aceites headless e abre o jogo normal, em XDG isolado. Sem instalação de software ou manipulação de saves reais.

## Evidências e limites

- Godot 4.8 stable oficial. Regressão completa: 82/82 scripts test_*.gd PASS (primeiro ciclo); a suíte de memória ampliada depois passou com 44 verificações, zero falhas. Suíte anterior de autonomia: 74/74. Casos: descoberta real de fonte inicialmente fora de visão, isolamento do conhecimento, memória persistente, rejeição atômica de dados incorretos, F5/F9, replay, ameaça, pausa, migração, múltiplos destinos externos, capacidade e expiração.
- Probes isolados: descoberta 10/10; perigo 11/11. Ambos os boots headless normais durante 120 frames passaram sem erros.
- Não executado: benchmark de grande escala com muitos residentes e exploração de regiões distantes fora da margem. Não se presume memória de mapa completa, partilha social de conhecimento, viagem entre regiões inativas ou planejamento de expedições. Valores DEV sujeitos à homologação posterior.
- Lançadores Linux: validação de sintaxe e importação PASS; execução real do aceite R7b: 15/15 suítes PASS, incluindo a suíte de memória de 44 verificações.

- **Homologação física R7b: PASS**. Proprietário confirmou em 21/12/2026: "Funciona! prossiga para a proxima etapa". Autorizou explicitamente a integração da PR #136 após os checks. Revisão testada: 91bec9218ba0b48fd1a194485ccac992c4cecbd5; mudança posterior apenas documental.
