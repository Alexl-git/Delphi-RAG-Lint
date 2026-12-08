unit DLT.T3s1.Perf3Libskip;

/// <summary>Twin (PARTIAL) of run_v162_perf3_libskip.ps1 (PERF3.1): the IDE plugin never lints a read-only library unit. Source anchors S1-S5: the live runner's fire gate asks IsAnalysableFile (not the bare .pas extension), IsAnalysableFile asks IsLibrarySourceFile, the worker skips a library-owned file ('runner: SKIP') before AggregateDiagnostics, TriggerDiagnosticsOnSave and the ProjectNotifier file-opened kick ask IsAnalysableFile.</summary>
/// <remarks>Seven of the runner's checks (S1 x3, S2, S3, S4, S5 -> 7 tests). NOT twinned: part H, which builds tests\autotest\fixtures\libskip\LibSkipHarness.dpr with dcc64 and runs the exe (9 cases + exit code): needs a compiler build. No engine is run; the source files are read as the runner reads them. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_perf3_libskip.ps1 twin (source anchors only).</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Perf3LibskipTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Perf3LibskipCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

/// <summary>A plugin source file as text.</summary>
function Plug(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pName));
end;

procedure TDLT3s1Perf3LibskipTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Live: string:= Plug('DragLint.Plugin.LiveDiagnostics.pas');
  var Ed: string:= Plug('DragLint.Plugin.Editor.pas');
  var Pn: string:= Plug('DragLint.Plugin.ProjectNotifier.pas');

  // S1: the text between the buffer read and the FIRE log line is the fire gate.
  var Fire: TMatch:= TRegEx.Match(Live, '(?s)BufText:= ActiveBufferText\(FilePath\);(.*?)runner: FIRE', [roIgnoreCase]);
  FRec.Add('S1  fire gate found', Fire.Success);
  FRec.Add('S1  fire gate asks IsAnalysableFile(FilePath)', Fire.Success and C4Rx(Fire.Groups[1].Value, 'IsAnalysableFile\(FilePath\)'));
  FRec.Add('S1b fire gate has no bare .pas extension test left', Fire.Success and not C4Rx(Fire.Groups[1].Value, 'SameText\(ExtractFileExt\(FilePath\), ''\.pas''\)'));

  var IsA: TMatch:= TRegEx.Match(Live, '(?s)\nfunction IsAnalysableFile\(const APath: string\): Boolean;\r?\n(?:var|begin)(.*?)\nend;', [roIgnoreCase]);
  FRec.Add('S2  IsAnalysableFile asks IsLibrarySourceFile', IsA.Success and C4Rx(IsA.Groups[1].Value, 'IsLibrarySourceFile\('));

  var Work: TMatch:= TRegEx.Match(Live, '(?s)(?:TThread\.CreateAnonymousThread|CreateOwnedAnonymousThread)\((.*?)AggregateDiagnostics\(Ctx\)', [roIgnoreCase]);
  FRec.Add('S3  worker skips a library-owned file before AggregateDiagnostics',
    Work.Success and C4Rx(Work.Groups[1].Value, 'IsLibrarySourceFile\(') and C4Rx(Work.Groups[1].Value, 'runner: SKIP'));

  var Trig: TMatch:= TRegEx.Match(Ed, '(?s)\nfunction TriggerDiagnosticsOnSave\(const AFile: string\): Boolean;(.*?)GLspClient\.Notify', [roIgnoreCase]);
  FRec.Add('S4  TriggerDiagnosticsOnSave asks IsAnalysableFile(AFile) before the request', Trig.Success and C4Rx(Trig.Groups[1].Value, 'IsAnalysableFile\(AFile\)'));

  var Kick: TMatch:= TRegEx.Match(Pn, '(?s)v0\.46: kick the live-diagnostics runner(.*?)NotifyEditDirty', [roIgnoreCase]);
  FRec.Add('S5  file-opened kick asks IsAnalysableFile(FileName)', Kick.Success and C4Rx(Kick.Groups[1].Value, 'IsAnalysableFile\(FileName\)'));
end;

procedure TDLT3s1Perf3LibskipTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Perf3LibskipTest.T1Perf3LibskipCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Perf3LibskipCheck', ['S1  fire gate found', 'S1  fire gate asks IsAnalysableFile(FilePath)', 'S1b fire gate has no bare .pas extension test left',
    'S2  IsAnalysableFile asks IsLibrarySourceFile', 'S3  worker skips a library-owned file before AggregateDiagnostics',
    'S4  TriggerDiagnosticsOnSave asks IsAnalysableFile(AFile) before the request', 'S5  file-opened kick asks IsAnalysableFile(FileName)']);
  TDUnitX.RegisterTestFixture(TDLT3s1Perf3LibskipTest);

end.
