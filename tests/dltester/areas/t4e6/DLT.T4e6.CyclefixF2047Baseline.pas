unit DLT.T4e6.CyclefixF2047Baseline;

/// <summary>Twin of run_cyclefix_f2047_baseline.ps1: the baseline gate of `cycles --fix` lets a run through when the baseline
/// fails ONLY with F2047 on a unit of the group being fixed (fixture tests\fixtures\cyclefix\f2047clause), and refuses or rolls back
/// in the three controls (F2047 in another group, a masked E2003, a non-F2047 baseline error).</summary>
/// <remarks>ENGDCC: `cycles --fix` without --no-compile builds the baseline (and the edit) itself, so every such call is the spawned
/// engine under TT4eDcc.GatedRun; the index and the `cycles --f2047` read are in-process (TT4e6Fx.Run, scratch DBs). The runner's
/// step (0) (a --no-compile run and a raw baseline print) only writes to the host, so it is not a test. rsvars.bat missing -> the
/// runner's SKIP text for every id. 16 checks -> 16 tests. Category t4e6.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_f2047_baseline.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixF2047BaselineTest = class
  strict private
    FRec: TC4Rec;
    FKeep: TObjectList<TJSONValue>;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the parsed results.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixF2047BaselineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

const
  FIXTURE = 'tests\fixtures\cyclefix\f2047clause';
  DPROJ = 'F2047Clause.dproj';
  FIX_TIMEOUT_MS = 1_800_000;
  FZ_UNIT = 'unit FzUnit;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  FzValue = FzBogus;'#13#10#13#10 +
    'implementation'#13#10#13#10'end.'#13#10;
  MASK_FROM = '  IdUnit in ''IdUnit.pas'';';
  MASK_TO = '  IdUnit in ''IdUnit.pas'','#13#10'  FzUnit in ''FzUnit.pas'';';
  OTHER_FROM = 'uses'#13#10'  FaUnit in ''FaUnit.pas'','#13#10'  FbUnit in ''FbUnit.pas'','#13#10'  IcUnit in ''IcUnit.pas'','#13#10 +
    '  IdUnit in ''IdUnit.pas'';';
  OTHER_TO = 'uses'#13#10'  FzUnit in ''FzUnit.pas'','#13#10'  FaUnit in ''FaUnit.pas'','#13#10'  FbUnit in ''FbUnit.pas'','#13#10 +
    '  IcUnit in ''IcUnit.pas'','#13#10'  IdUnit in ''IdUnit.pas'';';
  ANCHOR_MISSING = 'patch anchor not found in F2047Clause.dpr: ';
  PROOF_RX = '(?m)^compile: baseline F2047 in this group -- the build after the edit is the only proof';

  ID_SETUP = 'setup: fixture indexed';
  ID_A_EXIT = 'a: exit 0';
  ID_A_STATUS = 'a: baseline.status = f2047-in-group';
  ID_A_VERDICT = 'a: verdict mechanical';
  ID_A_TEXT = 'a: text run says the after-build is the only proof';
  ID_B_EXIT = 'b: exit 0';
  ID_B_NOREF = 'b: no refusal';
  ID_B_LEAF = 'b: the leaf was created and the sources changed';
  ID_B_LEFT = 'b: no F2047 group left after the edit';
  ID_C_EXIT = 'c: F2047 in another group -> exit 1';
  ID_C_DIRTY = 'c: a dirty-baseline refusal';
  ID_C_APPLY = 'c: --apply refused too, no source written';
  ID_D_EXIT = 'd: masked E2003 -> exit 1';
  ID_D_ERR = 'd: compile-error naming the E2003 line and the F2047 note';
  ID_D_ROLL = 'd: rolled back, sources byte-identical';
  ID_E = 'e: a non-F2047 baseline error -> run-level dirty-baseline (exit 1)';

type
  /// <summary>One indexed project copy (New-Proj).</summary>
  TProj = record
    Root, Dproj, Db: string;
  end;

  /// <summary>One `cycles --fix` run (Run-Fix): exit, stdout, parsed JSON (owned by the keep list).</summary>
  TFixRes = record
    Code: Integer;
    Out: string;
    J: TJSONValue;
  end;

function Ids: TArray<string>;
begin
  Result:= [ID_SETUP, ID_A_EXIT, ID_A_STATUS, ID_A_VERDICT, ID_A_TEXT, ID_B_EXIT, ID_B_NOREF, ID_B_LEAF, ID_B_LEFT, ID_C_EXIT,
    ID_C_DIRTY, ID_C_APPLY, ID_D_EXIT, ID_D_ERR, ID_D_ROLL, ID_E];
end;

/// <summary>Position of a check id in Ids (-1 when absent).</summary>
function IdIndex(const pId: string): Integer;
begin
  var A: TArray<string>:= Ids;
  for var I: Integer:= 0 to High(A) do
    if A[I] = pId then
      Exit(I);
  Result:= -1;
end;

/// <summary>Get-SrcHash: name=sha256 of every .pas/.dpr/.dproj in the folder, by name.</summary>
function SrcHash(const pDir: string): string;
begin
  var Names: TArray<string>:= nil;
  for var F: string in TDirectory.GetFiles(pDir) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      Names:= Names + [TPath.GetFileName(F)];
  end;
  TArray.Sort<string>(Names, TIStringComparer.Ordinal);
  var Parts: TArray<string>:= nil;
  for var N: string in Names do
    Parts:= Parts + [N + '=' + THashSHA2.GetHashStringFromFile(TPath.Combine(pDir, N))];
  Result:= string.Join(';', Parts);
end;

/// <summary>Replace-Text: an ordinal replace in an ASCII file; False when the anchor is missing (the runner throws).</summary>
function ReplaceText(const pPath, pFrom, pTo: string): Boolean;
begin
  var T: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  Result:= T.Contains(pFrom);
  if Result then
    TFile.WriteAllText(pPath, T.Replace(pFrom, pTo), TEncoding.ASCII);
end;

/// <summary>The first element of a JSON path as text ('' when absent).</summary>
function JS(pJ: TJSONValue; const pPath: string): string;
begin
  var A: TArray<string>:= C4Strs(pJ, pPath);
  Result:= (if Length(A) > 0 then A[0] else '');
end;

/// <summary>Kinds: every refusals[].kind of every cycle, then of the run.</summary>
function Kinds(const pR: TFixRes): TArray<string>;
begin
  Result:= nil;
  for var C: TJSONObject in C4Objs(pR.J, 'cycles') do
    for var X: TJSONObject in C4Objs(C, 'refusals') do
      Result:= Result + [C4Str(X, 'kind')];
  for var X: TJSONObject in C4Objs(pR.J, 'refusals') do
    Result:= Result + [C4Str(X, 'kind')];
end;

function Has(const pList: TArray<string>; const pWhat: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pWhat) then
      Exit(True);
end;

/// <summary>New-Proj without the index: copies the fixture's top-level files into a scratch subfolder.</summary>
function NewProj(pFx: TT4e6Fx; const pTag: string): TProj;  // dl:ok parameter-type-too-wide@d89c -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  Result.Root:= pFx.P(pTag);
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
    TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  Result.Dproj:= TPath.Combine(Result.Root, DPROJ);
  Result.Db:= pFx.P(pTag + '.sqlite');
end;

/// <summary>New-Proj with the runner's -Patch: writes FzUnit.pas and patches the .dpr; False when the anchor is missing.</summary>
function FzProj(pFx: TT4e6Fx; const pTag, pFrom, pTo: string; out pP: TProj): Boolean;
begin
  pP:= NewProj(pFx, pTag);
  TFile.WriteAllText(TPath.Combine(pP.Root, 'FzUnit.pas'), FZ_UNIT, TEncoding.ASCII);
  Result:= ReplaceText(TPath.Combine(pP.Root, 'F2047Clause.dpr'), pFrom, pTo);
end;

/// <summary>The index step of New-Proj (after the runner's patch).</summary>
procedure IndexProj(pFx: TT4e6Fx; const pP: TProj);
begin
  pFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

/// <summary>Run-Fix: `cycles --fix` (it compiles) on the spawned engine under the dcc gate; stdout only (2&gt;$null).</summary>
function RunFix(pFx: TT4e6Fx; pKeep: TObjectList<TJSONValue>; const pP: TProj; const pExtra: array of string;  // dl:ok parameter-type-too-wide@022a -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
  pJson: Boolean): TFixRes;  // dl:ok boolean-flag-parameter@3b49 -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', '1800', '--project', pP.Dproj, '--db', pP.Db, '--library-db',
    'none'];
  for var E: string in pExtra do
    A:= A + [E];
  if pJson then
    A:= A + ['--format', 'json'];
  var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work, FIX_TIMEOUT_MS);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.J:= nil;
  if pJson then
  begin
    Result.J:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
    if Result.J <> nil then
      pKeep.Add(Result.J);
  end;
end;

procedure TDLT4e6CyclefixF2047BaselineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FKeep:= TObjectList<TJSONValue>.Create(True);
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6f2047');
  try
    var PBase: TProj:= NewProj(Fx, 'base');
    IndexProj(Fx, PBase);
    FRec.Add(ID_SETUP, TFile.Exists(PBase.Db));

    // (a) dry run
    var A: TFixRes:= RunFix(Fx, FKeep, PBase, ['--unit', 'faunit', '--shadow-out', Fx.P('a-shadow')], True);
    FRec.Add(ID_A_EXIT, A.Code = 0, 'exit=' + A.Code.ToString + ' ' + A.Out);
    FRec.Add(ID_A_STATUS, SameText(JS(A.J, 'baseline.status'), 'f2047-in-group'), A.Out);
    FRec.Add(ID_A_VERDICT, SameText(JS(A.J, 'cycles[0].verdict'), 'mechanical'), A.Out);
    var At: TFixRes:= RunFix(Fx, FKeep, PBase, ['--unit', 'faunit', '--shadow-out', Fx.P('a-shadow-txt')], False);
    FRec.Add(ID_A_TEXT, TRegEx.IsMatch(At.Out, PROOF_RX, [roIgnoreCase]), At.Out);

    // (b) --apply
    var PApply: TProj:= NewProj(Fx, 'apply');
    IndexProj(Fx, PApply);
    var Before: string:= SrcHash(PApply.Root);
    var B: TFixRes:= RunFix(Fx, FKeep, PApply, ['--unit', 'faunit', '--apply'], True);
    FRec.Add(ID_B_EXIT, B.Code = 0, 'exit=' + B.Code.ToString + ' ' + B.Out);
    FRec.Add(ID_B_NOREF, Length(Kinds(B)) = 0, string.Join(',', Kinds(B)));
    FRec.Add(ID_B_LEAF, TFile.Exists(TPath.Combine(PApply.Root, 'FaUnit.Untangle.pas')) and (SrcHash(PApply.Root) <> Before));
    Fx.OutOnly:= True;
    var Left: string:= Fx.Run(['cycles', '--db', PApply.Db, '--library-db', 'none', '--f2047']).Out;
    Fx.OutOnly:= False;
    FRec.Add(ID_B_LEFT, not C4Rx(Left, 'faunit'), Left);

    // controls
    var C0: string:= SrcHash(PBase.Root);
    var C: TFixRes:= RunFix(Fx, FKeep, PBase, ['--unit', 'icunit'], True);
    FRec.Add(ID_C_EXIT, C.Code = 1, 'exit=' + C.Code.ToString + ' ' + C.Out);
    FRec.Add(ID_C_DIRTY, Has(Kinds(C), 'dirty-baseline'), string.Join(',', Kinds(C)));
    var C2: TFixRes:= RunFix(Fx, FKeep, PBase, ['--unit', 'icunit', '--apply'], True);
    FRec.Add(ID_C_APPLY, (C2.Code = 1) and (SrcHash(PBase.Root) = C0), 'exit=' + C2.Code.ToString);

    var PMask: TProj;
    if not FzProj(Fx, 'masked', MASK_FROM, MASK_TO, PMask) then
    begin
      TT4e6.NotReached(FRec, Ids, IdIndex(ID_D_EXIT), ANCHOR_MISSING + MASK_FROM);
      Exit;
    end;
    IndexProj(Fx, PMask);
    var M0: string:= SrcHash(PMask.Root);
    var M: TFixRes:= RunFix(Fx, FKeep, PMask, ['--unit', 'faunit', '--apply'], True);
    FRec.Add(ID_D_EXIT, M.Code = 1, 'exit=' + M.Code.ToString + ' ' + M.Out);
    FRec.Add(ID_D_ERR, Has(Kinds(M), 'compile-error') and C4Rx(M.Out, 'E2003') and C4Rx(M.Out, 'baseline already failed \(F2047\)'),
      M.Out);
    FRec.Add(ID_D_ROLL, SrcHash(PMask.Root) = M0);

    var POther: TProj;
    if not FzProj(Fx, 'otherror', OTHER_FROM, OTHER_TO, POther) then
    begin
      TT4e6.NotReached(FRec, Ids, IdIndex(ID_E), ANCHOR_MISSING + OTHER_FROM);
      Exit;
    end;
    IndexProj(Fx, POther);
    var E: TFixRes:= RunFix(Fx, FKeep, POther, ['--unit', 'faunit'], True);
    FRec.Add(ID_E, (E.Code = 1) and SameText(JS(E.J, 'refusals[0].kind'), 'dirty-baseline') and
      SameText(JS(E.J, 'baseline.status'), 'error'), E.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixF2047BaselineTest.TearDownFixture;
begin
  FKeep.Free;
  FRec.Free;
end;

procedure TDLT4e6CyclefixF2047BaselineTest.TT4e6CyclefixF2047BaselineCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixF2047BaselineCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixF2047BaselineTest);

end.
