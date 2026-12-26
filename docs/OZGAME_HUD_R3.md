# OzGame — V1.1 Interface, HUD Industrial R3

**Direção artística aprovada pelo proprietário em 26/12/2026.** Referência: [HUD de sobrevivência em pixel art.png](https://chatgpt.com/library?file_id=libfile_ae4a822c9058819191fb3826e79dd10a&account_id=personal). A aprovação do conceito não equivale à homologação do binário.

## Recorte de implementação

- HUD nativo Godot, painel carvão, bordas angulares, texto marfim, indicadores funcionais. Calendário e clima no topo central, sobrevivência à esquerda, atalhos 1–3 no centro inferior, arma à direita.
- Survival e Shelter DEV em execução gráfica normal iniciam em tela cheia. `--windowed` antes de `--` mantém janela. Foundation, World, Outbreak sem Survival, benchmarks e fixtures mantêm o comportamento anterior. Opções persistentes de vídeo e escalonamento independente da resolução base ficam para uma etapa própria.
- Leituras da mesma autoridade de jogo e ciclos de apresentação de 10 Hz; sem alteração de simulação, zoom, ações ou schema. Habilita redrawing somente quando os valores mudam. Fome/sede representam necessidade acumulada (0 é saciado), energia/resistência/sanidade representam reservas.
- Atalhos mostram o estoque real (comida agrega variantes consumíveis no Shelter). Ações de teclado originais mantidas. F1 alterna o diagnóstico anterior; conversas, grupos e comunidade ainda usam seus painéis textuais originais. Avisos transitórios; morte e sono recebem indicação dedicada.
- Contrato de apresentação de armas aceita arma branca com durabilidade e arma de fogo com munição atual/reserva e durabilidade. O combate DEV ainda não fornece equipamento, portanto exibe Desarmado, sem munição ou durabilidade fictícias. Integração do inventário de armas é pendência independente.
- `--oz-legacy-hud` depois de `--` recupera interface anterior sem alteração de saves. `--oz-hud-test` habilita apresentação em headless exclusivamente para teste.
- Não há menu principal novo, mapa, inventário completo, opções persistentes nem mudança de release.

## Aceite

`GODOT_BIN=/caminho/godot bash scripts/accept_industrial_hud_linux.sh --play` (dados XDG temporários, sem alterar saves do jogador). Conferir fullscreen 1920×1080, leitura do calendário, coleta G e consumo 1–3, dano e bandagem, F1, F2, F6, E, F5/F9, sono e interface em modo janela. Testar DPI/resoluções e desempenho antes de homologar. A arte é uma referência, não um bitmap colado ao jogo.

Testes headless Godot 4.8 no snapshot recuperado da main `4768788`: contrato 18/18, integração 10/10, importação e smoke Shelter sem erros; 17/17 suítes de regressão C02c R7d passaram. CI usa Godot fixado no workflow. Renderização e fullscreen físicos pendentes; não afirmar paridade visual antes do aceite. Sem merge ou publicação automática.

### Refinamento tipográfico R3.1

Peso sintético moderado da fonte interna do Godot, texto marfim mais claro, sombra de um pixel lógico, algarismos maiores nas áreas críticas e ajuste de tamanho aos espaços disponíveis. Mantém a resolução lógica de 640 × 360, a escala inteira do cenário, a geometria dos painéis e os comandos. A fonte continua sendo rasterizada nessa resolução lógica; não é um HUD nativo 1080p. Validação gráfica pendente.
