# Releasing Sunder

[Sunder Forever](https://www.curseforge.com/wow/addons/sunder-forever) is CurseForge project **1798860**. The [repository](https://github.com/fawkstrot/sunder) targets WoW Forever **1.60.1**. Ordinary pushes run checks. Only the manual **Release Sunder** workflow can upload with the GitHub Actions secret.

See the [upload history](#upload-history) for file IDs, checksums and visibility, [CurseForge setup](CURSEFORGE.md) for the current download and [session context](CONTEXT.md) for installation and in-game checks. Never reuse a version already uploaded, including 0.9.11.

## One-time setup (completed; reference for recovery)

1. Create an empty GitHub repository, without an initial README/license/gitignore, to preserve this repository's history. Add its real URL as `origin`, push the existing branch, and make that branch the GitHub default. Set `githubRepository` in `release.json` to the actual `owner/repository`.
2. Enable GitHub Issues. Point CurseForge's Source and Issues links to the repository and its `/issues` page. Local issue forms and the pull-request template become available after pushing the default branch.
3. Create a GitHub Actions environment named `release`. Add a secret there named `CURSEFORGE_API_TOKEN`, using your CurseForge upload token. Never paste it into chat, commit it, or put it in command arguments. Optionally require a reviewer for this environment if your GitHub plan supports it.
4. Confirm actual supported clients in-game. The tested target is WoW Forever 1.60.1. `gameVersionNames` in `release.json` records that selection. During upload, the workflow queries CurseForge’s live game-version list to resolve the selected names to IDs. It fails on missing or ambiguous names; it never silently selects a newer, untested patch. Numeric IDs remain an optional override. Inherited TOC numbers do not establish Retail/Classic compatibility.
5. Keep CurseForge's separate repository/webhook auto-packaging disabled when using this workflow, so two systems cannot publish the same release.

## Track work

- Open an issue describing a bug or feature; use a small branch and a pull request for its implementation.
- Reference the issue in the PR; `Fixes #123` closes the issue when merged into the default branch. Label issues by feature and use a milestone for a planned release if helpful.
- Add meaningful player-facing changes under `# Unreleased` in `addon/Sunder/CHANGELOG.md`. Link relevant issue/PR numbers. Git commit messages provide implementation history; release notes are curated for players.
- Run `python tools/sunder.py test` and record real in-game checks separately. Automated CI also validates pull requests and builds installable artifacts.

## Cut a release

1. Check remote tags and existing drafts, then choose the next unused version. Move approved changes into `# <version> (YYYY-MM-DD)` under `# Unreleased` in the [changelog](../addon/Sunder/CHANGELOG.md). Update `addon/Sunder/Sunder.toc` and `compat/ROTBOTForever/ROTBOTForever.toc` together. Add the dated entry to `addon/Sunder/Sunder/Modules/NewsData.lua`. Update the ordered news labels in `tests/regression/work/test_entry_points.py` so the current entry opens first and prior releases stay available. Refresh the [README](../README.md), [packaged overview](../addon/Sunder/LATEST.md), [player guide](../addon/Sunder/README.md), [listing draft](CURSEFORGE_DESCRIPTION.md) and affected feature guides. Keep the database schema unchanged for a normal release.
2. Run `python tools/sunder.py test`, then `python tools/release.py prepare --tag v<version> --release-type alpha` (use the matching `beta` or `release` for those channels). Preparation does not upload anything. It rejects inconsistent versions or project IDs and extracts only that version's changelog section.
3. Inspect `dist/Sunder-<version>.zip` (only `Sunder/`) and `dist/Sunder-<version>-upgrade.zip` (Sunder plus metadata-only ROTBOTForever). Smoke-test the intended client: saved-data reload, slash commands, minimap, standalone settings, optional Ellesmere Edit UI, whisper/reply/history, item protection and bank sorting.
4. Commit the reviewed changes, merge to `master`, create an annotated `v<version>` tag on the release commit and push the branch and tag. Check that both remote refs resolve to the intended commit and that both **Check and package Sunder** runs succeed. Keep published tags fixed.
5. Run **Release Sunder** from `master` with the existing tag and matching **release_type**. Leave **publish_curseforge** off for the rehearsal. Confirm the upload step was skipped. Compare the draft notes to the extracted changelog, verify the clean ZIP against the manifest and compare every file in both ZIPs with the tag. For Alpha or Beta, check both draft and prerelease flags.
6. For the authorized upload, repeat the same inputs with **publish_curseforge** enabled. Leave numeric IDs empty and use `1.60.1` for the version name. The workflow packages a separate checkout of the tag, refreshes the GitHub draft and uploads only the clean ZIP with its notes and channel. Keep the GitHub draft unpublished unless separately requested.
7. Read the upload job log for the resolved game version and a positive CurseForge file ID. If the response is missing or uncertain, check the project’s files before any retry. Compare both final draft archives against the rehearsal. Check the direct file link signed out and record whether it offers a download. A successful upload alone cannot establish visibility.
8. Update [project status](CURSEFORGE.md), [upload history](#upload-history) and [context](CONTEXT.md) with the actual workflow runs, hashes, file ID, installation and remaining limits. Push the documentation receipt to `master` without moving the tag.

The release command uploads only from a clean working tree at the matching committed tag. Version tags such as `0.10.0-alpha.1` or `0.10.0-beta.1` are classified appropriately; ordinary versions are releases. Unknown prerelease suffixes are rejected. `-alpha.N` maps to CurseForge Alpha, `-beta.N`/`-rc.N` to Beta; a bare version maps to Release. GitHub draft/prerelease flags do not control CurseForge classification. The startup notice checks the numeric version first, then alpha, beta, release candidate and stable in that order. Numbered builds within one stage compare numerically. Restarting the same build or returning to an older one keeps the previous notice checkpoint.

The prior 0.9.11 was a full release because it had no prerelease suffix. Use a fresh numbered alpha tag for each upload. Keep the GitHub draft unpublished unless requested.

## Artifacts and migration

`dist/release-notes.md`, `curseforge-metadata.json` and `release-manifest.json` describe the release. The manifest records the clean ZIP’s SHA-256. Record the manual upgrade ZIP’s hash separately. Windows checkout line endings and ZIP metadata can differ from the Linux build. Use the verified workflow assets for distribution and compare their entries to the tagged files. Tests, artwork masters, tooling, private backups and account data are excluded.

The first-upgrade bundle is attached to GitHub for manual migration, not sent as the ordinary CurseForge artifact. Existing ROTBOT users must install the upgrade loader once and verify a successful Sunder login/logout before normal addon-manager updates. The clean ZIP cannot import legacy SavedVariables by itself. See [migration](MIGRATION.md).

## Current verification limits

The [upload history](#upload-history) records checks, draft status and file visibility separately. The project is unlisted and its default Files view hides Alpha builds. Only WoW Forever is tested. Retail and other Classic flavors remain unverified. Native behavior still needs the in-game smoke checks above.

API reference: [CurseForge Upload API](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api).

## Upload history

2026-11-16: **0.10.0-alpha.1** uploaded successfully as **Alpha**, CurseForge file **9652042**, Forever **1.60.1**, through [Release Sunder run 43922901392](https://github.com/fawkstrot/sunder/actions/runs/43922901392). GitHub release is a draft prerelease with checked ZIPs/manifest; it remains unpublished. CurseForge review/public visibility is not yet confirmed. Do not upload this version again. See CONTEXT.md for commit/checksum and native-validation limits.

2026-11-16: CurseForge accepted **0.10.0-alpha.2** as **Alpha** for WoW Forever **1.60.1**, file **9656593**. The [upload run](https://github.com/fawkstrot/sunder/actions/runs/43972843929) used the tagged commit b0c0f4b. Keep the GitHub prerelease in draft. Public visibility on CurseForge has not been independently confirmed.

2026-11-18: CurseForge accepted **0.10.0-alpha.3** as **Alpha** for WoW Forever **1.60.1**, file **9688726**, from tagged commit **e1ad414**. [Rehearsal](https://github.com/fawkstrot/sunder/actions/runs/44370166249), both branch/tag CI runs and the [upload run](https://github.com/fawkstrot/sunder/actions/runs/44370305724) succeeded. Clean and upgrade draft assets were verified byte-for-byte against tagged source; clean ZIP SHA256: `05714be4a5d7a8cfaa1373e6856dc466335c4e37c28f36cb7c9637dd93aec0bb`. GitHub remains a draft prerelease. CurseForge acceptance does not independently establish public visibility. Do not upload this version again.

2026-11-19: Preparing fresh **0.10.0-alpha.4** as Alpha for Forever **1.60.1**, authorized by the user. Local checks and curated release preparation passed. Rehearsal and upload receipts will be recorded after completion; alpha.3 remains immutable. GitHub stays a draft prerelease.

2026-11-19: CurseForge accepted **0.10.0-alpha.4** as **Alpha** for WoW Forever **1.60.1**, file **9703400**, from tagged commit **3d5bf75**. [Rehearsal](https://github.com/fawkstrot/sunder/actions/runs/44581365008), both branch/tag CI runs and [upload](https://github.com/fawkstrot/sunder/actions/runs/44581574216) succeeded. Clean and upgrade draft assets match tagged source byte-for-byte. Clean ZIP SHA256: `0eb73977a0ec9413a2845cea207bac2c077db022c47e1976d0ed4900024766f8`. GitHub remains a draft prerelease; CurseForge public approval/visibility is unconfirmed. Do not upload this version again.

2026-12-22 — CurseForge accepted **0.10.0-alpha.5** for WoW Forever **1.60.1** as **Alpha**, file **10519418**, from tagged commit `0dfb620`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/50998835043), [tag check](https://github.com/fawkstrot/sunder/actions/runs/50998832257), [draft rehearsal](https://github.com/fawkstrot/sunder/actions/runs/50998990974) and [upload](https://github.com/fawkstrot/sunder/actions/runs/50999189055) passed. The rehearsal skipped the upload. The final run uploaded the clean archive once. Both sets of GitHub draft assets matched the tag byte for byte and the [release notes](../addon/Sunder/CHANGELOG.md#0100-alpha5-2026-12-22) matched the published metadata. Keep the GitHub prerelease in draft. Never upload this version again.

- Clean ZIP SHA-256 `96c0cb613f9451aeb91193614adeae73635ae5188c0f5b0ea4aa4b3d045244c9`
- Manual upgrade ZIP SHA-256 `9b3b48d8bf52c373218648d64d274b9f561e86858c33773076e1668eb14f4370`

The [project](https://www.curseforge.com/wow/addons/sunder-forever) remains **Unlisted**. At 07:29 UTC, the signed-out [Alpha 5 file page](https://www.curseforge.com/wow/addons/sunder-forever/files/10519418) showed the Download link, file ID 10519418, Alpha channel and Forever 1.60.1. The default Files view hides alphas. Share the direct file link.

### 0.10.0-alpha.6 · 2026-12-22

CurseForge accepted [file 10532397](https://www.curseforge.com/wow/addons/sunder-forever/files/10532397) as **Alpha** for WoW Forever **1.60.1** at 18:57 UTC. [Tag v0.10.0-alpha.6](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.6) points to `0fc3a33`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/51141972217), [tag check](https://github.com/fawkstrot/sunder/actions/runs/51141972060), [rehearsal](https://github.com/fawkstrot/sunder/actions/runs/51142122187) and [upload](https://github.com/fawkstrot/sunder/actions/runs/51142331611) passed. The rehearsal skipped the upload. The second run sent only the clean ZIP, once. Keep the GitHub prerelease in draft and the tag fixed.

The [curated notes](../addon/Sunder/CHANGELOG.md#0100-alpha6-2026-12-22) matched the draft. Both archives matched the tagged files byte for byte. The final hashes matched the rehearsal, and the upload log identified the same clean archive. Use these hashes for distribution.

| Archive | Files | SHA-256 |
| --- | ---: | --- |
| `Sunder-0.10.0-alpha.6.zip` | 265 | `eaf88e4ed601ba9f6bb6dd7ab2dbc4a6bb019d51da4a97cef8fda761d420421f` |
| `Sunder-0.10.0-alpha.6-upgrade.zip` | 266 | `50408e97f1a363cc0f4509d01a542bba09a6c87885d24536b0791e55b145490c` |

After an initial 404, the signed-out file page offered **Download** for `Sunder-0.10.0-alpha.6.zip` at 19:05 UTC and showed the correct channel, game version and notes. See [CurseForge status](CURSEFORGE.md) for listing details and [context](CONTEXT.md) for the installed copy and outstanding client checks.

### 0.10.0-alpha.7 · 2026-12-24

CurseForge accepted [file 10588959](https://www.curseforge.com/wow/addons/sunder-forever/files/10588959) for WoW Forever **1.60.1** on the **Alpha** channel at 23:33 UTC. [Tag v0.10.0-alpha.7](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.7) points to `76377bd`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/51686730486) and [tag check](https://github.com/fawkstrot/sunder/actions/runs/51686728960) passed. The [rehearsal](https://github.com/fawkstrot/sunder/actions/runs/51686850757) skipped the upload. The [publication run](https://github.com/fawkstrot/sunder/actions/runs/51687004780) uploaded the clean ZIP once. Keep the GitHub prerelease in draft and the tag fixed.

Both sets of assets matched the tagged files byte for byte. The [release notes](../addon/Sunder/CHANGELOG.md#0100-alpha7-2026-12-24) matched the draft. Archive hashes matched the rehearsal, and the upload log confirmed the same clean ZIP hash.

| Archive | Files | SHA-256 |
| --- | ---: | --- |
| `Sunder-0.10.0-alpha.7.zip` | 286 | `f87b959759b9cf909984ece82064e5b7b920a915a0f37d79d2d7fb3fce65665c` |
| `Sunder-0.10.0-alpha.7-upgrade.zip` | 287 | `8f3cd743a176d6ec8b9c53d1e7619a48331fb2e7ab13219599337d800dddff4e` |

The signed-out file page first returned 404. At 23:37 UTC it offered **Download** and **Install Via App** for Alpha 7 and showed the correct version and notes. See [CurseForge status](CURSEFORGE.md) and [context](CONTEXT.md) for the installation and remaining in-game checks.

### 0.10.0-alpha.8 · 2026-12-25

CurseForge accepted [file 10594672](https://www.curseforge.com/wow/addons/sunder-forever/files/10594672) for WoW Forever **1.60.1** on the **Alpha** channel at 06:53 UTC. [Tag v0.10.0-alpha.8](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.8) points to `31f3d41`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/51742547061) and [tag check](https://github.com/fawkstrot/sunder/actions/runs/51742547164) passed. The [rehearsal](https://github.com/fawkstrot/sunder/actions/runs/51742652862) skipped the upload. The [publication run](https://github.com/fawkstrot/sunder/actions/runs/51742809047) uploaded the clean ZIP once. The GitHub prerelease remains a draft.

Both archives matched the tagged files byte for byte. The [release notes](../addon/Sunder/CHANGELOG.md#0100-alpha8-2026-12-25) matched the draft. The rehearsal and publication produced identical archives and manifests. The upload log confirmed the clean ZIP hash.

| Archive | Files | SHA-256 |
| --- | ---: | --- |
| `Sunder-0.10.0-alpha.8.zip` | 286 | `ce674ed083fdc905a1b0c8204ccd996608de3e0cfef18b5befb589f0916bcd88` |
| `Sunder-0.10.0-alpha.8-upgrade.zip` | 287 | `3fd6806126d6978393f7e3dfe9666eef286c26893744298062d52b036c353f63` |

The signed-out browser initially showed 404. At 06:57 UTC the file page offered **Download** and **Install Via App** for Alpha 8 and showed the correct version and notes. See [CurseForge status](CURSEFORGE.md) and [context](CONTEXT.md) for the local installation and remaining in-game checks.

### 0.10.0-alpha.9 · Tagged only on 2026-12-26

[Tag v0.10.0-alpha.9](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.9) stays at `fc2d8aa`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/51899856508) and [tag check](https://github.com/fawkstrot/sunder/actions/runs/51899856217) failed because the composer test used the wrong filename case for `utils.lua`. A local installation passed on Windows. No release workflow ran for this tag and no file went to CurseForge. Use the next Alpha for these changes.

### 0.10.0-alpha.10 · 2026-12-26

CurseForge accepted [file 10615679](https://www.curseforge.com/wow/addons/sunder-forever/files/10615679) on the **Alpha** channel for WoW Forever **1.60.1**. [Tag v0.10.0-alpha.10](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.10) points to `b69b126`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/51900976788) and [tag check](https://github.com/fawkstrot/sunder/actions/runs/51900976728) passed. The [rehearsal](https://github.com/fawkstrot/sunder/actions/runs/51901073385) skipped upload. The [publication run](https://github.com/fawkstrot/sunder/actions/runs/51901201549) uploaded the clean package once. The GitHub prerelease remains a draft.

Both GitHub archives matched all tagged package files. The draft used the [curated notes](../addon/Sunder/CHANGELOG.md#0100-alpha10-2026-12-26). The release manifest, notes and both archives matched the rehearsal. The upload log confirmed the clean ZIP hash. The Windows install matched both archives after normalizing line endings in 73 files.

| Archive | Files | SHA-256 |
| --- | ---: | --- |
| `Sunder-0.10.0-alpha.10.zip` | 297 | `87144a7105bddb8afeca9148775cd7cbcc20112aecbf24da624eace4b002ca3e` |
| `Sunder-0.10.0-alpha.10-upgrade.zip` | 298 | `ef3d74f58d78ff1126c664196033edf36a9d04361edb26815ccba88e50ab3249` |

The signed-out file page initially returned 404. At 05:20 UTC on December 26, 2026, it showed **Download** and **Install Via App** for `Sunder-0.10.0-alpha.10.zip`, the Alpha channel, Forever 1.60.1 and the release notes. See [project status](CURSEFORGE.md) and [context](CONTEXT.md) for the local installation and remaining checks.

### 0.10.0-alpha.11 · 2026-12-27

CurseForge accepted [file 10638194](https://www.curseforge.com/wow/addons/sunder-forever/files/10638194) on the **Alpha** channel for WoW Forever **1.60.1**. [Tag v0.10.0-alpha.11](https://github.com/fawkstrot/sunder/tree/v0.10.0-alpha.11) points to `0bd9703`. The [master check](https://github.com/fawkstrot/sunder/actions/runs/52031553474), [tag check](https://github.com/fawkstrot/sunder/actions/runs/52031647262), [rehearsal](https://github.com/fawkstrot/sunder/actions/runs/52031751688) and [publication run](https://github.com/fawkstrot/sunder/actions/runs/52031925990) passed. The rehearsal skipped upload. The second run sent the clean ZIP once. GitHub retains the draft prerelease.

Both sets of assets matched the tagged source file by file. The [release notes](../addon/Sunder/CHANGELOG.md#0100-alpha11-2026-12-27), manifest and both archives matched the rehearsal. The upload log identified the same clean ZIP and resolved 1.60.1. The verified Windows installation differs from the tagged package only in line endings in 72 files.

| Archive | Files | SHA-256 |
| --- | ---: | --- |
| `Sunder-0.10.0-alpha.11.zip` | 299 | `837866bc3cd9744719a999df670d4ab80a837d580522ca899b96ea535a3abf40` |
| `Sunder-0.10.0-alpha.11-upgrade.zip` | 300 | `7ca59f2add13bd47a961dd7c6582372dac8e8de68dba7161fc5b80c38e8e5771` |

The signed-out page initially returned 404. At 00:42 UTC on December 27, 2026, it showed **Download** and **Install Via App** for `Sunder-0.10.0-alpha.11.zip`, the Alpha channel, Forever 1.60.1 and the release notes. See [project status](CURSEFORGE.md) and [the installation record](CONTEXT.md).
