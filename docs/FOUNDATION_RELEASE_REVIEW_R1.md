# Foundation RC2 — revisão de liberação R1

## Evidência de origem
Base de código e artefatos DEV: b3a31f98a2f582ff08ea424f48fee1a7ff610c64. Artefato de inventário 16184955388, run 48096413948; ZIP CRC verificado (918 entradas). O relatório confirmou oito arquivos .crate com SHA-256 correto, seis com candidatos upstream, dois sem candidatos e zero erros de coleta.

- libappindicator-sys 0.10.0: arquivo .crate 0b76d3d67eb285f611b14654cd097f52eb7e83acc2b59913147f8ac695b61149; manifesto publicado sem repository. Revisão registrada d9cfa26a20f9f1f91869d0253acd7d5adeda9999 encontrada em https://github.com/tauri-apps/libappindicator-rs/tree/d9cfa26a20f9f1f91869d0253acd7d5adeda9999. Manifesto sys/Cargo.toml confirma nome, versão e Apache-2.0 OR MIT; blobs LICENSE-APACHE 16fe87b06e802f094b3fbb0894b137bca2b16ef1 e LICENSE-MIT 50e79e21ccd1454f00695108ae01eaff9569689a. A coleta agora permite apenas essa associação exata revisada e revalida o manifesto remoto; a CI ainda deve comprovar a coleta.
- selectors 0.41.0: arquivo .crate 8322aebea94a6cc288ff884e8a49bdbceef60206c400c6c46d22e62fc4fd91a6; revisão https://github.com/servo/stylo/tree/34d25f741765a0bdb894f8271852e633299352d8, manifesto selectors/Cargo.toml confirma MPL-2.0. Árvore integral sem licença MPL na raiz ou no pacote selectors; não reutilizar licenças MIT de outros crates. Referência oficial https://www.mozilla.org/MPL/2.0/ e fonte exata https://static.crates.io/crates/selectors/selectors-0.41.0.crate. Incluir texto MPL, preservação de avisos e disponibilização das fontes correspondentes na distribuição; revisar obrigações antes da release. A ausência de candidato não é ausência de declaração de licença.

## Homologação
Artefatos DEV da base (não release):
- Linux jogo: https://github.com/jej3zin/outbreakzones/actions/runs/48096414051/artifacts/16185150483
- Linux launcher: https://github.com/jej3zin/outbreakzones/actions/runs/48096414061/artifacts/16188049871
- Windows jogo: https://github.com/jej3zin/outbreakzones/actions/runs/48096414051/artifacts/16184179185
- Windows launcher: https://github.com/jej3zin/outbreakzones/actions/runs/48096414061/artifacts/16184596770

Validar checksum de cada ZIP extraído antes de executar. Usar perfil isolado, não substituir versão existente. Verificar movimentação, corrida, agachamento, colisão, zoom, oclusão, relógio, bloqueio de segundo launcher, impedimento de fechar com jogo ativo, confirmação/cancelamento de parada forçada, saída normal e reinício. Registrar sistema, GPU, revisão, resultados e erros. CI gráfica Linux software não substitui GPU real nem Windows gráfico.

## Gates
A tentativa cancelada do job Linux foi reexecutada (run 48096466723). Não confundir CI com homologação. Ainda exigidos: revisão da coletânea de avisos completa (Rust/npm/Godot/runtime nativo), política de distribuição e assinatura de produção aprovadas, validação local, revisão final e merge explícito. Nenhuma chave privada no repositório. Nenhum binário foi alterado nesta revisão de auditoria; os artefatos DEV antigos são da base, não da nova revisão. Nenhum release publicado. World permanece pausado.
