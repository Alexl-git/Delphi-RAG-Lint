unit DLT.T2a4.CliErrorReason;

/// <summary>Every ambiguous CLI exit also says WHY (owner ruling 2026-10-25, A14): unknown-verb (exit 2), unknown-flag
/// (exit 3) and stale-index (exit 3, also for `ask` and `compare`) each carry an `error[reason]:` stderr line, or with
/// --json a JSON object on stderr and (2.8) a drag-lint/cli-error/1 document on stdout; valid calls carry no reason (positive controls).</summary>
/// <remarks>Twin of tests\autotest\run_cli_error_reason.ps1 (17 checks -> 17 tests, same expectations; fixtures
/// tests\fixtures\menutree and tests\fixtures\compare-verb). The ask / compare calls set DRAGLINT_ASK_REPORT to a missing
/// script (restored after), so no PowerShell fallback can answer instead of the engine. Category t2a4.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DUnitX.TestFramework;

type
  /// <summary>run_cli_error_reason.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@7d12 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror
  [Category('t2a4')]
  TDLT2a4CliErrorReasonTest = class
  strict private
    FWork: string;
    FDocs: TObjectList<TJSONValue>;
    FVersion, FVerbText, FVerbJson, FFlagText, FFlagJson, FMtFresh, FMtStaleText, FMtStaleJson: TDLRunResult;
    FAskFresh, FCmpFresh, FAskStale, FCmpStaleText, FCmpStaleJson, FCmpUsage: TDLRunResult;
    function ErrObj(const pText: string): TJSONObject;
    function RunAsk(const pArgs: array of string): TDLRunResult;
  public
    /// <summary>Stages both fixtures and runs every command once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the parsed documents.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>control: --version exits 0, no error[ token, no error object.</summary>
    [Test] procedure ControlVersion;
    /// <summary>unknown verb, text: exit 2, error[unknown-verb]: first token.</summary>
    [Test] procedure UnknownVerbText;
    /// <summary>unknown verb, --json: exit 2, JSON error=unknown-verb verb=..., stdout one cli-error document.</summary>
    [Test] procedure UnknownVerbJson;
    /// <summary>unknown flag, text: exit 3, error[unknown-flag]: first token.</summary>
    [Test] procedure UnknownFlagText;
    /// <summary>unknown flag, --json: exit 3, JSON error=unknown-flag flag=..., stdout one cli-error document.</summary>
    [Test] procedure UnknownFlagJson;
    /// <summary>control: menu-tree on a fresh index exits 0, no reason.</summary>
    [Test] procedure ControlMenuTreeFresh;
    /// <summary>stale index, text: exit 3, error[stale-index]: first token.</summary>
    [Test] procedure StaleIndexText;
    /// <summary>stale index, --json: exit 3, JSON error=stale-index, stdout one cli-error document.</summary>
    [Test] procedure StaleIndexJson;
    /// <summary>control: ask on a fresh index exits 0, no error[ token.</summary>
    [Test] procedure ControlAskFresh;
    /// <summary>control: compare on a fresh index exits 0, no error[ token.</summary>
    [Test] procedure ControlCompareFresh;
    /// <summary>ask stale, text: exit 3, an error[stale-index]: line.</summary>
    [Test] procedure AskStaleText;
    /// <summary>ask stale: the ask-report: prose still comes first (IDE prefix contract).</summary>
    [Test] procedure AskStaleProseFirst;
    /// <summary>ask stale: stdout stays empty.</summary>
    [Test] procedure AskStaleStdoutEmpty;
    /// <summary>compare stale, text: exit 3, an error[stale-index]: line.</summary>
    [Test] procedure CompareStaleText;
    /// <summary>compare stale, --format json: exit 3, stderr JSON error=stale-index.</summary>
    [Test] procedure CompareStaleJsonError;
    /// <summary>compare stale, --format json: the compare/1 envelope still parses on stdout (exit_code 3).</summary>
    [Test] procedure CompareStaleEnvelope;
    /// <summary>control: compare usage refusal (exit 2) has no error[stale-index].</summary>
    [Test] procedure ControlCompareUsage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2a4.Common;

const
  EXIT_USAGE = 2;
  EXIT_FATAL = 3;

function TDLT2a4CliErrorReasonTest.ErrObj(const pText: string): TJSONObject;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('{') then
    begin
      var V: TJSONValue:= TJSONObject.ParseJSONValue(L);
      if V = nil then Continue;
      FDocs.Add(V);
      if (V is TJSONObject) and (TJSONObject(V).GetValue('error') <> nil) then Exit(TJSONObject(V));
    end;
end;

function TDLT2a4CliErrorReasonTest.RunAsk(const pArgs: array of string): TDLRunResult;
begin
  TT2a.SetEnv('DRAGLINT_ASK_REPORT', TPath.Combine(FWork, 'no-such-Ask-Report.ps1'));
  try
    Result:= TDLEngine.Run(pArgs, FWork);
  finally
    TT2a.SetEnv('DRAGLINT_ASK_REPORT', '');
  end;
end;

procedure TDLT2a4CliErrorReasonTest.SetupFixture;
begin
  FDocs:= TObjectList<TJSONValue>.Create(True);
  FWork:= TDLWorkDir.New('errreason');
  FVersion:= TDLEngine.Run(['--version'], FWork);
  FVerbText:= TDLEngine.Run(['nosuchverb-a14'], FWork);
  FVerbJson:= TDLEngine.Run(['nosuchverb-a14', '--json'], FWork);
  FFlagText:= TDLEngine.Run(['cycles', '--no-such-flag-a14'], FWork);
  FFlagJson:= TDLEngine.Run(['cycles', '--no-such-flag-a14', '--json'], FWork);
  var Fx: string:= TPath.Combine(FWork, 'fx');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\menutree'), Fx);
  var Proj: string:= TPath.Combine(Fx, 'MenuTreeFixture.dproj');
  var Db: string:= TPath.Combine(FWork, 'fixture.sqlite');
  TDLEngine.Run(['index', '--project', Proj, '--db', Db], FWork);
  FMtFresh:= TDLEngine.Run(['menu-tree', '--project', Proj, '--db', Db, '--format', 'paths'], FWork);
  TFile.AppendAllText(TPath.Combine(Fx, 'MT.Builder.pas'), #13#10 + '{ touched by run_cli_error_reason }', TEncoding.ASCII);
  FMtStaleText:= TDLEngine.Run(['menu-tree', '--project', Proj, '--db', Db, '--format', 'paths'], FWork);
  FMtStaleJson:= TDLEngine.Run(['menu-tree', '--project', Proj, '--db', Db, '--format', 'json', '--json'], FWork);
  var Cv: string:= TPath.Combine(FWork, 'cv');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\compare-verb'), Cv);
  var CvProj: string:= TPath.Combine(Cv, 'Cmp.dproj');
  var CvDb: string:= TPath.Combine(FWork, 'cmp.sqlite');
  var CvOld: string:= TPath.Combine(FWork, 'old.txt');
  var AskArgs: TArray<string>:= ['ask', 'who-writes', '--target', 'Unit1.TFoo.FName', '--project', CvProj, '--db', CvDb, '--plain',
    '--out-root', TPath.Combine(FWork, 'bundles')];
  RunAsk(['index', '--project', CvProj, '--db', CvDb]);
  FAskFresh:= RunAsk(AskArgs);
  TFile.WriteAllText(CvOld, FAskFresh.StdOut, TUTF8Encoding.Create(False));
  FCmpFresh:= RunAsk(['compare', '--old', CvOld, '--db', CvDb]);
  TFile.AppendAllText(TPath.Combine(Cv, 'Unit1.pas'), #13#10 + '{ touched by run_cli_error_reason }', TEncoding.ASCII);
  FAskStale:= RunAsk(AskArgs);
  FCmpStaleText:= RunAsk(['compare', '--old', CvOld, '--db', CvDb]);
  FCmpStaleJson:= RunAsk(['compare', '--old', CvOld, '--db', CvDb, '--format', 'json']);
  FCmpUsage:= RunAsk(['compare']);
end;

procedure TDLT2a4CliErrorReasonTest.TearDownFixture;
begin
  FDocs.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CliErrorReasonTest.ControlVersion;
begin
  Assert.IsTrue((FVersion.ExitCode = 0) and not FVersion.StdErr.Contains('error[') and (ErrObj(FVersion.StdErr) = nil), 'exit=' + FVersion.ExitCode.ToString);
end;

procedure TDLT2a4CliErrorReasonTest.UnknownVerbText;
begin
  Assert.IsTrue((FVerbText.ExitCode = EXIT_USAGE) and TT2a.Matches(FVerbText.StdErr, '^error\[unknown-verb\]: .*nosuchverb-a14'), 'exit=' + FVerbText.ExitCode.ToString + ' ' + FVerbText.StdErr);
end;

{ 2.8 JSON28: under --json stdout is one drag-lint/cli-error/1 document naming the same reason (before: empty). }
function IsErrorDocument(const pStdOut, pReason: string): Boolean;
begin
  Result:= pStdOut.Trim.StartsWith('{"schema":"drag-lint/cli-error/1"') and pStdOut.Contains('"error":"' + pReason + '"');
end;

procedure TDLT2a4CliErrorReasonTest.UnknownVerbJson;
begin
  var J: TJSONObject:= ErrObj(FVerbJson.StdErr);
  Assert.IsTrue((FVerbJson.ExitCode = EXIT_USAGE) and (J <> nil) and (TT2a.Str(J, 'error') = 'unknown-verb') and (TT2a.Str(J, 'verb') = 'nosuchverb-a14') and
    IsErrorDocument(FVerbJson.StdOut, 'unknown-verb'), 'exit=' + FVerbJson.ExitCode.ToString + ' ' + FVerbJson.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.UnknownFlagText;
begin
  Assert.IsTrue((FFlagText.ExitCode = EXIT_FATAL) and TT2a.Matches(FFlagText.StdErr, '^error\[unknown-flag\]: .*--no-such-flag-a14'), 'exit=' + FFlagText.ExitCode.ToString + ' ' + FFlagText.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.UnknownFlagJson;
begin
  var J: TJSONObject:= ErrObj(FFlagJson.StdErr);
  Assert.IsTrue((FFlagJson.ExitCode = EXIT_FATAL) and (J <> nil) and (TT2a.Str(J, 'error') = 'unknown-flag') and (TT2a.Str(J, 'flag') = '--no-such-flag-a14') and
    IsErrorDocument(FFlagJson.StdOut, 'unknown-flag'), 'exit=' + FFlagJson.ExitCode.ToString + ' ' + FFlagJson.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.ControlMenuTreeFresh;
begin
  Assert.IsTrue((FMtFresh.ExitCode = 0) and not FMtFresh.StdErr.Contains('error[') and (ErrObj(FMtFresh.StdErr) = nil), 'exit=' + FMtFresh.ExitCode.ToString);
end;

procedure TDLT2a4CliErrorReasonTest.StaleIndexText;
begin
  Assert.IsTrue((FMtStaleText.ExitCode = EXIT_FATAL) and TT2a.Matches(FMtStaleText.StdErr, '^error\[stale-index\]: '), 'exit=' + FMtStaleText.ExitCode.ToString + ' ' + FMtStaleText.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.StaleIndexJson;
begin
  var J: TJSONObject:= ErrObj(FMtStaleJson.StdErr);
  Assert.IsTrue((FMtStaleJson.ExitCode = EXIT_FATAL) and (J <> nil) and (TT2a.Str(J, 'error') = 'stale-index') and IsErrorDocument(FMtStaleJson.StdOut, 'stale-index'),
    'exit=' + FMtStaleJson.ExitCode.ToString + ' ' + FMtStaleJson.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.ControlAskFresh;
begin
  Assert.IsTrue((FAskFresh.ExitCode = 0) and not FAskFresh.StdErr.Contains('error[') and TT2a.Matches(FAskFresh.StdOut, '^COMMAND who-writes '),
    'exit=' + FAskFresh.ExitCode.ToString + ' err=' + FAskFresh.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.ControlCompareFresh;
begin
  Assert.IsTrue((FCmpFresh.ExitCode = 0) and not FCmpFresh.StdErr.Contains('error['), 'exit=' + FCmpFresh.ExitCode.ToString + ' err=' + FCmpFresh.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.AskStaleText;
begin
  Assert.IsTrue((FAskStale.ExitCode = EXIT_FATAL) and TT2a.Matches(FAskStale.StdErr, '^error\[stale-index\]: ask: '), 'exit=' + FAskStale.ExitCode.ToString + ' err=' + FAskStale.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.AskStaleProseFirst;
begin
  Assert.IsTrue(FAskStale.StdErr.StartsWith('ask-report: stale index'), FAskStale.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.AskStaleStdoutEmpty;
begin
  Assert.AreEqual('', FAskStale.StdOut.Trim, 'stdout');
end;

procedure TDLT2a4CliErrorReasonTest.CompareStaleText;
begin
  Assert.IsTrue((FCmpStaleText.ExitCode = EXIT_FATAL) and TT2a.Matches(FCmpStaleText.StdErr, '^error\[stale-index\]: compare: '), 'exit=' + FCmpStaleText.ExitCode.ToString + ' err=' + FCmpStaleText.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.CompareStaleJsonError;
begin
  var J: TJSONObject:= ErrObj(FCmpStaleJson.StdErr);
  Assert.IsTrue((FCmpStaleJson.ExitCode = EXIT_FATAL) and (J <> nil) and (TT2a.Str(J, 'error') = 'stale-index'), 'exit=' + FCmpStaleJson.ExitCode.ToString + ' err=' + FCmpStaleJson.StdErr);
end;

procedure TDLT2a4CliErrorReasonTest.CompareStaleEnvelope;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FCmpStaleJson.StdOut);
  FDocs.Add(V);
  Assert.IsTrue((V is TJSONObject) and (TT2a.Str(TJSONObject(V), 'exit_code') = '3'), FCmpStaleJson.StdOut);
end;

procedure TDLT2a4CliErrorReasonTest.ControlCompareUsage;
begin
  Assert.IsTrue((FCmpUsage.ExitCode = EXIT_USAGE) and not FCmpUsage.StdErr.Contains('stale-index'), 'exit=' + FCmpUsage.ExitCode.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CliErrorReasonTest);

end.
