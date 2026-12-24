program ConsoleDemo;

{$mode delphiunicode}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils,
  ConsoleDemo.Main in 'ConsoleDemo.Main.pas';

begin
  try
    RunConsoleDemo;
  except
    on E: Exception do
    begin
      WriteLn('Error: ', E.Message);
      Halt(1);
    end;
  end;
end.
