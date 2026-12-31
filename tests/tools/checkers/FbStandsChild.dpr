program FbStandsChild;

{ Says that Firebird did not answer the first ParamStr(2) times it is started, then "created". One character in the file ParamStr(1) for each start.
  The program under test of DLT.SelfTest.FbTurn. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils;

begin
  TFile.AppendAllText(ParamStr(1), '.');
  if Length(TFile.ReadAllText(ParamStr(1))) > StrToInt(ParamStr(2)) then
    Writeln('created')
  else
  begin
    Writeln('[FireDAC][Phys][FB]', ParamStr(3));
    ExitCode:= 1;
  end;
end.
