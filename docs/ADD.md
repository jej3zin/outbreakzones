# ADD — Art Design Document

Revisão 1.0 | 07/12/2026 | Direção artística homologada; guias de produção propostos.

## 1. Identidade visual

2D top-down 3/4 com profundidade, pixel art 64×64 para sprites-base, atmosfera sombria, imersiva e coerente. Não usar perspectiva isométrica pura como câmera padrão. A estética evolui com a sociedade: normalidade habitada, tensão, colapso, abandono e reconstrução. Arte não pode ocultar informações essenciais para jogar.

## 2. Escala e câmera

Sprites-base de personagem 64×64; objetos maiores podem ocupar múltiplos blocos. Diferenciar tamanho da célula de sprite, footprint no chão, caixa de colisão e altura visual. Proposta inicial: testar tile de 64 px, pivô na base dos pés e viewport interna 640×360, com zoom ajustável. Essa resolução escala por inteiro para 1280×720, 1920×1080, 2560×1440 e 3840×2160; personagem de 64 px corresponde a 192 px na escala 3× antes de zoom, portanto o enquadramento precisa de playtest. Não forçar proporção de tela nem ampliar sprites com interpolação borrada. Letterbox, expansão de área ou ajuste de UI são decisões a medir.

Depth: chão, sombras, objetos, entidades ordenadas por Y, elementos altos, teto e efeitos. Mesma orientação de perspectiva e ângulo de luz em assets; pivôs e pontos de contato consistentes. Telhado pode desaparecer ao entrar, com transição clara e sem alterar estado físico. Andares e subsolos devem ser legíveis.

## 3. Paleta e eras

| Era | Linguagem visual proposta |
|---|---|
| Civilização | cores naturais, iluminação funcional, comércio, mobiliário íntegro |
| Infecção | sinais de quarentena, menor atividade, luzes de emergência |
| Colapso | danos, incêndios localizados, interrupções de energia, abandono |
| Sobrevivência | desgaste, vegetação, barricadas, materiais reaproveitados |
| Reconstrução | reparos visíveis, agricultura, energia restaurada, marcas comunitárias |

Paleta final e identidade gráfica geral do jogo ainda pendentes. A [logo oficial do OzLauncher V1.0](OZLAUNCHER_LOGO.md), porém, foi homologada em 26/12/2026. Evitar filtro cinza constante, usar contraste de valor e cor para separar chão, elementos interativos, personagens e perigo. Não usar somente cor para indicar estado.

## 4. Sprites e animações

Oito direções de movimento. Pacote mínimo do personagem: idle e caminhar em todas as direções, com corrida e agachamento conforme marcos; demais ações: interação, esquiva, ataque, mira, recarga, uso de ferramentas, ferimento e morte. Espelhamento apenas se não inverter detalhes relevantes (mãos, equipamentos, textos). Proposta: 4–8 quadros por ciclo de movimento, ajustar por teste de leitura; não fixar taxa de quadros universal. Equipamento pode usar camadas sincronizadas; arte e lógica de hitbox desacopladas.

Cada asset possui ID, origem, autor, licença, versão, dimensão, pivô, frame layout, direção, footprint, categoria, dependências e preview. Convenção proposta: `categoria_nome_variante_direcao_acao.ext`, minúsculas ASCII. Fontes editáveis em OzAssets; export PNG/atlas para OzGame; sem cópias manuais divergentes. Importar nearest-neighbor em arte pixelada e verificar bordas de atlas. Testar cintilação subpixel, alinhamento e iluminação com câmera móvel.

## 5. Ambiente, estruturas e efeitos

Tiles: ruas, calçadas, pisos, vegetação, água, terreno, paredes, portas, janelas e telhados. Objetos: mobiliário, carros, iluminação, itens de ambiente, sinais e equipamentos. Edifícios: camadas de interior/exterior e estados íntegro, danificado, reparado/fortificado; ruína parcial quando suportada. Estruturas construíveis: barricadas, muros, torres, portões e infraestrutura, com variação por material e condição. Projetos fantasma devem mostrar validade/obstrução, sem depender apenas de verde/vermelho.

Ciclo dia/noite contínuo, sombras, iluminação local, lanterna, chuva, neblina, neve apropriada, fogo, sangue e partículas. Efeitos não devem reduzir a legibilidade nem a meta de performance. Implementar redução de flashes, intensidade de partículas, sombras e efeitos conforme opções; gore e intensidade final a definir.

## 6. Áudio

Áudio ambiente por região/era, passos por superfície, clima, ruídos de cidade, silêncio pós-colapso, infectados, combate, ferramentas, estruturas e interfaces. Áudio de gameplay é também informação de percepção; separar emissão de evento de ruído da reprodução sonora. Mixagem por barramentos (música, ambiente, efeitos, voz, UI); volume independente e legendas/indicadores quando aplicável. Música contextual, sem presença constante obrigatória. Formatos e compressão a validar (WAV fonte; Ogg Vorbis ou formato suportado para distribuição).

## 7. UI e launcher

HUD minimalista, escala e indicadores configuráveis; inventário, relógio, mapa opcional, diário, ações contextuais, painel comunitário e manutenção. Separar fonte de UI de arte de mundo para legibilidade. PT-BR/EN, textos localizáveis sem inserir strings permanentes nos sprites. OzLauncher tem identidade visual relacionada, mas interface de aplicativo desktop independente. Prototipar fluxo instalar → jogar → atualizar/recuperar; estados, botões e erros legíveis.

## 8. Ferramentas de produção

Godot, Aseprite ou LibreSprite, Blender para referências e objetos, Krita para conceito/texturas, Audacity para áudio, LMMS para música, VSCodium e Git. NEXUS utiliza ferramentas locais autorizadas por CLI/API sempre que possível, interface gráfica apenas quando necessário. Registrar versões e licenças; não pressupor instalação ou licença comercial do Aseprite.

## 9. Aceitação de assets

Revisão de perspectiva, escala, pivô, paleta, animação, colisão, transparência, licença, exportação, integração e custo. Validar no jogo em 720p/1080p/1440p/4K e em condições de dia/noite. Reprovar pixel borrado, sobreposição incorreta, efeito ilegível, licença desconhecida e asset sem fonte rastreável. A homologação final da identidade visual depende de amostras reais, não de imagens de referência externas.
