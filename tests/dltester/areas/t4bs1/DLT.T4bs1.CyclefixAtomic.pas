unit DLT.T4bs1.CyclefixAtomic;

/// <summary>Twin of run_cyclefix_atomic.ps1 (E18 Task 11): `cycles --fix --apply` writes all files or none, rolls back byte-identical, and verifies the result against the prediction after a child re-index -- (a) apply + re-index + verify, (b) a write failing part-way, (c) --no-reindex, (d)/(e) the BREAK seams repaired by R4, (f) an unrepairable compile error, (g) the re-index target guard, (h) the build timeout, (i) bytes AND mtimes restored for a BOM unit, (j) an exception after the write, (k) the write-failure seam is ignored outside TEMP.</summary>
/// <remarks>One test per Check of the runner (68 ids, same names). Every case is a fresh circular-demo copy indexed in the scratch folder (one scratch copy of the platform library is passed as --library-db, as the runner does per run); the engine is SPAWNED with per-spawn environment variables (DRAGLINT_CYCLEFIX_BREAK, DRAGLINT_TEST_FAIL_WRITE_AT, DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS) and one scratch copy of the platform library as --library-db (the runner copies it per run). Every --apply that builds the copy holds one dcc gate slot (DLT.T4e.Dcc). Case (k) lives under %LOCALAPPDATA%, outside TEMP, as the runner does. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_atomic.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1CyclefixAtomicTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every arm once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixAtomicCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T4e.Dcc,
  DLT.T4bs1.Common,
  DLT.T4bs1.CyclefixApply;

/// <summary>Text of a JSON path of a value, '' when absent.</summary>
function S(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if not Assigned(pJ) then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if not Assigned(V) then
    Exit;
  Result:= (if V is TJSONString then TJSONString(V).Value else V.ToString);
end;

/// <summary>Length of the array at a JSON path, 0 when absent or no array.</summary>
function Cnt(pJ: TJSONValue; const pPath: string): Integer;
begin
  Result:= 0;
  if not Assigned(pJ) then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

/// <summary>True when the JSON path holds literal true.</summary>
function IsTrue(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= Assigned(pJ) and (pJ.FindValue(pPath) is TJSONTrue);
end;

/// <summary>True when the JSON path holds literal false.</summary>
function IsFalse(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= Assigned(pJ) and (pJ.FindValue(pPath) is TJSONFalse);
end;

/// <summary>True when one element of the array at a JSON path has Key = Value (kind refusals).</summary>
function RefusalCount(pCy: TJSONValue; const pKind: string): Integer;
begin
  Result:= 0;
  if Assigned(pCy) and (pCy.FindValue('refusals') is TJSONArray) then
    for var E: TJSONValue in TJSONArray(pCy.FindValue('refusals')) do
      if S(E, 'kind') = pKind then
        Inc(Result);
end;

/// <summary>Number of files in a folder that match a mask.</summary>
function Files(const pDir, pMask: string): Integer;
begin
  Result:= Length(TDirectory.GetFiles(pDir, pMask));
end;

/// <summary>True when one entry of written[] ends with a name.</summary>
function WrittenEnds(pCy: TJSONValue; const pName: string): Integer;
begin
  Result:= 0;
  if Assigned(pCy) and (pCy.FindValue('written') is TJSONArray) then
    for var E: TJSONValue in TJSONArray(pCy.FindValue('written')) do
      if (E is TJSONString) and EndsText(pName, TJSONString(E).Value) then
        Inc(Result);
end;

procedure TDLT4bs1CyclefixAtomicTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1atomic');
  var Cf: TCfa:= TCfa.Create(Fx);
  try
    // (a) apply, re-index, verify
    var A: TCfaDemo:= Cf.NewDemo('a');
    FRec.Add('setup: demo indexed', TFile.Exists(A.Db));
    var R: TCfaRun;
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot (--apply builds the copy with dcc); dropping it releases the slot
      R:= Cf.Fix(A, ['--unit', 'demogageport', '--apply'], []);
    end;
    var Cy: TJSONValue:= TCfa.Cy(R);
    FRec.Add('a: exit 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out + ' ' + R.Err);
    FRec.Add('a: mode = apply', S(R.Json, 'mode') = 'apply', R.Out);
    FRec.Add('a: written[] = 5 files (4 edited + 1 new)', Cnt(Cy, 'written') = 5, S(Cy, 'written'));  // dl:ok magic-literal@1d7e -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: fixture count copied from the runner check
    FRec.Add('a: the new leaf DemoGagePort.Untangle.pas is written', WrittenEnds(Cy, 'DemoGagePort.Untangle.pas') = 1, S(Cy, 'written'));
    FRec.Add('a: the new leaf exists', TFile.Exists(TPath.Combine(A.Proj, 'DemoGagePort.Untangle.pas')));
    FRec.Add('a: one .BCK<n> backup per edited file (4)', Length(TCfa.Backups(A.Proj)) = 4, IntToStr(Length(TCfa.Backups(A.Proj))));  // dl:ok magic-literal@b4c3 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: fixture count copied from the runner check
    FRec.Add('a: backups[] has 4 entries', Cnt(Cy, 'backups') = 4, S(Cy, 'backups'));  // dl:ok magic-literal@48db -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: fixture count copied from the runner check
    FRec.Add('a: recovery.txt written', TFile.Exists(TPath.Combine(A.Proj, 'recovery.txt')));
    FRec.Add('a: compile.status = ok', S(Cy, 'compile.status') = 'ok', S(Cy, 'compile'));
    FRec.Add('a: reindex.status = done', S(Cy, 'reindex.status') = 'done', S(Cy, 'reindex'));
    FRec.Add('a: verified = true', IsTrue(Cy, 'verified'), 'verified=' + S(Cy, 'verified') + ' reason=' + S(Cy, 'verify_reason') + ' predicted: ' + S(Cy, 'predicted') + ' actual: ' + S(Cy, 'actual'));
    var Cyc: string:= TT3.Go(Fx, ['cycles', '--db', A.Db]).StdOut;
    FRec.Add('a: cycles on the re-indexed DB prints 2 groups', TT4.Rx(Cyc, '(?m)^2 circular unit group\(s\) found:'), Cyc);
    FRec.Add('a: ok = true, exit_code 0', IsTrue(R.Json, 'ok') and (S(R.Json, 'exit_code') = '0'), R.Out);

    // (b) a write failing part-way
    var B: TCfaDemo:= Cf.NewDemo('b');
    var HB: string:= TCfa.TreeHash(B.Proj);
    var DbB: string:= TCfa.Sha(B.Db);
    R:= Cf.Fix(B, ['--unit', 'demogageport', '--apply'], ['DRAGLINT_TEST_FAIL_WRITE_AT=3']);
    Cy:= TCfa.Cy(R);
    FRec.Add('b: exit 2', R.Code = 2, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    FRec.Add('b: says rolled back, project not changed', TT4.Rx(S(R.Json, 'error'), 'rolled back, project not changed'), R.Out);
    FRec.Add('b: refusal write-failed in the cycle', RefusalCount(Cy, 'write-failed') >= 1, R.Out);
    FRec.Add('b: tree byte-identical', TCfa.TreeHash(B.Proj) = HB);
    FRec.Add('b: no .Untangle.pas left', Files(B.Proj, '*.Untangle.pas') = 0);
    FRec.Add('b: no .BCK left', Length(TCfa.Backups(B.Proj)) = 0);
    FRec.Add('b: no recovery.txt left', not TFile.Exists(TPath.Combine(B.Proj, 'recovery.txt')));
    FRec.Add('b: DB copy unchanged', TCfa.Sha(B.Db) = DbB);
    var T: TCfaRun:= Cf.Fix(B, ['--unit', 'demogageport', '--apply'], ['DRAGLINT_TEST_FAIL_WRITE_AT=3'], False);
    FRec.Add('b: text run: exit 2 and the rollback line', (T.Code = 2) and T.Out.Contains('rolled back, project not changed'), T.Out);
    FRec.Add('b: text run: tree still byte-identical', TCfa.TreeHash(B.Proj) = HB);

    // (c) --no-reindex
    var C: TCfaDemo:= Cf.NewDemo('c');
    var DbC: string:= TCfa.Sha(C.Db);
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
      R:= Cf.Fix(C, ['--unit', 'demogageport', '--apply', '--no-reindex'], []);
    end;
    Cy:= TCfa.Cy(R);
    FRec.Add('c: exit 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    FRec.Add('c: reindex.status = skipped', S(Cy, 'reindex.status') = 'skipped', S(Cy, 'reindex'));
    FRec.Add('c: verified = false, reason not re-indexed', IsFalse(Cy, 'verified') and (S(Cy, 'verify_reason') = 'not re-indexed'), 'verified=' + S(Cy, 'verified') + ' reason=' + S(Cy, 'verify_reason'));
    FRec.Add('c: the files are written', Cnt(Cy, 'written') = 5);  // dl:ok magic-literal@0575 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: fixture count copied from the runner check
    FRec.Add('c: DB copy unchanged', TCfa.Sha(C.Db) = DbC);

    // (d)/(e) BREAK seams repaired by R4
    var Breaks: TArray<TArray<string>>:= [['d', 'demogageport', '1', 'E2015'], ['e', 'demoblueprint', '2', 'E2010']];
    for var Cs: TArray<string> in Breaks do
    begin
      var X: TCfaDemo:= Cf.NewDemo(Cs[0]);
      begin
        var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
        R:= Cf.Fix(X, ['--unit', Cs[1], '--apply', '--no-reindex'], ['DRAGLINT_CYCLEFIX_BREAK=' + Cs[2]]);
      end;
      Cy:= TCfa.Cy(R);
      FRec.Add(Cs[0] + ': exit 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out + ' ' + R.Err);
      FRec.Add(Cs[0] + ': stderr announces TEST BREAK active', R.Err.Contains('TEST BREAK active'), R.Err);
      FRec.Add(Cs[0] + ': compile.status = ok, two builds', (S(Cy, 'compile.status') = 'ok') and (S(Cy, 'compile.builds') = '2'), S(Cy, 'compile'));
      FRec.Add(Cs[0] + ': repairs[0].code = ' + Cs[3], (Cnt(Cy, 'repairs') >= 1) and (S(Cy, 'repairs[0].code') = Cs[3]), S(Cy, 'repairs'));
    end;

    // (f) unrepairable compile error -> rollback
    var F: TCfaDemo:= Cf.NewDemo('f');
    var HF: string:= TCfa.TreeHash(F.Proj);
    var DbF: string:= TCfa.Sha(F.Db);
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
      R:= Cf.Fix(F, ['--unit', 'demogageport', '--apply'], ['DRAGLINT_CYCLEFIX_BREAK=3']);
    end;
    Cy:= TCfa.Cy(R);
    FRec.Add('f: exit 1', R.Code = 1, 'exit=' + IntToStr(R.Code) + ' ' + R.Out + ' ' + R.Err);
    FRec.Add('f: refusal compile-error', RefusalCount(Cy, 'compile-error') = 1, S(Cy, 'refusals'));
    FRec.Add('f: compile.status = error with the dcc lines', (S(Cy, 'compile.status') = 'error') and (Cnt(Cy, 'compile.errors') >= 1) and TT4.Rx(S(Cy, 'compile.errors[0].code'), '^[EF]\d{4}$'), S(Cy, 'compile'));
    FRec.Add('f: no repair was made', Cnt(Cy, 'repairs') = 0, S(Cy, 'repairs'));
    FRec.Add('f: rolled_back = true', IsTrue(Cy, 'rolled_back'));
    FRec.Add('f: tree byte-identical', TCfa.TreeHash(F.Proj) = HF);
    FRec.Add('f: no new leaf, no .BCK, no recovery.txt', (Files(F.Proj, '*.Untangle.pas') = 0) and (Length(TCfa.Backups(F.Proj)) = 0) and not TFile.Exists(TPath.Combine(F.Proj, 'recovery.txt')));
    FRec.Add('f: DB copy unchanged', TCfa.Sha(F.Db) = DbF);

    // (g) re-index target guard: a DIRECTORY index, not the project DB
    var G: TCfaDemo;
    G.Proj:= TT3s5.Tree(Fx, 'circular-demo', 'g-proj', True);
    G.Dproj:= TPath.Combine(G.Proj, 'CircularDemo.dproj');
    G.Db:= Fx.P('g-dir.sqlite');
    TT3.Go(Fx, ['index', G.Proj, '--db', G.Db]);
    var DbG: string:= TCfa.Sha(G.Db);
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
      R:= Cf.Fix(G, ['--unit', 'demogageport', '--apply'], []);
    end;
    Cy:= TCfa.Cy(R);
    FRec.Add('g: the plan was applied (compile ok)', S(Cy, 'compile.status') = 'ok', 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    FRec.Add('g: reindex.status = skipped, reason names the project index rule', (S(Cy, 'reindex.status') = 'skipped') and TT4.Rx(S(Cy, 'reindex.reason'), 'project index'), S(Cy, 'reindex'));
    FRec.Add('g: verified = false', IsFalse(Cy, 'verified'));
    FRec.Add('g: the directory DB is unchanged', TCfa.Sha(G.Db) = DbG);

    // (i) rollback restores bytes AND mtimes (BOM file, pre-existing recovery.txt)
    var I: TCfaDemo:= Cf.NewDemo('i', True);
    var SI: string:= TCfa.TreeHash(I.Proj, True);
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
      R:= Cf.Fix(I, ['--unit', 'demogageport', '--apply'], ['DRAGLINT_CYCLEFIX_BREAK=3']);
    end;
    Cy:= TCfa.Cy(R);
    FRec.Add('i: compile-error rollback, exit 1', (R.Code = 1) and IsTrue(Cy, 'rolled_back') and (WrittenEnds(Cy, 'DemoGagePort.pas') = 1), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    FRec.Add('i: bytes AND mtimes of every file (BOM unit, recovery.txt) restored', TCfa.TreeHash(I.Proj, True) = SI);
    var Bom: TBytes:= TFile.ReadAllBytes(TPath.Combine(I.Proj, 'DemoGagePort.pas'));
    FRec.Add('i: DemoGagePort.pas still starts with the UTF-8 BOM', (Length(Bom) > 2) and (Bom[0] = $EF) and (Bom[1] = $BB) and (Bom[2] = $BF));  // dl:ok magic-literal@76ef -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: BOM byte indexes

    // (j) an exception after the write -> rollback, exit 2
    var J: TCfaDemo:= Cf.NewDemo('j', True);
    var SJ: string:= TCfa.TreeHash(J.Proj, True);
    var DbJ: string:= TCfa.Sha(J.Db);
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
      R:= Cf.Fix(J, ['--unit', 'demogageport', '--apply'], ['DRAGLINT_CYCLEFIX_BREAK=4']);
    end;
    Cy:= TCfa.Cy(R);
    var BuildErr: Integer:= 0;
    if Assigned(Cy) and (Cy.FindValue('refusals') is TJSONArray) then
      for var E: TJSONValue in TJSONArray(Cy.FindValue('refusals')) do
        if (S(E, 'kind') = 'build-error') and TT4.Rx(S(E, 'reason'), 'TEST BREAK 4') then
          Inc(BuildErr);
    FRec.Add('j: exit 2', R.Code = 2, 'exit=' + IntToStr(R.Code) + ' ' + R.Out + ' ' + R.Err);
    FRec.Add('j: error says rolled back, project not changed', TT4.Rx(S(R.Json, 'error'), 'rolled back, project not changed'), R.Out);
    FRec.Add('j: refusal build-error carrying the exception message', BuildErr = 1, S(Cy, 'refusals'));
    FRec.Add('j: rolled_back = true', IsTrue(Cy, 'rolled_back'));
    FRec.Add('j: bytes AND mtimes of every file restored', TCfa.TreeHash(J.Proj, True) = SJ);
    FRec.Add('j: DB copy unchanged', TCfa.Sha(J.Db) = DbJ);

    // (k) the write-failure seam is TEMP-only: a project outside TEMP ignores it
    var OutRoot: string:= TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'drag-lint-cyclefix-atomic-' + IntToStr(GetCurrentProcessId));
    try
      var Src: string:= TT3s5.Tree(Fx, 'circular-demo', 'k-src', True);
      var K: TCfaDemo;
      K.Proj:= TPath.Combine(OutRoot, 'k-proj');
      TDirectory.CreateDirectory(K.Proj);
      for var P: string in TDirectory.GetFiles(Src) do
        TFile.Copy(P, TPath.Combine(K.Proj, TPath.GetFileName(P)));
      K.Dproj:= TPath.Combine(K.Proj, 'CircularDemo.dproj');
      K.Db:= TPath.Combine(OutRoot, 'k.sqlite');
      TT3.Go(Fx, ['index', '--project', K.Dproj, '--db', K.Db]);
      begin
        var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
        R:= Cf.Fix(K, ['--unit', 'demogageport', '--apply', '--no-reindex'], ['DRAGLINT_TEST_FAIL_WRITE_AT=1']);
      end;
      FRec.Add('k: outside TEMP the seam is ignored: exit 0, 5 files written', (R.Code = 0) and (Cnt(TCfa.Cy(R), 'written') = 5), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);  // dl:ok magic-literal@851b -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: fixture count copied from the runner check
    finally
      if TDirectory.Exists(OutRoot) then
        TDirectory.Delete(OutRoot, True);
    end;

    // (h) build timeout
    var H: TCfaDemo:= Cf.NewDemo('h');
    var HH: string:= TCfa.TreeHash(H.Proj);
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-22 PS24-01: the reference IS the held gate slot
      R:= Cf.Fix(H, ['--unit', 'demogageport', '--apply'], ['DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS=1']);
    end;
    FRec.Add('h: exit 1', R.Code = 1, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    FRec.Add('h: refusals[0].kind = build-timeout', S(R.Json, 'refusals[0].kind') = 'build-timeout', R.Out);
    FRec.Add('h: stderr announces the timeout seam', R.Err.Contains('TEST BUILD TIMEOUT active'), R.Err);
    FRec.Add('h: nothing written', TCfa.TreeHash(H.Proj) = HH);
  finally
    Cf.Free;
    Fx.Free;
  end;
end;

procedure TDLT4bs1CyclefixAtomicTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1CyclefixAtomicTest.T1CyclefixAtomicCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixAtomicCheck', [
    'setup: demo indexed', 'a: exit 0', 'a: mode = apply', 'a: written[] = 5 files (4 edited + 1 new)',
    'a: the new leaf DemoGagePort.Untangle.pas is written', 'a: the new leaf exists', 'a: one .BCK<n> backup per edited file (4)',
    'a: backups[] has 4 entries', 'a: recovery.txt written', 'a: compile.status = ok', 'a: reindex.status = done', 'a: verified = true',
    'a: cycles on the re-indexed DB prints 2 groups', 'a: ok = true, exit_code 0', 'b: exit 2', 'b: says rolled back, project not changed',
    'b: refusal write-failed in the cycle', 'b: tree byte-identical', 'b: no .Untangle.pas left', 'b: no .BCK left', 'b: no recovery.txt left',
    'b: DB copy unchanged', 'b: text run: exit 2 and the rollback line', 'b: text run: tree still byte-identical', 'c: exit 0',
    'c: reindex.status = skipped', 'c: verified = false, reason not re-indexed', 'c: the files are written', 'c: DB copy unchanged', 'd: exit 0',
    'd: stderr announces TEST BREAK active', 'd: compile.status = ok, two builds', 'd: repairs[0].code = E2015', 'e: exit 0',
    'e: stderr announces TEST BREAK active', 'e: compile.status = ok, two builds', 'e: repairs[0].code = E2010', 'f: exit 1',
    'f: refusal compile-error', 'f: compile.status = error with the dcc lines', 'f: no repair was made', 'f: rolled_back = true',
    'f: tree byte-identical', 'f: no new leaf, no .BCK, no recovery.txt', 'f: DB copy unchanged', 'g: the plan was applied (compile ok)',
    'g: reindex.status = skipped, reason names the project index rule', 'g: verified = false', 'g: the directory DB is unchanged',
    'i: compile-error rollback, exit 1', 'i: bytes AND mtimes of every file (BOM unit, recovery.txt) restored',
    'i: DemoGagePort.pas still starts with the UTF-8 BOM', 'j: exit 2', 'j: error says rolled back, project not changed',
    'j: refusal build-error carrying the exception message', 'j: rolled_back = true', 'j: bytes AND mtimes of every file restored',
    'j: DB copy unchanged', 'k: outside TEMP the seam is ignored: exit 0, 5 files written', 'h: exit 1', 'h: refusals[0].kind = build-timeout',
    'h: stderr announces the timeout seam', 'h: nothing written']);
  TDUnitX.RegisterTestFixture(TDLT4bs1CyclefixAtomicTest);

end.
