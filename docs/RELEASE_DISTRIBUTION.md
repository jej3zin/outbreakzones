# Release distribution policy (owner approved 2026-12-08)

Every public release must include OzGame and OzLauncher for Linux and Windows x86_64. Source archives alone are not a homologated release.

Required gates:
- Build both applications from the exact release revision using locked toolchains.
- Run existing core, native export, graphics, lifecycle, launcher and signature contract checks; reject failed, skipped or cancelled required jobs.
- Package game executable with its PCK, and launcher with its required runtime instructions. Generate SHA-256 checksums and verify downloaded packages.
- Validate native runtime on each target; do not confuse cross-compilation with runtime validation.
- Publish only after all mandatory checks pass, using a draft release until assets are attached and verified. Restrict release write permission to the publication job.
- Preserve existing tags and release assets; do not silently replace binaries or move tags.
- Production signing and third-party notices remain subject to the existing Foundation release boundary. Checksums are not signatures.

## Existing release v0.1.0
The published release has no attached application assets. Existing CI uploads developer artifacts with a 14-day retention period, not release assets. Repair must build from the exact v0.1.0 tag and verify the gates above; if the tagged source cannot satisfy them, issue a new corrective version rather than retagging.

## Implementation acceptance
Four independently downloadable packages (game and launcher on Linux and Windows), checksums, exact revision provenance, no publication after failed validation, and an explicit recovery procedure. Portable packages are acceptable as an initial distribution format only with documented native dependencies; installers require separate validation.

## Production configuration and recovery
Create the protected GitHub environment production-release, restrict deployment to release tags, and configure owner review if supported. Set OZ_RELEASE_APPROVED_SHA only to the full exact validated tag commit. Set OZ_DISTRIBUTION_CLEARED_SHA to that same commit only after documented license obligations, actual target runtime acceptance and production signing policy are satisfied. The variables are manual attestations, not automatic proof of these conditions. Do not set them for the PR merge-test revision. Existing public releases are deliberately rejected by this workflow. A failed draft upload may leave partial assets; inspect and clean only the draft with owner authorization before retrying. Never move v0.1.0. A corrective v0.1.1 tag requires synchronized product versions and validation of the final revision. No production signing or license clearance is claimed by CI.

## Foundation v0.1.1 — exact-build signing handoff

The package job now includes the two platform notice-review ZIPs and MPL source-review ZIP from the same CI run in the signed inventory. These are review evidence, not automatic license clearance. Before production, review the actual distributed components, notices and source obligations; do not set clearance if the candidates are incomplete. The owner must also approve actual Linux and Windows runtime acceptance.

After merging and validating the final revision, create the protected production-release environment and restrict it to release tags. Set OZ_RELEASE_APPROVED_SHA and, only after documented distribution clearance, OZ_DISTRIBUTION_CLEARED_SHA to the exact tag commit. Create the v0.1.1 tag once. Download the resulting tag run's OZ-release-assets artifact (not PR or another build). Check its SHA256SUMS.txt against all seven payload files. Use a separately protected Ed25519 private key under the owner's control, outside the repository. Never paste the private key into GitHub or chat. If the publication job initially fails because the signature is absent, rerun only the failed publish job after providing the signature, while the same artifact is still available. Do not rerun the entire build: archive bytes may change.

```sh
sha256sum -c SHA256SUMS.txt
openssl pkeyutl -sign -rawin -inkey /path/to/owner-private.pem -in SHA256SUMS.txt -out SHA256SUMS.sig
openssl pkey -in /path/to/owner-private.pem -pubout -out RELEASE-PUBLIC.pem
openssl pkeyutl -verify -pubin -inkey RELEASE-PUBLIC.pem -rawin -in SHA256SUMS.txt -sigfile SHA256SUMS.sig
base64 -w0 SHA256SUMS.sig
```

Set environment variables OZ_RELEASE_PUBLIC_KEY_PEM (public PEM contents only) and OZ_RELEASE_SIGNATURE_B64 (base64 signature only). The publish job verifies the detached signature before creating a draft, attaches all files and verifies downloaded bytes before making it public. Publish the trusted public key fingerprint through an independently trusted channel; a key bundled with a release alone does not establish identity. This detached archive signature is separate from the per-platform offline manifest proof; it is not OS-native signing or updater integration.

No production private key, production signature or legal clearance has been generated by CI. The workflow does not automatically repair an existing published release. Preserve the original tag and use v0.1.1 only after all required gates.

## World v0.2.0 candidate — R10

World packaging uses exact-run World preview (including native World save and launcher lifecycle checks on Linux/Windows), not the Foundation-only export manifest. Four outer archives plus three notice/source review ZIPs remain the release inventory; game archives preserve all five original preview files and add INSTALL.txt, LICENSE and REVISION.txt. The SHA256SUMS.txt inside each game archive is not replaced. The user must verify the signed outer inventory with an independently trusted key, then inner checksums before manual installation. This is still portable manual distribution, not an installer or authenticated launcher updater. Foundation v0.1.1 tag and its original artifact are unchanged. The R10 candidate metadata is 0.2.0 on an isolated branch, not a published release. Tag check prevents an incompatible tag using these builds. The Foundation-specific per-platform signature proof remains historical; this pipeline uses the separate detached signature on the complete outer inventory. Do not set release clearance without local acceptance, review of notices and source obligations, and owner-controlled signing of the exact tag run. No key, tag or release generated by R10.

## Exceção de homologação Windows — R17 (aprovada em 14/12/2026)

A decisão OZ-D22 substitui exclusivamente a exigência de homologação gráfica manual Windows como bloqueio para a distribuição experimental. Continuam obrigatórios os builds e testes automatizados nativos Windows, a homologação real Linux, a revisão de licenças, os checksums, a assinatura e a aprovação explícita de integração/publicação. As notas de release e instruções de download devem distinguir Linux homologado de Windows experimental, sem afirmar equivalência de validação gráfica. Não autoriza alterar tags existentes nem assinar artefatos de PR. O pacote Foundation original deve receber aceite Linux próprio. Referência: PR #41, comentário 7714774525.

## Outbreak 0.3.0 — RC5 R2

Candidata com metadados de versão 0.3.0 sincronizados (7 valores), sem mudança de gameplay ou dependências. O workflow de distribuição mantém todos os gates anteriores, adiciona Outbreak native preview obrigatório e baixa os artefatos OUTBREAK-DEV da mesma revisão. package_release.py --outbreak preserva cinco arquivos verificados de jogo, acrescenta instruções dos três modos, licença e proveniência; os quatro pacotes e três arquivos de revisão de licenças continuam no inventário externo. --world e formato Foundation históricos continuam disponíveis no script, mutuamente exclusivos de --outbreak. verify_outbreak_version.py rejeita inconsistência e tag diferente de v0.3.0; publish também exige tag exata. Nenhuma alteração nos gates de aprovação, clearance ou assinatura do inventário; PR nunca publica. Windows GUI experimental conforme OZ-D22. Linux precisa de aceite do candidato final antes da publicação. Instruções de artefatos DEV não são assinaturas individuais. Revisão real dos avisos e fontes, aprovação, smoke final, pós-merge e assinatura do run da tag ainda pendentes. Não assinar SHA sintético de PR. Tags existentes preservadas.


## Survival 0.4.0 — candidata DEV

Sete metadados sincronizados em 0.4.0; --survival adiciona instruções dos quatro modos, slot survival-dev, F5/F9 separado e alternativa Linux/NVIDIA sem VSync, mantendo limite 60 FPS. O pipeline mantém o preview nativo Outbreak/Survival e demais gates, verifica versão e tag v0.4.0, preserva os cinco arquivos internos de jogo e quatro pacotes externos mais três arquivos de revisão. Não muda aprovação SHA, clearance, assinatura, ambiente protegido ou inventário. Windows experimental conforme OZ-D22; Linux depende do aceite do build final. Sem autorização para assinar PR ou substituir tags. A versão é um recorte DEV: equipamentos, crafting, distribuição dinâmica de recursos e configurações/backup completos não homologados; critérios do roadmap permanecem registrados.

## Shelter 0.5.0 — candidata H07c

Os sete metadados sincronizados em 0.5.0 e o verificador de tag exata bloqueiam versões divergentes. O job package baixa os previews Shelter e Outbreak dos **mesmos run e SHA**, checa que os binários são idênticos e mantém os inventários separados em cada pacote de jogo: `shelter/` (seis arquivos, identidade de modo) e `other-modes/` (cinco arquivos). Isso duplica a distribuição dos dois binários por plataforma para simplificar e tornar verificável cada instalação, sem duplicar o runtime de uma única instância. O pacote Launcher preserva manifesto, hashes e lockfiles. Continuam quatro pacotes externos, três arquivos de licença e o manifesto assinado. O job publish continua protegido por revisão, SHA, clearance, assinatura e tag exata. Nenhuma chave/variável/tag/release criada nesta candidata. Ver [aceite e detalhes](SHELTER_RC_0_5_0.md).

## Shelter 0.5.0 — standalone notice hardening

Each portable archive now carries the same-run platform notice ZIP, corresponding MPL source ZIP and a recipient-facing THIRD-PARTY-NOTICES.txt outside strict runtime inventories. The outer signed inventory still includes all seven payloads. The source archive gate excludes `Legacy/` (historical assets not cleared for redistribution); Git history remains untouched. Confirm actual GitHub-generated source archives before production. Conservative dependency evidence is not legal clearance; owner review of actual distributed assets and obligations, final Linux runtime acceptance and exact-tag offline signature remain mandatory.
