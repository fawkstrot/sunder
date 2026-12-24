# CurseForge project setup

[Download Sunder 0.10.0-alpha.7 for WoW Forever 1.60.1](https://www.curseforge.com/wow/addons/sunder-forever/files/10588959). CurseForge file **10588959** comes from commit `76377bd`. The [project](https://www.curseforge.com/wow/addons/sunder-forever) is **Unlisted**. In **Files**, enable **Show alpha files** to include prereleases. See [release history](RELEASING.md#upload-history) for checksums and workflow runs.

Share the direct file link above. On December 24, 2026, the signed-out page returned 404 shortly after upload. At 23:37 UTC it showed **Download**, **Install Via App**, the Alpha channel, Forever 1.60.1 and the release notes for `Sunder-0.10.0-alpha.7.zip`.

## Project checklist

1. Use existing project **1798860** in the Authors dashboard. Do not create a duplicate.
2. The listing is named **Sunder Forever**; runtime/repository branding remains **Sunder**. Suggested short summary: **Smooth chat, unified Whispers, item protection, and modular quality-of-life tools.**
3. Upload `assets/branding/Sunder-project-icon.png` (512×512 PNG). It satisfies the published minimum 400×400 project-icon guidance.
4. Use categories that describe shipped features. On December 22 the [public listing](https://www.curseforge.com/wow/addons/sunder-forever) showed **All Rights Reserved**. The [repository](../LICENSE) and [packaged license](../addon/Sunder/LICENSE) say **MIT**. The release did not change that field. Confirm the intended project label with the owner before editing it. Preserve the bundled notices.
5. Review the [listing draft](CURSEFORGE_DESCRIPTION.md) against the tagged build before updating the public description. The release workflow updates file notes only. Use verified in-game screenshots cleared of private information.
6. Source: `https://github.com/fawkstrot/sunder`. External issues: `https://github.com/fawkstrot/sunder/issues` (saved). Leave CurseForge issue tags/templates empty; GitHub owns them.
7. Target **WoW Forever 1.60.1**. The manual GitHub workflow resolves that selected name against the live CurseForge version API. Use a new version for each upload. Only add client tags after direct validation.
8. Project ID **1798860** is configured for release automation. The repository currently uses its own packaging tool; CurseForge Automatic Packaging must remain disabled because GitHub Actions already builds and uploads the package. Do not upload the entire Git repository as an addon ZIP.

For existing ROTBOT installations, provide the separate manual upgrade bundle and migration instructions through the first transition. The ordinary clean ZIP contains only Sunder; it cannot load an old SavedVariables file by itself. Subsequent addon-manager updates work from Sunder's own database.

## Release inputs and local builds

`tools/sunder.py package` takes the version from the working TOC. Local ZIPs can contain **Unreleased** changes under the last upload's filename. Use the tagged source and verified draft assets to identify a published build.

- Runtime and TOC: `addon/Sunder/`.
- Project icon: `assets/branding/Sunder-project-icon.png`.
- Description: `docs/CURSEFORGE_DESCRIPTION.md`.
- Clean release ZIP: `dist/Sunder-<version>.zip`.
- First-upgrade bundle: `dist/Sunder-<version>-upgrade.zip`.
- Checks/build artifacts: `.github/workflows/ci.yml`.
- Manual tagged releases: `.github/workflows/release.yml`.
- Canonical release notes: `addon/Sunder/CHANGELOG.md`.
- Project and supported-version configuration: `release.json`.

## Reference

[Creating and submitting a project](https://support.curseforge.com/support/solutions/articles/9000197241), [submission guidance and icon dimensions](https://support.curseforge.com/support/solutions/articles/9000199552), [file types and approval](https://support.curseforge.com/support/solutions/articles/9000197242-file-types-and-additional-fields), and [ZIP structure troubleshooting](https://support.curseforge.com/support/solutions/articles/9000196615).

Review the project settings before changing the listing. Preserve its existing visibility unless the owner requests a change.

## Alpha channel

Choose a fresh numbered alpha and select **alpha** in **Release Sunder**. The uploader classified the bare 0.9.11 version as Release. Keep the GitHub draft private until publication is requested. The [upload history](RELEASING.md#upload-history) records each alpha.

### First alpha upload

2026-11-16: **0.10.0-alpha.1** uploaded successfully as **Alpha**, CurseForge file **9652042**, Forever **1.60.1**, through [Release Sunder run 43922901392](https://github.com/fawkstrot/sunder/actions/runs/43922901392). GitHub release is a draft prerelease with checked ZIPs/manifest; it remains unpublished. CurseForge review/public visibility is not yet confirmed. Do not upload this version again. See CONTEXT.md for commit/checksum and native-validation limits.
