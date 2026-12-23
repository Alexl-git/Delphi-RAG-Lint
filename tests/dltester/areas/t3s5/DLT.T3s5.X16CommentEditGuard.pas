unit DLT.T3s5.X16CommentEditGuard;

/// <summary>Twin of run_v165_X16_comment_edit_guard.ps1 (v165 EXT-PIN X16): a COMMENT-ONLY edit in a hashed unit must not force a re-pin of the extractor or the resolver version guard; a CODE edit still must. Part A: the guards' PascalCodeOnly normaliser (drops // { } (* *) comments, keeps {$..} directives and '..' strings, collapses whitespace). Part B: on a scratch copy of src\ + the two guards + their baselines each guard is pinned, then one file is edited at a time and the guard's exit code read.</summary>
/// <remarks>Same 27 checks as the runner (A0 x2, A1-A14, B0 x2, B1-B9 -> 27 tests; the runner's B-check names end in "(exit N, want W)", here that is the failure detail). The extractor guard is a PowerShell script (the resolver guard is native since 2.2 PSF22E2, run through ResolverGuardRun of DLT.T4cs5.ResolverVersionGuard; A0r compares its reducer with the extractor block on a 12-sample corpus), so the script parts run in pwsh children through TDLProcess (Job Object, hard timeout): Part A as tests\dltester\areas\t3s5\fixtures\x16_part_a.ps1 (the runner's expressions verbatim, one "id PASS|FAIL" line each), Part B on a scratch copy of src\**\*.pas, tests\*.baseline and resolver-surface.txt (the runner's robocopy), every edit restored byte-identical after its guard run. The real tree is never written. Category t3s5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_X16_comment_edit_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5')]
  TDLT3s5X16CommentEditGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1X16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  System.NetEncoding,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs5.ResolverVersionGuard;

type
  /// <summary>An edit of one source text.</summary>
  TEditFn = reference to function(const pText: string): string;

const
  PartAIds: array[0..15] of string = ('A0e', 'A0r', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'A10', 'A11', 'A12', 'A13', 'A14');
  PartANames: array[0..15] of string = (
    'A0 the extractor guard carries the PascalCodeOnly block',
    'A0 the native resolver guard reduces code exactly as the extractor guard block (no drift between the two guards)',
    'A1 // line comment dropped',
    'A2 { } comment separates tokens (a{x}b = a b)',
    'A3 (* *) comment over lines dropped',
    'A4 /// doc line dropped',
    'A5 {$..} directive kept (IFDEF X <> IFDEF Y)',
    'A6 (*$..*) directive kept',
    'A7 // inside a string kept',
    'A8 { } inside a string kept',
    'A9 '''' escape inside a string',
    'A10 whitespace runs collapse',
    'A11 positive control: a code change differs',
    'A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)',
    'A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)',
    'A14 the four-quote char literal does not open a multi-line string');
  Parser = 'src\parser\DRagLint.Parser.Delphi13.pas';
  Resolver = 'src\index\DRagLint.Index.CallResolver.pas';
  Storage = 'src\storage\DRagLint.Storage.SQLite.pas';
  ExtractorGuard = 'run_extractor_version_guard.ps1';
  /// <summary>Marker name of the resolver guard: run natively (DLT.T4cs5.ResolverVersionGuard), not as a script (the PowerShell runner is retired).</summary>
  ResolverGuard = 'native:resolver';
  Crlf = #13#10;
  /// <summary>Folder of the scratch repo copy inside the fixture.</summary>
  WorkName = 'w';
  /// <summary>Hard limit of the Part A child (ms).</summary>
  ChildTimeoutMs = 300000;
  /// <summary>Hard limit of one guard run (ms).</summary>
  GuardTimeoutMs = 600000;

/// <summary>Part A: the normaliser expressions, run by pwsh; the id -> verdict map of its output lines.</summary>
function RunPartA: TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tests\dltester\areas\t3s5\fixtures\x16_part_a.ps1'), '-Autotest', TDLPaths.Repo('tests\autotest')], '', ChildTimeoutMs);
  for var L: string in R.StdOut.Replace(Crlf, #10).Split([#10]) do
  begin
    var P: Integer:= L.IndexOf(' ');
    if P > 0 then
      Result.AddOrSetValue(L.Substring(0, P), L.Substring(P + 1).Trim);
  end;
end;

/// <summary>A0r: the native resolver reducer gives the extractor guard block's output on every corpus sample of Part A (S0..S11, base64 input and output).</summary>
function ReducersAgree(pA: TDictionary<string, string>): Boolean;
begin
  Result:= True;
  for var I: Integer:= 0 to 11 do  // dl:ok magic-literal@a853 -- the corpus size of x16_part_a.ps1
  begin
    var V: string;
    if not pA.TryGetValue('S' + IntToStr(I), V) then
      Exit(False);
    var Parts: TArray<string>:= V.Split([' ']);
    if Length(Parts) <> 2 then
      Exit(False);
    var Inp: string:= TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Parts[0]));
    var Want: string:= TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Parts[1]));
    if ResolverCodeOnly(Inp) <> Want then
      Result:= False;
  end;
end;

/// <summary>Copies the pieces of the repo the two guards read into a scratch tree (the runner's robocopy of src\**\*.pas, the guards, the three baseline files).</summary>
procedure CopyWork(pFx: TC4Fx; const pWork: string);  // dl:ok duplicate-code@ecf9 -- REVIEWED 2026-12-05 DTEST3: the same scratch copy of src, the guard and its baselines as the t3s2 twin of run_v163_P1_guard_drift: a different runner in another area, kept self-contained so each twin stays independent
begin
  var Src: string:= TDLPaths.Repo('src');
  for var F: string in TDirectory.GetFiles(Src, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Dst: string:= TPath.Combine(pFx.P(pWork + '\src'), F.Substring(Src.Length + 1));
    TDirectory.CreateDirectory(ExtractFileDir(Dst));
    TFile.Copy(F, Dst, True);
  end;
  TDirectory.CreateDirectory(pFx.P(pWork + '\tests\autotest'));
  for var F: string in ['extractor-version.baseline', 'resolver-version.baseline', 'resolver-surface.txt'] do
    TFile.Copy(TDLPaths.Repo('tests\' + F), pFx.P(pWork + '\tests\' + F), True);
  TFile.Copy(TDLPaths.Repo('tests\autotest\' + ExtractorGuard), pFx.P(pWork + '\tests\autotest\' + ExtractorGuard), True);
end;

/// <summary>The runner's Invoke-Guard: one guard of the scratch copy in a pwsh child, output merged.</summary>
function InvokeGuard(pFx: TC4Fx; const pWork, pName: string): TDLProcResult;
begin
  if pName = ResolverGuard then
  begin
    var V, H, Failed: string;
    Result:= Default(TDLProcResult);
    Result.ExitCode:= Ord(ResolverGuardRun(pFx.P(pWork), V, H, Failed) > 0);
    Result.StdOut:= V + '|' + H + #13#10 + Failed;
    Exit;
  end;
  Result:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', pFx.P(pWork + '\tests\autotest\' + pName)], '', GuardTimeoutMs);
end;

/// <summary>The runner's Set-Pin: a probe baseline makes the guard print the CURRENT version|hash, which becomes the baseline; True when the guard then exits 0.</summary>
function SetPin(pFx: TC4Fx; const pWork, pGuard, pBaseline: string): Boolean;
begin
  var Bl: string:= pFx.P(pWork + '\tests\' + pBaseline);
  TFile.WriteAllText(Bl, '0.0.0-probe|x' + Crlf, TEncoding.ASCII);
  var R: TDLProcResult:= InvokeGuard(pFx, pWork, pGuard);
  var Last: string:= '';
  for var M: TMatch in TRegEx.Matches(R.Both, '(?m)(\d+\.\d+\.\d+[^|\s]*\|[0-9a-f]{64})\s*$') do
    Last:= M.Groups[1].Value;
  if Last = '' then
    Exit(False);
  TFile.WriteAllText(Bl, Last + Crlf, TEncoding.ASCII);
  Result:= InvokeGuard(pFx, pWork, pGuard).ExitCode = 0;
end;

/// <summary>The runner's Test-Edit: one edit, one guard run, the file restored byte-identical; records the check.</summary>
procedure TestEdit(pFx: TC4Fx; pRec: TC4Rec; const pRel: string; const pEdit: TEditFn; const pGuard: string; pWant: Integer; const pWhat: string);
begin
  var P: string:= pFx.P(WorkName + '\' + pRel);
  var Orig: TBytes:= TFile.ReadAllBytes(P);
  TFile.WriteAllBytes(P, TEncoding.ASCII.GetBytes(pEdit(TEncoding.ASCII.GetString(Orig))));
  var R: TDLProcResult;
  try
    R:= InvokeGuard(pFx, WorkName, pGuard);
  finally
    TFile.WriteAllBytes(P, Orig);
  end;
  pRec.Add(pWhat, R.ExitCode = pWant, 'exit ' + IntToStr(R.ExitCode) + ', want ' + IntToStr(pWant));
end;

/// <summary>Inserts a text right after the first match of a regular expression (the runner's `Regex.Replace(t, "$1...", 1)`).</summary>
function InsertAfterFirst(const pText, pPattern, pInsert: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern);
  if not M.Success then
    Exit(pText);
  var EndAt: Integer:= M.Index + M.Length - 1;
  Result:= Copy(pText, 1, EndAt) + pInsert + Copy(pText, EndAt + 1, MaxInt);
end;

procedure TDLT3s5X16CommentEditGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  // ---- Part A: the normaliser
  var A: TDictionary<string, string>:= RunPartA;
  try
    for var I: Integer:= 0 to High(PartAIds) do
    begin
      var V: string;
      if (PartAIds[I] <> 'A0r') and A.TryGetValue(PartAIds[I], V) then
        FRec.Add(PartANames[I], V = 'PASS', V);
    end;
    FRec.Add(PartANames[1], ReducersAgree(A), 'native resolver reducer vs the extractor guard block');
  finally
    A.Free;
  end;
  // ---- Part B: both guards on a scratch repo copy
  var Fx: TC4Fx:= TC4Fx.Create('t3s5x16');
  try
    CopyWork(Fx, WorkName);
    FRec.Add('B0 extractor guard pinned on the copy (exit 0)', SetPin(Fx, WorkName, ExtractorGuard, 'extractor-version.baseline'));
    FRec.Add('B0 resolver guard pinned on the copy (exit 0)', SetPin(Fx, WorkName, ResolverGuard, 'resolver-version.baseline'));
    TestEdit(Fx, FRec, Parser, function(const pT: string): string begin Result:= pT + '// X16 probe: a trailing line comment' + Crlf; end,
      ExtractorGuard, 0, 'B1 extractor: // line appended -> unchanged');
    TestEdit(Fx, FRec, Parser, function(const pT: string): string
      begin
        Result:= TRegEx.Replace(pT, '(?m)^implementation\r?$', 'implementation' + Crlf + '{ X16 probe }' + Crlf + '(* X16 probe *)' + Crlf + '/// <summary>X16</summary>');
      end, ExtractorGuard, 0, 'B2 extractor: { } (* *) /// after implementation -> unchanged');
    TestEdit(Fx, FRec, Storage, function(const pT: string): string
      begin
        Result:= InsertAfterFirst(pT, '(?m)^(?:procedure|function)\s+\w+\.PutSymbolFacts\b[^\r\n]*\r?\n', '// X16 probe inside an emit slice' + Crlf);
      end, ExtractorGuard, 0, 'B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged');
    TestEdit(Fx, FRec, Resolver, function(const pT: string): string begin Result:= pT + '// X16 probe' + Crlf; end,
      ResolverGuard, 0, 'B4 resolver: // line appended to CallResolver -> unchanged');
    TestEdit(Fx, FRec, Storage, function(const pT: string): string
      begin
        Result:= pT.Replace('REVIEWED 2026-12-02 (v163 INT2): memo read', 'REVIEWED 2026-12-03 (X16 probe): memo read');
      end, ResolverGuard, 0, 'B5 resolver: dl:ok marker re-worded in PersistGlobalArgWrites -> unchanged');
    TestEdit(Fx, FRec, Parser, function(const pT: string): string begin Result:= pT + 'X16Probe' + Crlf; end,
      ExtractorGuard, 1, 'B6 positive control: extractor: a code token -> FAIL');
    TestEdit(Fx, FRec, Parser, function(const pT: string): string begin Result:= pT + '{$DEFINE X16PROBE}' + Crlf; end,
      ExtractorGuard, 1, 'B7 positive control: extractor: a {$DEFINE} directive -> FAIL');
    TestEdit(Fx, FRec, Resolver, function(const pT: string): string begin Result:= pT + 'X16Probe' + Crlf; end,
      ResolverGuard, 1, 'B8 positive control: resolver: a code token -> FAIL');
    TestEdit(Fx, FRec, Storage, function(const pT: string): string
      begin
        { 2.4 INT24: the dl:ok dataset-open-without-close marker on this line was removed (the rule is local-only now), so the
          anchor is the first QAnc.Open; after the PersistGlobalArgWrites implementation header }
        var Old: string:= 'QAnc.Open;';
        var R: Integer:= TRegEx.Match(pT, '(?m)^(?:procedure|function)\s+(?:\w+\.)?PersistGlobalArgWrites\b').Index;
        var P: Integer:= if R > 0 then pT.IndexOf(Old, R - 1) else -1;
        if P < 0 then
          Exit(pT);
        Result:= pT.Substring(0, P) + 'QAnc.Open; X16Probe;' + pT.Substring(P + Old.Length);
      end, ResolverGuard, 1, 'B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5X16CommentEditGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5X16CommentEditGuardTest.T1X16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: A0 the extractor guard carries the PascalCodeOnly block
  //REG: A0 the native resolver guard reduces code exactly as the extractor guard block (no drift between the two guards)
  //REG: A1 // line comment dropped
  //REG: A2 { } comment separates tokens (a{x}b = a b)
  //REG: A3 (* *) comment over lines dropped
  //REG: A4 /// doc line dropped
  //REG: A5 {$..} directive kept (IFDEF X <> IFDEF Y)
  //REG: A6 (*$..*) directive kept
  //REG: A7 // inside a string kept
  //REG: A8 { } inside a string kept
  //REG: A9 '' escape inside a string
  //REG: A10 whitespace runs collapse
  //REG: A11 positive control: a code change differs
  //REG: A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)
  //REG: A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)
  //REG: A14 the four-quote char literal does not open a multi-line string
  //REG: B1 extractor: // line appended -> unchanged
  //REG: B2 extractor: { } (* *) /// after implementation -> unchanged
  //REG: B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged
  //REG: B4 resolver: // line appended to CallResolver -> unchanged
  //REG: B5 resolver: dl{colon}ok marker re-worded in PersistGlobalArgWrites -> unchanged
  //REG: B6 positive control: extractor: a code token -> FAIL
  //REG: B7 positive control: extractor: a {$DEFINE} directive -> FAIL
  //REG: B8 positive control: resolver: a code token -> FAIL
  //REG: B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)
  //REGISTRY-BEGIN
  TC4Registry.Add('T1X16Check', [
    'B0 extractor guard pinned on the copy (exit 0)', 'B0 resolver guard pinned on the copy (exit 0)',
    'A0 the extractor guard carries the PascalCodeOnly block', 'A0 the native resolver guard reduces code exactly as the extractor guard block (no drift between the two guards)',
    'A1 // line comment dropped', 'A2 { } comment separates tokens (a{x}b = a b)', 'A3 (* *) comment over lines dropped', 'A4 /// doc line dropped',
    'A5 {$..} directive kept (IFDEF X <> IFDEF Y)', 'A6 (*$..*) directive kept', 'A7 // inside a string kept', 'A8 { } inside a string kept',
    'A9 '''' escape inside a string', 'A10 whitespace runs collapse', 'A11 positive control: a code change differs',
    'A12 // inside a triple-quote multi-line string is code (REVFIX-EXT 1)', 'A13 { } inside a triple-quote multi-line string is code (REVFIX-EXT 1)',
    'A14 the four-quote char literal does not open a multi-line string', 'B1 extractor: // line appended -> unchanged',
    'B2 extractor: { } (* *) /// after implementation -> unchanged', 'B3 extractor: // line inside the PutSymbolFacts emit slice -> unchanged',
    'B4 resolver: // line appended to CallResolver -> unchanged', 'B5 resolver: dl:ok marker re-worded in PersistGlobalArgWrites -> unchanged',
    'B6 positive control: extractor: a code token -> FAIL', 'B7 positive control: extractor: a {$DEFINE} directive -> FAIL',
    'B8 positive control: resolver: a code token -> FAIL',
    'B9 positive control: resolver: code token in PersistGlobalArgWrites -> FAIL (it is resolver surface)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5X16CommentEditGuardTest);

end.
