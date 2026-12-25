unit DLT.T4cs5.ResolverVersionGuard;

/// <summary>Twin of run_resolver_version_guard.ps1: if the way the index RESOLVES changes, DRAGLINT_RESOLVER_VERSION must be bumped. The resolve surface is the routines listed in tests\resolver-surface.txt (path::Routine or path::*), each reduced to its code only (comments dropped, directives and strings kept, whitespace collapsed), hashed with SHA-256 together with its path and routine name and compared with the single active line of tests\resolver-version.baseline. Drift control: a routine of DRagLint.Storage.SQLite.pas / DRagLint.Core.Model.pas whose name matches the resolve vocabulary must be in the manifest or in its reasoned EXCLUDE list.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1: declared version, manifest exists, non-empty manifest, every entry resolves, no unclassified resolve routine, exactly ONE baseline line, surface vs baseline (one id for the runner's three outcomes unchanged / changed and bumped / changed but NOT bumped). The twin is a native port (no PowerShell): the code-only reducer is the runner's regex, the hash the same bytes (UTF-8 of the parts joined by LF). Reads the repo tree the twin runs from (TDLPaths.RepoRoot); no engine is started. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolver_version_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5ResolverVersionGuardTest = class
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
    procedure T1ResolverGuardCheck(const pId: string);
  end;

/// <summary>Runs the native resolver guard (the seven checks of the retired run_resolver_version_guard.ps1) on the tree under pRepo; the scratch-copy tests of other twins call this instead of spawning the script.</summary>
/// <param name="pRepo">Root holding src\, tests\resolver-surface.txt and tests\resolver-version.baseline.</param>
/// <param name="pVersion">Receives DRAGLINT_RESOLVER_VERSION as declared there (empty when not found).</param>
/// <param name="pHash">Receives the SHA-256 of the resolve surface (empty when the surface could not be read).</param>
/// <param name="pFailed">Receives the red check ids with their detail.</param>
/// <returns>The number of red checks; 0 = the runner's exit code 0.</returns>
function ResolverGuardRun(const pRepo: string; out pVersion, pHash: string; out pFailed: string): Integer;

/// <summary>The resolver guard's code-only reducer (comments dropped, directives and strings kept, whitespace collapsed), for twins that compare it with the extractor guard's PowerShell block.</summary>
/// <param name="pText">Pascal source text.</param>
/// <returns>The reduced text.</returns>
function ResolverCodeOnly(const pText: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.T4fs1.TextMemo,
  DLT.Paths;

type
  /// <summary>One manifest entry.</summary>
  TS5Entry = record
    Path: string;
    Routine: string;
  end;

  /// <summary>One top-level routine of an implementation section.</summary>
  TS5Routine = record
    Name: string;
    Text: string;
  end;

const
  ID_DECLARED = 'DRAGLINT_RESOLVER_VERSION is declared';
  ID_MANIFEST = 'resolver surface manifest exists';
  ID_NONEMPTY = 'manifest is non-empty';
  ID_RESOLVE = 'every manifest entry resolves to real source';
  ID_VOCAB = 'no resolve-vocabulary routine is unclassified';
  ID_ONE = 'baseline carries exactly ONE active line';
  ID_SURFACE = 'resolve surface matches the baseline (unchanged, or changed AND the version bumped)';
  Q3 = #39#39#39;
  /// <summary>Prefix of a stderr line DLBattery.exe repeats to the reader although the test passed.</summary>
  NotePrefix = 'DLT.Note: ';

function CodeOnlyPattern: string;
begin
  Result:= '(' + Q3 + '(?=[ \t]*\r?\n)[\s\S]*?\r?\n[ \t]*' + Q3 + '|' + #39 + '[^' + #39 + '\r\n]*' + #39 + ')'
    + '|(\{\$[^}]*\}|\(\*\$[\s\S]*?\*\))'
    + '|((?:\s|//[^\r\n]*|\{(?!\$)[^}]*\}|\(\*(?!\$)[\s\S]*?\*\))+)';
end;

/// <summary>The runner's ConvertTo-PascalCodeOnly: comments dropped, directives and strings kept, whitespace and comment runs collapsed to one space.</summary>
function ReduceToCode(const pText: string): string;
begin
  if pText = '' then
    Exit('');
  Result:= '';
  var Pos: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(pText, CodeOnlyPattern) do
  begin
    Result:= Result + pText.Substring(Pos, M.Index - 1 - Pos) + (if (M.Groups.Count > 3) and M.Groups[3].Success then ' ' else M.Value);  // dl:ok magic-literal@897e -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Pos:= M.Index - 1 + M.Length;
  end;
  Result:= (Result + pText.Substring(Pos)).Trim;
end;

var
  GCodeOnly: TDLTextMemo = nil;

function CodeOnly(const pText: string): string;
begin
  if not Assigned(GCodeOnly) then GCodeOnly:= TDLTextMemo.Create(ReduceToCode);
  Result:= GCodeOnly.Get(pText);
end;

/// <summary>The runner's Get-TopLevelRoutines: routine headers in column 1 AFTER the `implementation` line, each with its text up to the next header.</summary>
function TopLevelRoutines(const pPath: string): TArray<TS5Routine>;
begin
  Result:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.UTF8);
  var Starts: TArray<Integer>:= nil;
  var Names: TArray<string>:= nil;
  var InImpl: Boolean:= False;
  for var I: Integer:= 0 to High(Lines) do
  begin
    if not InImpl then
    begin
      if TRegEx.IsMatch(Lines[I], '^implementation\s*$', [roIgnoreCase]) then
        InImpl:= True;
      Continue;
    end;
    var M: TMatch:= TRegEx.Match(Lines[I], '^(function|procedure|constructor|destructor)\s+([A-Za-z0-9_]+\.)?([A-Za-z0-9_]+)', [roIgnoreCase]);
    if M.Success then
    begin
      Starts:= Starts + [I];
      Names:= Names + [M.Groups[3].Value];
    end;
  end;
  for var K: Integer:= 0 to High(Starts) do
  begin
    var EndLine: Integer:= (if K + 1 <= High(Starts) then Starts[K + 1] - 1 else High(Lines));
    var R: TS5Routine;
    R.Name:= Names[K];
    R.Text:= '';
    for var L: Integer:= Starts[K] to EndLine do
      R.Text:= R.Text + (if L = Starts[K] then '' else #10) + Lines[L];
    Result:= Result + [R];
  end;
end;

function NormPath(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '/').ToLower;
end;

function SameEntryPath(const pA, pB: string): Boolean;
begin
  Result:= NormPath(pA) = NormPath(pB);
end;

/// <summary>The seven checks of the runner against the tree under pRepo; pVersion / pHash receive the declared version and the surface hash (empty when the surface could not be read), pNote the re-pin line when the surface changed with a bump (else empty).</summary>
procedure RunChecks(const pRepo: string; pRec: TC4Rec; out pVersion, pHash, pNote: string);
begin
  pNote:= '';
  pVersion:= '';
  pHash:= '';
  var Repo: string:= pRepo;
  var Manifest: string:= TPath.Combine(Repo, 'tests\resolver-surface.txt');
  var Baseline: string:= TPath.Combine(Repo, 'tests\resolver-version.baseline');
  var ModelPas: string:= TPath.Combine(Repo, 'src\core\DRagLint.Core.Model.pas');
  var VM: TMatch:= TRegEx.Match(TFile.ReadAllText(ModelPas, TEncoding.UTF8), 'DRAGLINT_RESOLVER_VERSION\s*=\s*''([^'']+)''', [roIgnoreCase]);
  pRec.Add(ID_DECLARED, VM.Success, ModelPas);
  pRec.Add(ID_MANIFEST, TFile.Exists(Manifest), Manifest);
  if not VM.Success or not TFile.Exists(Manifest) then
    Exit;
  var Version: string:= VM.Groups[1].Value;
  var Entries: TArray<TS5Entry>:= nil;
  var Excludes: TArray<string>:= nil;
  for var Ln: string in TFile.ReadAllLines(Manifest, TEncoding.UTF8) do
  begin
    var T: string:= Ln.Trim;
    if (T = '') or T.StartsWith('#') then
      Continue;
    var X: TMatch:= TRegEx.Match(T, '^EXCLUDE\s+(\S+)', [roIgnoreCase]);
    if X.Success then
    begin
      Excludes:= Excludes + [X.Groups[1].Value.ToLower];
      Continue;
    end;
    var P: Integer:= T.IndexOf('::');
    var E: TS5Entry;
    E.Path:= (if P < 0 then T else T.Substring(0, P)).Trim;
    E.Routine:= (if P < 0 then '' else T.Substring(P + 2)).Trim;
    Entries:= Entries + [E];
  end;
  pRec.Add(ID_NONEMPTY, Length(Entries) > 5, IntToStr(Length(Entries)) + ' entry/entries');  // dl:ok magic-literal@8cfa -- expected count or literal copied 1:1 from the runner check this test twins
  // hash the surface, sorted by path then routine
  TArray.Sort<TS5Entry>(Entries, TComparer<TS5Entry>.Construct(
    function(const pA, pB: TS5Entry): Integer
    begin
      Result:= CompareText(pA.Path, pB.Path);
      if Result = 0 then
        Result:= CompareText(pA.Routine, pB.Routine);
    end));
  var Parts: TArray<string>:= nil;
  var Missing: string:= '';
  for var E: TS5Entry in Entries do
  begin
    var Full: string:= TPath.Combine(Repo, E.Path.Replace('/', '\'));
    if not TFile.Exists(Full) then
    begin
      Missing:= Missing + E.Path + ', ';
      Continue;
    end;
    if E.Routine = '*' then
      Parts:= Parts + [E.Path + '::*'#10 + CodeOnly(TFile.ReadAllText(Full, TEncoding.UTF8))]
    else
    begin
      var Found: Boolean:= False;
      for var R: TS5Routine in TopLevelRoutines(Full) do
        if SameText(R.Name, E.Routine) then
        begin
          Found:= True;
          Parts:= Parts + [E.Path + '::' + E.Routine + #10 + CodeOnly(R.Text)];
        end;
      if not Found then
        Missing:= Missing + E.Path + '::' + E.Routine + ', ';
    end;
  end;
  pRec.Add(ID_RESOLVE, Missing = '', Missing);
  var Sha: THashSHA2:= THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  Sha.Update(TEncoding.UTF8.GetBytes(string.Join(#10, Parts)));
  var Hash: string:= Sha.HashAsString.ToLower;
  pVersion:= Version;
  pHash:= Hash;
  // drift control: a resolve-ish routine that nobody classified
  var Unclassified: string:= '';
  var Walk: TArray<string>:= ['src/storage/DRagLint.Storage.SQLite.pas', 'src/core/DRagLint.Core.Model.pas'];
  for var F: string in Walk do
    for var R: TS5Routine in TopLevelRoutines(TPath.Combine(Repo, F.Replace('/', '\'))) do
    begin
      if not TRegEx.IsMatch(R.Name, 'resolve|candidate|ancestry|inherit|calledge|call_edge|helper|arity|generic', [roIgnoreCase]) then
        Continue;
      var InManifest: Boolean:= False;
      for var E: TS5Entry in Entries do
        if SameEntryPath(E.Path, F) and SameText(E.Routine, R.Name) then
          InManifest:= True;
      var Excluded: Boolean:= False;
      for var Ex: string in Excludes do
        if Ex = R.Name.ToLower then
          Excluded:= True;
      if not InManifest and not Excluded then
        Unclassified:= Unclassified + F + '::' + R.Name + ', ';
    end;
  pRec.Add(ID_VOCAB, Unclassified = '', Unclassified + ' -- add to the manifest, or EXCLUDE it with a reason');
  // baseline: exactly ONE active line
  var Active: TArray<string>:= nil;
  if TFile.Exists(Baseline) then
    for var Ln: string in TFile.ReadAllLines(Baseline, TEncoding.UTF8) do
      if (Ln <> '') and not Ln.Trim.StartsWith('#') then
        Active:= Active + [Ln];
  pRec.Add(ID_ONE, Length(Active) = 1, IntToStr(Length(Active)) + ' found -- an appended line makes this guard permanently green');
  var Ok: Boolean:= False;
  var Detail: string:= 'no baseline: ' + Version + '|' + Hash;
  if Length(Active) >= 1 then
  begin
    var Line: string:= Active[0].Trim;
    var Bar: Integer:= Line.IndexOf('|');
    var Sv: string:= (if Bar < 0 then Line else Line.Substring(0, Bar));
    var Sh: string:= (if Bar < 0 then '' else Line.Substring(Bar + 1));
    if Sh = Hash then
    begin
      Ok:= True;
      Detail:= 'unchanged, version=' + Version;
    end
    else if Sv <> Version then
    begin
      Ok:= True;
      Detail:= 'changed AND bumped ' + Sv + ' -> ' + Version + ': update the baseline to ' + Version + '|' + Hash;
      pNote:= Detail; // a green test shows no detail, and tools\release\freeze-2.0.ps1 re-pins from this line
    end
    else
      Detail:= 'resolve changed but DRAGLINT_RESOLVER_VERSION did NOT: still ''' + Version + '''; baseline hash ' + Sh + ' now ' + Hash;
  end;
  pRec.Add(ID_SURFACE, Ok, Detail);
end;

function ResolverGuardRun(const pRepo: string; out pVersion, pHash: string; out pFailed: string): Integer;
begin
  var Note: string;
  var Rec: TC4Rec:= TC4Rec.Create;
  try
    RunChecks(pRepo, Rec, pVersion, pHash, Note);
    Result:= Rec.Failures(pFailed);
  finally
    Rec.Free;
  end;
end;

function ResolverCodeOnly(const pText: string): string;
begin
  Result:= CodeOnly(pText);
end;

procedure TDLT4cs5ResolverVersionGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var V, H, Note: string;
  RunChecks(TDLPaths.RepoRoot, FRec, V, H, Note);
  if Note <> '' then System.Writeln(ErrOutput, NotePrefix + Note);
end;

procedure TDLT4cs5ResolverVersionGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5ResolverVersionGuardTest.T1ResolverGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolverGuardCheck', [ID_DECLARED, ID_MANIFEST, ID_NONEMPTY, ID_RESOLVE, ID_VOCAB, ID_ONE, ID_SURFACE]);
  TDUnitX.RegisterTestFixture(TDLT4cs5ResolverVersionGuardTest);

finalization
  FreeAndNil(GCodeOnly);

end.
