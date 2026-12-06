unit DLT.T3s12.WithFixAfterProof;

/// <summary>Twin of run_with_fix_after_proof.ps1 (1.52.2 Q8, owner ruling 2026-11-19): the with fixer of `lint --fix` (fix-all, the path without --fix-rule) runs the unwith AFTER proof before it hands out an edit: the rewritten file is re-indexed into a COPY of the DB and every ref of the rewritten body must bind to what it bound before; any difference declines the fix and leaves the source byte-identical. Fixture tests\fixtures\refactor\unwith (UwCases.pas, the silent-rebind case at `with M do Writeln('silent-rebind ' ...`). (a) DECLINE: the test seam DRAGLINT_UNWITH_TEST_SKIP_PREFIX=Count leaves `Count` bare where the closure says prefix, so it would bind to the routine's local; the fix must decline (file byte-identical, the note names rebind-after and Count, the project DB untouched, no after-proof copy left behind). (b) APPLY (positive control): the same command without the seam rewrites the with (no `with M do` on that line, `M.Count + M.Value` present, ASCII + CRLF kept).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED hermetic engine (the seam is an environment variable of the child, set for the one call). The runner's `--library-db` is the ONE scratch copy of the platform library DB (DLT.T3s5b.Common TT3s5bLib: one copy per DLTester process, shared with t3s5b, deleted at process end; the real library DB is never given to an engine); without the library DB every test passes as SKIP (the runner prints SKIP and exits 0). `--no-compile-gate`: the proof is under test, not the build. Check "(a) no after-proof DB copy left behind" scans the product's fixed scratch root (the engine writes its after-proof folder beside the shadow roots, whatever TEMP is) for an after-proof.sqlite in an *_unwithfix folder written since this run began, as the runner does with its 5-minute window; the twin only reads there. Category t3s12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_with_fix_after_proof.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s12')]
  TDLT3s12WithFixAfterProofTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once (the decline arm, then the apply arm).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1WithFixAfterProofCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common;

const
  ID_A_IDENTICAL = '(a) the file is byte-identical (fix declined)';
  ID_A_NOTE = '(a) the note says declined, rebind-after';
  ID_A_NAME = '(a) the note names the rebound name Count';
  ID_A_DB = '(a) the real DB is not written';
  ID_A_LEFT = '(a) no after-proof DB copy left behind';
  ID_B_GONE = '(b) the with is gone';
  ID_B_PREFIX = '(b) every member carries its prefix';
  ID_B_ASCII = '(b) ASCII kept';
  ID_B_CRLF = '(b) CRLF kept (no bare LF)';
  FIXTURE = 'tests\fixtures\refactor\unwith';
  CASES_UNIT = 'UwCases.pas';
  PROJECT_FILE = 'UwDemo.dproj';
  INDEX_DB = 'uw.sqlite';
  SEAM_ENV = 'DRAGLINT_UNWITH_TEST_SKIP_PREFIX';
  SEAM_PREFIX = 'Count';
  HIDDEN_ENV = 'UW_HIDDEN';
  SILENT_MARK = 'silent-rebind ''';
  PROOF_DB = 'after-proof.sqlite';
  PROOF_FOLDERS = '*_unwithfix';
  PROOF_ROOT = 'C:\TEMP';  // dl-hyg:ok the product writes its after-proof folder to the fixed scratch root whatever TEMP is; the twin only READS there (the runner's leftover scan)  // dl:ok hardcoded-absolute-path@23ec -- REVIEWED 2026-12-06 DTEST3: the product writes its after-proof folder to the fixed scratch root whatever TEMP is (no TEMP override); the twin only READS there, to repeat the runner leftover scan, and writes nothing
  MAX_ASCII = 127;

/// <summary>New-Copy: the fixture in a numbered scratch folder, indexed as a project (no --library-db, as the runner).</summary>
function NewCopy(pFx: TC4Fx; const pName: string): string;
begin
  pFx.CopyFixture(FIXTURE, pName);
  Result:= pFx.P(pName);
  SetEnvironmentVariable(HIDDEN_ENV, nil);
  var R: TDLProcResult:= TT3.Go(pFx, ['index', '--project', TPath.Combine(Result, PROJECT_FILE), '--db', TPath.Combine(Result, INDEX_DB)], True);
  if R.ExitCode <> 0 then
    raise EInOutError.CreateFmt('index failed in %s: %s', [Result, R.Both]);
end;

/// <summary>With-Line: the 1-based line of the `with` (the 0-based index of the silent-rebind body line).</summary>
function WithLine(const pDir: string): Integer;
begin
  var Src: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pDir, CASES_UNIT), TEncoding.ASCII);
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(SILENT_MARK) then
      Exit(I);
  raise EArgumentException.Create('silent-rebind site not found in the fixture');
end;

/// <summary>Invoke-Fix: `lint --in --db --library-db (the scratch copy) --enable with-statement --fix --fix-line --apply --no-compile-gate`.</summary>
function InvokeFix(pFx: TC4Fx; const pDir: string; pLine: Integer): string;
begin
  Result:= TT3.Go(pFx, ['lint', '--in', TPath.Combine(pDir, CASES_UNIT), '--db', TPath.Combine(pDir, INDEX_DB), '--library-db', TT3s5bLib.Path,
    '--enable', 'with-statement', '--fix', '--fix-line', IntToStr(pLine), '--apply', '--no-compile-gate'], True).Both;
end;

function HashOf(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

/// <summary>The after-proof DB copies an *_unwithfix folder of the scratch root holds, written since pSince.</summary>
function ProofLeft(pSince: TDateTime): string;
begin
  Result:= '';
  for var Dir: string in TDirectory.GetDirectories(PROOF_ROOT, PROOF_FOLDERS) do
  begin
    var Copy: string:= TPath.Combine(Dir, PROOF_DB);
    if TFile.Exists(Copy) and (TFile.GetLastWriteTime(Copy) >= pSince) then
      Result:= Result + (if Result = '' then '' else '; ') + Copy;
  end;
end;

procedure DeclineArm(pFx: TC4Fx; pRec: TC4Rec; pSince: TDateTime);
begin
  var D: string:= NewCopy(pFx, 'decline');
  var L: Integer:= WithLine(D);
  var Src: string:= TPath.Combine(D, CASES_UNIT);
  var Before: string:= HashOf(Src);
  var DbBefore: string:= HashOf(TPath.Combine(D, INDEX_DB));
  var Out: string;
  SetEnvironmentVariable(SEAM_ENV, SEAM_PREFIX);
  try
    Out:= InvokeFix(pFx, D, L);
  finally
    SetEnvironmentVariable(SEAM_ENV, nil);
  end;
  pRec.Add(ID_A_IDENTICAL, HashOf(Src) = Before, Out);
  pRec.Add(ID_A_NOTE, ContainsText(Out, 'declined') and ContainsText(Out, 'rebind-after'), Out);
  pRec.Add(ID_A_NAME, ContainsText(Out, 'Count: '), Out);
  pRec.Add(ID_A_DB, HashOf(TPath.Combine(D, INDEX_DB)) = DbBefore);
  var Left: string:= ProofLeft(pSince);
  pRec.Add(ID_A_LEFT, Left = '', 'leftover after-proof copies: [' + Left + ']');
end;

procedure ApplyArm(pFx: TC4Fx; pRec: TC4Rec);
begin
  var D: string:= NewCopy(pFx, 'apply');
  var L: Integer:= WithLine(D);
  var Out: string:= InvokeFix(pFx, D, L);
  var Src: string:= TPath.Combine(D, CASES_UNIT);
  var Bytes: TBytes:= TFile.ReadAllBytes(Src);
  var Text: string:= TEncoding.ASCII.GetString(Bytes);
  var Lines: TArray<string>:= TFile.ReadAllLines(Src, TEncoding.ASCII);
  var WithText: string:= (if L - 1 < Length(Lines) then Lines[L - 1] else '');
  pRec.Add(ID_B_GONE, not TRegEx.IsMatch(WithText, '^\s*with M do', [roIgnoreCase]), WithText + ' || ' + Out);
  pRec.Add(ID_B_PREFIX, ContainsText(Text, 'M.Count + M.Value'), Out);
  var NonAscii: Boolean:= False;
  for var B: Byte in Bytes do
    if B > MAX_ASCII then
      NonAscii:= True;
  pRec.Add(ID_B_ASCII, not NonAscii);
  pRec.Add(ID_B_CRLF, not TRegEx.IsMatch(Text, '[^\r]\n'));
end;

procedure TDLT3s12WithFixAfterProofTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT3s5bLib.Available then
    Exit;
  var Since: TDateTime:= Now;
  var Fx: TC4Fx:= TC4Fx.Create('t3s12withfix');
  try
    DeclineArm(Fx, FRec, Since);
    ApplyArm(Fx, FRec);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s12WithFixAfterProofTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s12WithFixAfterProofTest.T1WithFixAfterProofCheck(const pId: string);
begin
  if not TT3s5bLib.Available then
    Assert.Pass('SKIP: no platform library DB at ' + TT3s5bLib.Source);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WithFixAfterProofCheck', [ID_A_IDENTICAL, ID_A_NOTE, ID_A_NAME, ID_A_DB, ID_A_LEFT, ID_B_GONE, ID_B_PREFIX, ID_B_ASCII, ID_B_CRLF]);
  TDUnitX.RegisterTestFixture(TDLT3s12WithFixAfterProofTest);

end.
