program XlsxMakeFixture;

{$APPTYPE CONSOLE}

{ drag-lint 2.2 lane D02: regenerates the committed .xlsx fixture set of the Excel reader tests on purpose.
  Usage: XlsxMakeFixture.exe <dir>   (normally this folder: tests\pipemod\fixtures\excel). The bytes are
  deterministic; DLTester area v220d02 (FixtureCommittedAndDeterministic) fails when the committed set drifts. }

uses
  System.SysUtils,
  PipeMod.XlsxFixture in '..\..\PipeMod.XlsxFixture.pas';

begin
  try
    if ParamCount <> 1 then
    begin
      Writeln('usage: XlsxMakeFixture.exe <dir>');
      ExitCode := 2;
      Exit;
    end;
    PipeMod.XlsxFixture.XlsxMakeFixture(ParamStr(1));
    Writeln('fixture written to ', ParamStr(1));
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 2;
    end;
  end;
end.