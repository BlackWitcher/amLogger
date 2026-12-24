# amLogger — IDE Installation

[Русский](INSTALL.md) | English

Back to [README](../README.en.md) | [Русский README](../README.md)

The `TamLogger` component can be installed on the Delphi and Lazarus component palettes. The distribution includes ready-to-use packages for both IDEs and a shared registration unit, `src/amLogger.Reg.pas`.

The registration unit is only needed by the IDE. Applications only use `src/amLogger.pas`.

## Files

| Path | Purpose |
|---|---|
| `src/amLogger.pas` | main logger unit and `TamLogger` component |
| `src/amLogger.Reg.pas` | registers `TamLogger` on the `amLogger` palette page |
| `src/amLogger.dcr` | Delphi icon resource (24×24, 32-bit bitmap with alpha) |
| `src/amLogger_icon.lrs` | Lazarus icon resource (24×24 PNG) |
| `assets/amLogger-512.png` | icon source image and preview |
| `packages/Delphi/dclAmLogger.dpk` | Delphi design-time package (`{$DESIGNONLY}`) |
| `packages/Lazarus/amLoggerPkg.lpk` | Lazarus package (RunAndDesignTime) |
| `packages/Lazarus/amLoggerPkg.pas` | helper file generated automatically by Lazarus; do not edit it manually |
| `scripts/build-packages.ps1` | builds the Delphi and Lazarus packages with zero-diagnostics validation |

After installation, the component appears on the **`amLogger`** palette page with its own icon. `TamLogger` is a non-visual component: you can drop it onto a form or create it in code with `TamLogger.Create(nil)`.

## Delphi

`packages/Delphi/dclAmLogger.dpk` contains the `amLogger` and `amLogger.Reg` units and is intended for IDE installation only.

1. Open `packages\Delphi\dclAmLogger.dpk` in Delphi (`File > Open...`).
2. In the Project Manager, right-click `dclAmLogger.bpl` and choose **Install**. If needed, run **Compile** first.
3. Make sure `dclAmLogger` is checked in `Component > Install Packages...` and that `TamLogger` is available on the `amLogger` palette page.
4. To use the logger in an application, add the `src` directory to the project's unit search path (`Project > Options > Delphi Compiler > Search path` for Win32 or Win64), or add `src\amLogger.pas` directly to the project. The design-time package is not added to applications as a runtime dependency.

Uninstall: open `Component > Install Packages...`, select `dclAmLogger`, and click **Remove**.

## Lazarus

`packages/Lazarus/amLoggerPkg.lpk` has type **RunAndDesignTime**: it can be installed into the IDE and required by projects. The package name is `amLoggerPkg` (different from the `amLogger` unit name so Lazarus does not generate a conflicting helper unit). The package requires `FCL` and `LCLBase` (the icon resource is registered through `LResources`).

1. Open `packages/Lazarus/amLoggerPkg.lpk` via `Package > Open Package File (.lpk)...`.
2. Click **Compile** (optional), then **Use > Install**.
3. Confirm the Lazarus IDE rebuild and wait for it to restart.
4. After restart, the `TamLogger` component appears on the **`amLogger`** palette page.
5. To use it in a project, add the package as a requirement: in the Project Inspector choose **Add > New Requirement** and select `amLoggerPkg`. Alternatively, add the `src` directory to `Other Unit Files` in the project options.

Uninstall: open `amLoggerPkg.lpk`, click **Use > Uninstall** (or remove the package via `Package > Manage Installed Packages...`), and rebuild the IDE.

## Verifying package builds

From the repository root:

```powershell
# All packages: Delphi dcc32, Delphi dcc64, Lazarus
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -All

# Delphi only or Lazarus only
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -Delphi
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -Lazarus
```

The script builds `dclAmLogger.dpk` with `dcc32` and `dcc64`, builds `amLoggerPkg.lpk` with `lazbuild`, and treats any compiler message `Error`, `Fatal`, `Warning`, `Hint`, `Note` from source files as a failure. Tool startup lines from `lazbuild` and `fpc.cfg` reading are filtered out. Build outputs are placed in `build\packages\`.
