# TrafficMonitor Skins

A collection of redesigned English floating-window skins for [TrafficMonitor](https://github.com/ryuXmetsu/TrafficMonitor).

The redesigned skins are numbered `ryuX_01` through `ryuX_23`.

[Browse previews, descriptions and downloads](skin_download_en.md)

Extract a package and copy the desired skin folder into the skins directory beside TrafficMonitor.exe. Restart TrafficMonitor and select the skin in its settings.

## Edit or regenerate the designs

The [design manifest](tools/skin-designs.json) contains palettes, layouts,
credits and plugin mappings. On Windows, run these commands from the repository
root to render packages and previews into an empty output directory.

```powershell
./tools/render-skins.ps1 -OutputDirectory ./artifacts/skin-build
./tools/validate-skins.ps1
```

The validation command checks the committed packages under `skins`. The
renderer writes new packages and previews for review before replacing the
catalog assets. English labels are drawn into the background artwork.

Original download filenames remain available as aliases for existing links.
Original creator credits are retained in the catalog and skin metadata.
