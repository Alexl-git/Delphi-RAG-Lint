program XDemo;

{$APPTYPE CONSOLE}

uses
  XBase in 'XBase.pas',
  XHelp in 'XHelp.pas',
  XLib in 'XLib.pas';

var
  F: TXFoo;

begin
  F := TXFoo.Create;
  try
    Writeln(F.Calc(1));
  finally
    F.Free;
  end;
end.