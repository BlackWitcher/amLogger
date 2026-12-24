# amLogger

[Русский](README.md) | English

`amLogger` (`src/amLogger.pas`) is the improved successor to my old logger, whose first version was written back in 2020.

It is a cross-platform, thread-safe file logger for Delphi and Free Pascal. The non-visual `TamLogger` component can write a log to a file, rotate it, clean old entries, and report errors without raising exceptions to the caller. Licensed under MIT ([LICENSE](LICENSE)).

## Features

- Writes logs in the selected encoding via `TEncoding`: UTF-8 (default, no BOM), UTF-16/UTF-32, and Windows code pages (Windows-1251, CP866, and others). BOM output is enabled by the `WriteBom` property.
- Accepts messages of any size and multiline text.
- Buffers entries and flushes them to the file immediately, on a timer, or when the buffer is full; the buffer size threshold is configured by the `BufferSize` property.
- Rotates files by size or time (hour, day, week starting Monday, month, or a custom interval), keeps the latest N files, and deletes archives by age or date.
- Safely cleans old entries inside a file: writes retained entries to a temporary file, replaces the main file, and can recover after a failure.
- Background writer and cleaner threads wait on `TEvent` instead of polling in a loop.
- Safe to use from multiple threads in one process. `OnLog` is called outside the critical section; the last-10-message history and error diagnostics are thread-safe.
- Public methods do not raise exceptions to the caller: error text, category, exception class, and counters are available through component properties.
- Ready for the Delphi and Lazarus designers: editable properties are published, no files or threads are created at design time, and initialization happens in `Loaded` when a form is loaded. INI is never read automatically: settings are loaded explicitly via `LoadConfig` from `ConfigFile` or `Logger.ini`.
- Flexible configuration: `FilenameTemplate` with date/time/application tokens, toggleable `ThreadID` output (`WriteThreadId`), safe `Stop`/`IsActive`, and proper buffer flushing when an active logger is freed.
- Has no dependency on the Windows API, VCL/LCL, or `MessageBox`.

## Supported environments

- Delphi Studio 37.0: `dcc32` (Win32), `dcc64` (Win64).
- FPC 3.2.2 in `-Mdelphiunicode` mode: Windows `x86_64-win64`, Linux `x86_64-linux`.
- The module, examples, and packages build with no compiler messages `Error`, `Fatal`, `Warning`, `Hint`, `Note`.

## IDE installation

The component is installed on the `amLogger` palette page with its own icon:

- Delphi — design-time package `packages/Delphi/dclAmLogger.dpk` (icon resource `src/amLogger.dcr`);
- Lazarus — package `packages/Lazarus/amLoggerPkg.lpk` (icon resource `src/amLogger_icon.lrs`, `LCLBase` dependency).

For step-by-step instructions, see [docs/INSTALL.en.md](docs/INSTALL.en.md) ([Russian](docs/INSTALL.md)). The registration unit is `src/amLogger.Reg.pas`.

## Quick start

Minimal example: create a logger, set the log file, write messages, and check diagnostics.

```pascal
program QuickStart;

{$IFDEF FPC}{$mode delphiunicode}{$H+}{$ENDIF}

uses
  SysUtils, amLogger;

var
  Logger: TamLogger;
begin
  Logger := TamLogger.Create(nil); // default values; INI is loaded only explicitly via LoadConfig
  try
    // SaveInterval = 0: every entry is flushed to the file immediately.
    Logger.SaveInterval := 0;

    // The method does not raise an exception; it returns False on error.
    if not Logger.SetLogFilename(ExtractFilePath(ParamStr(0)) + 'app.log') then
    begin
      WriteLn('Failed to open the log file [', TamLogErrorKindName[Logger.LastErrorKind],
        ']: ', Logger.LastError);
      if Logger.LastErrorException <> nil then
        WriteLn('  Exception class: ', Logger.LastErrorException.ClassName);
      Halt(1);
    end;

    Logger.Log('Application started', lsInfo);
    Logger.Log('Low disk space', lsWarning);
    Logger.Log('Fatal failure', lsCritical);
    Logger.Log('Plain message'); // lsNone status is omitted from the line

    Logger.Dump; // optional when SaveInterval = 0

    // Check diagnostics after writing.
    if Logger.LastErrorKind <> leNone then
      WriteLn('Log write error [', TamLogErrorKindName[Logger.LastErrorKind],
        ']: ', Logger.LastError);
  finally
    Logger.Free; // flushes the remaining buffer and stops threads
  end;
end.
```

`app.log` will contain lines like:

```text
2026-12-23 13:15:47:943, ThreadID:1716, [Info]: Application started
2026-12-23 13:15:47:943, ThreadID:1716, [Warning]: Low disk space
2026-12-23 13:15:47:944, ThreadID:1716, [Critical]: Fatal failure
2026-12-23 13:15:47:944, ThreadID:1716: Plain message
```

Logger methods do not raise exceptions to the caller: the result and error cause are available through `LastErrorKind`, `LastError`, `LastErrorException`, `FailCount`, and `DroppedCount`.

## Detailed guide

Detailed usage examples have been moved to a separate guide:

- [Руководство по использованию (русский)](docs/USAGE.md)
- [Usage guide (English)](docs/USAGE.en.md)

The guide covers the `OnLog` event, multithreading and worker thread shutdown, encoding and BOM, entry format and `WriteThreadId`, intervals, `BufferSize` and flushing, file rotation with examples (including negative values and disabling `RotationEnabled`), the `FilenameTemplate` log file name template, explicit INI configuration (`ConfigFile`/`LoadConfig`), properties and methods (`IsActive`, `Stop`, `CloneEncoding`), errors and diagnostics, cleaning old entries, designer behavior, and limitations.

## Examples and build

```powershell
# Build examples: FPC Windows, FPC Linux (WSL), Delphi dcc32, Delphi dcc64
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -All

# Individual example configurations
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Fpc
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Wsl
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-examples.ps1 -Delphi

# Build IDE packages (Delphi and Lazarus)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-packages.ps1 -All
```

Tool paths are not stored in the repository: `scripts/tools.ps1` contains placeholders, and actual paths are configured in a local copy, via the `AMLOGGER_FPC`, `AMLOGGER_DELPHI_ROOT`, `AMLOGGER_LAZBUILD`, and `AMLOGGER_WSL_DISTRO` environment variables, or via `PATH`. See `scripts/README.md` and `examples/README.md` for details.

## Structure

```
src/amLogger.pas                logger unit
src/amLogger.Reg.pas            IDE palette registration
src/amLogger.dcr                component icon for Delphi (24×24, 32-bit)
src/amLogger_icon.lrs           component icon for Lazarus (24×24 PNG)
assets/amLogger-512.png         icon source image
packages/Delphi/dclAmLogger.dpk Delphi design-time package
packages/Lazarus/amLoggerPkg.lpk Lazarus package
examples/ConsoleDemo/           console example (FPC and Delphi)
examples/VclDemo/               VCL example (Delphi)
scripts/tools.ps1                tool discovery from placeholders, environment variables, and PATH
scripts/build-examples.ps1      build examples
scripts/build-packages.ps1      build Delphi and Lazarus packages
.github/workflows/ci.yml        CI: FPC Linux (module, ConsoleDemo, and registration build)
README.md                       overview and quick start (Russian)
README.en.md                    overview and quick start (English)
docs/USAGE.md                   detailed usage guide (Russian)
docs/USAGE.en.md                detailed usage guide (English)
docs/INSTALL.md                 IDE installation guide (Russian)
docs/INSTALL.en.md              IDE installation guide (English)
LICENSE                         MIT license
```

## License

MIT. The full text is in the [LICENSE](LICENSE) file.
