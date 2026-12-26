# OzGame — V1.1 Interface / Contextos sociais R1

Reformulação industrial do conteúdo anteriormente exibido como texto de depuração. Native Control sobre o HUD existente, proporcional ao viewport lógico 640×360. Sem pausa do mundo, sem capturar mouse/foco e sem executar comandos na apresentação. As seleções e ações continuam pelas teclas homologadas; não há botões que movimentem o cursor de construção ou emitam ações artificiais.

## Contextos

- **F6 Comunidade**: painéis laterais separam território (base atual, dimensão, limites, previsão de expansão), estoque (item selecionado e quantidades reais da carga/base), autonomia (estado, reparo, coleta, cargas), cultivo (sementes/água, alvo, permissões) e civil/ordem selecionados (saúde, vínculo, situação, exploração e relatos já expostos, expedição/carga, estado da ordem). Preserva centro do terreno para posicionar o cursor. Resultado confirmado ou recusado tem faixa própria e mantém duração existente.
- **E Conversa**: identidade DEV do civil selecionado, saúde/ferimento observáveis, opções atuais de convite ou acompanhamento, status e resposta da autoridade existente. Tab troca o alvo quando possível; E fecha. Não inventa diálogos, personalidade, identidade canônica ou condições aceitas.
- **F2 Grupo**: até quatro acompanhantes reais, vida, condição/hemorragia, separação, situação e resposta da ordem coletiva. Ações teclado 2/3/4/6 (seguir/aguardar/base/reagrupar). Nenhuma ordem de NPC muda por exibir o painel.
- F1 permite alternar para a exibição diagnóstica anterior; se um detalhe longo exceder o espaço do painel compacto, o diagnóstico completo permanece disponível. O ajuste Mostrar HUD não impede acesso a interfaces essenciais de comunidade/grupo/conversa. Perfis legacy, benchmarks e fixtures mantidos.

A projeção de comunidade compartilha as mesmas linhas da apresentação anterior quando necessário; a de grupo compartilha o formatador read-only para F1 e o painel. O domínio continua responsável por alcance, recrutamento, tarefas, estoques, autonomia, construção, agricultura e respostas. Nenhum esquema de checkpoint ou algoritmo de IA foi alterado.

## Aceite

`GODOT_BIN=/caminho/godot bash scripts/accept_industrial_hud_linux.sh --play` (ambiente XDG isolado) ou a aceitação cumulativa de menu. F6, B, 7/8/9, F7/F8, F10/F11/F12, E, Tab, 1/2/3/4/5, F2, F1. Conferir mundo ativo, cursor de cultivo, limites, conteúdo de estoque, ordens e recusas. Testes headless verificam projeções e preservação das ações; aparência em tela real e layout 1080p aguardam homologação. Sem merge/release automático.
