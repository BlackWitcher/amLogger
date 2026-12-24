unit ConsoleDemo.Main;

interface

procedure RunConsoleDemo;

implementation

uses
  Classes, SysUtils, amLogger;

type
  TDemoLogHandler = class
  private
    FCount: Integer;
  public
    procedure HandleLog(Sender: TObject);
    property Count: Integer read FCount;
  end;

procedure TDemoLogHandler.HandleLog(Sender: TObject);
var
  Logger: TamLogger;
begin
  Inc(FCount);
  if Sender is TamLogger then
  begin
    Logger := TamLogger(Sender);
    WriteLn('  [OnLog] ', Trim(Logger.LastMessage));
  end;
end;

procedure RunConsoleDemo;
var
  Logger: TamLogger;
  Handler: TDemoLogHandler;
  LogPath: string;
  I: Integer;
begin
  WriteLn('amLogger ', amLoggerVersion, ' - console demo');

  // INI is loaded only on explicit LoadConfig; this demo configures intervals explicitly.
  Logger := TamLogger.Create(nil);
  Handler := TDemoLogHandler.Create;
  try
    // Immediate flush, no background cleanup and no automatic old-row removal.
    Logger.SaveInterval := 0;
    Logger.KeepInterval := 0;
    Logger.ClearInterval := 0;
    Logger.OnLog := Handler.HandleLog;

    LogPath := ExtractFilePath(ParamStr(0)) + 'ConsoleDemo.log';
    if not Logger.SetLogFilename(LogPath) then
    begin
      WriteLn('Cannot use log file: ', Logger.LastError);
      Exit;
    end;

    Logger.Log('Application started', lsInfo);
    Logger.Log('Low disk space warning', lsWarning);
    Logger.Log('Critical failure simulated', lsCritical);
    Logger.Log('Plain message without a status');
    Logger.Dump;

    WriteLn('Log file: ', Logger.Filename);
    WriteLn('IsReady: ', Logger.IsReady);
    WriteLn('HistoryCount: ', Logger.HistoryCount);
    for I := 0 to Logger.HistoryCount - 1 do
      WriteLn('  History[', I, ']: ', Trim(Logger.History[I]));
    WriteLn('LastMessage: ', Logger.LastMessage);
    WriteLn('LastError: "', Logger.LastError, '" (', TamLogErrorKindName[Logger.LastErrorKind], ')');
    if Logger.LastErrorException <> nil then
      WriteLn('LastErrorException: ', Logger.LastErrorException.ClassName)
    else
      WriteLn('LastErrorException: <none>');
    WriteLn('FailCount: ', Logger.FailCount, ', DroppedCount: ', Logger.DroppedCount,
      ', OnLog calls: ', Handler.Count);
  finally
    Logger.OnLog := nil;
    Logger.Free;
    Handler.Free;
  end;

  WriteLn('Done.');
end;

end.
