unit DLT.T4e7.LintTreeCompileShadow;

/// <summary>Twin of run_lint_tree_compile_shadow.ps1: `lint-tree --compile` (tier 3) compiles dependents against the UNSAVED
/// buffer, the shadow copy beats a STALE .dcu built first, compile findings are remapped to the real units (a dependent's
/// included, the probe never listed), an unchanged buffer compiles nothing, and no shadow folder is left in TEMP.</summary>
/// <remarks>FIXDCC + ENGDCC: the stale .dcu build (dcc32 -Q -B) runs through TT4e7.GatedBat; the compiling `lint-tree --compile`
/// run through TT4eDcc.GatedRun, the unchanged-buffer run (compiles nothing) on the process route, stdout only; index / baseline on the process route, fixture and DB in a
/// TT4e7Fx scratch folder. dcc32.exe missing -> the runner's SKIP text for every id. 13 checks -> 13 tests. Category t4e7.
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_tree_compile_shadow.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7LintTreeCompileShadowTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7LintTreeCompileShadowCheck(const pId: string);
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e7.Common;

const
  DCC32 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc32.exe'; // dl:ok hardcoded-absolute-path@9d76 -- REVIEWED 2026-12-06 DTEST4E t4e7: the dcc32 path the runner probes for its SKIP
  C_ENGINE = 'engine present';
  C_BASE = 'baseline captured';
  C_STALE = 'a STALE TreeB.dcu exists before tier 3 runs';
  C_RAN = 'tier 3 ran';
  C_BEAT = 'the shadow buffer BEAT the stale .dcu';
  C_NAMES = 'the compile error names the removed routine';
  C_DEP = 'a compile finding comes from the DEPENDENT (makes the remap check real)';
  C_NOSHADOW = 'no finding points into the shadow directory';
  C_NOPROBE = 'the generated probe unit never appears as a finding';
  C_ERRORS = 'compile findings are errors, not warnings';
  C_NEG1 = 'NEG unchanged buffer -> tier 3 reports nothing';
  C_NEG2 = 'NEG unchanged buffer -> tier 3 does not even run';
  C_LEFT = 'no shadow directory is left behind';
  TREE_B = 'unit TreeB;'#13#10#13#10'interface'#13#10#13#10'procedure FreeProc;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure FreeProc;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  TREE_A = 'unit TreeA;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  TreeB;'#13#10#13#10'procedure UseIt;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure UseIt;'#13#10'begin'#13#10'  FreeProc;'#13#10'end;'#13#10#13#10'end.'#13#10;
  TREE_P = 'program TreeP;'#13#10#13#10'uses'#13#10'  TreeB in ''TreeB.pas'','#13#10'  TreeA in ''TreeA.pas'';'#13#10#13#10 +
    'begin'#13#10'end.'#13#10;
  TREE_PROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><MainSource>TreeP.dpr</MainSource></PropertyGroup>'#13#10 +
    '  <ItemGroup><DCCReference Include="TreeB.pas"/><DCCReference Include="TreeA.pas"/></ItemGroup>'#13#10'</Project>';
  TREE_BUF = 'unit TreeB;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

function Ids: TArray<string>;
begin
  Result:= [C_ENGINE, C_BASE, C_STALE, C_RAN, C_BEAT, C_NAMES, C_DEP, C_NOSHADOW, C_NOPROBE, C_ERRORS, C_NEG1, C_NEG2, C_LEFT];
end;

/// <summary>The compile findings (ref_kind = compile) of a Run-Compile result.</summary>
function CompileFindings(pJ: TJSONValue): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'findings') do
    if C4Str(O, 'ref_kind') = 'compile' then
      Result:= Result + [O];
end;

function CountRx(const pItems: TArray<TJSONObject>; const pKey, pRx: string): Integer;
begin
  Result:= 0;
  for var O: TJSONObject in pItems do
    if C4Rx(C4Str(O, pKey), pRx) then
      Inc(Result);
end;

procedure TDLT4e7LintTreeCompileShadowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Present: Boolean:= TFile.Exists(TDLPaths.EngineExe);
  FRec.Add(C_ENGINE, Present, TDLPaths.EngineExe);
  if not Present then
  begin
    TT4e7.NotReached(FRec, Ids, FRec.Count, 'LINT-TREE COMPILE GUARD: FAIL (no engine)');
    Exit;
  end;
  if not TFile.Exists(DCC32) then
  begin
    FSkip:= '[SKIP] dcc32 not found at ' + DCC32 + ' -- tier 3 cannot be exercised on this machine';
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7treecc');
  TT4eDcc.BeginTwinBudget; { TWINTIMEOUT 1.71: the three gated runs share ONE gate budget }
  var R1: TJSONValue:= nil;
  var R2: TJSONValue:= nil;
  try
    try
      var Work: string:= Fx.P('w');
      Fx.Put('w\TreeB.pas', TREE_B);
      Fx.Put('w\TreeA.pas', TREE_A);
      Fx.Put('w\TreeP.dpr', TREE_P);
      TFile.WriteAllText(TPath.Combine(Work, 'TreeP.dproj'), TREE_PROJ, TEncoding.ASCII);
      Fx.Put('w\buf\TreeB.buf.pas', TREE_BUF);
      var Db: string:= TPath.Combine(Work, 'fx.sqlite');
      var Dproj: string:= TPath.Combine(Work, 'TreeP.dproj');
      var UnitB: string:= TPath.Combine(Work, 'TreeB.pas');
      var Base: string:= TPath.Combine(Work, 'b.json');
      Fx.Run(['index', Work, '--db', Db, '--rebuild']);
      Fx.Run(['lint-tree', '--unit', UnitB, '--db', Db, '--write-baseline', Base]);
      FRec.Add(C_BASE, TFile.Exists(Base), Base);

      TT4e7.GatedBat(Fx.Work, 'stale_dcu.bat', ['cd /d "' + Work + '"', '"' + DCC32 + '" -Q -B TreeP.dpr']);
      FRec.Add(C_STALE, TFile.Exists(TPath.Combine(Work, 'TreeB.dcu')),
        'without it, a passing compile proves nothing about shadow precedence');

      var A: TArray<string>:= ['lint-tree', '--unit', UnitB, '--db', Db, '--baseline', Base, '--project', Dproj, '--platform',
        'win32', '--compile', '--format', 'json'];
      R1:= TJSONObject.ParseJSONValue(TT4eDcc.GatedRun(TDLPaths.EngineExe, A + ['--buffer',
        TPath.Combine(Work, 'buf\TreeB.buf.pas')], Fx.Work).StdOut.Trim);
      FRec.Add(C_RAN, (R1 <> nil) and C4IsTrue(R1, 'compiled'));
      var Cc: TArray<TJSONObject>:= CompileFindings(R1);
      FRec.Add(C_BEAT, Length(Cc) >= 1,
        'zero compile errors here means dcc bound TreeB.dcu, not the shadow TreeB.pas -- a silent all-clear');
      FRec.Add(C_NAMES, CountRx(Cc, 'message', 'FreeProc') >= 1);
      FRec.Add(C_DEP, CountRx(Cc, 'file', 'TreeA') >= 1);
      FRec.Add(C_NOSHADOW, CountRx(Cc, 'file', 'draglint_tree_') = 0);
      FRec.Add(C_NOPROBE, CountRx(Cc, 'file', 'draglint_probe') = 0);
      var NotErr: Integer:= 0;
      for var O: TJSONObject in Cc do
        if not SameText(C4Str(O, 'severity'), 'error') then
          Inc(NotErr);
      FRec.Add(C_ERRORS, NotErr = 0);

      { unchanged buffer: tier 3 compiles nothing (C_NEG2 asserts it), so this run takes no dcc slot (DCCGATE 1.71) }
      R2:= TJSONObject.ParseJSONValue(TDLProcess.Run(TDLPaths.EngineExe, A, Fx.Work).StdOut.Trim);
      var Cc2: TArray<TJSONObject>:= CompileFindings(R2);
      FRec.Add(C_NEG1, Length(Cc2) = 0, 'got ' + Length(Cc2).ToString);
      FRec.Add(C_NEG2, not C4IsTrue(R2, 'compiled'));

      var Left: TArray<string>:= TDirectory.GetDirectories(TPath.Combine(TDLTemp.Run.Root, 'tmp'), 'draglint_tree_*');
      FRec.Add(C_LEFT, Length(Left) = 0, 'found ' + Length(Left).ToString);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    TT4eDcc.EndTwinBudget;
    R1.Free;
    R2.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e7LintTreeCompileShadowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7LintTreeCompileShadowTest.TT4e7LintTreeCompileShadowCheck(const pId: string);
begin
  if (FSkip <> '') and (pId <> C_ENGINE) then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7LintTreeCompileShadowCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7LintTreeCompileShadowTest);

end.
