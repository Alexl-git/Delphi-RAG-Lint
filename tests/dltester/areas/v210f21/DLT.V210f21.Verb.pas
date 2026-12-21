unit DLT.V210f21.Verb;

/// <summary>move-member verb, slice 1 (2.1 F21): the plan print, the refusal exit code, refactor-preview/1, --apply (unbuilt
/// and through the compile gate) and the narrowing of ambiguous-reference for a unit-qualified call to another symbol.</summary>
/// <remarks>Two copies of one small project are written per run (SetupFixture): 'mv' is only planned against, 'ap' is
/// rewritten by the --apply test. The compile-gate test copies tests\fixtures\refactor\mvverb and skips without RAD Studio.
/// Every engine call is a spawned engine with `--library-db none`. Category v210f21.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common,
  DLT.T4f.Common,
  DRagLint.Core.Interfaces;

type
  /// <summary>The move-member verb.</summary>
  [TestFixture]
  [Category('v210f21')]
  TDLV210f21VerbTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    procedure WriteProject(const pSub: string);
    function Verb(const pSub: string; const pExtra: array of string): TC4Res;
  public
    /// <summary>Writes and indexes the two fixture copies once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--plan prints the plan of the engine (golden lines) and exits 0, writing nothing.</summary>
    [Test] procedure PlanPrintsTheEnginePlan;
    /// <summary>A refused plan exits 2 and names the refusal code; --json carries the same code.</summary>
    [Test] procedure RefusalExitsTwoWithTheCode;
    /// <summary>--preview-json prints refactor-preview/1 (hunks of the 4 files, an apply_cmd); a refused move prints a refused document, exit 2.</summary>
    [Test] procedure PreviewJsonIsTheApplyBytes;
    /// <summary>Neither / both of --plan and --apply, --apply without --project or --no-compile-gate, a missing flag: exit 2.</summary>
    [Test] procedure UsageErrorsExitTwo;
    /// <summary>A unit-qualified call of ANOTHER routine of the same name does not refuse the move (ambiguous-reference narrowed); a
    /// really unresolved reference of that name still does.</summary>
    [Test] procedure UnitQualifiedCallOfAnotherRoutineDoesNotRefuse;
    /// <summary>--apply --no-compile-gate writes every file of the plan; a second run on the changed files refuses and writes nothing.</summary>
    [Test] procedure ApplyWithoutGateWritesThePlan;
    /// <summary>--apply --project through the compile gate: exit 0, the routine moved, the project builds.</summary>
    [Test] procedure ApplyThroughTheCompileGate;
    /// <summary>The MCP tool move_member is listed, answers with the files of the command line's preview, and refuses an apply argument.</summary>
    [Test] procedure McpToolIsPlanOnly;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DRagLint.Refactor.MoveMember,
  DRagLint.Storage.SQLite;

const
  CRLF = #13#10;
  TWICE = 'uMvA.Twice';

{ The lines joined with CRLF, plus a final CRLF. }
function Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var S in pLines do
    Result:= Result + S + CRLF;
end;

{ How many times pPart occurs in pText. }
function CountOf(const pText, pPart: string): Integer;
begin
  Result:= 0;
  var P:= Pos(pPart, pText);
  while P > 0 do
  begin
    Inc(Result);
    P:= Pos(pPart, pText, P + Length(pPart));
  end;
end;

procedure TDLV210f21VerbTest.WriteProject(const pSub: string);
begin
  FFx.Put(pSub + '\mv.dpr', Lines(['program mv;', '', 'uses', '  uMvBase in ''uMvBase.pas'',', '  uMvA in ''uMvA.pas'',',
    '  uMvB in ''uMvB.pas'',', '  uMvC in ''uMvC.pas'',', '  uMvD in ''uMvD.pas'',', '  uMvHub in ''uMvHub.pas'',', '  uMvE in ''uMvE.pas'',', '  uMvF in ''uMvF.pas'',', '  uMvG in ''uMvG.pas'';', '',
    'begin', 'end.']));
  FFx.Put(pSub + '\uMvBase.pas', Lines(['unit uMvBase;', '', 'interface', '', 'function BaseInc(N: Integer): Integer;', '',
    'implementation', '', 'function BaseInc(N: Integer): Integer;', 'begin', '  Result := N + 1;', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uMvA.pas', Lines(['unit uMvA;', '', 'interface', '', 'uses', '  uMvBase;', '', 'type',
    '  TShade = (shLight, shDark);', '', 'const', '  CLimit = 10;', '', '/// <summary>Doubles N.</summary>',
    'function Twice(N: Integer): Integer;', 'function UsesPriv(N: Integer): Integer;',
    'function NeedsBase(N: Integer): Integer;', 'function Clash(N: Integer): Integer;',
    'function Capped(N: Integer): Integer;', '', 'implementation', '', 'const', '  CPriv = 3;', '',
    'function Twice(N: Integer): Integer;', 'begin', '  Result := N * 2;', 'end;', '',
    'function UsesPriv(N: Integer): Integer;', 'begin', '  Result := N + CPriv;', 'end;', '',
    'function NeedsBase(N: Integer): Integer;', 'begin', '  Result := BaseInc(N);', 'end;', '',
    'function Clash(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',
    'function Capped(N: Integer): Integer;', 'begin', '  if N > CLimit then', '    Result := CLimit', '  else',
    '    Result := N;', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uMvB.pas', Lines(['unit uMvB;', '', 'interface', '', 'function Clash(N: Integer): Integer;', '',
    'implementation', '', 'function Clash(N: Integer): Integer;', 'begin', '  Result := -N;', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uMvC.pas', Lines(['unit uMvC;', '', 'interface', '', 'function CUse(N: Integer): Integer;', '',
    'implementation', '', 'uses', '  uMvA;', '', 'function CUse(N: Integer): Integer;', 'begin',
    '  Result := Twice(N) + CLimit;', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uMvD.pas', Lines(['unit uMvD;', '', 'interface', '', 'uses', '  uMvA;', '', 'procedure Paint(S: TShade);',
    'function DTwice(N: Integer): Integer;', '', 'implementation', '', 'procedure Paint(S: TShade);', 'begin', 'end;', '',
    'function DTwice(N: Integer): Integer;', 'begin', '  Result := Twice(N);', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uMvHub.pas', Lines(['unit uMvHub;', '', 'interface', '', 'uses', '  uMvD;', '', 'procedure HubGo;', '',
    'implementation', '', 'uses', '  uMvA;', '', 'procedure HubGo;', 'begin', '  Paint(shDark);', 'end;', '', 'end.']));
  { uMvE: the unit-qualified call of uMvA.Capped (a refusal for Capped) and, on line 13, one of uMvB.Clash (another routine of the same name as uMvA.Clash) }
  FFx.Put(pSub + '\uMvE.pas', Lines(['unit uMvE;', '', 'interface', '', 'implementation', '', 'uses', '  uMvA, uMvB;', '',
    'procedure ECall;', 'begin', '  uMvA.Capped(1);', '  uMvB.Clash(1);', 'end;', '', 'end.']));
  { uMvF calls Orphan without using uMvG: an unresolved reference with no call edge at all }
  FFx.Put(pSub + '\uMvG.pas', Lines(['unit uMvG;', '', 'interface', '', 'function Orphan(N: Integer): Integer;', '', 'implementation', '',
    'function Orphan(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uMvF.pas', Lines(['unit uMvF;', '', 'interface', '', 'implementation', '', 'procedure FCall;', 'begin', '  Orphan(2);', 'end;', '', 'end.']));
  var Ix:= FFx.IndexProj(FFx.P(pSub + '\mv.dpr'), FFx.P(pSub + '.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project ' + pSub + ': ' + Ix.Out);
end;

procedure TDLV210f21VerbTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210f21');
  WriteProject('mv');
  WriteProject('ap');
  FStore:= TSQLiteSymbolStore.Create(FFx.P('mv.sqlite'), True);
end;

procedure TDLV210f21VerbTest.TearDownFixture;
begin
  FStore:= nil;
  FreeAndNil(FFx);
end;

{ move-member against the index of one fixture copy; pExtra are the verb's own flags. }
function TDLV210f21VerbTest.Verb(const pSub: string; const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['move-member', '--db', FFx.P(pSub + '.sqlite'), '--library-db', 'none'];
  for var A in pExtra do
    Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

procedure TDLV210f21VerbTest.PlanPrintsTheEnginePlan;
begin
  var R:= Verb('mv', ['--name', TWICE, '--to-unit', 'uMvB', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'move-member uMvA.Twice -> uMvB');
  Assert.Contains(R.Out, 'uses: uMvC.pas implementation +uMvB');
  Assert.Contains(R.Out, 'delete uMvA.pas:26-30');
  Assert.IsTrue(TFile.ReadAllText(FFx.P('mv\uMvA.pas')).Contains('function Twice'), 'a plan writes nothing');
end;

procedure TDLV210f21VerbTest.RefusalExitsTwoWithTheCode;
begin
  var R:= Verb('mv', ['--name', 'uMvA.TShade', '--to-unit', 'uMvHub', '--plan']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'uses-cycle');
  var J:= Verb('mv', ['--name', 'uMvA.TShade', '--to-unit', 'uMvHub', '--plan', '--json']);
  Assert.AreEqual(2, J.Code, J.Out);
  Assert.IsNotNull(J.J, 'a JSON object: ' + J.Out);
  Assert.AreEqual('uses-cycle', J.J.GetValue<string>('refused.code'));
  Assert.AreEqual('move-member/1', J.J.GetValue<string>('schema'));
  Assert.AreEqual(0, Verb('mv', ['--name', 'uMvA.TShade', '--to-unit', 'uMvB', '--plan']).Code, 'control: the same type into uMvB plans');
end;

procedure TDLV210f21VerbTest.PreviewJsonIsTheApplyBytes;
begin
  var R:= Verb('mv', ['--name', TWICE, '--to-unit', 'uMvB', '--preview-json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsNotNull(R.J, R.Out);
  Assert.AreEqual('refactor-preview/1', R.J.GetValue<string>('schema'));
  Assert.AreEqual('move-member', R.J.GetValue<string>('verb'));
  Assert.AreEqual(4, (R.J.GetValue<TJSONArray>('files')).Count, 'uMvA, uMvB, uMvC, uMvD change');
  Assert.Contains(R.J.GetValue<string>('apply_cmd'), '--apply');
  Assert.AreEqual(0, CountOf(R.Out, '--preview-json'), 'the apply command does not repeat --preview-json');
  var X:= Verb('mv', ['--name', 'uMvA.TShade', '--to-unit', 'uMvHub', '--preview-json']);
  Assert.AreEqual(2, X.Code, X.Out);
  Assert.AreEqual('uses-cycle', X.J.GetValue<string>('refused.code'));
  Assert.AreEqual(0, (X.J.GetValue<TJSONArray>('files')).Count, 'a refused preview lists no file');
end;

procedure TDLV210f21VerbTest.UsageErrorsExitTwo;
begin
  Assert.AreEqual(2, Verb('mv', ['--name', TWICE, '--to-unit', 'uMvB']).Code, 'neither --plan nor --apply');
  Assert.AreEqual(2, Verb('mv', ['--name', TWICE, '--to-unit', 'uMvB', '--plan', '--apply', '--no-compile-gate']).Code, 'both');
  var NoProject:= Verb('mv', ['--name', TWICE, '--to-unit', 'uMvB', '--apply']);
  Assert.AreEqual(2, NoProject.Code, NoProject.Out);
  Assert.Contains(NoProject.Out, '--project');
  Assert.AreEqual(2, Verb('mv', ['--to-unit', 'uMvB', '--plan']).Code, 'no --name');
  Assert.AreEqual(2, Verb('mv', ['--name', TWICE, '--plan']).Code, 'no --to-unit');
  Assert.IsTrue(TFile.ReadAllText(FFx.P('mv\uMvA.pas')).Contains('function Twice'), 'nothing was written');
end;

procedure TDLV210f21VerbTest.UnitQualifiedCallOfAnotherRoutineDoesNotRefuse;
begin
  var Req:= Default(TMoveMemberRequest);
  Req.Symbol:= 'uMvA.Clash';
  Req.TargetUnit:= 'uMvC';
  var P:= PlanMoveMember(FStore, Req);
  Assert.AreEqual('none', MoveMemberRefusalCode(P.Refusal), RenderMoveMemberPlan(P));
  { positive controls: a call written unit-qualified to the MOVING routine, and a really unresolved reference of its name, still refuse }
  Req.Symbol:= 'uMvA.Capped';
  Req.TargetUnit:= 'uMvB';
  Assert.AreEqual('unparsed-site', MoveMemberRefusalCode(PlanMoveMember(FStore, Req).Refusal));
  Req.Symbol:= 'uMvG.Orphan';
  Assert.AreEqual('ambiguous-reference', MoveMemberRefusalCode(PlanMoveMember(FStore, Req).Refusal));
end;

procedure TDLV210f21VerbTest.ApplyWithoutGateWritesThePlan;
begin
  var Before:= TFile.ReadAllText(FFx.P('ap\uMvB.pas'));
  var R:= Verb('ap', ['--name', TWICE, '--to-unit', 'uMvB', '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(0, R.Code, R.Out);
  var A:= TFile.ReadAllText(FFx.P('ap\uMvA.pas'));
  var B:= TFile.ReadAllText(FFx.P('ap\uMvB.pas'));
  Assert.IsFalse(Before.Contains('Twice'), 'control: uMvB did not hold the routine');
  Assert.DoesNotContain(A, 'Twice');
  Assert.AreEqual(2, CountOf(B, 'function Twice(N: Integer): Integer;'), 'declaration and implementation in uMvB');
  Assert.Contains(TFile.ReadAllText(FFx.P('ap\uMvC.pas')), '  uMvA, uMvB;' + CRLF);
  Assert.Contains(TFile.ReadAllText(FFx.P('ap\uMvD.pas')), 'uses uMvB;');
  { the files changed since the index: a second run refuses and writes nothing }
  var Again:= Verb('ap', ['--name', TWICE, '--to-unit', 'uMvB', '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(2, Again.Code, Again.Out);
  Assert.AreEqual(B, TFile.ReadAllText(FFx.P('ap\uMvB.pas')), 'the refused run left uMvB alone');
end;

procedure TDLV210f21VerbTest.ApplyThroughTheCompileGate;
begin
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
  FFx.CopyFixture('tests\fixtures\refactor\mvverb', 'gt');
  var Ix:= FFx.IndexProj(FFx.P('gt\MvDemo.dproj'), FFx.P('gt.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, Ix.Out);
  var Run: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['move-member', '--name', 'MvLib.Twice', '--to-unit', 'MvTarget',
    '--apply', '--project', FFx.P('gt\MvDemo.dproj'), '--rsvars', T4E_RSVARS, '--db', FFx.P('gt.sqlite'), '--library-db', 'none'],
    FFx.Work);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'the project builds');
  Assert.DoesNotContain(TFile.ReadAllText(FFx.P('gt\MvLib.pas')), 'Twice');
  Assert.Contains(TFile.ReadAllText(FFx.P('gt\MvTarget.pas')), 'function Twice(N: Integer): Integer;');
  Assert.Contains(TFile.ReadAllText(FFx.P('gt\MvApp.pas')), 'MvLib, MvTarget;');
  Assert.IsTrue(TT4eDcc.BuildOk(TT4eDcc.MsBuild(FFx.P('gt\MvDemo.dproj'), 'Debug', 'Win64').Both, ['BUILD_EXITCODE=0'], 'error [EF]\d+'),
    'the moved project builds on its own');
end;

procedure TDLV210f21VerbTest.McpToolIsPlanOnly;
const
  R_INIT = 1;
  R_LIST = 2;
  R_PLAN = 3;
  R_APPLY = 4;
  INVALID_PARAMS = -32602;
begin
  var Sess:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P('mv.sqlite'),
    [TT4fRpc.Msg(R_INIT, 'initialize', '{}'), TT4fRpc.Msg(R_LIST, 'tools/list', '{}'),
     TT4fRpc.Msg(R_PLAN, 'tools/call', '{"name":"move_member","arguments":{"name":"uMvA.Twice","to_unit":"uMvB"}}'),
     TT4fRpc.Msg(R_APPLY, 'tools/call', '{"name":"move_member","arguments":{"name":"uMvA.Twice","to_unit":"uMvB","apply":true}}')], []);
  try
    var Names:= '';
    for var Item: TJSONValue in TJSONObject(Sess.ResultOf(R_LIST)).GetValue<TJSONArray>('tools') do
      Names:= Names + '|' + Item.GetValue<string>('name', '') + '|';
    Assert.Contains(Names, '|move_member|');
    var Content:= TJSONObject(Sess.ResultOf(R_PLAN)).GetValue<TJSONArray>('content');
    var Doc:= TJSONObject.ParseJSONValue(Content.Items[0].GetValue<string>('text', ''));
    try
      Assert.IsNotNull(Doc, 'the tool answers a JSON document');
      var Cli:= Verb('mv', ['--name', TWICE, '--to-unit', 'uMvB', '--preview-json']);
      Assert.AreEqual(Cli.J.GetValue<TJSONArray>('files').ToJSON, Doc.GetValue<TJSONArray>('files').ToJSON,
        'the tool returns the files of the command line''s preview');
      Assert.AreEqual('move-member', Doc.GetValue<string>('verb'));
    finally
      Doc.Free;
    end;
    var E:= Sess.ErrorOf(R_APPLY);
    Assert.IsNotNull(E, 'an apply argument is refused');
    Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
    Assert.IsTrue(TFile.ReadAllText(FFx.P('mv\uMvA.pas')).Contains('function Twice'), 'nothing was written');
  finally
    Sess.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210f21VerbTest);

end.
