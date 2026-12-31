program PipeModConformance;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-CONF (SPEC-PIPEMOD section 7 / 10): the conformance suite as a console program -- the
  out-of-process half (a module exe) and, for the fake, the in-process half too. Runner:
  the DLTester twin DLT.Ps2509.PipemodConformance (tests\dltester\areas\ps2509).

    PipeModConformance.exe --kind fake|csv|paradox|excel (--exe <dl-data-KIND.exe> | --inproc) [--scratch <dir>] [--groups C-READ,...]
                           [--huge-rows N] [--big-rows N] [--expect-version V] [--results <file>] [--keep]

  Output: the suite's PASS / FAIL / SKIP lines, GROUP lines and one SUMMARY line. --results appends that SUMMARY line
  (tab-separated, with the date) to ONE results file. The scratch folder is deleted at the end unless --keep.
  Exit: 0 every check passed (and at least one ran), 1 a check failed, 2 bad arguments / the suite could not start. }

uses
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DRagLint.Core.Model,
  DRagLint.PipeMod.Protocol in '..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.FakeDriver in 'PipeMod.FakeDriver.pas',
  PipeMod.ConfSession in 'PipeMod.ConfSession.pas',
  PipeMod.ConfFixtures in 'PipeMod.ConfFixtures.pas',
  PipeMod.Conformance in 'PipeMod.Conformance.pas',
  PipeMod.ConfFixture.Paradox in 'fixtures\paradox\PipeMod.ConfFixture.Paradox.pas',
  PipeMod.XlsxFixture in 'PipeMod.XlsxFixture.pas',
  PipeMod.ConfFixture.Excel in 'PipeMod.ConfFixture.Excel.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  EXIT_GREEN = 0;
  EXIT_RED = 1;
  EXIT_USAGE = 2;
  DEFAULT_HUGE_ROWS = 32_000_000;
  DEFAULT_BIG_ROWS = 2_000_000;

var
  GKind, GExe, GScratch, GGroups, GResults, GVersion: string;
  GPdxSource, GPdxHelper: string;  { --kind paradox: the fixture tables and the Win32 PdxTests.exe helper (PIPEMOD-PDX) }
  GInProc, GKeep: Boolean;
  GHugeRows, GBigRows: Int64;
  GSummary: string;

procedure Usage(const pWhy: string);  // dl:ok noreturn-contract@4923 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: Usage is the console runner's bad-arguments exit (Halt 2); callers rely on it not returning
begin
  Writeln(ErrOutput, 'PipeModConformance: ' + pWhy);
  Writeln(ErrOutput, 'usage: PipeModConformance --kind fake|csv|paradox|excel (--exe <module exe> | --inproc) [--scratch <dir>] ' +
    '[--groups G1,G2] [--huge-rows N] [--big-rows N] [--expect-version V] [--results <file>] [--keep] | --version');
  Halt(EXIT_USAGE);
end;

procedure ParseArgs;
var
  i: Integer;

  function Value: string;
  begin
    if i >= ParamCount then
      Usage(ParamStr(i) + ' needs a value');
    Inc(i);
    Result := ParamStr(i);
  end;

begin
  GHugeRows := DEFAULT_HUGE_ROWS;
  GBigRows := DEFAULT_BIG_ROWS;
  GVersion := DRAGLINT_VERSION;
  i := 1;
  while i <= ParamCount do
  begin
    if ParamStr(i) = '--kind' then
      GKind := Value
    else if ParamStr(i) = '--exe' then
      GExe := TPath.GetFullPath(Value)
    else if ParamStr(i) = '--inproc' then
      GInProc := True
    else if ParamStr(i) = '--scratch' then
      GScratch := TPath.GetFullPath(Value)
    else if ParamStr(i) = '--groups' then
      GGroups := Value
    else if ParamStr(i) = '--huge-rows' then
      GHugeRows := StrToInt64(Value)
    else if ParamStr(i) = '--pdx-source' then
      GPdxSource := Value
    else if ParamStr(i) = '--pdx-helper' then
      GPdxHelper := Value
    else if ParamStr(i) = '--big-rows' then
      GBigRows := StrToInt64(Value)
    else if ParamStr(i) = '--expect-version' then
      GVersion := Value
    else if ParamStr(i) = '--results' then
      GResults := TPath.GetFullPath(Value)
    else if ParamStr(i) = '--version' then
    begin
      Writeln('PipeModConformance ' + DRAGLINT_VERSION);
      Halt(EXIT_GREEN);
    end
    else if ParamStr(i) = '--keep' then
      GKeep := True
    else
      Usage('unknown argument ' + ParamStr(i));
    Inc(i);
  end;
  if (GKind <> 'fake') and (GKind <> 'csv') and (GKind <> 'paradox') and (GKind <> 'excel') then
    Usage('--kind must be fake, csv, paradox or excel (firebird gets its descriptor with its module)');
  if (GKind = 'paradox') and ((GPdxSource = '') or (GPdxHelper = '')) then
    Usage('--kind paradox needs --pdx-source <tables dir> and --pdx-helper <PdxTests.exe>');
  if GInProc = (GExe <> '') then
    Usage('give exactly one of --exe and --inproc');
  if GInProc and (GKind <> 'fake') then
    Usage('--inproc is wired for the fake only (a real module is tested through its exe)');
  if (GExe <> '') and not TFile.Exists(GExe) then
    Usage('no module exe at ' + GExe);
  if GScratch = '' then
    GScratch := TPath.Combine(TPath.GetTempPath, Format('pipemod-conf-%s-%d', [GKind, GetCurrentProcessId]));
end;

function Run: Integer;
var
  VTarget: TPmConfTarget;
  VFixture: TPmConfFixture;
  VOptions: TPmConfOptions;
  VSuite: TPmConformance;
begin
  VTarget := Default(TPmConfTarget);
  VTarget.Kind := GKind;
  VTarget.ExePath := GExe;
  VTarget.FaultSwitches := GKind = 'fake';
  if GInProc then
    VTarget.Factory :=
      function(const pFaults: string): TPipeModDriverFactory
      begin
        Result := FakeDriverFactory(pFaults);
      end;
  if GKind = 'paradox' then
    VFixture := TPmConfParadoxFixture.Create(GPdxSource, GPdxHelper, GBigRows)
  else if GKind = 'excel' then
    VFixture := TPmConfExcelFixture.Create(GBigRows)
  else if GKind = 'fake' then
    VFixture := TPmConfFakeFixture.Create(GHugeRows)
  else
    VFixture := TPmConfCsvFixture.Create(GBigRows);
  VOptions := TPmConfOptions.Defaults(GScratch);
  VOptions.Groups := GGroups;
  VOptions.ExpectedVersion := GVersion;
  VSuite := TPmConformance.Create(VTarget, VFixture, VOptions,
    procedure(const pLine: string)
    begin
      Writeln(pLine);
      Flush(Output);
      if pLine.StartsWith('SUMMARY ') then
        GSummary := pLine;
    end);
  try
    Result := if VSuite.Run then EXIT_GREEN else EXIT_RED;
  finally
    VSuite.Free;
    VFixture.Free;
  end;
end;

procedure AppendResult(pCode: Integer);
var
  VLine: string;
begin
  if GResults = '' then
    Exit;
  VLine := Format('%s'#9'%s'#9'%s'#9'%s'#9'exit=%d'#13#10, [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), GKind,
    if GExe <> '' then GExe else 'inproc', GSummary, pCode]);
  TFile.AppendAllText(GResults, VLine, TEncoding.ASCII);
end;

var
  GCode: Integer;

begin
  try
    ParseArgs;
    GCode := Run;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'PipeModConformance: the suite failed to run: ', E.ClassName, ': ', E.Message);
      GCode := EXIT_USAGE;
    end;
  end;
  if not GKeep and TDirectory.Exists(GScratch) then
    try
      TDirectory.Delete(GScratch, True);
    except
      on E: Exception do
        Writeln(ErrOutput, 'PipeModConformance: undeleted scratch ', GScratch, ' -- ', E.Message);
    end;
  AppendResult(GCode);
  ExitCode := GCode;
end.
