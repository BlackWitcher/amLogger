{*
  amLogger IDE registration.
  (c) 2020-2024 BlackWitcher
  License: MIT (see LICENSE).
}
unit amLogger.Reg;

{$IFDEF FPC}{$mode delphiunicode}{$H+}{$ENDIF}

interface

uses
  Classes, amLogger
  {$IFDEF FPC}
  {$IFDEF AMLOGGER_LAZARUS_ICON}, LResources{$ENDIF}
  {$ENDIF};

procedure Register;

implementation

{$IFDEF FPC}
  // Значок Lazarus подключается в amLoggerPkg.lpk через LCLBase (-dAMLOGGER_LAZARUS_ICON).
{$ELSE}
  {$R amLogger.dcr}
{$ENDIF}

procedure Register;
begin
  {$IFDEF FPC}
  {$IFDEF AMLOGGER_LAZARUS_ICON}
  {$I amLogger_icon.lrs}
  {$ENDIF}
  {$ENDIF}
  RegisterComponents('amLogger', [TamLogger]);
end;

end.
