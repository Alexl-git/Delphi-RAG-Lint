unit DLT.V240pluginfix24.Fixes;

/// <summary>PLUGINFIX24: plugin bugs found by AUTOPILOT24B. (1) A run whose command asks for JSON reads stdout on its
/// own pipe, so the engine's stderr note ("N of M indexed file(s) changed...") cannot break the document (card
/// D10B-STALE: Split Data Module said "no plan"); the note goes to GEngineStderrHook (the plugin log). (3)/(4) The
/// Project Explorer index of a project without one is the project's DbPathTemplate path, never the library
/// (cards EXPLIDE-LIB-NOINDEX, EXPLIDE-A A3).</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The JSON-run split (DragLint.Plugin.ProcRun) and the Explorer DB choice (DragLint.Plugin.ExplorerPage).</summary>
  [TestFixture]
  [Category('v240pluginfix24')]
  TDLV240Pluginfix24Test = class
  strict private
    FDir: string;
    function Script(const pName, pBody: string): string;
  public
    /// <summary>A scratch folder for the fake engine scripts; the hook is cleared.</summary>
    [Setup] procedure Setup;
    /// <summary>The hook is cleared again.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--json, --preview-json and --format json count; other flags and longer words do not.</summary>
    [Test] procedure CommandWantsJsonOnArgumentBoundaries;
    /// <summary>stdout is the output; each stderr line reaches the hook; blank stdout gives stderr.</summary>
    [Test] procedure JsonRunOutputPrefersStdoutAndLogsStderr;
    /// <summary>A plan printed between two stderr notes is read as a 2-part plan; a non-JSON command still merges.</summary>
    [Test] procedure JsonRunWithEngineNoteStillGivesThePlan;
    /// <summary>A JSON run that prints only on stderr hands that text to the caller.</summary>
    [Test] procedure JsonRunWithBlankStdoutGivesStderr;
    /// <summary>The cancellable runner (live lint) splits a JSON run the same way.</summary>
    [Test] procedure CancellableJsonRunSplitsToo;
    /// <summary>Manifest first, then a reader DB that is not the library, else the template path.</summary>
    [Test] procedure ExplorerDbIsTheProjectNeverTheLibrary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Temp,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.DmSplitSpec,
  DragLint.Plugin.ExplorerPage;

const
  RUN_MS = 20000;
  NOTE = 'drag-lint: note: 1 of 2 indexed file(s) changed since this index was built e.g. UseDm2.pas.';
  PLAN = '{"module":"dmAlpha","ok":true,"parts":[{"index":1,"name":"dmAlphaA","components":["a"]},' +
    '{"index":2,"name":"dmAlphaB","components":["b"]}],"refusals":[]}';
  REFUSAL = 'datamodule: no form, data module or class named "X"';

var
  GLines: TArray<string>;

function TDLV240Pluginfix24Test.Script(const pName, pBody: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
  TFile.WriteAllText(Result, '@echo off'#13#10 + pBody, TEncoding.ASCII);
end;

procedure TDLV240Pluginfix24Test.Setup;
begin
  FDir:= TDLTemp.NewTestDir('V240Pluginfix24', 'Fixes');
  GLines:= nil;
  GEngineStderrHook:=
    procedure(pLine: string)
    begin
      GLines:= GLines + [pLine];
    end;
end;

procedure TDLV240Pluginfix24Test.TearDown;
begin
  GEngineStderrHook:= nil;
end;

procedure TDLV240Pluginfix24Test.CommandWantsJsonOnArgumentBoundaries;
begin
  Assert.IsTrue(CommandWantsJson('"x.exe" datamodule split "dmA" --plan --json --db "a.sqlite"'));
  Assert.IsTrue(CommandWantsJson('"x.exe" hover --qname "U.T" --db "a" --format json'));
  Assert.IsTrue(CommandWantsJson('"x.exe" outline --in "a.pas" --format=JSON'));
  Assert.IsTrue(CommandWantsJson('"x.exe" extract-const --name A --preview-json'));
  Assert.IsTrue(CommandWantsJson('cmd.exe /c ""C:\p\fake.cmd" --plan --json"'), 'a closing quote ends the flag too');
  Assert.IsFalse(CommandWantsJson('"x.exe" lint "a.pas"'), 'control: a text command');
  Assert.IsFalse(CommandWantsJson('"x.exe" export --jsonl --db "a"'), 'a longer flag');
  Assert.IsFalse(CommandWantsJson('"x.exe" query --text "x--json" --db "a"'), 'inside a longer argument');
  Assert.IsFalse(CommandWantsJson(''));
end;

procedure TDLV240Pluginfix24Test.JsonRunOutputPrefersStdoutAndLogsStderr;
begin
  Assert.AreEqual(PLAN, JsonRunOutput(PLAN, NOTE + #13#10 + #13#10 + 'second'#13#10));
  Assert.AreEqual<Integer>(2, Length(GLines), 'one hook call per non-empty stderr line');
  Assert.AreEqual(NOTE, GLines[0]);
  Assert.AreEqual('second', GLines[1]);
  Assert.AreEqual(REFUSAL, JsonRunOutput('  '#13#10, REFUSAL).Trim, 'blank stdout: the stderr text is the output');
  GEngineStderrHook:=
    procedure(pLine: string)
    begin
      raise EInvalidOpException.Create('hook failed');
    end;
  Assert.AreEqual(PLAN, JsonRunOutput(PLAN, NOTE), 'a raising hook does not fail the run');
  Assert.IsFalse(Assigned(GEngineStderrHook), 'a raising hook is dropped');
end;

procedure TDLV240Pluginfix24Test.JsonRunWithEngineNoteStillGivesThePlan;
begin
  var Fake: string:= Script('plan.cmd', 'echo ' + NOTE + ' 1>&2'#13#10 + 'echo ' + PLAN + #13#10 +
    'echo drag-lint: note: after the document 1>&2'#13#10);
  var Output: string;
  var Code: Integer:= RunCaptureStdout('cmd.exe /c ""' + Fake + '" --plan --json"', Output, RUN_MS);
  Assert.AreEqual(0, Code);
  var Info: TDmSplitPlanInfo:= ReadSplitPlan(Output);
  Assert.IsTrue(Info.Read, 'the plan is read although the engine printed notes: ' + Output);
  Assert.AreEqual<Integer>(2, Length(Info.Parts));
  Assert.DoesNotContain(Output, 'note:');
  Assert.IsTrue(Length(GLines) >= 2, 'both notes reached the log hook');
  Assert.Contains(GLines[0], 'indexed file(s) changed');
  { positive control: the script really prints the note -- a command that does not ask for JSON still merges it }
  GLines:= nil;
  var MergedCode: Integer:= RunCaptureStdout('cmd.exe /c ""' + Fake + '" --plan"', Output, RUN_MS);
  Assert.AreEqual(0, MergedCode);
  Assert.Contains(Output, 'indexed file(s) changed', 'control: merged output holds the note');
  Assert.IsFalse(ReadSplitPlan(Output).Read, 'control: merged, the plan cannot be read (the 2.3 bug)');
  Assert.AreEqual<Integer>(0, Length(GLines), 'control: a merged run tells the hook nothing');
end;

procedure TDLV240Pluginfix24Test.JsonRunWithBlankStdoutGivesStderr;
begin
  var Fake: string:= Script('refuse.cmd', 'echo ' + REFUSAL + ' 1>&2'#13#10 + 'exit /b 1'#13#10);
  var Output: string;
  var Code: Integer:= RunCaptureStdout('cmd.exe /c ""' + Fake + '" --plan --json"', Output, RUN_MS);
  Assert.AreEqual(1, Code);
  Assert.Contains(Output, REFUSAL, 'the refusal still reaches the caller');
  Assert.IsFalse(ReadSplitPlan(Output).Read);
end;

procedure TDLV240Pluginfix24Test.CancellableJsonRunSplitsToo;
begin
  var Fake: string:= Script('lint.cmd', 'echo ' + NOTE + ' 1>&2'#13#10 + 'echo []'#13#10);
  var Output: string;
  var H: THandle;
  var Pid: DWORD;
  RunCaptureStdoutCancellable('cmd.exe /c ""' + Fake + '" --json"', Output, RUN_MS, 0, H, Pid);
  CloseProcessHandle(H);
  Assert.AreEqual('[]', Output.Trim);
  Assert.IsTrue(Length(GLines) >= 1, 'the note reached the log hook');
end;

procedure TDLV240Pluginfix24Test.ExplorerDbIsTheProjectNeverTheLibrary;
const
  LIB = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@662d -- REVIEWED 2026-12-23 PLUGINFIX24: fixture TEXT for a pure path choice; no file is opened
  EXTRA = 'C:\idx\extra.sqlite';  // dl:ok hardcoded-absolute-path@c55c -- REVIEWED 2026-12-23 PLUGINFIX24: fixture TEXT for a pure path choice; no file is opened
  TEMPLATE = 'C:\p\Shop\_D-RAG\Shop.sqlite';  // dl:ok hardcoded-absolute-path@5f1c -- REVIEWED 2026-12-23 PLUGINFIX24: fixture TEXT for a pure path choice; no file is opened
  OWN = 'C:\p\Shop\Shop.sqlite';  // dl:ok hardcoded-absolute-path@e944 -- REVIEWED 2026-12-23 PLUGINFIX24: fixture TEXT for a pure path choice; no file is opened
  MANIFEST = 'C:\Projects\.drag-lint\Shop.sqlite';  // dl:ok hardcoded-absolute-path@529f -- REVIEWED 2026-12-23 PLUGINFIX24: fixture TEXT for a pure path choice; no file is opened
begin
  Assert.AreEqual(TEMPLATE, ExplorerProjectDb('', [LIB], [LIB, EXTRA], TEMPLATE),
    'only the library resolves: the project template path (EXPLIDE-LIB-NOINDEX)');
  Assert.AreEqual(TEMPLATE, ExplorerProjectDb('', [UpperCase(LIB), EXTRA], [LIB, EXTRA], TEMPLATE), 'case ignored');
  Assert.AreEqual(TEMPLATE, ExplorerProjectDb('', [], [LIB], TEMPLATE), 'nothing resolves: the template path (A3)');
  Assert.AreEqual(OWN, ExplorerProjectDb('', [OWN, LIB], [LIB], TEMPLATE), 'control: an existing project DB is kept');
  Assert.AreEqual(MANIFEST, ExplorerProjectDb(MANIFEST, [LIB], [LIB], TEMPLATE), 'control: the manifest section wins');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240Pluginfix24Test);

end.
