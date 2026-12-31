program FbStandsChild;

{ Says that Firebird did not answer the first ParamStr(2) times it is started, then "created". One character in the file ParamStr(1) for each start.
  ParamStr(4) is its database: like Firebird it leaves a part of the file behind when the create fails, and makes no file that is there.
  The program under test of DLT.SelfTest.FbTurn. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils;

begin
  TFile.AppendAllText(ParamStr(1), '.');
  if TFile.Exists(ParamStr(4)) then
  begin
    Writeln('I/O error during "CreateFile (create)"');
    Halt(1);
  end;
  TFile.WriteAllText(ParamStr(4), 'part');
  if Length(TFile.ReadAllText(ParamStr(1))) > StrToInt(ParamStr(2)) then
    Writeln('created')
  else
  begin
    Writeln('[FireDAC][Phys][FB]', ParamStr(3));
    ExitCode:= 1;
  end;
end.
