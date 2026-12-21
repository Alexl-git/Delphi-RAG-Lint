program CmDemo;

{$APPTYPE CONSOLE}

uses
  CmLib in 'CmLib.pas';

var
  F: TCmFoo;

begin
  F := TCmFoo.Create;
  try
    Writeln(F.AddUp(1, 2));
  finally
    F.Free;
  end;
end.
