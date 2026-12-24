# amLogger — Usage Guide

[Русский](USAGE.md) | English

Back to [README](../README.en.md) | [Русский README](../README.md)

Detailed feature descriptions, configuration examples, and an API reference for the `TamLogger` component.

## OnLog event

`OnLog` is a regular `TNotifyEvent` (an object method). The event is called after a message is added to the buffer and outside the critical section. In the handler you can read logger properties and call `Log` re-entrantly. An exception from the handler is caught and recorded in diagnostics (`LastErrorKind = leHandler`), while the message remains in the log.

## Multithreading

The logger can be used from multiple threads in one process:

- `Log`, `Dump`, `CleanOldRows`, `SetLogFilename`, `Stop`, `LoadConfig`, reading and changing properties are synchronized. The `cs` critical section protects the buffer, file, history, and settings; `FLifecycleCS` protects starting and stopping background threads. Concurrent `Log` calls do not mix lines, and each line includes the calling thread's `ThreadID` (when `WriteThreadId = True`, the default).
- `History`, `HistoryCount`, `LastMessage`, `LastError`, `LastErrorKind`, `LastErrorException`, `FailCount`, `DroppedCount`, `IsReady`, `IsActive`, `Filename`, `FilenameTemplate`, `ConfigFile` can be read from any thread.
- `OnLog` is called outside the critical section. If several threads call `Log`, the handler may also be invoked concurrently from different threads, so it must be thread-safe. To update VCL/LCL, use `TThread.Synchronize` or `TThread.Queue` (in Delphi also `TThread.ForceQueue`).
- Do not destroy the logger while other threads may still call its methods. First stop worker threads, then in the main thread set `OnLog := nil` and call `Free`. `Destroy` only stops the logger's own threads (`TamWriterThread` and `TamCleanerThread`) and flushes the buffer; it cannot stop application threads.
- Set settings and `Filename` before starting worker threads. Concurrent changes are synchronized, but the order in which different properties are applied from different threads is undefined. Switching `Filename` or `FilenameTemplate` is a single operation: the old file's buffer is flushed first, then the new file is opened; if flushing or opening fails, the active file and its name are preserved.
- If no file is specified (`Filename = ''` and `FilenameTemplate = ''`), `Logger.log` in the executable's directory is used. With normal runtime creation, this file is checked and created if necessary immediately in the constructor. If the file cannot be opened, the logger remains inactive (`IsReady = False`, `IsActive = False`) and records the error in diagnostics without raising an exception.
- Calling `Log` while the logger is inactive (`IsActive = False`, for example after `Stop` or an open error) does not raise an exception: the message is dropped, `DroppedCount` and `FailCount` are incremented, and `LastErrorKind` is set to `leConfig`.
- `Stop` flushes the buffer, stops background threads, and deactivates the logger (`IsActive = False`, `IsReady = False`). Repeated `Stop` calls are safe; reopen with `SetLogFilename` or `Filename`. `Free` on an active logger calls `Stop` itself, so buffered records are preserved.
- The logger is designed for a single writer process; inter-process synchronization is not provided.

Worker thread example:

```pascal
type
  TLogWorker = class(TThread)
  private
    FLogger: TamLogger;
    FWorkerId: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(ALogger: TamLogger; AWorkerId: Integer);
  end;

constructor TLogWorker.Create(ALogger: TamLogger; AWorkerId: Integer);
begin
  inherited Create(False);
  FLogger := ALogger;
  FWorkerId := AWorkerId;
  FreeOnTerminate := False; // wait with WaitFor and free manually
end;

procedure TLogWorker.Execute;
var
  I: Integer;
begin
  for I := 1 to 1000 do
  begin
    if Terminated then
      Exit;
    FLogger.Log('Worker ' + IntToStr(FWorkerId) + ', message ' + IntToStr(I), lsInfo);
  end;
end;
```

Stopping worker threads correctly before destroying the logger:

```pascal
var
  Workers: array of TLogWorker;
  I: Integer;
begin
  // ... create and start worker threads ...
  try
    // ... application work ...
  finally
    // 1. Ask worker threads to finish and wait for them.
    for I := 0 to High(Workers) do
      Workers[I].Terminate;
    for I := 0 to High(Workers) do
      Workers[I].WaitFor;
    for I := 0 to High(Workers) do
      FreeAndNil(Workers[I]);

    // 2. Main thread only: detach the handler and free the logger.
    FLogger.OnLog := nil;
    FreeAndNil(FLogger);
  end;
end;
```

Before `TamLogger.Free`, wait for all worker threads to finish (for example, using `Terminate` + `WaitFor`, events, or a counter); otherwise a thread may access an already destroyed logger. Check `Terminated` in `Execute` so the thread exits without blocking the main thread.

## Encoding and BOM

Log text is encoded via `TEncoding` (from `SysUtils`, available in Delphi and FPC/Lazarus).

| Property | Type and default | Purpose |
|---|---|---|
| `Encoding` | `TEncoding`, UTF-8 | Write-only: the setter clones the passed object, `nil` resets to UTF-8. There is no getter, so the internal `TEncoding` object cannot be obtained or freed externally |
| `EncodingCodePage` | `Integer`, `65001` | Code page for INI, DFM, and simple configuration: `65001` — UTF-8, `1200`/`1201` — UTF-16 LE/BE, `12000`/`12001` — UTF-32 LE/BE, `1251` — Windows-1251, `866` — OEM 866, `1252` — Windows-1252, `28591` — ISO-8859-1, `0` — system ANSI (`TEncoding.ANSI`) |
| `WriteBom` | `Boolean`, `False` | Write a BOM (the `TEncoding.GetPreamble` preamble) to the beginning of a new or empty file |

- Any encoding available through `TEncoding.GetEncoding` on the current platform is supported: standard Unicode encodings and Windows code pages (ANSI/OEM and multibyte). For UTF-32 LE/BE (12000/12001), a built-in `TEncoding` implementation is used because standard `TEncoding.GetEncoding` does not support them in Delphi and FPC 3.2.2 on Windows.
- On Linux, FPC converts encodings via `cwstring`/iconv (the `amLogger` unit includes `cwstring`); standard Windows code pages (1251, 866, 1252, etc.) are available.
- `Encoding := TEncoding.GetEncoding(1251)` clones the object: after assignment, the passed object remains owned by the calling code, while the logger keeps its own copy. `EncodingCodePage := 1251` does the same by code page number.
- `Encoding` has no getter: the internal `TEncoding` cannot be accessed for external freeing by design. To get a copy of the current encoding, call `CloneEncoding`; the returned object is owned by the caller and must be freed with `Free`. The current code page can be read via `EncodingCodePage`.
- `WriteBom` only applies to encodings that have a preamble: UTF-8 (`EF BB BF`), UTF-16, and UTF-32. Single-byte code pages (1251, 866, etc.) have no preamble, so no BOM is written even with `WriteBom = True`.
- The BOM is written once, before the first write to a new or empty file. Appending to an already populated file does not duplicate the BOM.
- For an existing file, the encoding must match the encoding it was written in; cleaning preserves the encoding and BOM.
- `Encoding`, `EncodingCodePage`, or `WriteBom` can be changed while the active file is empty (for example, after `SetLogFilename` for a new file). For a non-empty file, the change is rejected with `LastErrorKind = leConfig` to avoid mixing encodings.
- An unknown or unsupported code page is recorded in diagnostics (`LastErrorKind = leConfig`), the current encoding is unchanged; when loading INI explicitly through `LoadConfig`, UTF-8 is used as the default.

Example using a code page number:

```pascal
if Logger.SetLogFilename(ExtractFilePath(ParamStr(0)) + 'app-1251.log') then
begin
  Logger.EncodingCodePage := 1251; // Windows-1251
  Logger.Log('Привет, мир!', lsInfo);
end;
```

Example using a `TEncoding` object:

```pascal
Enc := TEncoding.GetEncoding(866);
try
  Logger.Encoding := Enc; // the logger clones Enc
finally
  Enc.Free;
end;
```

Getting a copy of the current encoding:

```pascal
Enc := Logger.CloneEncoding;
try
  // Enc.CodePage and other encoding properties
finally
  Enc.Free;
end;
```

UTF-16 LE with BOM and explicit `Logger.ini` loading via `LoadConfig`:

```ini
[Logger]
Filename=Logs\app.log
EncodingCodePage=1200
WriteBom=1
```

## Text format and encoding

- The file is written in the selected encoding; by default it is UTF-8 (code page 65001) without BOM. Cyrillic and other Unicode characters are preserved according to the encoding.
- By default `WriteThreadId = True`. Entry line: `2026-12-23 13:15:47:943, ThreadID:1716, [Info]: Application started`.
- Status `lsNone` is omitted from the line: `2026-12-23 13:15:47:944, ThreadID:1716: Text`.
- When `WriteThreadId = False`, the `, ThreadID:<id>` marker is omitted: `2026-12-23 13:15:47:943, [Info]: Application started` or `2026-12-23 13:15:47:944: Text`. The property can be toggled at runtime, including on an active logger.
- Statuses: `lsCritical` (`[Critical]`), `lsWarning` (`[Warning]`), `lsInfo` (`[Info]`), `lsNone`.
  Status names are available in `TamLogStatusName`.
- `sLineBreak` is the platform line separator (CRLF on Windows, LF on Linux).
- Multiline text is preserved; during cleaning, a new entry boundary is detected by a valid timestamp (23 characters) and the status/`ThreadID` marker, taking the encoding and BOM into account. Cleaning recognizes lines both with and without `ThreadID`, so toggling `WriteThreadId` does not prevent cleaning existing files.

## Intervals and flushing

| Property | Default | Behavior |
|---|---|---|
| `SaveInterval` | `10000` ms | `> 0` — the `TamWriterThread` thread flushes the buffer on a timer and when the `BufferSize` threshold is reached; `0` — flush immediately after each `Log` in the calling thread; `< 0` — manually only (`Dump` and on `Destroy`) |
| `BufferSize` | `655360` (640 KB) | Buffer size threshold in bytes for early flushing when `SaveInterval > 0`: when the buffer reaches the threshold, it is flushed without waiting for the timer. `0` (and negative values normalized to `0`) disables size-based flushing; the threshold is not used when `SaveInterval <= 0` |
| `KeepInterval` | `0` | `> 0` — entries older than the specified age are removed during cleaning; `<= 0` — old entries are not removed |
| `ClearInterval` | `0` | `> 0` — the `TamCleanerThread` thread performs cleaning at this period; `<= 0` — scheduled cleaning is disabled |

- `BufferSize` is specified in bytes and applies to the next record: for example, `Logger.BufferSize := 64 * 1024` lowers the early flush threshold to 64 KB, while `Logger.BufferSize := 0` leaves only timer-based flushing via `SaveInterval`. With `SaveInterval = 0` every record is flushed immediately, and with `SaveInterval < 0` flushing is manual only.
- `BufferSize` can be set in `Logger.ini` with the `BufferSize` key (default `655360`).

The logger has two background threads:

- `TamWriterThread` — flushes the buffer to the file according to `SaveInterval` and when `BufferSize` is reached;
- `TamCleanerThread` — periodic cleaning according to `ClearInterval`: removes old entries inside the current file (`KeepInterval`) and deletes old rotated files according to retention rules.

When intervals change, the threads are correctly started, stopped, and restarted. `Destroy` stops and frees both threads; after `Destroy` they do not access the logger. If a write fails, the buffer is preserved, the error is recorded in diagnostics, and a retry occurs on the next `Dump` or regular flush.

## File rotation

| Property | Default | Purpose |
|---|---|---|
| `RotationEnabled` | `False` | Master switch for rotation and cleanup of rotated files |
| `RotationMaxSize` | `10485760` (10 MB) | Maximum size of one file in bytes; `0` — unlimited, negative values are normalized to `0` |
| `RotationPeriod` | `lrpNone` | Rotation period: `lrpNone`, `lrpHour`, `lrpDay`, `lrpWeek`, `lrpMonth`, `lrpCustom` |
| `RotationInterval` | `0` | Interval in milliseconds for `RotationPeriod = lrpCustom`; `0` — not used, negative values are normalized to `0` |
| `RotationMaxFiles` | `5` | Maximum number of log files, including the active one; `0` — unlimited, negative values are normalized to `0` |
| `RotationMaxAge` | `0` | Maximum age of rotated files in milliseconds (`Int64`); `0` — unlimited, negative values are normalized to `0` |
| `RotationCutoffDate` | `0` | Absolute cutoff date/time (`TDateTime`): older archives are deleted; `0` — not set, negative values are normalized to `0` |

Rules:

- Rotation is enabled when `RotationEnabled = True`. The trigger is `RotationMaxSize > 0` and/or `RotationPeriod <> lrpNone`; retention settings (`RotationMaxFiles`, `RotationMaxAge`, `RotationCutoffDate`) do not create new files by themselves.
- `RotationMaxSize` is specified in bytes. For example, `RotationMaxSize := 12345` limits a file to 12,345 bytes (about 12 KB); this is useful for observing rotation in practice or for tiny logs. `0` disables the size limit.
- Negative values of `RotationMaxSize`, `RotationInterval`, `RotationMaxFiles`, `RotationMaxAge`, and `RotationCutoffDate` are normalized to `0` on assignment (and when loaded from INI). For example, after `RotationMaxSize := -1` the property reads back `0`, so the size limit is disabled; `RotationMaxFiles := -1` yields `0` (unlimited number of files).
- `lrpHour`, `lrpDay`, `lrpWeek`, `lrpMonth` are calendar boundaries: hour, day, week starting on Monday, month.
- `lrpCustom` uses `RotationInterval` as an interval from creation or the first write to the current file. If `RotationInterval = 0`, the custom trigger does not fire.
- If `RotationMaxFiles > 0`, the active file and at most `RotationMaxFiles - 1` newest rotated files are kept; older ones are deleted.
- `RotationMaxAge` is calculated relative to the current time on each cleaning: it is a sliding window. A year equals `365 * 24 * 60 * 60 * 1000 = 31536000000` ms and easily fits in `Int64`.
- `RotationCutoffDate` is an absolute date (`TDateTime`). Archives whose rotation time is earlier than the specified value are deleted. A future date deletes all existing archives, while the active file remains. For a "older than 3 days at cleanup time" window, use `RotationMaxAge`, not a one-time `RotationCutoffDate`.
- `RotationMaxAge` and `RotationCutoffDate` can be set together; the later (stricter) boundary is applied.
- `RotationEnabled = False` completely disables rotation and deletion of rotated files, but does not reset configured triggers or retention settings. You can configure them in advance while rotation is off and then enable it; on the next `RotationEnabled := True`, the saved values take effect again. Configuring triggers while rotation is already enabled also works, but the very next write or cleanup may immediately rotate according to the new rule, so it is more convenient to disable `RotationEnabled` first when changing several parameters.
- A file can exceed `RotationMaxSize` only if a single entry is larger than the limit: that entry is written in full to a new empty file.
- An archive is named `app-YYYYMMDD-HHNNSS-ZZZ.log` (with `-1`, `-2`, ... added on collision). The active file keeps the name `app.log`. Cleaning only deletes files matching this pattern.

Typical use cases:

- `RotationMaxSize := 10 * 1024 * 1024` and `RotationPeriod := lrpNone` — size-based splitting without time binding.
- `RotationMaxSize := 0` and `RotationPeriod := lrpDay` (or `lrpHour`, `lrpWeek`, `lrpMonth`) — a new file at each calendar boundary.
- `RotationMaxSize := 0`, `RotationPeriod := lrpCustom`, `RotationInterval := 1800000` — a new file every 30 minutes.
- `RotationMaxSize := 12345` — a small limit for tests, debugging, or very compact logs.
- `RotationEnabled := False` after configuring triggers — a temporary rotation pause (for example, during maintenance) that preserves all settings; a subsequent `RotationEnabled := True` resumes rotation without reconfiguration.
- `RotationMaxFiles := 5`, `RotationMaxAge := 7 * 24 * 60 * 60 * 1000` — keep recent files limited by count and age.

Example of configuring triggers and then disabling and re-enabling rotation:

```pascal
Logger.RotationMaxSize := 12345;      // 12,345 bytes
Logger.RotationPeriod := lrpDay;
Logger.RotationInterval := 0;
Logger.RotationMaxFiles := 3;
Logger.RotationMaxAge := 0;
Logger.RotationCutoffDate := 0;

// While RotationEnabled = False, the file is not rotated and archives are not deleted,
// but all settings above are preserved.
Logger.RotationEnabled := False;
Logger.Log('Write to a single file', lsInfo);

// Enable it again: the saved triggers take effect.
Logger.RotationEnabled := True;
```

### Rotation configuration examples

Using `TamLogRotationPeriod`:

```pascal
// Hourly, daily, weekly (starting Monday), or monthly:
Logger.RotationEnabled := True;
Logger.RotationMaxSize := 0;       // time-based rotation only, no size rotation
Logger.RotationPeriod := lrpDay;   // lrpHour / lrpDay / lrpWeek / lrpMonth

// Size-based rotation only, no time rotation:
Logger.RotationMaxSize := 10 * 1024 * 1024;
Logger.RotationPeriod := lrpNone;
```

`lrpCustom` and `RotationInterval`:

```pascal
Logger.RotationEnabled := True;
Logger.RotationMaxSize := 0;
Logger.RotationPeriod := lrpCustom;
Logger.RotationInterval := 30 * 60 * 1000; // every 30 minutes (1800000 ms)
// Logger.RotationInterval := 12 * 60 * 1000; // every 12 minutes (720000 ms)
```

`RotationCutoffDate`:

```pascal
Logger.RotationEnabled := True;
Logger.RotationMaxSize := 300 * 1024 * 1024;
Logger.RotationMaxFiles := 5;

// Delete archives older than 2026-11-30:
Logger.RotationCutoffDate := EncodeDate(2026, 11, 30);

// A future date (2030-01-01) deletes all existing archives; the active file remains:
// Logger.RotationCutoffDate := EncodeDate(2030, 1, 1);

// Clear the date limit:
// Logger.RotationCutoffDate := 0;
```

`RotationMaxAge`:

```pascal
Logger.RotationCutoffDate := 0;
Logger.RotationMaxAge := 3 * 24 * 60 * 60 * 1000; // older than 3 days at cleanup time
// Logger.RotationMaxAge := 365 * 24 * 60 * 60 * 1000; // one year
```

Combined example: keep the last 5 files no older than 2026-12-20, each no larger than 300 MB.

```pascal
Logger.RotationEnabled := True;
Logger.RotationMaxSize := 300 * 1024 * 1024;
Logger.RotationPeriod := lrpNone; // or lrpDay for date-based rotation
Logger.RotationInterval := 0;
Logger.RotationMaxFiles := 5;
Logger.RotationMaxAge := 0;
Logger.RotationCutoffDate := EncodeDate(2026, 12, 20);
```

In `Logger.ini`:

```ini
[Logger]
Filename=Logs\app.log
SaveInterval=1000
KeepInterval=604800000
ClearInterval=3600000
RotationEnabled=1
RotationMaxSize=314572800
RotationPeriod=day
RotationInterval=0
RotationMaxFiles=5
RotationMaxAge=0
RotationCutoffDate=2026-12-20
```

Example for a custom 30-minute interval and a cutoff date of 2026-11-30:

```ini
[Logger]
RotationEnabled=1
RotationMaxSize=0
RotationPeriod=custom
RotationInterval=1800000
RotationMaxFiles=5
RotationMaxAge=0
RotationCutoffDate=30.11.2026
```

`RotationCutoffDate` in INI accepts `YYYY-MM-DD` or `DD.MM.YYYY`, optionally with time `YYYY-MM-DD HH:NN:SS`. `RotationPeriod` in INI is `none`, `hour`, `day`, `week`, `month`, or `custom`.

## Log file name template

The `FilenameTemplate` property defines a log file name template. Supported tokens (case-insensitive):

| Token | Substitution |
|---|---|
| `{app}` | executable file name without extension |
| `{date}` | current date `YYYY-MM-DD` |
| `{time}` | current time `HH-NN-SS` |
| `{yyyy}`, `{mm}`, `{dd}` | year, month, day |
| `{hh}`, `{nn}`, `{ss}`, `{zzz}` | hours, minutes, seconds, milliseconds |
| `{{`, `}}` | literal `{` and `}` characters |

- Example: `Logger.FilenameTemplate := '{app}_{yyyy}-{mm}-{dd}.log';` creates a file like `MyApp_2026-12-24.log` in the executable's directory.
- A relative path in the template is resolved relative to the executable's directory; an absolute path is also allowed.
- The `{app}` token substitutes the executable name without extension, `{{...}}` writes literal braces, and unknown tokens remain in the name as-is.
- While the template is non-empty, `Log` recalculates the file name before each write: when date/time values change (for example, after midnight for `{date}`), the logger flushes the buffer and switches to the new file automatically. If the new file cannot be opened, the previous active file is preserved and the error is recorded in diagnostics (`leFile`).
- Setting a non-empty `Filename` (via the property or `SetLogFilename`) clears `FilenameTemplate` and opens the specified file directly. Setting `FilenameTemplate := ''` disables the template while keeping the current active file.
- When INI is explicitly loaded, the `FilenameTemplate` key (if set) takes precedence over `Filename`.

```pascal
Logger.SaveInterval := 0;
Logger.FilenameTemplate := '{app}_{date}.log';
Logger.Log('Entry for the current date', lsInfo);
```

## INI configuration

The INI file is **not read automatically**: neither by the `TamLogger.Create` constructor, nor in the designer, nor when loading DFM/LFM. INI settings are applied only by an explicit `LoadConfig` call at runtime.

- `ConfigFile` is an arbitrary name or path of the configuration INI file. The property only stores the path and does not read anything by itself. A relative path is resolved relative to the executable's directory.
- `LoadConfig` (no argument) uses the path from `ConfigFile`, or `Logger.ini` in the executable's directory if `ConfigFile` is empty.
- `LoadConfig(AFileName)` uses the explicitly passed path (relative paths are resolved against the executable's directory) and, after a successful load, remembers it in `ConfigFile`.
- The method returns `True` when settings are applied successfully. If the file is missing, inaccessible, or contains a critical error, it returns `False` and records the reason in `LastError`/`LastErrorKind` (`leConfig` or `leFile`); no exception is raised and the current logger state is preserved. In design mode `LoadConfig` does nothing and returns `False`.
- If the INI is read and applied but the target log file cannot be opened, `LoadConfig` returns `False`, the logger remains inactive (`IsReady = False`, `IsActive = False`), and the error is recorded with `LastErrorKind = leFile`.
- On a successful load, the logger flushes the old file's buffer, stops and restarts background threads, and opens the file according to the new `Filename`/`FilenameTemplate`. Keys absent from the INI keep the current property values; unknown keys are ignored.

Key names in the `[Logger]` section match property names:

| INI key | Default | Property |
|---|---|---|
| `Filename` | `Logger.log` | `Filename` |
| `FilenameTemplate` | empty | `FilenameTemplate` |
| `EncodingCodePage` | `65001` | `EncodingCodePage` |
| `WriteBom` | `0` | `WriteBom` |
| `WriteThreadId` | `1` | `WriteThreadId` |
| `SaveInterval` | `10000` | `SaveInterval` |
| `BufferSize` | `655360` | `BufferSize` |
| `KeepInterval` | `0` | `KeepInterval` |
| `ClearInterval` | `0` | `ClearInterval` |
| `RotationEnabled` | `0` | `RotationEnabled` |
| `RotationMaxSize` | `10485760` | `RotationMaxSize` |
| `RotationPeriod` | `none` | `RotationPeriod` |
| `RotationInterval` | `0` | `RotationInterval` |
| `RotationMaxFiles` | `5` | `RotationMaxFiles` |
| `RotationMaxAge` | `0` | `RotationMaxAge` |
| `RotationCutoffDate` | empty | `RotationCutoffDate` |

- Boolean keys accept `1`/`0`, `true`/`false`, `yes`/`no`, `on`/`off` (case-insensitive); invalid values are ignored and the current value is kept.
- `Filename`: a relative path is resolved relative to the executable's directory; an empty value is replaced with `Logger.log`.
- If a non-empty `FilenameTemplate` is set in the INI, it is used to build the file name; otherwise `Filename` is used.
- Negative rotation values and `BufferSize` are normalized to `0`. `RotationCutoffDate` accepts `YYYY-MM-DD` or `DD.MM.YYYY`, optionally with time `YYYY-MM-DD HH:NN:SS`.
- `RotationPeriod` in INI is `none`, `hour`, `day`, `week`, `month`, or `custom`.
- Per-key parsing errors do not abort loading: the current values (or defaults) are used for them.

Example of explicitly loading an arbitrary settings file:

```pascal
Logger.ConfigFile := 'config\logger-prod.ini'; // relative to the executable's directory
if not Logger.LoadConfig then
  WriteLn('Settings not loaded [', TamLogErrorKindName[Logger.LastErrorKind],
    ']: ', Logger.LastError);

// An explicit path argument is also remembered in ConfigFile:
// Logger.LoadConfig('config\logger-test.ini');
```

## Properties and methods

| Member | Type | Purpose |
|---|---|---|
| `Log(Text, Status)` | method | Write a message; `Status` defaults to `lsNone`. When inactive, the message is dropped with diagnostics |
| `Dump` | method | Flush the buffer to the file |
| `CleanOldRows` | method | Remove old entries and extra rotated files |
| `Stop` | method | Flush the buffer, stop background threads, and deactivate the logger (`IsActive = False`) |
| `BufferSize` | property | Buffer size threshold in bytes for early flushing when `SaveInterval > 0` (default `655360`; `0` disables it) |
| `SetLogFilename(FileName)` | method | Open/create a log file; returns `False` on error. Clears `FilenameTemplate` |
| `LoadConfig(AFileName)` | method | Explicitly load settings from INI; without an argument uses `ConfigFile` or `Logger.ini`; returns `False` on error |
| `CloneEncoding` | method | Return a copy of the current encoding (`TEncoding`); the caller must free it |
| `Filename` | property | Path to the active file; on error the original value is preserved. Assignment switches the file and clears `FilenameTemplate` |
| `FilenameTemplate` | property | Log file name template with tokens; recalculated before writing. An empty string disables the template |
| `ConfigFile` | property | INI file name/path for `LoadConfig`; does not read the file by itself |
| `Encoding` | property | Write-only: the assigned `TEncoding` object is cloned; there is no getter, use `EncodingCodePage` and `CloneEncoding` to read |
| `EncodingCodePage` | property | Code page of the current encoding (default 65001) |
| `WriteBom` | property | Write BOM to a new/empty file |
| `WriteThreadId` | property | Include `, ThreadID:<id>` in an entry line (default `True`) |
| `IsReady` | property | Whether the logger is ready to write |
| `IsActive` | property | Whether the logger is active (file open and accepting records); `False` after `Stop` or an open error |
| `History[Index]` | property | History of the last 10 messages; an empty string if out of range |
| `HistoryCount` | property | Number of messages in history (up to 10) |
| `LastMessage` | property | Last written message without the trailing `sLineBreak` |
| `LastError` | property | Text of the last recorded error |
| `LastErrorKind` | property | Error category (`TamLogErrorKind`) |
| `LastErrorException` | property | Class of the caught exception or `nil` |
| `FailCount` | property | Total number of recorded errors |
| `DroppedCount` | property | Number of messages lost due to an error in `Log` or an inactive logger |

## Errors and diagnostics

`Log`, `Dump`, `CleanOldRows`, `SetLogFilename`, `LoadConfig`, and `Stop` do not raise exceptions to the caller. Diagnostics are available through `TamLogger` properties:

| Property | Type | Purpose |
|---|---|---|
| `LastError` | `string` | Text of the last recorded error (empty string if there were no errors) |
| `LastErrorKind` | `TamLogErrorKind` | Semantic code of the last error |
| `LastErrorException` | `ExceptClass` | Class of the caught exception (`nil` if the error is not related to an exception) |
| `FailCount` | `Int64` | Total number of recorded errors |
| `DroppedCount` | `Int64` | Number of messages lost due to an error in `Log` |

`TamLogErrorKind` values (names are in `TamLogErrorKindName`):

- `leNone` — no error;
- `leConfig` — configuration or argument error (for example, an empty file name or changing the encoding on a non-empty file);
- `leFile` — error opening or creating a file;
- `leWrite` — error writing to a file;
- `leClean` — error cleaning a file;
- `leRotate` — error rotating or deleting a rotated file;
- `leThread` — error starting or stopping a thread;
- `leHandler` — exception in the `OnLog` handler;
- `leInternal` — other internal error (including in `Log`).

Errors are represented by a semantic code, an exception class, and text. The numeric OS code is platform-dependent and is not always available from RTL exceptions, and storing an `Exception` instance would require ownership and cloning rules when reading from another thread. `SetLogFilename` checks file accessibility, updates `Filename`, `IsReady`, and `IsActive`, and on error preserves the original state and records diagnostics. If `Log` is called while `IsActive = False` (after `Stop` or an open error), the message is not written: `DroppedCount` and `FailCount` are incremented, and `LastErrorKind` is set to `leConfig`.

## Cleaning old entries

Cleaning does not overwrite the active file in place:

1. The file is read from the beginning until the first entry that is not yet expired.
2. Current entries are copied to a temporary file `<log>.compact.tmp` in the same directory.
3. The active file is replaced with the prepared temporary file:
   - FPC Linux — atomic `rename`;
   - Delphi Windows — `TFile.Replace` (`ReplaceFile` API);
   - FPC Windows — backup copy `<log>.compact.bak`, replacement, and rollback on error.
4. The temporary and backup files are deleted after a successful replacement.

If the process was interrupted during replacement, recovery is performed on the next open or clean: if the active file is missing and `<log>.compact.bak` exists, it is restored, and any remaining `.compact.tmp` and `.compact.bak` files are deleted. The encoding and BOM are preserved during cleaning. The cost of this approach is temporary disk space equal to the size of the retained entries.

## Component in the Delphi and Lazarus designer

`TamLogger` is a non-visual component (`TComponent`). Editable properties are published and available in the Object Inspector: `SaveInterval`, `BufferSize`, `KeepInterval`, `ClearInterval`, `EncodingCodePage`, `WriteBom`, `WriteThreadId`, rotation properties, `Filename`, `FilenameTemplate`, `ConfigFile`, `OnLog`.

- In design mode (`csDesigning` on the component or its owner), the constructor does not read INI, open a file, or start threads. Setters store values, `SetLogFilename` only remembers the name, `Log`, `Dump`, and `CleanOldRows` do not touch the file system, `LoadConfig` does nothing and returns `False`, and `Loaded` does not activate the logger. `IsReady` and `IsActive` remain `False`.
- INI is not read when loading from DFM/LFM either (`csLoading` on the component or its owner): the constructor only creates fields with default values, and setters apply form properties without opening the file or starting threads. After properties are loaded, `Loaded` is called: it opens the file (according to `Filename` or `FilenameTemplate`) and starts background threads. DFM/LFM values are not overridden by any INI file.
- If INI settings are needed at runtime, call `LoadConfig` explicitly — for example, in `FormCreate` after the form is loaded or immediately after `Create`. The method applies INI keys over the current values (including DFM/LFM values); keys absent from the INI preserve the properties set in the form or code.
- Normal runtime creation (`TamLogger.Create(nil)` or dynamic `Create(Owner)` outside stream loading) initializes immediately in the constructor: it opens the file from `Filename`/`FilenameTemplate`, or `Logger.log` in the executable's directory if no name is specified, and starts background threads.
- The component is registered on the `amLogger` palette page with its own icon by `src/amLogger.Reg.pas`; ready-to-use packages are `packages/Delphi/dclAmLogger.dpk` and `packages/Lazarus/amLoggerPkg.lpk`. Step-by-step installation is described in [docs/INSTALL.en.md](INSTALL.en.md) ([Russian](INSTALL.md)).

## Limitations

- Cleaning requires temporary disk space equal to the size of the retained entries and write permissions in the directory; copying takes noticeable time for very large files.
- Rotation deletes only archives matching its own file name pattern; there is no global limit on the total size of all files (file size, file count, age, and date are limited).
- Entry boundaries during cleaning are detected by line format (`timestamp` and the status/`ThreadID` marker, optionally without `ThreadID`). Lines that do not look like the start of an entry are treated as a continuation of the previous entry.
- The logger is designed for a single writer process; inter-process synchronization is not provided.
- Windows code pages and other encodings are supported through `TEncoding`; on Linux their availability depends on iconv/`cwstring`. Cleaning supports UTF-16/UTF-32 and ASCII-compatible code pages (UTF-8, ANSI/OEM, and most multibyte ones); exotic non-ASCII-compatible encodings (such as EBCDIC) are not supported.
