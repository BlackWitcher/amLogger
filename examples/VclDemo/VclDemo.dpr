program VclDemo;

uses
  Vcl.Forms,
  VclDemo.Main in 'VclDemo.Main.pas' {MainForm};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'amLogger VCL Demo';
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
