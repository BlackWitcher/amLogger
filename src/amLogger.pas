{*
  amLogger interface and class implementation.
  (c) 2020-2026 BlackWitcher
  Cross-platform (Delphi + FPC), thread-safe file logger with defect fixes.
  License: MIT (see LICENSE).
}
{$IFDEF FPC}{$mode delphiunicode}{$H+}{$ENDIF}
unit amLogger;

interface

uses
  Classes, SyncObjs, SysUtils;

type
  // Log message statuses enum
  TamLogStatus = (lsNone, lsCritical, lsWarning, lsInfo);

  // Rotation period: none, hourly, daily, monthly, custom interval, calendar week
  TamLogRotationPeriod = (lrpNone, lrpHour, lrpDay, lrpMonth, lrpCustom, lrpWeek);

  // Semantic category of the last logged error (stable across platforms)
  TamLogErrorKind = (leNone, leConfig, leFile, leWrite, leClean, leRotate, leThread, leHandler, leInternal);

type

  // Logger interface
  ILogger = interface
    ['{0817902C-E0C5-47C9-8B5E-D10B3DA61A30}']

    //Getters and setters
    function GetSaveInterval: Int64;
    procedure SetSaveInterval(const Value: Int64);
    function GetBufferSize: Integer;
    procedure SetBufferSize(const Value: Integer);
    function GetKeepInterval: Int64;
    procedure SetKeepInterval(const Value: Int64);
    function GetCleanInterval: Int64;
    procedure SetCleanInterval(const Value: Int64);
    procedure SetEncoding(const Value: TEncoding);
    function GetEncodingCodePage: Integer;
    procedure SetEncodingCodePage(const Value: Integer);
    function GetWriteBom: Boolean;
    procedure SetWriteBom(const Value: Boolean);
    function GetWriteThreadId: Boolean;
    procedure SetWriteThreadId(const Value: Boolean);
    function GetRotationEnabled: Boolean;
    procedure SetRotationEnabled(const Value: Boolean);
    function GetRotationMaxSize: Int64;
    procedure SetRotationMaxSize(const Value: Int64);
    function GetRotationPeriod: TamLogRotationPeriod;
    procedure SetRotationPeriod(const Value: TamLogRotationPeriod);
    function GetRotationInterval: Int64;
    procedure SetRotationInterval(const Value: Int64);
    function GetRotationMaxFiles: Integer;
    procedure SetRotationMaxFiles(const Value: Integer);
    function GetRotationMaxAge: Int64;
    procedure SetRotationMaxAge(const Value: Int64);
    function GetRotationCutoffDate: TDateTime;
    procedure SetRotationCutoffDate(const Value: TDateTime);
    function GetFilename: string;
    procedure SetFilename(const Value: String);
    function GetFilenameTemplate: string;
    procedure SetFilenameTemplate(const Value: String);
    function GetConfigFile: string;
    procedure SetConfigFile(const Value: String);
    function GetHistory(Index: Integer): String;
    function GetReady: Boolean;
    function GetActive: Boolean;
    function GetHistoryCount: Integer;
    function GetLastMessage: String;
    function CloneEncoding: TEncoding;

    // Dump buffer to storage (i.e. log-file)
    procedure Dump;

    // Clear old log records in storage
    procedure CleanOldRows;

    // Stop logger, flush buffer and stop background threads
    procedure Stop;

    // Setup log filename
    function SetLogFilename(const AFilename: String): boolean;

    // Load settings from INI file (explicit call only).
    function LoadConfig(const AFileName: String = ''): Boolean;

    // Main logging procedure
    procedure Log(Text: String; Status: TamLogStatus = lsNone);

    // Interval (in ms) to save buffer to storage. 0 - immediately. Less 0 - never (manual saving)
    property SaveInterval: Int64 read GetSaveInterval write SetSaveInterval;

    // Buffer size threshold (bytes) for early flush when SaveInterval > 0.
    // 0 (and negative values normalized to 0) disables size-based flushing.
    property BufferSize: Integer read GetBufferSize write SetBufferSize;

    // Interval (in ms) when log record will be "old" and will be deleted. Less or equal 0 - won't be deleted (always actual)
    property KeepInterval: Int64 read GetKeepInterval write SetKeepInterval;

    // Cleaning interval (in ms). Less or equal 0 - cleaning is disabled
    property ClearInterval: Int64 read GetCleanInterval write SetCleanInterval;

    // Text encoding and BOM of the log file. Default UTF-8 (code page 65001) without BOM.
    // Encoding is write-only: setter clones the passed object; use CloneEncoding to get a copy.
    property Encoding: TEncoding write SetEncoding;
    property EncodingCodePage: Integer read GetEncodingCodePage write SetEncodingCodePage;
    property WriteBom: Boolean read GetWriteBom write SetWriteBom;
    property WriteThreadId: Boolean read GetWriteThreadId write SetWriteThreadId;

    // File rotation (disabled by default). RotationMaxFiles = 0 - unlimited,
    // RotationMaxSize/RotationMaxAge = 0 - unlimited, RotationCutoffDate = 0 - not set.
    property RotationEnabled: Boolean read GetRotationEnabled write SetRotationEnabled;
    property RotationMaxSize: Int64 read GetRotationMaxSize write SetRotationMaxSize;
    property RotationPeriod: TamLogRotationPeriod read GetRotationPeriod write SetRotationPeriod;
    property RotationInterval: Int64 read GetRotationInterval write SetRotationInterval;
    property RotationMaxFiles: Integer read GetRotationMaxFiles write SetRotationMaxFiles;
    property RotationMaxAge: Int64 read GetRotationMaxAge write SetRotationMaxAge;
    property RotationCutoffDate: TDateTime read GetRotationCutoffDate write SetRotationCutoffDate;

    // Log filename and configuration
    property Filename: String read GetFilename write SetFilename;
    property FilenameTemplate: String read GetFilenameTemplate write SetFilenameTemplate;
    property ConfigFile: String read GetConfigFile write SetConfigFile;

    // Check if instance prepared to make logging
    property IsReady: Boolean read GetReady;

    // True while logger is active (file open and accepting records)
    property IsActive: Boolean read GetActive;

    // Log history
    property History[Index: Integer]: String read GetHistory;

    // Current rows count in log history
    property HistoryCount: Integer read GetHistoryCount;

    // Last logged message
    property LastMessage: String read GetLastMessage;
  end;

  // Class for log writing
  TamWriterThread = class;

  // Class for log cleaning
  TamCleanerThread = class;

  // Logger class
  TamLogger = class(TComponent, ILogger)
  private
  var
    cs: TCriticalSection;
    FLifecycleCS: TCriticalSection;
    FWriteEvent: TEvent;
    FCleanEvent: TEvent;
    FSaveInterval: Int64;
    FBufferSize: Integer;
    FClearInterval: Int64;
    FKeepInterval: Int64;
    FEncoding: TEncoding;
    FWriteBom: Boolean;
    FWriteThreadId: Boolean;
    FFilenameTemplate: String;
    FConfigFile: String;
    FRotationEnabled: Boolean;
    FRotationMaxSize: Int64;
    FRotationPeriod: TamLogRotationPeriod;
    FRotationInterval: Int64;
    FRotationMaxFiles: Integer;
    FRotationMaxAge: Int64;
    FRotationCutoffDate: TDateTime;
    FCurrentFileSize: Int64;
    FCurrentFileStamp: TDateTime;
    FInitialized: Boolean;
    FFilename: String;
    FLastMessage: String;
    FLastError: String;
    FLastErrorKind: TamLogErrorKind;
    FLastErrorException: ExceptClass;
    FFailCount: Int64;
    FDroppedCount: Int64;
    FReady: Boolean;
    FActive: Boolean;
    FWriteThread: TamWriterThread;
    FCleanThread: TamCleanerThread;
    FBuf: TBytes;
    FBufPos: Integer;
    // Fixed history ring: 10 recent messages, matching the documented History size.
    FHistory: array[0..9] of String;
    FHistoryCount: Integer;
    FOnLog: TNotifyEvent;

    procedure DoDump; // Flush the buffer to the file (called with cs held)
    function DoClean: Boolean; // Remove old records from the file (called with cs held)
    function RotationTriggered: Boolean;
    function RotationFlushBeforeAppend(NewBytes: Integer): Boolean;
    function RotationDue(const AFileStamp, ANow: TDateTime): Boolean;
    procedure RotateIfNeeded;
    function CleanupRotatedFiles: Boolean;
    procedure EnsureTemplateFileLocked;
    function IsDesignTime: Boolean;
    function IsLoadingComponent: Boolean;
    function OpenLogFile(const AFilename: String; AClearTemplate: Boolean): Boolean;
    procedure InitializeRuntime;
    procedure CreateWriteThread;
    procedure FreeWriteThread;
    procedure CreateCleanThread;
    procedure FreeCleanThread;
    procedure EnsureThreads; // Called with FLifecycleCS held
    procedure RefreshCurrentFileInfo(const AFileName: string);
    procedure AddToHistory(const Value: String);
    function GetSaveInterval: Int64;
    procedure SetSaveInterval(const Value: Int64);
    function GetBufferSize: Integer;
    procedure SetBufferSize(const Value: Integer);
    function GetCleanInterval: Int64;
    procedure SetCleanInterval(const Value: Int64);
    function GetKeepInterval: Int64;
    procedure SetKeepInterval(const Value: Int64);
    procedure SetEncoding(const Value: TEncoding);
    function GetEncodingCodePage: Integer;
    procedure SetEncodingCodePage(const Value: Integer);
    function GetWriteBom: Boolean;
    procedure SetWriteBom(const Value: Boolean);
    function GetWriteThreadId: Boolean;
    procedure SetWriteThreadId(const Value: Boolean);
    function GetRotationEnabled: Boolean;
    procedure SetRotationEnabled(const Value: Boolean);
    function GetRotationMaxSize: Int64;
    procedure SetRotationMaxSize(const Value: Int64);
    function GetRotationPeriod: TamLogRotationPeriod;
    procedure SetRotationPeriod(const Value: TamLogRotationPeriod);
    function GetRotationInterval: Int64;
    procedure SetRotationInterval(const Value: Int64);
    function GetRotationMaxFiles: Integer;
    procedure SetRotationMaxFiles(const Value: Integer);
    function GetRotationMaxAge: Int64;
    procedure SetRotationMaxAge(const Value: Int64);
    function GetRotationCutoffDate: TDateTime;
    procedure SetRotationCutoffDate(const Value: TDateTime);
    function GetHistory(Index: Integer): String;
    function GetHistoryCount: Integer;
    procedure SetFilename(const Value: String);
    function GetFilename: String;
    function GetFilenameTemplate: string;
    procedure SetFilenameTemplate(const Value: String);
    function GetConfigFile: string;
    procedure SetConfigFile(const Value: String);
    function GetReady: Boolean;
    function GetActive: Boolean;
    function GetLastMessage: String;
    function GetLastError: String;
    function GetLastErrorKind: TamLogErrorKind;
    function GetLastErrorException: ExceptClass;
    function GetFailCount: Int64;
    function GetDroppedCount: Int64;
    function GetOnLog: TNotifyEvent;
    procedure SetOnLog(const Value: TNotifyEvent);
    procedure AppendToBuffer(const Data: TBytes);
    function FormatLogLine(const Text: String; Status: TamLogStatus): String;
    procedure RecordErrorLocked(const Msg: String; Kind: TamLogErrorKind; E: Exception = nil;
      AExceptionClass: ExceptClass = nil);
    procedure RecordError(const Msg: String; Kind: TamLogErrorKind; E: Exception = nil;
      AExceptionClass: ExceptClass = nil);
    procedure InvokeOnLog(Handler: TNotifyEvent);
  protected
    procedure DoOnLog;
    procedure Loaded; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Dump;
    procedure CleanOldRows;
    procedure Stop;

    function SetLogFilename(const AFilename: String): boolean;
    function LoadConfig(const AFileName: String = ''): Boolean;
    function CloneEncoding: TEncoding;
    procedure Log(Text: String; Status: TamLogStatus = lsNone);

    property IsReady: Boolean read GetReady;
    property IsActive: Boolean read GetActive;
    property History[Index: Integer]: String read GetHistory;
    property HistoryCount: Integer read GetHistoryCount;
    property LastMessage: String read GetLastMessage;

    // Encoding is write-only: the setter clones the object; use CloneEncoding to get a copy.
    property Encoding: TEncoding write SetEncoding;

    // Error diagnostics (class-only; ILogger intentionally keeps its original shape)
    property LastError: String read GetLastError;
    property LastErrorKind: TamLogErrorKind read GetLastErrorKind;
    property LastErrorException: ExceptClass read GetLastErrorException;
    property FailCount: Int64 read GetFailCount;
    property DroppedCount: Int64 read GetDroppedCount;
  published
    // Published component properties visible in the Object Inspector
    property SaveInterval: Int64 read GetSaveInterval write SetSaveInterval;
    property BufferSize: Integer read GetBufferSize write SetBufferSize;
    property KeepInterval: Int64 read GetKeepInterval write SetKeepInterval;
    property ClearInterval: Int64 read GetCleanInterval write SetCleanInterval;
    property EncodingCodePage: Integer read GetEncodingCodePage write SetEncodingCodePage;
    property WriteBom: Boolean read GetWriteBom write SetWriteBom;
    property WriteThreadId: Boolean read GetWriteThreadId write SetWriteThreadId;
    property RotationEnabled: Boolean read GetRotationEnabled write SetRotationEnabled;
    property RotationMaxSize: Int64 read GetRotationMaxSize write SetRotationMaxSize;
    property RotationPeriod: TamLogRotationPeriod read GetRotationPeriod write SetRotationPeriod;
    property RotationInterval: Int64 read GetRotationInterval write SetRotationInterval;
    property RotationMaxFiles: Integer read GetRotationMaxFiles write SetRotationMaxFiles;
    property RotationMaxAge: Int64 read GetRotationMaxAge write SetRotationMaxAge;
    property RotationCutoffDate: TDateTime read GetRotationCutoffDate write SetRotationCutoffDate;
    property Filename: String read GetFilename write SetFilename;
    property FilenameTemplate: String read GetFilenameTemplate write SetFilenameTemplate;
    property ConfigFile: String read GetConfigFile write SetConfigFile;
    property OnLog: TNotifyEvent read GetOnLog write SetOnLog;
  end;

  // Thread for logging
  TamWriterThread = class(TThread)
  public
    Log: TamLogger;
    procedure Execute; override;
  end;

  // Thread for log cleaning
  TamCleanerThread = class(TThread)
  public
    Log: TamLogger;
    procedure Execute; override;
  end;

const
  // Library version (SemVer)
  amLoggerVersion = '5.1.1';

  // Message texts for status enum. A plain '' literal is used for portability:
  // EmptyStr has different types in Delphi and FPC 3.2.2.
  TamLogStatusName : array[TamLogStatus] of String = ('', 'Critical', 'Warning', 'Info');

  // Error kind names for diagnostics:
  TamLogErrorKindName : array[TamLogErrorKind] of String =
    ('None', 'Config', 'File', 'Write', 'Clean', 'Rotate', 'Thread', 'Handler', 'Internal');

  // Rotation period names (used in INI and docs):
  TamLogRotationPeriodName : array[TamLogRotationPeriod] of String =
    ('none', 'hour', 'day', 'month', 'custom', 'week');

function DateTimeToMsec(dt: TDateTime): Int64;
function MsecToDateTime(msec: Int64): TDateTime;

implementation

uses
  IniFiles{$IFDEF FPC}{$IFDEF UNIX}, cthreads, cwstring{$ENDIF}{$ENDIF}{$IFNDEF FPC}, System.IOUtils{$ENDIF};

type
{$IFDEF FPC}
  TPlatformString = AnsiString;
{$ELSE}
  TPlatformString = string;
{$ENDIF}

{$IFDEF FPC}
  PUtf32Char = PUnicodeChar;
{$ELSE}
  PUtf32Char = PChar;
{$ENDIF}

  // UTF-32 LE/BE encoding: the standard TEncoding implementation supports neither
  // code pages 12000/12001 in Delphi nor in FPC 3.2.2 on Windows, so the logger
  // provides its own minimal UTF-32 codec.
  TTamUtf32Encoding = class(TEncoding)
  private
    FBigEndian: Boolean;
    function DecodeOne(Bytes: PByte; AvailableBytes: Integer;
      out CP: Cardinal; out Used: Integer): Boolean;
  protected
    function GetByteCount(Chars: PUtf32Char; CharCount: Integer): Integer; overload; override;
    function GetBytes(Chars: PUtf32Char; CharCount: Integer; Bytes: PByte;
      ByteCount: Integer): Integer; overload; override;
    function GetCharCount(Bytes: PByte; ByteCount: Integer): Integer; overload; override;
    function GetChars(Bytes: PByte; ByteCount: Integer; Chars: PUtf32Char;
      CharCount: Integer): Integer; overload; override;
    {$IFDEF FPC}
    // These overrides only exist in the FPC TEncoding API; parameters are
    // intentionally unused for UTF-32 conversion.
    {$push}{$warn 5024 off}
    function GetAnsiBytes(Chars: PAnsiChar; CharCount: Integer): TBytes; override;
    function GetAnsiString(Bytes: PByte; ByteCount: Integer): AnsiString; override;
    {$pop}
    {$ENDIF}
    function GetCodePage: Cardinal; override;
    function GetEncodingName: UnicodeString; override;
  public
    constructor Create(ABigEndian: Boolean);
    function Clone: TEncoding; override;
    function GetMaxByteCount(CharCount: Integer): Integer; override;
    function GetMaxCharCount(ByteCount: Integer): Integer; override;
    function GetPreamble: TBytes; override;
  end;

  TRotatedFileRec = record
    FilePath: string;
    StampMsec: Int64;
    Seq: Integer;
  end;
  TRotatedFileArray = array of TRotatedFileRec;

  TUnicodeReaderKind = (urkUtf16LE, urkUtf16BE, urkUtf32LE, urkUtf32BE);

  TEncodedReader = record
    FS: TFileStream;
    Kind: TUnicodeReaderKind;
    Buffer: TBytes;
    BufPos: Integer;
    BufLen: Integer;
    BytesRead: Int64;
  end;

const
  // Default logging parameters
  CDEFAULT_BUFFER_SIZE = 640 * 1024;
  CDEFAULT_FILENAME = 'Logger.log';
  CDEFAULT_CONFIG_FILENAME = 'Logger.ini';
  CDEFAULT_SAVE_INTERVAL = 10000;
  CDEFAULT_KEEP_INTERVAL = 0;
  CDEFAULT_CLEAR_INTERVAL = 0;
  CDEFAULT_ROTATION_MAX_SIZE = 10 * 1024 * 1024;
  CDEFAULT_ROTATION_MAX_FILES = 5;

  // INI section and log-record markers
  CCFG_SECTION_NAME = 'Logger';
  CTHREAD_LABEL = 'ThreadID';
  CTHREAD_MARKER = ', ThreadID:';

  // Internal limits
  CINFINITE_WAIT = Cardinal($FFFFFFFF);
  CMAX_WAIT_MS = Cardinal($7FFFFFFF);
  CCOPY_CHUNK = 65536;
  CHEAD_MAX_CHARS = 64;
  CROTATED_SEQ_LIMIT = 1000000;

  // Compaction temporary suffixes
  CCOMPACT_TMP_SUFFIX = '.compact.tmp';
  CCOMPACT_BAK_SUFFIX = '.compact.bak';

  // Date helpers
  CMSEC_PER_DAY: Double = 24.0 * 60.0 * 60.0 * 1000.0;
  CDAYS_IN_MONTH: array[1..12] of Byte = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);

{$REGION 'Internal helper routines'}
function RenameFileNoHint(const AOldName, ANewName: string): Boolean;
begin
  {$IFDEF FPC}
  Result := RenameFile(TPlatformString(AOldName), TPlatformString(ANewName));
  {$ELSE}
  try
    TFile.Move(AOldName, ANewName);
    Result := True;

  except
    Result := False;
  end;
  {$ENDIF}
end;

function ExceptionText(E: Exception): string;
begin
  Result := string(E.Message);
end;

function IntToStrU(Value: Int64): string;
begin
  Result := string(IntToStr(Value));
end;

function ReadIniString(AIni: TIniFile; const ASection, AIdent, ADefault: string): string;
begin
  Result := string(AIni.ReadString(TPlatformString(ASection), TPlatformString(AIdent), TPlatformString(ADefault)));
end;

function StrToInt64DefU(const S: string; const Default: Int64): Int64;
begin
  Result := StrToInt64Def(TPlatformString(S), Default);
end;

function ReadIniInt64(AIni: TIniFile; const ASection, AIdent: string;
  const ADefault: Int64): Int64;
begin
  Result := StrToInt64DefU(ReadIniString(AIni, ASection, AIdent, ''),
    ADefault);
end;

function NonNegativeInt64(const AValue: Int64): Int64; inline;
begin
  if AValue < 0 then
    Result := 0
  else
    Result := AValue;
end;

function NonNegativeInteger(const AValue: Int64): Integer; inline;
begin
  if AValue < 0 then
    Result := 0
  else if AValue > MaxInt then
    Result := MaxInt
  else
    Result := Integer(AValue);
end;

function NonNegativeDateTime(const AValue: TDateTime): TDateTime; inline;
begin
  if AValue < 0 then
    Result := 0
  else
    Result := AValue;
end;

function CreateEncodingByCodePage(CodePage: Integer): TEncoding;
var
  Probe: TBytes;
begin
  case CodePage of
    0:
      Result := TEncoding.ANSI.Clone;
    12000:
      Result := TTamUtf32Encoding.Create(False);
    12001:
      Result := TTamUtf32Encoding.Create(True);
  else
    Result := TEncoding.GetEncoding(CodePage);
  end;

  // FPC's GetEncoding does not validate the code page eagerly: an unsupported
  // page may only fail later with an empty name or broken round-trip. Probe it
  // now so invalid values are reported consistently on all platforms.
  try
    {$IFDEF FPC}
    if Result.EncodingName = '' then
      raise Exception.Create(TPlatformString('Unsupported code page: ' +
        IntToStrU(Int64(CodePage))));
    {$ENDIF}
    Probe := Result.GetBytes('A');
    if (Length(Probe) = 0) or (Result.GetString(Probe) <> 'A') then
      raise Exception.Create(TPlatformString('Unsupported code page: ' +
        IntToStrU(Int64(CodePage))));

  except
    FreeAndNil(Result);
    raise;
  end;
end;

function CreateDefaultEncoding: TEncoding;
begin
  Result := TEncoding.GetEncoding(65001);
end;

function DateTimeToMsec(dt: TDateTime): Int64;
begin
  Result := Round(dt * CMSEC_PER_DAY);
end;

function MsecToDateTime(msec: Int64): TDateTime;
begin
  Result := msec / CMSEC_PER_DAY;
end;

function CurrentThreadIDValue: TThreadID;
begin
  {$IFDEF FPC}
  Result := GetCurrentThreadID;
  {$ELSE}
  Result := TThread.CurrentThread.ThreadID;
  {$ENDIF}
end;

function IntervalToTimeout(Interval: Int64): Cardinal;
begin
  if Interval <= 0 then
    Result := 0
  else if Interval > CMAX_WAIT_MS then
    Result := CMAX_WAIT_MS
  else
    Result := Cardinal(Interval);
end;

function IsAbsolutePath(const APath: string): Boolean;
begin
  if APath = '' then
    Exit(False);
  {$IFDEF MSWINDOWS}
  if (APath[1] = '\') or ((Length(APath) >= 2) and (APath[2] = ':')) then
    Exit(True);
  {$ENDIF}
  Result := APath[1] = '/';
end;

function ResolvePathRelativeToExe(const APath: string): string;
begin
  if APath = '' then
    Exit('');
  // Anchor relative configuration paths to the executable directory rather
  // than the current working directory, which may change at runtime.
  if IsAbsolutePath(APath) then
    Result := ExpandFileName(APath)
  else
    Result := ExpandFileName(ExtractFilePath(ParamStr(0)) + APath);
end;

function ResolveFilenameTemplate(const ATemplate: string; ATime: TDateTime): string;
var
  i, j: Integer;
  Token, RawToken: string;
begin
  Result := '';
  i := 1;
  while i <= Length(ATemplate) do
  begin
    if ATemplate[i] = '{' then
    begin
      if (i < Length(ATemplate)) and (ATemplate[i + 1] = '{') then
      begin
        Result := Result + '{';
        Inc(i, 2);
        Continue;
      end;
      j := i + 1;
      while (j <= Length(ATemplate)) and (ATemplate[j] <> '}') do
        Inc(j);
      if j > Length(ATemplate) then
      begin
        Result := Result + '{';
        Inc(i);
        Continue;
      end;
      RawToken := Copy(ATemplate, i, j - i + 1);
      Token := LowerCase(Copy(ATemplate, i + 1, j - i - 1));
      // FPC 3.2.2 does not support string labels in case statements, so token
      // matching stays as an if/else chain; unknown tokens are kept verbatim
      // so the template never silently loses user text.
      if Token = 'app' then
        Result := Result + ChangeFileExt(ExtractFileName(ParamStr(0)), '')
      else if Token = 'date' then
        Result := Result + string(FormatDateTime('yyyy-mm-dd', ATime))
      else if Token = 'time' then
        Result := Result + string(FormatDateTime('hh-nn-ss', ATime))
      else if Token = 'yyyy' then
        Result := Result + string(FormatDateTime('yyyy', ATime))
      else if Token = 'mm' then
        Result := Result + string(FormatDateTime('mm', ATime))
      else if Token = 'dd' then
        Result := Result + string(FormatDateTime('dd', ATime))
      else if Token = 'hh' then
        Result := Result + string(FormatDateTime('hh', ATime))
      else if Token = 'nn' then
        Result := Result + string(FormatDateTime('nn', ATime))
      else if Token = 'ss' then
        Result := Result + string(FormatDateTime('ss', ATime))
      else if Token = 'zzz' then
        Result := Result + string(FormatDateTime('zzz', ATime))
      else
        Result := Result + RawToken;
      i := j + 1;
      Continue;
    end;
    if (ATemplate[i] = '}') and (i < Length(ATemplate)) and (ATemplate[i + 1] = '}') then
    begin
      Result := Result + '}';
      Inc(i, 2);
      Continue;
    end;
    Result := Result + ATemplate[i];
    Inc(i);
  end;
end;

function DaysInMonthCount(Year, Month: Integer): Integer;
begin
  Result := CDAYS_IN_MONTH[Month];
  if (Month = 2) and (Year mod 4 = 0) and
     ((Year mod 100 <> 0) or (Year mod 400 = 0)) then
    Result := 29;
end;

function ParseBoolText(const S: string; Default: Boolean): Boolean;
var
  T: String;
begin
  T := LowerCase(Trim(S));
  if (T = '1') or (T = 'true') or (T = 'yes') or (T = 'on') then
    Result := True
  else if (T = '0') or (T = 'false') or (T = 'no') or (T = 'off') then
    Result := False
  else
    Result := Default;
end;

function ParseRotationPeriodText(const S: string): TamLogRotationPeriod;
var
  T: String;
begin
  // FPC 3.2.2 does not support string selectors in case statements, so the
  // textual INI values are mapped with an if/else chain.
  T := LowerCase(Trim(S));
  if T = 'custom' then
    Result := lrpCustom
  else if T = 'hour' then
    Result := lrpHour
  else if T = 'day' then
    Result := lrpDay
  else if T = 'month' then
    Result := lrpMonth
  else if T = 'week' then
    Result := lrpWeek
  else
    Result := lrpNone;
end;

function ReadIniBool(AIni: TIniFile; const ASection, AIdent: string;
  const ADefault: Boolean): Boolean;
begin
  Result := ParseBoolText(ReadIniString(AIni, ASection, AIdent, ''),
    ADefault);
end;

function ParseDigits(const S: string; Pos, Len: Integer; out Value: Integer): Boolean;
var
  i: Integer;
begin
  Result := False;
  Value := 0;
  if (Pos < 1) or (Pos + Len - 1 > Length(S)) then
    Exit;
  for i := Pos to Pos + Len - 1 do
  begin
    if (S[i] < '0') or (S[i] > '9') then
      Exit;
    Value := Value * 10 + Ord(S[i]) - Ord('0');
  end;
  Result := True;
end;

function IsDigitChar(C: Char): Boolean; inline;
begin
  Result := (C >= '0') and (C <= '9');
end;

function TryParseDateText(const S: string; out Value: TDateTime): Boolean;
var
  T: String;
  Y, Mo, D, H, Mi, Se: Integer;
begin
  Result := False;
  Value := 0;
  T := Trim(S);
  if Length(T) < 10 then
    Exit;
  if (T[5] = '-') and (T[8] = '-') then
  begin
    if not ParseDigits(T, 1, 4, Y) or not ParseDigits(T, 6, 2, Mo) or
       not ParseDigits(T, 9, 2, D) then
      Exit;
  end
  else if (T[3] = '.') and (T[6] = '.') then
  begin
    if not ParseDigits(T, 1, 2, D) or not ParseDigits(T, 4, 2, Mo) or
       not ParseDigits(T, 7, 4, Y) then
      Exit;
  end
  else
  begin
    Exit;
  end;

  H := 0;
  Mi := 0;
  Se := 0;
  if Length(T) > 10 then
  begin
    if (Length(T) <> 19) or (T[11] <> ' ') or (T[14] <> ':') or (T[17] <> ':') then
      Exit;
    if not ParseDigits(T, 12, 2, H) or not ParseDigits(T, 15, 2, Mi) or
       not ParseDigits(T, 18, 2, Se) then
      Exit;
  end;

  if (Y < 1) or (Y > 9999) or (Mo < 1) or (Mo > 12) then
    Exit;
  if (D < 1) or (D > DaysInMonthCount(Y, Mo)) then
    Exit;
  if (H > 23) or (Mi > 59) or (Se > 59) then
    Exit;

  try
    Value := EncodeDate(Word(Y), Word(Mo), Word(D)) +
      EncodeTime(Word(H), Word(Mi), Word(Se), 0);
    Result := True;

  except
    Value := 0;
    Result := False;
  end;
end;

function MondayOfWeek(const DT: TDateTime): TDateTime;
var
  D: TDateTime;
  Dow: Integer;
begin
  D := Int(DT);
  Dow := DayOfWeek(D); // Sunday=1, Monday=2, ..., Saturday=7
  if Dow = 1 then
    Result := D - 6
  else
    Result := D - (Dow - 2);
end;

function SameRotationPeriod(const A, B: TDateTime; Period: TamLogRotationPeriod): Boolean;
var
  Y1, Y2, Mo1, Mo2, D1, D2, H1, H2, Mi1, Mi2, S1, S2, Ms1, Ms2: Word;
begin
  case Period of
    lrpHour:
      begin
        DecodeDate(A, Y1, Mo1, D1);
        DecodeDate(B, Y2, Mo2, D2);
        DecodeTime(A, H1, Mi1, S1, Ms1);
        DecodeTime(B, H2, Mi2, S2, Ms2);
        Result := (Y1 = Y2) and (Mo1 = Mo2) and (D1 = D2) and (H1 = H2);
      end;
    lrpDay:
      begin
        DecodeDate(A, Y1, Mo1, D1);
        DecodeDate(B, Y2, Mo2, D2);
        Result := (Y1 = Y2) and (Mo1 = Mo2) and (D1 = D2);
      end;
    lrpWeek:
      Result := MondayOfWeek(A) = MondayOfWeek(B);
    lrpMonth:
      begin
        DecodeDate(A, Y1, Mo1, D1);
        DecodeDate(B, Y2, Mo2, D2);
        Result := (Y1 = Y2) and (Mo1 = Mo2);
      end;
  else
    Result := True;
  end;
end;

function RotationDueForPeriod(const AFileStamp, ANow: TDateTime;
  Period: TamLogRotationPeriod; IntervalMs: Int64): Boolean;
begin
  Result := False;
  if (AFileStamp <= 0) or (ANow <= 0) then
    Exit;
  case Period of
    lrpHour, lrpDay, lrpWeek, lrpMonth:
      Result := not SameRotationPeriod(AFileStamp, ANow, Period);
    lrpCustom:
      if IntervalMs > 0 then
        Result := (DateTimeToMsec(ANow) - DateTimeToMsec(AFileStamp)) >= IntervalMs;
  end;
end;

function BuildRotatedFileName(const AFileName: string; Stamp: TDateTime): string;
var
  Dir, Name, Ext, Base, Candidate, StampText: string;
  n: Integer;
begin
  Dir := ExtractFilePath(AFileName);
  Name := ExtractFileName(AFileName);
  Ext := ExtractFileExt(Name);
  if Ext <> '' then
    Base := Copy(Name, 1, Length(Name) - Length(Ext))
  else
    Base := Name;
  StampText := string(FormatDateTime('yyyymmdd-hhnnss-zzz', Stamp));
  Candidate := Dir + Base + '-' + StampText;
  Result := Candidate + Ext;
  if not FileExists(TPlatformString(Result)) then
    Exit;
  n := 1;
  while n < CROTATED_SEQ_LIMIT do
  begin
    Result := Candidate + '-' + IntToStrU(n) + Ext;
    if not FileExists(TPlatformString(Result)) then
      Exit;
    Inc(n);
  end;
  raise Exception.Create('Cannot build unique rotated file name');
end;

// Parses a rotated file name shaped like <base>-YYYYMMDD-HHNNSS-ZZZ[-n]<ext>.
function TryParseRotatedFileName(const AFileName, ABaseName, AExt: string;
  out AMsec: Int64; out ASeq: Integer): Boolean;
var
  Prefix, Rest, ExtRest: string;
  Y, Mo, D, H, Mi, S, Ms, i: Integer;
  DT: TDateTime;
begin
  Result := False;
  AMsec := 0;
  ASeq := 0;
  Prefix := ABaseName + '-';
  if Copy(AFileName, 1, Length(Prefix)) <> Prefix then
    Exit;
  Rest := Copy(AFileName, Length(Prefix) + 1, MaxInt);
  if Length(Rest) < 19 then
    Exit;
  if (Rest[9] <> '-') or (Rest[16] <> '-') then
    Exit;
  if not ParseDigits(Rest, 1, 4, Y) or not ParseDigits(Rest, 5, 2, Mo) or
     not ParseDigits(Rest, 7, 2, D) or not ParseDigits(Rest, 10, 2, H) or
     not ParseDigits(Rest, 12, 2, Mi) or not ParseDigits(Rest, 14, 2, S) or
     not ParseDigits(Rest, 17, 3, Ms) then
    Exit;

  ExtRest := Copy(Rest, 20, MaxInt);
  if AExt <> '' then
  begin
    if Length(ExtRest) < Length(AExt) then
      Exit;
    if Copy(ExtRest, Length(ExtRest) - Length(AExt) + 1, Length(AExt)) <> AExt then
      Exit;
    ExtRest := Copy(ExtRest, 1, Length(ExtRest) - Length(AExt));
  end;
  if ExtRest <> '' then
  begin
    if (Length(ExtRest) < 2) or (ExtRest[1] <> '-') then
      Exit;
    for i := 2 to Length(ExtRest) do
      if not IsDigitChar(ExtRest[i]) then
        Exit;
    if not ParseDigits(ExtRest, 2, Length(ExtRest) - 1, ASeq) then
      Exit;
  end;

  if (Y < 1) or (Y > 9999) or (Mo < 1) or (Mo > 12) then
    Exit;
  if (D < 1) or (D > DaysInMonthCount(Y, Mo)) then
    Exit;
  if (H > 23) or (Mi > 59) or (S > 59) or (Ms > 999) then
    Exit;
  try
    DT := EncodeDate(Word(Y), Word(Mo), Word(D)) +
      EncodeTime(Word(H), Word(Mi), Word(S), Word(Ms));
    AMsec := DateTimeToMsec(DT);
    Result := True;

  except
    AMsec := 0;
    ASeq := 0;
    Result := False;
  end;
end;

procedure SortRotatedFiles(var Files: TRotatedFileArray);
var
  i, j: Integer;
  Tmp: TRotatedFileRec;
begin
  for i := 1 to High(Files) do
  begin
    Tmp := Files[i];
    j := i - 1;
    while (j >= 0) and
      ((Files[j].StampMsec > Tmp.StampMsec) or
       ((Files[j].StampMsec = Tmp.StampMsec) and (Files[j].Seq > Tmp.Seq)) or
       ((Files[j].StampMsec = Tmp.StampMsec) and (Files[j].Seq = Tmp.Seq) and
        (Files[j].FilePath > Tmp.FilePath))) do
    begin
      Files[j + 1] := Files[j];
      Dec(j);
    end;
    Files[j + 1] := Tmp;
  end;
end;

function GetFileInfo(const AFileName: string; out ASize: Int64;
  out AWriteTime: TDateTime): Boolean;
var
  SR: TSearchRec;
begin
  Result := False;
  ASize := 0;
  AWriteTime := 0;
  if FindFirst(TPlatformString(AFileName), faAnyFile, SR) = 0 then
  begin
    try
      if (SR.Attr and faDirectory) = 0 then
      begin
        ASize := SR.Size;
        try
          {$IFDEF FPC}
          AWriteTime := FileDateToDateTime(SR.Time);
          {$ELSE}
          AWriteTime := TFile.GetLastWriteTime(AFileName);
          {$ENDIF}

        except
          AWriteTime := 0;
        end;
        Result := True;
      end;

    finally
      FindClose(SR);
    end;
  end;
end;

// Checks whether the beginning of a line looks like the start of a log record.
// Only the fixed prefix is available while scanning, so the timestamp field is
// followed by ':' (lsNone without ThreadID), ', [status]' (no ThreadID),
// or ', ThreadID:' (default format).
function IsRecordMarkerText(const Head: String; HeadLen: Integer): Boolean;
var
  i, MarkerLen: Integer;
begin
  Result := False;
  if (HeadLen < 24) or (Length(Head) < 24) then
    Exit;
  if Head[24] = ':' then
  begin
    Result := True;
    Exit;
  end;
  if Head[24] <> ',' then
    Exit;
  MarkerLen := Length(CTHREAD_MARKER);
  if (HeadLen >= 23 + MarkerLen) and (Length(Head) >= 23 + MarkerLen) then
  begin
    Result := True;
    for i := 1 to MarkerLen do
      if Head[23 + i] <> CTHREAD_MARKER[i] then
      begin
        Result := False;
        Break;
      end;
    if Result then
      Exit;
  end;
  if (HeadLen >= 26) and (Length(Head) >= 26) and
     (Head[25] = ' ') and (Head[26] = '[') then
    Result := True;
end;

// Validates fixed-format timestamp fields directly instead of relying on
// exception-heavy EncodeDate/EncodeTime: cleaning calls this for every prefix
// and malformed/partial lines are expected input.
function TryParseLogTimestampText(const Head: String; out RecMsec: Int64): Boolean;
var
  Y, Mo, D, H, Mi, S, Ms: Integer;

  function Dgt(Pos: Integer): Integer;
  begin
    Result := Ord(Head[Pos]) - Ord('0');
  end;

  function AllDigits(Pos, Len: Integer): Boolean;
  var
    i: Integer;
  begin
    Result := False;
    for i := Pos to Pos + Len - 1 do
      if (Head[i] < '0') or (Head[i] > '9') then
        Exit;
    Result := True;
  end;

begin
  Result := False;
  RecMsec := 0;
  if Length(Head) < 23 then
    Exit;
  if not ((Head[5] = '-') and (Head[8] = '-') and (Head[11] = ' ') and
          (Head[14] = ':') and (Head[17] = ':') and (Head[20] = ':')) then
    Exit;
  if not (AllDigits(1, 4) and AllDigits(6, 2) and AllDigits(9, 2) and
          AllDigits(12, 2) and AllDigits(15, 2) and AllDigits(18, 2) and
          AllDigits(21, 3)) then
    Exit;

  Y := Dgt(1) * 1000 + Dgt(2) * 100 + Dgt(3) * 10 + Dgt(4);
  Mo := Dgt(6) * 10 + Dgt(7);
  D := Dgt(9) * 10 + Dgt(10);
  H := Dgt(12) * 10 + Dgt(13);
  Mi := Dgt(15) * 10 + Dgt(16);
  S := Dgt(18) * 10 + Dgt(19);
  Ms := Dgt(21) * 100 + Dgt(22) * 10 + Dgt(23);

  if (Y < 1) or (Y > 9999) or (Mo < 1) or (Mo > 12) then
    Exit;
  if (D < 1) or (D > DaysInMonthCount(Y, Mo)) then
    Exit;
  if (H > 23) or (Mi > 59) or (S > 59) or (Ms > 999) then
    Exit;

  try
    RecMsec := DateTimeToMsec(EncodeDate(Word(Y), Word(Mo), Word(D)) +
      EncodeTime(Word(H), Word(Mi), Word(S), Word(Ms)));
    Result := True;

  except
    Result := False;
    RecMsec := 0;
  end;
end;

// Probes file accessibility by opening and closing it; the caller reports the
// failure via semantic diagnostics instead of receiving an exception.
function IsLogFileWritable(const AFileName: string; out AError: string;
  out AExceptionClass: ExceptClass): Boolean;
var
  FS: TFileStream;
begin
  Result := False;
  AError := '';
  AExceptionClass := nil;
  try
    if FileExists(AFileName) then
      FS := TFileStream.Create(TPlatformString(AFileName), fmOpenWrite or fmShareDenyWrite)
    else
      FS := TFileStream.Create(TPlatformString(AFileName), fmCreate);
    try
      // The file is open (and created when missing) if Create succeeded above.

    finally
      FreeAndNil(FS);
    end;
    Result := True;

  except
    on E: Exception do
    begin
      AError := ExceptionText(E);
      AExceptionClass := ExceptClass(E.ClassType);
    end;
  end;
end;

procedure EncodedReaderInit(var R: TEncodedReader; AFS: TFileStream;
  AKind: TUnicodeReaderKind);
begin
  R.FS := AFS;
  R.Kind := AKind;
  SetLength(R.Buffer, CCOPY_CHUNK);
  R.BufPos := 0;
  R.BufLen := 0;
  R.BytesRead := 0;
end;

function EncodedReaderReadByte(var R: TEncodedReader; out B: Byte): Boolean;
begin
  Result := False;
  if R.BufPos >= R.BufLen then
  begin
    R.BufLen := R.FS.Read(R.Buffer[0], Length(R.Buffer));
    R.BufPos := 0;
    if R.BufLen <= 0 then
      Exit;
  end;
  B := R.Buffer[R.BufPos];
  Inc(R.BufPos);
  Inc(R.BytesRead);
  Result := True;
end;

procedure EncodedReaderUnreadByte(var R: TEncodedReader);
begin
  if R.BufPos > 0 then
    Dec(R.BufPos);
  if R.BytesRead > 0 then
    Dec(R.BytesRead);
end;

function EncodedReaderNextCP(var R: TEncodedReader; out CP: Cardinal): Boolean;
var
  B0, B1, B2, B3: Byte;
  i: Integer;
begin
  Result := False;
  CP := 0;
  case R.Kind of
    urkUtf16LE, urkUtf16BE:
      begin
        if not EncodedReaderReadByte(R, B0) or
           not EncodedReaderReadByte(R, B1) then
          Exit;
        if R.Kind = urkUtf16LE then
          CP := Cardinal(B0) or (Cardinal(B1) shl 8)
        else
          CP := (Cardinal(B0) shl 8) or Cardinal(B1);
        if (CP >= $D800) and (CP <= $DBFF) then
        begin
          if EncodedReaderReadByte(R, B2) and
             EncodedReaderReadByte(R, B3) then
          begin
            if R.Kind = urkUtf16LE then
              i := Integer(B2) or (Integer(B3) shl 8)
            else
              i := (Integer(B2) shl 8) or Integer(B3);
            if (i >= $DC00) and (i <= $DFFF) then
            begin
              CP := $10000 + ((CP - $D800) shl 10) + Cardinal(i - $DC00);
            end
            else
            begin
              EncodedReaderUnreadByte(R);
              EncodedReaderUnreadByte(R);
            end;
          end;
        end;
        Result := True;
      end;

    urkUtf32LE, urkUtf32BE:
      begin
        if not EncodedReaderReadByte(R, B0) or
           not EncodedReaderReadByte(R, B1) or
           not EncodedReaderReadByte(R, B2) or
           not EncodedReaderReadByte(R, B3) then
          Exit;
        if R.Kind = urkUtf32LE then
          CP := Cardinal(B0) or (Cardinal(B1) shl 8) or
                (Cardinal(B2) shl 16) or (Cardinal(B3) shl 24)
        else
          CP := (Cardinal(B0) shl 24) or (Cardinal(B1) shl 16) or
                (Cardinal(B2) shl 8) or Cardinal(B3);
        Result := True;
      end;
  end;
end;

// Finds the byte offset for ASCII-compatible encodings (UTF-8, ANSI/OEM,
// multibyte code pages): LF (10) and the ASCII record markers have identical
// byte values, so scanning raw bytes is fast and sufficient without decoding.
function FindCleanCutOffsetBytes(const AFileName: string; const APreamble: TBytes;
  CutoffMsec: Int64; out CutOffset: Int64): Boolean;
var
  FS: TFileStream;
  Chunk, Header: TBytes;
  n, i, HeadLen: Integer;
  PosAbs, LineStart: Int64;
  InOld, StopScan, FoundCut, PreambleMatch, HasPreamble: Boolean;
  RecMsec: Int64;
  Head: String;
  B: Byte;

  procedure ProcessLine;
  begin
    if HeadLen = 0 then
      Exit;
    if IsRecordMarkerText(Head, HeadLen) then
    begin
      if TryParseLogTimestampText(Head, RecMsec) then
      begin
        if RecMsec <= CutoffMsec then
        begin
          InOld := True;
        end
        else
        begin
          if InOld then
          begin
            CutOffset := LineStart;
            FoundCut := True;
          end;
          StopScan := True;
        end;
      end
      else
      begin
        // Looks like a record start but the timestamp is malformed; treat the
        // record as current so cleaning never deletes data on a bad header.
        if InOld then
        begin
          CutOffset := LineStart;
          FoundCut := True;
        end;
        StopScan := True;
      end;
    end;
  end;

begin
  Result := False;
  CutOffset := 0;
  Header := nil;
  Chunk := nil;
  if not FileExists(TPlatformString(AFileName)) then
    Exit;

  FS := TFileStream.Create(TPlatformString(AFileName), fmOpenRead or fmShareDenyNone);
  try
    PosAbs := 0;
    HasPreamble := Length(APreamble) > 0;
    if HasPreamble and (FS.Size >= Length(APreamble)) then
    begin
      SetLength(Header, Length(APreamble));
      if FS.Read(Header[0], Length(APreamble)) = Length(APreamble) then
      begin
        PreambleMatch := True;
        for i := 0 to High(APreamble) do
          if Header[i] <> APreamble[i] then
          begin
            PreambleMatch := False;
            Break;
          end;
        if PreambleMatch then
          PosAbs := Length(APreamble);
      end;
    end;
    FS.Position := PosAbs;

    SetLength(Chunk, CCOPY_CHUNK);
    Head := '';
    HeadLen := 0;
    LineStart := PosAbs;
    InOld := False;
    StopScan := False;
    FoundCut := False;
    RecMsec := 0;

    while not StopScan do
    begin
      n := FS.Read(Chunk[0], Length(Chunk));
      if n <= 0 then
        Break;
      for i := 0 to n - 1 do
      begin
        B := Chunk[i];
        if B = 10 then
        begin
          ProcessLine;
          if StopScan then
            Break;
          HeadLen := 0;
          LineStart := PosAbs + 1;
        end
        else
        begin
          if HeadLen < CHEAD_MAX_CHARS then
          begin
            SetLength(Head, HeadLen + 1);
            Head[HeadLen + 1] := Char(B);
          end;
          Inc(HeadLen);
        end;
        Inc(PosAbs);
      end;
    end;

    if (not StopScan) and (HeadLen > 0) then
      ProcessLine;

    if FoundCut then
    begin
      Result := True;
    end
    else if InOld then
    begin
      CutOffset := PosAbs;
      Result := True;
    end;

  finally
    FreeAndNil(FS);
  end;
end;

// Finds the offset of the first record that must remain after removing old
// records, honoring the file encoding and optional BOM. Returns False when
// there is nothing to clean.
// UTF-16/UTF-32 content is scanned as code points, not raw bytes, because byte
// 0x0A can occur inside multi-byte code units in those encodings.
function FindCleanCutOffset(const AFileName: string; Encoding: TEncoding;
  CutoffMsec: Int64; out CutOffset: Int64): Boolean;
var
  FS: TFileStream;
  Reader: TEncodedReader;
  CP: Cardinal;
  Kind: TUnicodeReaderKind;
  Head: String;
  HeadLen: Integer;
  LineStart, PosAbs: Int64;
  InOld, StopScan, FoundCut, FirstCP: Boolean;
  RecMsec: Int64;

  procedure ProcessLine;
  begin
    if HeadLen = 0 then
      Exit;
    if IsRecordMarkerText(Head, HeadLen) then
    begin
      if TryParseLogTimestampText(Head, RecMsec) then
      begin
        if RecMsec <= CutoffMsec then
        begin
          InOld := True;
        end
        else
        begin
          if InOld then
          begin
            CutOffset := LineStart;
            FoundCut := True;
          end;
          StopScan := True;
        end;
      end
      else
      begin
        if InOld then
        begin
          CutOffset := LineStart;
          FoundCut := True;
        end;
        StopScan := True;
      end;
    end;
  end;

begin
  Result := False;
  CutOffset := 0;
  CP := Encoding.CodePage;
  case CP of
    1200: Kind := urkUtf16LE;
    1201: Kind := urkUtf16BE;
    12000: Kind := urkUtf32LE;
    12001: Kind := urkUtf32BE;
  else
    begin
      Result := FindCleanCutOffsetBytes(AFileName, Encoding.GetPreamble,
        CutoffMsec, CutOffset);
      Exit;
    end;
  end;

  if not FileExists(TPlatformString(AFileName)) then
    Exit;

  FS := TFileStream.Create(TPlatformString(AFileName), fmOpenRead or fmShareDenyNone);
  try
    Reader.Buffer := nil;
    EncodedReaderInit(Reader, FS, Kind);
    Head := '';
    HeadLen := 0;
    LineStart := 0;
    InOld := False;
    StopScan := False;
    FoundCut := False;
    FirstCP := True;
    RecMsec := 0;

    while not StopScan do
    begin
      if not EncodedReaderNextCP(Reader, CP) then
        Break;
      if FirstCP then
      begin
        FirstCP := False;
        if CP = $FEFF then
        begin
          LineStart := Reader.BytesRead;
          Continue;
        end;
        LineStart := 0;
      end;

      if CP = 10 then
      begin
        ProcessLine;
        if StopScan then
          Break;
        HeadLen := 0;
        LineStart := Reader.BytesRead;
      end
      else
      begin
        if HeadLen < CHEAD_MAX_CHARS then
        begin
          SetLength(Head, HeadLen + 1);
          if CP <= $FFFF then
            Head[HeadLen + 1] := Char(CP)
          else
            Head[HeadLen + 1] := '?';
        end;
        Inc(HeadLen);
      end;
    end;

    if (not StopScan) and (HeadLen > 0) then
      ProcessLine;

    PosAbs := Reader.BytesRead;
    if FoundCut then
    begin
      Result := True;
    end
    else if InOld then
    begin
      CutOffset := PosAbs;
      Result := True;
    end;

  finally
    FreeAndNil(FS);
  end;
end;

// Recovers from an interrupted compaction: if the active file is missing but
// .compact.bak exists, restore the backup; if the active file is in place,
// remove leftover temporary/backup files.
procedure RecoverCompactionFiles(const AFileName: string);
var
  TempName, BackupName: string;
begin
  TempName := AFileName + CCOMPACT_TMP_SUFFIX;
  BackupName := AFileName + CCOMPACT_BAK_SUFFIX;
  if (not FileExists(TPlatformString(AFileName))) and
     FileExists(TPlatformString(BackupName)) then
  begin
    if not RenameFileNoHint(BackupName, AFileName) then
      raise Exception.Create(TPlatformString('Log recovery: cannot restore "' + AFileName + '"'));
  end;
  if FileExists(TPlatformString(AFileName)) then
  begin
    if FileExists(TPlatformString(BackupName)) then
      DeleteFile(TPlatformString(BackupName));
    if FileExists(TPlatformString(TempName)) then
      DeleteFile(TPlatformString(TempName));
  end;
end;

// Atomically/safely replaces the active file with a prepared temporary file.
function ReplaceLogFile(const AFileName, ATempName, ABackupName: string): Boolean;
begin
  {$IFDEF FPC}
  Result := False;
    {$IFDEF UNIX}
  // On POSIX, rename atomically replaces an existing file.
  Result := RenameFileNoHint(ATempName, AFileName);
    {$ELSE}
  // FPC Windows: keep a backup, replace, and roll back on failure.
  if FileExists(TPlatformString(ABackupName)) then
    DeleteFile(TPlatformString(ABackupName));
  if not RenameFileNoHint(AFileName, ABackupName) then
    Exit;
  if RenameFileNoHint(ATempName, AFileName) then
  begin
    DeleteFile(TPlatformString(ABackupName));
    Result := True;
  end
  else
  begin
    RenameFileNoHint(ABackupName, AFileName);
    Result := False;
  end;
    {$ENDIF}
  {$ELSE}
  // Delphi Windows: TFile.Replace uses ReplaceFile (atomic replace + backup).
  try
    if FileExists(ABackupName) then
      DeleteFile(ABackupName);
    TFile.Replace(ATempName, AFileName, ABackupName);
    if FileExists(ABackupName) then
      DeleteFile(ABackupName);
    Result := True;

  except
    Result := False;
  end;
  {$ENDIF}
end;

// Safe file cleaning: retained records are copied to a temporary file in the
// same directory, then the original file is replaced (with a .compact.bak
// backup during replacement). The encoding and BOM (when present in the source
// file) are preserved. Returns the new file size.
function CompactLogFile(const AFileName: string; Encoding: TEncoding;
  CutOffset: Int64): Int64;
var
  Src, Dst: TFileStream;
  Chunk, Bom, Head: TBytes;
  TempName, BackupName: string;
  Remaining, ToRead: Int64;
  n, i: Integer;
  HasBom: Boolean;
begin
  Result := 0;
  Chunk := nil;
  Bom := nil;
  Head := nil;
  TempName := AFileName + CCOMPACT_TMP_SUFFIX;
  BackupName := AFileName + CCOMPACT_BAK_SUFFIX;
  RecoverCompactionFiles(AFileName);

  Src := TFileStream.Create(TPlatformString(AFileName), fmOpenRead or fmShareDenyWrite);
  try
    if CutOffset < 0 then
      CutOffset := 0;
    if CutOffset > Src.Size then
      CutOffset := Src.Size;

    Bom := Encoding.GetPreamble;
    HasBom := False;
    // Without a preamble there is nothing to detect; also avoids indexing an
    // empty dynamic array when the encoding has no BOM.
    if (Length(Bom) > 0) and (Src.Size >= Length(Bom)) then
    begin
      SetLength(Head, Length(Bom));
      Src.Position := 0;
      if Src.Read(Head[0], Length(Bom)) = Length(Bom) then
      begin
        HasBom := True;
        for i := 0 to High(Bom) do
          if Head[i] <> Bom[i] then
          begin
            HasBom := False;
            Break;
          end;
      end;
    end;
    Src.Position := CutOffset;

    Dst := TFileStream.Create(TPlatformString(TempName), fmCreate);
    try
      SetLength(Chunk, CCOPY_CHUNK);
      Remaining := Src.Size - CutOffset;
      if (Remaining > 0) and HasBom then
      begin
        Dst.WriteBuffer(Bom[0], Length(Bom));
        Inc(Result, Length(Bom));
      end;
      while Remaining > 0 do
      begin
        if Remaining > Length(Chunk) then
          ToRead := Length(Chunk)
        else
          ToRead := Remaining;
        n := Src.Read(Chunk[0], Integer(ToRead));
        if n <> Integer(ToRead) then
          raise Exception.Create('Log compact: read failed');
        Dst.WriteBuffer(Chunk[0], n);
        Inc(Result, n);
        Dec(Remaining, n);
      end;

    finally
      FreeAndNil(Dst);
    end;

  finally
    FreeAndNil(Src);
  end;

  if FileExists(TPlatformString(BackupName)) then
    DeleteFile(TPlatformString(BackupName));
  if not ReplaceLogFile(AFileName, TempName, BackupName) then
  begin
    DeleteFile(TPlatformString(TempName));
    raise Exception.Create(TPlatformString('Log compact: cannot replace "' + AFileName + '"'));
  end;
end;
{$ENDREGION}

{$REGION 'TTamUtf32Encoding methods'}
constructor TTamUtf32Encoding.Create(ABigEndian: Boolean);
begin
  inherited Create;
  FBigEndian := ABigEndian;
  FIsSingleByte := False;
  FMaxCharSize := 4;
end;

function TTamUtf32Encoding.Clone: TEncoding;
begin
  Result := TTamUtf32Encoding.Create(FBigEndian);
end;

function TTamUtf32Encoding.GetCodePage: Cardinal;
begin
  if FBigEndian then
    Result := 12001
  else
    Result := 12000;
end;

function TTamUtf32Encoding.GetEncodingName: UnicodeString;
begin
  if FBigEndian then
    Result := 'utf-32be'
  else
    Result := 'utf-32le';
end;

function TTamUtf32Encoding.GetPreamble: TBytes;
begin
  Result := nil;
  SetLength(Result, 4);
  if FBigEndian then
  begin
    Result[0] := $00;
    Result[1] := $00;
    Result[2] := $FE;
    Result[3] := $FF;
  end
  else
  begin
    Result[0] := $FF;
    Result[1] := $FE;
    Result[2] := $00;
    Result[3] := $00;
  end;
end;

function TTamUtf32Encoding.GetMaxByteCount(CharCount: Integer): Integer;
begin
  Result := CharCount * 4;
end;

function TTamUtf32Encoding.GetMaxCharCount(ByteCount: Integer): Integer;
begin
  // Allow a partial trailing code unit and worst-case surrogate pair expansion.
  Result := ((ByteCount div 4) + 1) * 2;
end;

function TTamUtf32Encoding.DecodeOne(Bytes: PByte; AvailableBytes: Integer;
  out CP: Cardinal; out Used: Integer): Boolean;
var
  B0, B1, B2, B3: Byte;
begin
  Result := False;
  CP := 0;
  Used := 0;
  if AvailableBytes < 4 then
    Exit;
  B0 := Bytes^;
  Inc(Bytes);
  B1 := Bytes^;
  Inc(Bytes);
  B2 := Bytes^;
  Inc(Bytes);
  B3 := Bytes^;
  if FBigEndian then
    CP := (Cardinal(B0) shl 24) or (Cardinal(B1) shl 16) or
          (Cardinal(B2) shl 8) or Cardinal(B3)
  else
    CP := Cardinal(B0) or (Cardinal(B1) shl 8) or
          (Cardinal(B2) shl 16) or (Cardinal(B3) shl 24);
  Used := 4;
  Result := True;
end;

// PUtf32Char is a 16-bit character pointer on Delphi/FPC, so a UTF-16 surrogate
// pair occupies two input elements but represents one UTF-32 code point.
function TTamUtf32Encoding.GetByteCount(Chars: PUtf32Char; CharCount: Integer): Integer;
var
  i: Integer;
  U, U2: Cardinal;
begin
  Result := 0;
  i := 0;
  while i < CharCount do
  begin
    U := Ord(Chars[i]) and $FFFF;
    if (U >= $D800) and (U <= $DBFF) and (i + 1 < CharCount) then
    begin
      U2 := Ord(Chars[i + 1]) and $FFFF;
      if (U2 >= $DC00) and (U2 <= $DFFF) then
        Inc(i);
    end;
    Inc(Result, 4);
    Inc(i);
  end;
end;

function TTamUtf32Encoding.GetBytes(Chars: PUtf32Char; CharCount: Integer;
  Bytes: PByte; ByteCount: Integer): Integer;
var
  i, j: Integer;
  U, U2, CP: Cardinal;

  procedure PutCP(AValue: Cardinal);
  begin
    if j + 4 > ByteCount then
      Exit;
    if FBigEndian then
    begin
      Bytes[j] := Byte((AValue shr 24) and $FF);
      Bytes[j + 1] := Byte((AValue shr 16) and $FF);
      Bytes[j + 2] := Byte((AValue shr 8) and $FF);
      Bytes[j + 3] := Byte(AValue and $FF);
    end
    else
    begin
      Bytes[j] := Byte(AValue and $FF);
      Bytes[j + 1] := Byte((AValue shr 8) and $FF);
      Bytes[j + 2] := Byte((AValue shr 16) and $FF);
      Bytes[j + 3] := Byte((AValue shr 24) and $FF);
    end;
    Inc(j, 4);
  end;

begin
  j := 0;
  i := 0;
  while i < CharCount do
  begin
    if j + 4 > ByteCount then
      Break;
    U := Ord(Chars[i]) and $FFFF;
    if (U >= $D800) and (U <= $DBFF) and (i + 1 < CharCount) then
    begin
      U2 := Ord(Chars[i + 1]) and $FFFF;
      if (U2 >= $DC00) and (U2 <= $DFFF) then
      begin
        CP := $10000 + ((U - $D800) shl 10) + (U2 - $DC00);
        Inc(i);
      end
      else
      begin
        CP := $FFFD;
      end;
    end
    else if (U >= $D800) and (U <= $DFFF) then
    begin
      CP := $FFFD;
    end
    else
    begin
      CP := U;
    end;
    PutCP(CP);
    Inc(i);
  end;
  Result := j;
end;

function TTamUtf32Encoding.GetCharCount(Bytes: PByte; ByteCount: Integer): Integer;
var
  i: Integer;
  CP: Cardinal;
  Used: Integer;
begin
  // Each UTF-32 code point above U+FFFF is represented by two UTF-16 chars.
  Result := 0;
  i := 0;
  while i + 3 < ByteCount do
  begin
    if not DecodeOne(@Bytes[i], ByteCount - i, CP, Used) then
      Break;
    if CP > $FFFF then
      Inc(Result, 2)
    else
      Inc(Result, 1);
    Inc(i, Used);
  end;
end;

function TTamUtf32Encoding.GetChars(Bytes: PByte; ByteCount: Integer;
  Chars: PUtf32Char; CharCount: Integer): Integer;
var
  i, j: Integer;
  CP: Cardinal;
  Used: Integer;

  // Emits one UTF-16 code unit; non-BMP values are split by this function.
  procedure PutUnit(AUnit: Word);
  begin
    if j >= CharCount then
      Exit;
    Chars[j] := WideChar(AUnit);
    Inc(j);
  end;

begin
  j := 0;
  i := 0;
  while (i + 3 < ByteCount) and (j < CharCount) do
  begin
    if not DecodeOne(@Bytes[i], ByteCount - i, CP, Used) then
      Break;
    if CP <= $FFFF then
    begin
      PutUnit(Word(CP));
    end
    else
    begin
      Dec(CP, $10000);
      PutUnit(Word($D800 + (CP shr 10)));
      PutUnit(Word($DC00 + (CP and $3FF)));
    end;
    Inc(i, Used);
  end;
  Result := j;
end;

{$IFDEF FPC}
// FPC's TEncoding declares these methods; unused parameters are intentionally
// ignored because this class only implements Unicode UTF-32 conversion.
{$push}{$warn 5024 off}
function TTamUtf32Encoding.GetAnsiBytes(Chars: PAnsiChar; CharCount: Integer): TBytes;
begin
  Result := nil;
end;

function TTamUtf32Encoding.GetAnsiString(Bytes: PByte; ByteCount: Integer): AnsiString;
begin
  Result := '';
end;
{$pop}
{$ENDIF}
{$ENDREGION}

{ TamLogger }

procedure TamLogger.RecordErrorLocked(const Msg: String; Kind: TamLogErrorKind; E: Exception;
  AExceptionClass: ExceptClass);
begin
  Inc(FFailCount);
  FLastError := Msg;
  FLastErrorKind := Kind;
  if E <> nil then
    FLastErrorException := ExceptClass(E.ClassType)
  else
    FLastErrorException := AExceptionClass;
end;

procedure TamLogger.RecordError(const Msg: String; Kind: TamLogErrorKind; E: Exception;
  AExceptionClass: ExceptClass);
begin
  cs.Enter;
  try
    RecordErrorLocked(Msg, Kind, E, AExceptionClass);

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.InvokeOnLog(Handler: TNotifyEvent);
begin
  if not Assigned(Handler) then
    Exit;
  try
    Handler(Self);

  except
    on E: Exception do
    begin
      // Handler failures must not propagate into Log or discard the message
      // already stored in the buffer; keep them in diagnostics as leHandler.
      RecordError('OnLog: ' + ExceptionText(E), leHandler, E);
    end;
  end;
end;

procedure TamLogger.AddToHistory(const Value: String);
var
  i: Integer;
begin
  // cs is already held by the caller.
  if FHistoryCount >= Length(FHistory) then
  begin
    for i := 0 to High(FHistory) - 1 do
      FHistory[i] := FHistory[i + 1];
    FHistory[High(FHistory)] := Value;
  end
  else
  begin
    FHistory[FHistoryCount] := Value;
    Inc(FHistoryCount);
  end;
end;

procedure TamLogger.AppendToBuffer(const Data: TBytes);
var
  NeedLen, NewCap: Integer;
begin
  if Length(Data) = 0 then
    Exit;
  NeedLen := FBufPos + Length(Data);
  if NeedLen > Length(FBuf) then
  begin
    NewCap := Length(FBuf);
    if NewCap < 4096 then
      NewCap := 4096;
    // Grow geometrically so many large/multiline records do not cause
    // quadratic reallocation of the buffer.
    while NewCap < NeedLen do
    begin
      if NewCap > MaxInt div 2 then
        NewCap := NeedLen
      else
        NewCap := NewCap * 2;
    end;
    SetLength(FBuf, NewCap);
  end;
  Move(Data[0], FBuf[FBufPos], Length(Data));
  Inc(FBufPos, Length(Data));
end;

function TamLogger.FormatLogLine(const Text: String; Status: TamLogStatus): String;
var
  Prefix: String;
begin
  Prefix := string(FormatDateTime('yyyy-mm-dd hh:mm:ss:zzz', Now));
  if FWriteThreadId then
    Prefix := Prefix + ', ' + CTHREAD_LABEL + ':' +
      IntToStrU(Int64(CurrentThreadIDValue));
  if Status = lsNone then
    Prefix := Prefix + ': '
  else
    Prefix := Prefix + ', [' + TamLogStatusName[Status] + ']: ';
  Result := Prefix + Trim(Text) + sLineBreak;
end;

function TamLogger.RotationDue(const AFileStamp, ANow: TDateTime): Boolean;
begin
  Result := FRotationEnabled and
    RotationDueForPeriod(AFileStamp, ANow, FRotationPeriod, FRotationInterval);
end;

function TamLogger.RotationTriggered: Boolean;
begin
  Result := False;
  if not FRotationEnabled then
    Exit;
  if FCurrentFileSize <= 0 then
    Exit;
  if (FRotationMaxSize > 0) and (FCurrentFileSize + FBufPos > FRotationMaxSize) then
  begin
    Result := True;
    Exit;
  end;
  if (FRotationPeriod <> lrpNone) and (FCurrentFileStamp > 0) and
     RotationDue(FCurrentFileStamp, Now) then
    Result := True;
end;

function TamLogger.RotationFlushBeforeAppend(NewBytes: Integer): Boolean;
begin
  Result := False;
  if (not FRotationEnabled) or (FBufPos <= 0) then
    Exit;
  if (FRotationMaxSize > 0) and (FCurrentFileSize + FBufPos + NewBytes > FRotationMaxSize) then
  begin
    Result := True;
    Exit;
  end;
  if (FRotationPeriod <> lrpNone) and (FCurrentFileSize > 0) and (FCurrentFileStamp > 0) and
     RotationDue(FCurrentFileStamp, Now) then
    Result := True;
end;

function TamLogger.CleanupRotatedFiles: Boolean;
var
  Dir, BaseName, Ext, Mask, RecName: string;
  SR: TSearchRec;
  Files: TRotatedFileArray;
  Count, i, MaxArchived, Seq: Integer;
  StampMsec, CutoffMsec, TempCutoff: Int64;
  HasCutoff, NeedDelete: Boolean;
begin
  Result := False;
  if (FFilename = '') or (not FRotationEnabled) then
    Exit;
  if (FRotationMaxFiles <= 0) and (FRotationMaxAge <= 0) and (FRotationCutoffDate <= 0) then
    Exit;
  try
    Dir := ExtractFilePath(FFilename);
    BaseName := ExtractFileName(FFilename);
    Ext := ExtractFileExt(BaseName);
    if Ext <> '' then
      BaseName := Copy(BaseName, 1, Length(BaseName) - Length(Ext));
    Mask := Dir + BaseName + '-' + '*' + Ext;
    Count := 0;
    Files := nil;
    if FindFirst(TPlatformString(Mask), faAnyFile, SR) = 0 then
    begin
      try
        repeat
          if (SR.Attr and faDirectory) = 0 then
          begin
            RecName := UnicodeString(SR.Name);
            if TryParseRotatedFileName(RecName, BaseName, Ext, StampMsec, Seq) then
            begin
              SetLength(Files, Count + 1);
              Files[Count].FilePath := Dir + RecName;
              Files[Count].StampMsec := StampMsec;
              Files[Count].Seq := Seq;
              Inc(Count);
            end;
          end;
        until FindNext(SR) <> 0;

      finally
        FindClose(SR);
      end;
    end;
    if Count = 0 then
      Exit;

    SortRotatedFiles(Files);

    HasCutoff := False;
    CutoffMsec := 0;
    // RotationMaxAge and RotationCutoffDate may both be set; keep the later
    // (stricter) cutoff so both retention rules are honored.
    if FRotationMaxAge > 0 then
    begin
      TempCutoff := DateTimeToMsec(Now);
      if FRotationMaxAge >= TempCutoff then
        CutoffMsec := Low(Int64)
      else
        CutoffMsec := TempCutoff - FRotationMaxAge;
      HasCutoff := True;
    end;
    if FRotationCutoffDate > 0 then
    begin
      TempCutoff := DateTimeToMsec(FRotationCutoffDate);
      if (not HasCutoff) or (TempCutoff > CutoffMsec) then
        CutoffMsec := TempCutoff;
      HasCutoff := True;
    end;

    if FRotationMaxFiles > 0 then
      MaxArchived := FRotationMaxFiles - 1
    else
      MaxArchived := Count;

    for i := 0 to Count - 1 do
    begin
      NeedDelete := False;
      if HasCutoff and (Files[i].StampMsec < CutoffMsec) then
        NeedDelete := True;
      if (FRotationMaxFiles > 0) and (i < Count - MaxArchived) then
        NeedDelete := True;
      if NeedDelete then
      begin
        if DeleteFile(TPlatformString(Files[i].FilePath)) then
          Result := True
        else
          RecordErrorLocked('Rotation cleanup: cannot delete "' + Files[i].FilePath + '"', leRotate);
      end;
    end;

  except
    on E: Exception do
    begin
      RecordErrorLocked('Rotation cleanup: ' + ExceptionText(E), leRotate, E);
    end;
  end;
end;

procedure TamLogger.RotateIfNeeded;
var
  RotatedName: string;
begin
  if not RotationTriggered then
    Exit;
  try
    RotatedName := BuildRotatedFileName(FFilename, Now);
    if not RenameFileNoHint(FFilename, RotatedName) then
      raise Exception.Create(TPlatformString('Cannot rename "' + FFilename + '" to "' + RotatedName + '"'));
    FCurrentFileSize := 0;
    FCurrentFileStamp := 0;
    CleanupRotatedFiles;

  except
    on E: Exception do
    begin
      RecordErrorLocked('Rotation: ' + ExceptionText(E), leRotate, E);
    end;
  end;
end;

procedure TamLogger.DoDump;
var
  FS: TFileStream;
  Bom: TBytes;
  FileExisted, WasEmpty: Boolean;
begin
  if (FBufPos <= 0) or (not FReady) then
    Exit;
  try
    if FRotationEnabled then
      RotateIfNeeded;
    FileExisted := FileExists(TPlatformString(FFilename));
    if not FileExisted then
    begin
      // Keep the metadata reset consistent even if the subsequent create fails.
      FCurrentFileSize := 0;
      FCurrentFileStamp := 0;
    end;
    if FileExisted then
      FS := TFileStream.Create(TPlatformString(FFilename),
        fmOpenWrite or fmShareDenyWrite)
    else
      FS := TFileStream.Create(TPlatformString(FFilename), fmCreate);
    try
      if FileExisted then
        FS.Seek(0, soEnd);
      FCurrentFileSize := FS.Position;
      WasEmpty := (FCurrentFileSize = 0);
      // Write the preamble only once, when the file has no bytes yet.
      if WasEmpty and FWriteBom then
      begin
        Bom := FEncoding.GetPreamble;
        if Length(Bom) > 0 then
          FS.WriteBuffer(Bom[0], Length(Bom));
      end;
      FS.WriteBuffer(FBuf[0], FBufPos);
      FCurrentFileSize := FS.Position;

    finally
      FreeAndNil(FS);
    end;
    if WasEmpty then
      FCurrentFileStamp := Now;
    FBufPos := 0;

  except
    on E: Exception do
    begin
      RecordErrorLocked('Write "' + FFilename + '": ' + ExceptionText(E), leWrite, E);
    end;
  end;
end;

function TamLogger.DoClean: Boolean;
var
  CutoffMsec, CutOffset: Int64;
begin
  Result := False;
  if (FKeepInterval <= 0) or (FFilename = '') then
    Exit;
  try
    RecoverCompactionFiles(FFilename);
    CutoffMsec := DateTimeToMsec(Now) - FKeepInterval;
    if not FindCleanCutOffset(FFilename, FEncoding, CutoffMsec, CutOffset) then
      Exit;
    if CutOffset <= 0 then
      Exit;
    FCurrentFileSize := CompactLogFile(FFilename, FEncoding, CutOffset);
    if FCurrentFileSize <= 0 then
      FCurrentFileStamp := 0;
    Result := True;

  except
    on E: Exception do
    begin
      RecordErrorLocked('CleanOldRows: ' + ExceptionText(E), leClean, E);
    end;
  end;
end;

procedure TamLogger.CreateWriteThread;
begin
  if FWriteThread <> nil then
    Exit;
  FWriteEvent.ResetEvent;
  FWriteThread := TamWriterThread.Create(True);
  try
    FWriteThread.Log := Self;
    FWriteThread.Start;

  except
    FreeAndNil(FWriteThread);
    raise;
  end;
end;

procedure TamLogger.FreeWriteThread;
var
  T: TamWriterThread;
begin
  T := FWriteThread;
  if T = nil then
    Exit;
  FWriteThread := nil;
  T.Terminate;
  FWriteEvent.SetEvent;
  T.WaitFor;
  FreeAndNil(T);
end;

procedure TamLogger.CreateCleanThread;
begin
  if FCleanThread <> nil then
    Exit;
  FCleanEvent.ResetEvent;
  FCleanThread := TamCleanerThread.Create(True);
  try
    FCleanThread.Log := Self;
    FCleanThread.Start;

  except
    FreeAndNil(FCleanThread);
    raise;
  end;
end;

procedure TamLogger.FreeCleanThread;
var
  T: TamCleanerThread;
begin
  T := FCleanThread;
  if T = nil then
    Exit;
  FCleanThread := nil;
  T.Terminate;
  FCleanEvent.SetEvent;
  T.WaitFor;
  FreeAndNil(T);
end;

procedure TamLogger.EnsureThreads;
var
  NeedWriter, NeedCleaner: Boolean;
begin
  if IsDesignTime then
    Exit;
  if (not FInitialized) and IsLoadingComponent then
    Exit;
  // Called while FLifecycleCS is held; file/thread operations use separate cs.
  NeedWriter := FReady and (FSaveInterval > 0);
  NeedCleaner := FReady and (FClearInterval > 0) and
    ((FKeepInterval > 0) or (FRotationEnabled and
      ((FRotationMaxFiles > 0) or (FRotationMaxAge > 0) or (FRotationCutoffDate > 0))));

  try
    if NeedWriter then
    begin
      if FWriteThread = nil then
        CreateWriteThread
      else
        FWriteEvent.SetEvent;
    end
    else
    begin
      FreeWriteThread;
    end;

  except
    on E: Exception do
    begin
      RecordError('Writer thread: ' + ExceptionText(E), leThread, E);
    end;
  end;

  try
    if NeedCleaner then
    begin
      if FCleanThread = nil then
        CreateCleanThread
      else
        FCleanEvent.SetEvent;
    end
    else
    begin
      FreeCleanThread;
    end;

  except
    on E: Exception do
    begin
      RecordError('Cleaner thread: ' + ExceptionText(E), leThread, E);
    end;
  end;
end;

function TamLogger.IsDesignTime: Boolean;
begin
  Result := (csDesigning in ComponentState) or
    ((Owner <> nil) and (csDesigning in Owner.ComponentState));
end;

function TamLogger.IsLoadingComponent: Boolean;
begin
  Result := (csLoading in ComponentState) or
    ((Owner <> nil) and (csLoading in Owner.ComponentState));
end;

procedure TamLogger.InitializeRuntime;
var
  Name: string;
begin
  if FInitialized then
    Exit;
  FInitialized := True;
  if IsDesignTime then
    Exit;
  if FFilenameTemplate <> '' then
    Name := ResolvePathRelativeToExe(ResolveFilenameTemplate(FFilenameTemplate, Now))
  else
    Name := FFilename;
  if Trim(Name) = '' then
    Name := ExtractFilePath(ParamStr(0)) + CDEFAULT_FILENAME;
  OpenLogFile(Name, False);
end;

procedure TamLogger.Loaded;
begin
  inherited Loaded;
  if IsDesignTime then
    Exit;
  try
    InitializeRuntime;

  except
    on E: Exception do
    begin
      RecordError('Loaded: ' + ExceptionText(E), leConfig, E);
    end;
  end;
end;

constructor TamLogger.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  cs := TCriticalSection.Create;
  FLifecycleCS := TCriticalSection.Create;
  FHistoryCount := 0;
  FWriteEvent := TEvent.Create(nil, False, False, '');
  FCleanEvent := TEvent.Create(nil, False, False, '');
  FSaveInterval := CDEFAULT_SAVE_INTERVAL;
  FBufferSize := CDEFAULT_BUFFER_SIZE;
  FKeepInterval := CDEFAULT_KEEP_INTERVAL;
  FClearInterval := CDEFAULT_CLEAR_INTERVAL;
  FEncoding := CreateDefaultEncoding;
  FWriteBom := False;
  FWriteThreadId := True;
  FFilenameTemplate := '';
  FConfigFile := '';
  FRotationEnabled := False;
  FRotationMaxSize := CDEFAULT_ROTATION_MAX_SIZE;
  FRotationPeriod := lrpNone;
  FRotationInterval := 0;
  FRotationMaxFiles := CDEFAULT_ROTATION_MAX_FILES;
  FRotationMaxAge := 0;
  FRotationCutoffDate := 0;
  FCurrentFileSize := 0;
  FCurrentFileStamp := 0;
  FInitialized := False;
  FFilename := '';
  FLastMessage := '';
  FLastError := '';
  FLastErrorKind := leNone;
  FLastErrorException := nil;
  FFailCount := 0;
  FDroppedCount := 0;
  FReady := False;
  FActive := False;
  FWriteThread := nil;
  FCleanThread := nil;
  FBufPos := 0;
  FOnLog := nil;
  try
    if not IsDesignTime then
    begin
      if IsLoadingComponent then
        FInitialized := False
      else
        InitializeRuntime;
    end;

  except
    on E: Exception do
    begin
      RecordError('Create: ' + ExceptionText(E), leConfig, E);
    end;
  end;
end;

procedure TamLogger.Stop;
begin
  if (cs = nil) or (FLifecycleCS = nil) then
    Exit;
  if IsDesignTime then
    Exit;
  // Keep the same lock order as lifecycle setters (FLifecycleCS, then cs) so
  // stopping threads cannot race with file switching or property updates.
  try
    FLifecycleCS.Enter;
    try
      cs.Enter;
      try
        if FReady and (FBufPos > 0) then
          DoDump;
        FActive := False;
        FReady := False;

      finally
        cs.Leave;
      end;
      FreeWriteThread;
      FreeCleanThread;

    finally
      FLifecycleCS.Leave;
    end;

  except
    on E: Exception do
    begin
      RecordError('Stop: ' + ExceptionText(E), leInternal, E);
    end;
  end;
end;

destructor TamLogger.Destroy;
begin
  if (cs <> nil) and (FLifecycleCS <> nil) then
    Stop;
  FreeAndNil(FWriteEvent);
  FreeAndNil(FCleanEvent);
  FreeAndNil(cs);
  FreeAndNil(FLifecycleCS);
  FreeAndNil(FEncoding);
  inherited Destroy;
end;

procedure TamLogger.Dump;
begin
  if IsDesignTime then
    Exit;
  try
    cs.Enter;
    try
      if FReady and (FBufPos > 0) then
        DoDump;

    finally
      cs.Leave;
    end;

  except
    on E: Exception do
    begin
      RecordError('Dump: ' + ExceptionText(E), leWrite, E);
    end;
  end;
end;

procedure TamLogger.CleanOldRows;
var
  Changed: Boolean;
  Handler: TNotifyEvent;
begin
  Changed := False;
  Handler := nil;
  if IsDesignTime then
    Exit;
  try
    cs.Enter;
    try
      if not FReady then
        Exit;
      Changed := False;
      if FKeepInterval > 0 then
        Changed := DoClean;
      if FRotationEnabled then
        if CleanupRotatedFiles then
          Changed := True;
      if Changed then
      begin
        AddToHistory('File cleaned.');
        FLastMessage := 'File cleaned.';
        Handler := FOnLog;
      end;

    finally
      cs.Leave;
    end;

  except
    on E: Exception do
    begin
      RecordError('CleanOldRows: ' + ExceptionText(E), leClean, E);
    end;
  end;
  if Changed and Assigned(Handler) then
    InvokeOnLog(Handler);
end;

procedure TamLogger.DoOnLog;
var
  Handler: TNotifyEvent;
begin
  Handler := OnLog;
  if Assigned(Handler) then
    InvokeOnLog(Handler);
end;

function TamLogger.GetSaveInterval: Int64;
begin
  cs.Enter;
  try
    Result := FSaveInterval;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetSaveInterval(const Value: Int64);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      if Value = FSaveInterval then
        Exit;
      FSaveInterval := Value;

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.GetBufferSize: Integer;
begin
  cs.Enter;
  try
    Result := FBufferSize;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetBufferSize(const Value: Integer);
begin
  cs.Enter;
  try
    FBufferSize := NonNegativeInteger(Value);

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetCleanInterval: Int64;
begin
  cs.Enter;
  try
    Result := FClearInterval;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetCleanInterval(const Value: Int64);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      if Value = FClearInterval then
        Exit;
      FClearInterval := Value;

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.GetKeepInterval: Int64;
begin
  cs.Enter;
  try
    Result := FKeepInterval;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetKeepInterval(const Value: Int64);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      if Value = FKeepInterval then
        Exit;
      FKeepInterval := Value;

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.CloneEncoding: TEncoding;
begin
  cs.Enter;
  try
    if FEncoding <> nil then
      Result := FEncoding.Clone
    else
      Result := CreateDefaultEncoding;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetEncoding(const Value: TEncoding);
var
  NewEnc: TEncoding;
begin
  cs.Enter;
  try
    // Reject encoding switches for a non-empty file: mixing encodings would
    // break record boundary detection in cleaning and corrupt appended text.
    if (not IsDesignTime) and FInitialized and FReady and (FCurrentFileSize > 0) then
    begin
      RecordErrorLocked('Encoding: cannot change for non-empty log file', leConfig);
      Exit;
    end;
    try
      if Value = nil then
      begin
        NewEnc := CreateDefaultEncoding;
      end
      else
      begin
        NewEnc := Value.Clone;
        if NewEnc = nil then
          NewEnc := CreateEncodingByCodePage(Value.CodePage);
      end;

    except
      on E: Exception do
      begin
        RecordErrorLocked('Encoding: ' + ExceptionText(E), leConfig, E);
        Exit;
      end;
    end;
    FreeAndNil(FEncoding);
    FEncoding := NewEnc;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetEncodingCodePage: Integer;
begin
  cs.Enter;
  try
    Result := Integer(FEncoding.CodePage);

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetEncodingCodePage(const Value: Integer);
var
  NewEnc: TEncoding;
begin
  cs.Enter;
  try
    if (not IsDesignTime) and FInitialized and FReady and (FCurrentFileSize > 0) then
    begin
      RecordErrorLocked('EncodingCodePage: cannot change for non-empty log file', leConfig);
      Exit;
    end;
    try
      NewEnc := CreateEncodingByCodePage(Value);

    except
      on E: Exception do
      begin
        RecordErrorLocked('EncodingCodePage ' + IntToStrU(Int64(Value)) + ': ' +
          ExceptionText(E), leConfig, E);
        Exit;
      end;
    end;
    FreeAndNil(FEncoding);
    FEncoding := NewEnc;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetWriteBom: Boolean;
begin
  cs.Enter;
  try
    Result := FWriteBom;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetWriteBom(const Value: Boolean);
begin
  cs.Enter;
  try
    if Value = FWriteBom then
      Exit;
    if (not IsDesignTime) and FInitialized and FReady and (FCurrentFileSize > 0) then
    begin
      RecordErrorLocked('WriteBom: cannot change for non-empty log file', leConfig);
      Exit;
    end;
    FWriteBom := Value;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetWriteThreadId: Boolean;
begin
  cs.Enter;
  try
    Result := FWriteThreadId;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetWriteThreadId(const Value: Boolean);
begin
  cs.Enter;
  try
    FWriteThreadId := Value;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetRotationEnabled: Boolean;
begin
  cs.Enter;
  try
    Result := FRotationEnabled;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationEnabled(const Value: Boolean);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      if Value = FRotationEnabled then
        Exit;
      FRotationEnabled := Value;

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.GetRotationMaxSize: Int64;
begin
  cs.Enter;
  try
    Result := FRotationMaxSize;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationMaxSize(const Value: Int64);
begin
  cs.Enter;
  try
    FRotationMaxSize := NonNegativeInt64(Value);

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetRotationPeriod: TamLogRotationPeriod;
begin
  cs.Enter;
  try
    Result := FRotationPeriod;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationPeriod(const Value: TamLogRotationPeriod);
begin
  cs.Enter;
  try
    FRotationPeriod := Value;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetRotationInterval: Int64;
begin
  cs.Enter;
  try
    Result := FRotationInterval;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationInterval(const Value: Int64);
begin
  cs.Enter;
  try
    FRotationInterval := NonNegativeInt64(Value);

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetRotationMaxFiles: Integer;
begin
  cs.Enter;
  try
    Result := FRotationMaxFiles;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationMaxFiles(const Value: Integer);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      FRotationMaxFiles := NonNegativeInteger(Value);

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.GetRotationMaxAge: Int64;
begin
  cs.Enter;
  try
    Result := FRotationMaxAge;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationMaxAge(const Value: Int64);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      FRotationMaxAge := NonNegativeInt64(Value);

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.GetRotationCutoffDate: TDateTime;
begin
  cs.Enter;
  try
    Result := FRotationCutoffDate;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetRotationCutoffDate(const Value: TDateTime);
begin
  FLifecycleCS.Enter;
  try
    cs.Enter;
    try
      FRotationCutoffDate := NonNegativeDateTime(Value);

    finally
      cs.Leave;
    end;
    EnsureThreads;

  finally
    FLifecycleCS.Leave;
  end;
end;

function TamLogger.GetFilename: String;
begin
  cs.Enter;
  try
    Result := FFilename;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetFilename(const Value: String);
begin
  SetLogFilename(Value);
end;

function TamLogger.GetFilenameTemplate: string;
begin
  cs.Enter;
  try
    Result := FFilenameTemplate;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetFilenameTemplate(const Value: String);
var
  V, NewName: string;
begin
  V := Trim(Value);
  if IsDesignTime or ((not FInitialized) and IsLoadingComponent) then
  begin
    cs.Enter;
    try
      FFilenameTemplate := V;

    finally
      cs.Leave;
    end;
    Exit;
  end;
  if V = '' then
  begin
    cs.Enter;
    try
      FFilenameTemplate := '';

    finally
      cs.Leave;
    end;
    Exit;
  end;
  NewName := ResolvePathRelativeToExe(ResolveFilenameTemplate(V, Now));
  if NewName = '' then
  begin
    cs.Enter;
    try
      RecordErrorLocked('FilenameTemplate: empty resolved filename', leConfig);

    finally
      cs.Leave;
    end;
    Exit;
  end;
  if OpenLogFile(NewName, False) then
  begin
    cs.Enter;
    try
      FFilenameTemplate := V;

    finally
      cs.Leave;
    end;
  end;
end;

function TamLogger.GetConfigFile: string;
begin
  cs.Enter;
  try
    Result := FConfigFile;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetConfigFile(const Value: String);
begin
  cs.Enter;
  try
    FConfigFile := Trim(Value);

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetHistory(Index: Integer): String;
begin
  cs.Enter;
  try
    if (Index >= 0) and (Index < FHistoryCount) then
      Result := FHistory[Index]
    else
      Result := '';

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetHistoryCount: Integer;
begin
  cs.Enter;
  try
    Result := FHistoryCount;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetReady: Boolean;
begin
  cs.Enter;
  try
    Result := FReady;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetActive: Boolean;
begin
  cs.Enter;
  try
    Result := FActive;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetLastMessage: String;
begin
  cs.Enter;
  try
    Result := FLastMessage;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetLastError: String;
begin
  cs.Enter;
  try
    Result := FLastError;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetLastErrorKind: TamLogErrorKind;
begin
  cs.Enter;
  try
    Result := FLastErrorKind;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetLastErrorException: ExceptClass;
begin
  cs.Enter;
  try
    Result := FLastErrorException;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetFailCount: Int64;
begin
  cs.Enter;
  try
    Result := FFailCount;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetDroppedCount: Int64;
begin
  cs.Enter;
  try
    Result := FDroppedCount;

  finally
    cs.Leave;
  end;
end;

function TamLogger.GetOnLog: TNotifyEvent;
begin
  cs.Enter;
  try
    Result := FOnLog;

  finally
    cs.Leave;
  end;
end;

procedure TamLogger.SetOnLog(const Value: TNotifyEvent);
begin
  cs.Enter;
  try
    FOnLog := Value;

  finally
    cs.Leave;
  end;
end;

function TamLogger.SetLogFilename(const AFilename: String): boolean;
var
  NewName: string;
begin
  try
    // Defer opening the log file while designing or loading DFM/LFM; remember
    // only the configured name until Loaded/runtime is ready to create files.
    if IsDesignTime or ((not FInitialized) and IsLoadingComponent) then
    begin
      if AFilename = '' then
        NewName := ''
      else
        NewName := ExpandFileName(AFilename);
      cs.Enter;
      try
        FFilename := NewName;
        FFilenameTemplate := '';
        FCurrentFileSize := 0;
        FCurrentFileStamp := 0;
        FReady := False;
        FActive := False;

      finally
        cs.Leave;
      end;
      Result := True;
      Exit;
    end;

    Result := OpenLogFile(AFilename, True);

  except
    on E: Exception do
    begin
      RecordError('SetLogFilename: ' + ExceptionText(E), leConfig, E);
      Result := False;
    end;
  end;
end;

// Called with cs held before each Log while FilenameTemplate is set: resolve
// date/time tokens and switch files after flushing the old buffer.
procedure TamLogger.EnsureTemplateFileLocked;
var
  NewName, FileErr: string;
  ErrClass: ExceptClass;
begin
  if FFilenameTemplate = '' then
    Exit;
  NewName := ResolvePathRelativeToExe(ResolveFilenameTemplate(FFilenameTemplate, Now));
  if (NewName = '') or (NewName = FFilename) then
    Exit;
  if FReady and (FBufPos > 0) then
  begin
    DoDump;
    if FBufPos > 0 then
      Exit;
  end;
  try
    RecoverCompactionFiles(NewName);
    if not IsLogFileWritable(NewName, FileErr, ErrClass) then
    begin
      RecordErrorLocked('FilenameTemplate "' + NewName + '": ' + FileErr, leFile, nil, ErrClass);
      Exit;
    end;

  except
    on E: Exception do
    begin
      RecordErrorLocked('FilenameTemplate "' + NewName + '": ' + ExceptionText(E),
        leFile, E);
      Exit;
    end;
  end;
  FFilename := NewName;
  RefreshCurrentFileInfo(NewName);
  FReady := True;
  FActive := True;
end;

procedure TamLogger.RefreshCurrentFileInfo(const AFileName: string);
begin
  if (not GetFileInfo(AFileName, FCurrentFileSize, FCurrentFileStamp)) or
     (FCurrentFileSize <= 0) then
  begin
    FCurrentFileSize := 0;
    FCurrentFileStamp := 0;
  end;
end;

function TamLogger.OpenLogFile(const AFilename: String; AClearTemplate: Boolean): boolean;
var
  NewName, FileErr: string;
  ErrClass: ExceptClass;
begin
  Result := False;
  try
    FLifecycleCS.Enter;
    try
      if AFilename = '' then
      begin
        RecordError('SetLogFilename: empty filename', leConfig);
        Exit;
      end;
      NewName := ExpandFileName(AFilename);
      cs.Enter;
      try
        RecoverCompactionFiles(NewName);
        if not IsLogFileWritable(NewName, FileErr, ErrClass) then
        begin
          RecordErrorLocked('SetLogFilename "' + NewName + '": ' + FileErr, leFile, nil, ErrClass);
          Exit;
        end;
        if FReady and (FBufPos > 0) and (FFilename <> '') then
        begin
          DoDump;
          if FBufPos > 0 then
            Exit;
        end;
        FFilename := NewName;
        if AClearTemplate then
          FFilenameTemplate := '';
        FReady := True;
        FActive := True;
        RefreshCurrentFileInfo(NewName);
        if FRotationEnabled then
          CleanupRotatedFiles;

      finally
        cs.Leave;
      end;
      EnsureThreads;
      Result := True;

    finally
      FLifecycleCS.Leave;
    end;

  except
    on E: Exception do
    begin
      RecordError('SetLogFilename: ' + ExceptionText(E), leFile, E);
      Result := False;
    end;
  end;
end;

procedure TamLogger.Log(Text: String; Status: TamLogStatus);
var
  Line: String;
  Bytes: TBytes;
  Handler: TNotifyEvent;
begin
  Handler := nil;
  if IsDesignTime then
    Exit;
  try
    cs.Enter;
    try
      if (not FActive) or (not FReady) then
      begin
        Inc(FDroppedCount);
        if FLastErrorKind = leNone then
          RecordErrorLocked('Log: logger is not active', leConfig);
        Exit;
      end;
      if FFilenameTemplate <> '' then
      begin
        EnsureTemplateFileLocked;
        if (not FActive) or (not FReady) then
        begin
          Inc(FDroppedCount);
          if FLastErrorKind = leNone then
            RecordErrorLocked('Log: logger is not active', leConfig);
          Exit;
        end;
      end;
      Line := FormatLogLine(Text, Status);
      Bytes := FEncoding.GetBytes(Line);
      if RotationFlushBeforeAppend(Length(Bytes)) then
        DoDump;
      AppendToBuffer(Bytes);
      AddToHistory(Line);
      FLastMessage := Trim(Line);
      if (FSaveInterval = 0) or
         ((FSaveInterval > 0) and (FBufferSize > 0) and (FBufPos >= FBufferSize)) then
        DoDump;
      // Capture the handler under cs but invoke it only after cs is released;
      // this lets OnLog call logger methods without deadlocking.
      Handler := FOnLog;

    finally
      cs.Leave;
    end;

  except
    on E: Exception do
    begin
      cs.Enter;
      try
        // A failed Log call must not propagate: only this record is dropped,
        // and the failure is preserved in diagnostics.
        Inc(FDroppedCount);
        RecordErrorLocked('Log: ' + ExceptionText(E), leInternal, E);

      finally
        cs.Leave;
      end;
      Exit;
    end;
  end;
  if Assigned(Handler) then
    InvokeOnLog(Handler);
end;

function TamLogger.LoadConfig(const AFileName: String): Boolean;
var
  RawPath, FullPath, LogName, TplName, TargetName, NewConfigFile: string;
  Ini: TIniFile;
  SaveMs, KeepMs, CleanMs: Int64;
  LogCP, LogCP64: Int64;
  BufSize: Integer;
  WBom, WThreadId, RotEnabled: Boolean;
  RotMaxSize, RotMaxAge, RotInterval: Int64;
  RotPeriod: TamLogRotationPeriod;
  RotMaxFiles: Integer;
  RotCutoffDate: TDateTime;
  HasFilenameKey, HasTemplateKey: Boolean;
  NewEnc: TEncoding;
begin
  Result := False;
  if IsDesignTime then
    Exit;

  // Snapshot all current settings first: keys absent from the INI file must
  // keep their current values, and reading happens without holding cs.
  cs.Enter;
  try
    LogName := FFilename;
    TplName := FFilenameTemplate;
    NewConfigFile := FConfigFile;
    SaveMs := FSaveInterval;
    BufSize := FBufferSize;
    KeepMs := FKeepInterval;
    CleanMs := FClearInterval;
    LogCP := Integer(FEncoding.CodePage);
    WBom := FWriteBom;
    WThreadId := FWriteThreadId;
    RotEnabled := FRotationEnabled;
    RotMaxSize := FRotationMaxSize;
    RotPeriod := FRotationPeriod;
    RotInterval := FRotationInterval;
    RotMaxFiles := FRotationMaxFiles;
    RotMaxAge := FRotationMaxAge;
    RotCutoffDate := FRotationCutoffDate;

  finally
    cs.Leave;
  end;

  RawPath := Trim(AFileName);
  if RawPath <> '' then
  begin
    NewConfigFile := RawPath;
  end
  else
  begin
    RawPath := Trim(NewConfigFile);
    if RawPath = '' then
      RawPath := CDEFAULT_CONFIG_FILENAME;
  end;

  FullPath := ResolvePathRelativeToExe(RawPath);
  if not FileExists(TPlatformString(FullPath)) then
  begin
    RecordError('LoadConfig: file not found: ' + FullPath, leConfig);
    Exit;
  end;

  try
    Ini := TIniFile.Create(TPlatformString(FullPath));
    try
      // Use ValueExists before every read so partial INI files and invalid
      // values keep the current defaults instead of resetting unrelated fields.
      HasFilenameKey := Ini.ValueExists(CCFG_SECTION_NAME, 'Filename');
      HasTemplateKey := Ini.ValueExists(CCFG_SECTION_NAME, 'FilenameTemplate');
      if HasFilenameKey then
      begin
        LogName := ReadIniString(Ini, CCFG_SECTION_NAME, 'Filename', LogName);
        if Trim(LogName) = '' then
          LogName := CDEFAULT_FILENAME;
        if not HasTemplateKey then
          TplName := '';
      end;
      if HasTemplateKey then
        TplName := ReadIniString(Ini, CCFG_SECTION_NAME, 'FilenameTemplate', TplName);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'SaveInterval') then
        SaveMs := ReadIniInt64(Ini, CCFG_SECTION_NAME, 'SaveInterval', SaveMs);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'BufferSize') then
        BufSize := NonNegativeInteger(ReadIniInt64(Ini, CCFG_SECTION_NAME,
          'BufferSize', BufSize));
      if Ini.ValueExists(CCFG_SECTION_NAME, 'KeepInterval') then
        KeepMs := ReadIniInt64(Ini, CCFG_SECTION_NAME, 'KeepInterval', KeepMs);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'ClearInterval') then
        CleanMs := ReadIniInt64(Ini, CCFG_SECTION_NAME, 'ClearInterval', CleanMs);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'EncodingCodePage') then
      begin
        LogCP64 := ReadIniInt64(Ini, CCFG_SECTION_NAME, 'EncodingCodePage', LogCP);
        if (LogCP64 < 0) or (LogCP64 > MaxInt) then
          LogCP64 := 65001;
        LogCP := Integer(LogCP64);
      end;
      if Ini.ValueExists(CCFG_SECTION_NAME, 'WriteBom') then
        WBom := ReadIniBool(Ini, CCFG_SECTION_NAME, 'WriteBom', WBom);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'WriteThreadId') then
        WThreadId := ReadIniBool(Ini, CCFG_SECTION_NAME, 'WriteThreadId', WThreadId);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationEnabled') then
        RotEnabled := ReadIniBool(Ini, CCFG_SECTION_NAME, 'RotationEnabled', RotEnabled);
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationMaxSize') then
        RotMaxSize := NonNegativeInt64(ReadIniInt64(Ini, CCFG_SECTION_NAME,
          'RotationMaxSize', RotMaxSize));
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationPeriod') then
        RotPeriod := ParseRotationPeriodText(ReadIniString(Ini, CCFG_SECTION_NAME,
          'RotationPeriod', ''));
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationInterval') then
        RotInterval := NonNegativeInt64(ReadIniInt64(Ini, CCFG_SECTION_NAME,
          'RotationInterval', RotInterval));
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationMaxFiles') then
        RotMaxFiles := NonNegativeInteger(ReadIniInt64(Ini, CCFG_SECTION_NAME,
          'RotationMaxFiles', RotMaxFiles));
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationMaxAge') then
        RotMaxAge := NonNegativeInt64(ReadIniInt64(Ini, CCFG_SECTION_NAME,
          'RotationMaxAge', RotMaxAge));
      if Ini.ValueExists(CCFG_SECTION_NAME, 'RotationCutoffDate') then
      begin
        if not TryParseDateText(ReadIniString(Ini, CCFG_SECTION_NAME,
          'RotationCutoffDate', ''), RotCutoffDate) then
          RotCutoffDate := 0;
      end;

    finally
      FreeAndNil(Ini);
    end;

  except
    on E: Exception do
    begin
      RecordError('LoadConfig: ' + ExceptionText(E), leConfig, E);
      Exit;
    end;
  end;

  try
    NewEnc := CreateEncodingByCodePage(Integer(LogCP));

  except
    on E: Exception do
    begin
      RecordError('LoadConfig: encoding ' + IntToStrU(LogCP) + ': ' +
        ExceptionText(E), leConfig, E);
      Exit;
    end;
  end;

  if Trim(TplName) <> '' then
  begin
    TargetName := ResolvePathRelativeToExe(ResolveFilenameTemplate(TplName, Now));
  end
  else
  begin
    if Trim(LogName) = '' then
      LogName := CDEFAULT_FILENAME;
    TargetName := ResolvePathRelativeToExe(LogName);
  end;
  if TargetName = '' then
    TargetName := ExtractFilePath(ParamStr(0)) + CDEFAULT_FILENAME;

  // During DFM/LFM loading only remember the parsed values; Loaded will open
  // the target file and start background threads once loading is complete.
  if (not FInitialized) and IsLoadingComponent then
  begin
    cs.Enter;
    try
      FSaveInterval := SaveMs;
      FBufferSize := BufSize;
      FKeepInterval := KeepMs;
      FClearInterval := CleanMs;
      FreeAndNil(FEncoding);
      FEncoding := NewEnc;
      FWriteBom := WBom;
      FWriteThreadId := WThreadId;
      FRotationEnabled := RotEnabled;
      FRotationMaxSize := RotMaxSize;
      FRotationPeriod := RotPeriod;
      FRotationInterval := RotInterval;
      FRotationMaxFiles := RotMaxFiles;
      FRotationMaxAge := RotMaxAge;
      FRotationCutoffDate := RotCutoffDate;
      FFilename := TargetName;
      FFilenameTemplate := TplName;
      FConfigFile := NewConfigFile;
      FCurrentFileSize := 0;
      FCurrentFileStamp := 0;
      FReady := False;
      FActive := False;

    finally
      cs.Leave;
    end;
    Result := True;
    Exit;
  end;

  // For a live logger, stop worker threads before swapping the encoding and
  // filename so no thread can observe a half-applied configuration. Opening the
  // new file restarts the required threads afterwards.
  try
    FLifecycleCS.Enter;
    try
      cs.Enter;
      try
        if FReady and (FBufPos > 0) then
          DoDump;
        FActive := False;
        FReady := False;

      finally
        cs.Leave;
      end;
      FreeWriteThread;
      FreeCleanThread;
      cs.Enter;
      try
        FSaveInterval := SaveMs;
        FBufferSize := BufSize;
        FKeepInterval := KeepMs;
        FClearInterval := CleanMs;
        FreeAndNil(FEncoding);
        FEncoding := NewEnc;
        NewEnc := nil;
        FWriteBom := WBom;
        FWriteThreadId := WThreadId;
        FRotationEnabled := RotEnabled;
        FRotationMaxSize := RotMaxSize;
        FRotationPeriod := RotPeriod;
        FRotationInterval := RotInterval;
        FRotationMaxFiles := RotMaxFiles;
        FRotationMaxAge := RotMaxAge;
        FRotationCutoffDate := RotCutoffDate;
        FFilename := TargetName;
        FFilenameTemplate := TplName;
        FConfigFile := NewConfigFile;
        FCurrentFileSize := 0;
        FCurrentFileStamp := 0;

      finally
        cs.Leave;
      end;

    finally
      FLifecycleCS.Leave;
    end;
    Result := OpenLogFile(TargetName, False);

  except
    on E: Exception do
    begin
      // NewEnc stays owned here only when an error occurs before it is
      // transferred into FEncoding.
      FreeAndNil(NewEnc);
      RecordError('LoadConfig: ' + ExceptionText(E), leConfig, E);
      Result := False;
    end;
  end;
end;

{ TamWriterThread }

procedure TamWriterThread.Execute;
var
  Interval: Int64;
  Timeout: Cardinal;
  R: TWaitResult;
begin
  while not Terminated do
  begin
    if Log = nil then
      Exit;
    Interval := Log.SaveInterval;
    if Interval <= 0 then
    begin
      Log.FWriteEvent.WaitFor(CINFINITE_WAIT);
      Continue;
    end;
    Timeout := IntervalToTimeout(Interval);
    R := Log.FWriteEvent.WaitFor(Timeout);
    if Terminated then
      Exit;
    if (R = wrTimeout) and (Log.SaveInterval > 0) then
      Log.Dump;
  end;
end;

{ TamCleanerThread }

procedure TamCleanerThread.Execute;
var
  Interval: Int64;
  Timeout: Cardinal;
  R: TWaitResult;
begin
  while not Terminated do
  begin
    if Log = nil then
      Exit;
    Interval := Log.ClearInterval;
    if Interval <= 0 then
    begin
      Log.FCleanEvent.WaitFor(CINFINITE_WAIT);
      Continue;
    end;
    Timeout := IntervalToTimeout(Interval);
    R := Log.FCleanEvent.WaitFor(Timeout);
    if Terminated then
      Exit;
    if (R = wrTimeout) and (Log.ClearInterval > 0) then
      Log.CleanOldRows;
  end;
end;

end.
