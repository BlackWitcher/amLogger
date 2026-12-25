{*
  amLogger IDE registration.
  (c) 2020-2026 BlackWitcher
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
  // The Lazarus icon resource is included by amLoggerPkg.lpk via LCLBase
  // (define AMLOGGER_LAZARUS_ICON).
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
