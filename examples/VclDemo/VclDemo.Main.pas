unit VclDemo.Main;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, amLogger;

type
  TMainForm = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FLogger: TamLogger;
    FFileLabel: TLabel;
    FStatusLabel: TLabel;
    FMessageEdit: TEdit;
    FLogInfoButton: TButton;
    FLogWarningButton: TButton;
    FLogCriticalButton: TButton;
    FDumpButton: TButton;
    FCleanButton: TButton;
    FClearMemoButton: TButton;
    FMemo: TMemo;
    procedure BuildUi;
    procedure UpdateStatus;
    procedure AppendMessageToUi(const S: String);
    procedure LoggerLog(Sender: TObject);
    procedure ClickLogInfo(Sender: TObject);
    procedure ClickLogWarning(Sender: TObject);
    procedure ClickLogCritical(Sender: TObject);
    procedure ClickDump(Sender: TObject);
    procedure ClickClean(Sender: TObject);
    procedure ClickClearMemo(Sender: TObject);
    procedure LogCurrentMessage(Status: TamLogStatus);
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

procedure TMainForm.BuildUi;
begin
  ClientWidth := 780;
  ClientHeight := 500;

  FFileLabel := TLabel.Create(Self);
  FFileLabel.Parent := Self;
  FFileLabel.SetBounds(12, 10, 756, 18);
  FFileLabel.AutoSize := False;

  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := Self;
  FStatusLabel.SetBounds(12, 32, 756, 18);
  FStatusLabel.AutoSize := False;

  FMessageEdit := TEdit.Create(Self);
  FMessageEdit.Parent := Self;
  FMessageEdit.SetBounds(12, 60, 524, 26);
  FMessageEdit.Text := 'Hello from VCL demo';

  FLogInfoButton := TButton.Create(Self);
  FLogInfoButton.Parent := Self;
  FLogInfoButton.SetBounds(12, 98, 112, 28);
  FLogInfoButton.Caption := 'Log Info';
  FLogInfoButton.OnClick := ClickLogInfo;

  FLogWarningButton := TButton.Create(Self);
  FLogWarningButton.Parent := Self;
  FLogWarningButton.SetBounds(130, 98, 112, 28);
  FLogWarningButton.Caption := 'Log Warning';
  FLogWarningButton.OnClick := ClickLogWarning;

  FLogCriticalButton := TButton.Create(Self);
  FLogCriticalButton.Parent := Self;
  FLogCriticalButton.SetBounds(248, 98, 112, 28);
  FLogCriticalButton.Caption := 'Log Critical';
  FLogCriticalButton.OnClick := ClickLogCritical;

  FDumpButton := TButton.Create(Self);
  FDumpButton.Parent := Self;
  FDumpButton.SetBounds(366, 98, 92, 28);
  FDumpButton.Caption := 'Dump';
  FDumpButton.OnClick := ClickDump;

  FCleanButton := TButton.Create(Self);
  FCleanButton.Parent := Self;
  FCleanButton.SetBounds(464, 98, 104, 28);
  FCleanButton.Caption := 'Clean old';
  FCleanButton.OnClick := ClickClean;

  FClearMemoButton := TButton.Create(Self);
  FClearMemoButton.Parent := Self;
  FClearMemoButton.SetBounds(574, 98, 104, 28);
  FClearMemoButton.Caption := 'Clear memo';
  FClearMemoButton.OnClick := ClickClearMemo;

  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.SetBounds(12, 138, 756, 350);
  FMemo.Anchors := [akLeft, akTop, akRight, akBottom];
  FMemo.ScrollBars := ssVertical;
  FMemo.WordWrap := False;
end;

procedure TMainForm.AppendMessageToUi(const S: String);
begin
  if FMemo <> nil then
    FMemo.Lines.Add(S);
end;

procedure TMainForm.UpdateStatus;
begin
  if FLogger = nil then
  begin
    FFileLabel.Caption := 'Logger is not initialized';
    FStatusLabel.Caption := '';
    Exit;
  end;

  if FLogger.LastError <> '' then
    FFileLabel.Caption := 'Log: ' + FLogger.Filename + ' | LastError: ' + FLogger.LastError
  else
    FFileLabel.Caption := 'Log: ' + FLogger.Filename;

  FStatusLabel.Caption := Format(
    'Ready=%s | History=%d | Errors=%d | Dropped=%d',
    [BoolToStr(FLogger.IsReady, True), FLogger.HistoryCount,
     FLogger.FailCount, FLogger.DroppedCount]);
end;

procedure TMainForm.LoggerLog(Sender: TObject);
begin
  if FLogger <> nil then
  begin
    AppendMessageToUi(Trim(FLogger.LastMessage));
    UpdateStatus;
  end;
end;

procedure TMainForm.LogCurrentMessage(Status: TamLogStatus);
var
  Text: String;
begin
  if FLogger = nil then
    Exit;
  Text := Trim(FMessageEdit.Text);
  if Text = '' then
    Text := 'Message from VCL demo';
  FLogger.Log(Text, Status);
  UpdateStatus;
end;

procedure TMainForm.ClickLogInfo(Sender: TObject);
begin
  LogCurrentMessage(lsInfo);
end;

procedure TMainForm.ClickLogWarning(Sender: TObject);
begin
  LogCurrentMessage(lsWarning);
end;

procedure TMainForm.ClickLogCritical(Sender: TObject);
begin
  LogCurrentMessage(lsCritical);
end;

procedure TMainForm.ClickDump(Sender: TObject);
begin
  if FLogger = nil then
    Exit;
  FLogger.Dump;
  AppendMessageToUi('Dump requested.');
  UpdateStatus;
end;

procedure TMainForm.ClickClean(Sender: TObject);
begin
  if FLogger = nil then
    Exit;
  FLogger.CleanOldRows;
  UpdateStatus;
end;

procedure TMainForm.ClickClearMemo(Sender: TObject);
begin
  FMemo.Clear;
end;

procedure TMainForm.FormCreate(Sender: TObject);
begin
  BuildUi;
  FLogger := TamLogger.Create(nil);
  FLogger.SaveInterval := 1000;
  FLogger.KeepInterval := 60000;
  FLogger.ClearInterval := 5000;
  FLogger.OnLog := LoggerLog;

  if not FLogger.SetLogFilename(ExtractFilePath(ParamStr(0)) + 'VclDemo.log') then
    AppendMessageToUi('Log file setup error: ' + FLogger.LastError);

  UpdateStatus;
  AppendMessageToUi('Ready. Press a button to write a log message.');
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  if FLogger <> nil then
  begin
    FLogger.OnLog := nil;
    FLogger.Free;
    FLogger := nil;
  end;
end;

end.
