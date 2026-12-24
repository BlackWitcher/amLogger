{ This file was automatically created by Lazarus. Do not edit!
  This source is only used to compile and install the package.
 }

unit amLoggerPkg;

{$warn 5023 off : no warning about unused units}
interface

uses
  amLogger, amLogger.Reg, LazarusPackageIntf;

implementation

procedure Register;
begin
  RegisterUnit('amLogger.Reg', @amLogger.Reg.Register);
end;

initialization
  RegisterPackage('amLoggerPkg', @Register);
end.
