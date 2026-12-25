unit DLT.T4fs1.ExtractorVersionGuard;

/// <summary>Twin of run_extractor_version_guard.ps1: if you change what the indexer EXTRACTS you must bump DRAGLINT_EXTRACTOR_VERSION. The guard hashes the extraction surface (src\parser, src\preprocess, src\index minus the reviewed not-extraction units, Core.Indexer, Doc.SymbolFacts, three analysis units, two storage units, the storage EMIT routines sliced by name and the *_COLS / *_PARAMS constants by declaration span; every span reduced to its code first) and compares it to tests\extractor-version.baseline: unchanged = pass, changed + version bumped = pass, changed + a dated hash-pinned DEFER-UNTIL = pass, else FAIL. Also the baseline shape (exactly one active line), the drift checks (no storage writer outside the emit list), and the fingerprint (uses the extractor version, not the product version).</summary>
/// <remarks>The ONLY extractor version guard since 2.6 PS26-06A (the PowerShell runner is retired). 14 checks (the runner's Checks, 1:1; its verdict line, whose name varies by branch, is one test: "baseline verdict"). A native port of the hash (System.Hash SHA-256, TRegEx for the code-only reduction). ORDER: paths, emit routine names and constant spans are sorted by ONE fixed order, ordinal on the lower-cased text, which is locale-independent and gives the same sequence as the runner's culture-aware Sort-Object did, so the pinned hash did not move. Checked on scratch trees by DLT.Ps2606a.ExtractorGuardControls, DLT.T3s5.X16CommentEditGuard, DLT.T3s2.P1GuardDrift and DLT.T4ds7.Fixra, all through ExtractorGuardRun. A surface change with a bump passes and prints "DLT.Note: update the baseline to: &lt;version&gt;|&lt;hash&gt;". Runs from the worktree tree (reads src\ and tests\), writes nothing. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_extractor_version_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1ExtractorVersionGuardTest = class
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
    procedure T1ExtractorGuardCheck(const pId: string);
  end;

const
  /// <summary>Id of the drift check: every storage writer (Upsert* / Put* / Insert* / Write*) is in the emit list or in the not-emit list.</summary>
  EXTRACTOR_GUARD_DRIFT = 'no storage writer is outside the emit list';

/// <summary>Runs the extractor version guard on the tree under pRepo; the scratch-tree tests of other units call this.</summary>
/// <param name="pRepo">Root holding src\ and tests\extractor-version.baseline.</param>
/// <param name="pVersion">Receives DRAGLINT_EXTRACTOR_VERSION as declared there (empty when not found).</param>
/// <param name="pHash">Receives the SHA-256 of the extraction surface; pVersion + '|' + pHash is the line the baseline must hold.</param>
/// <param name="pFailed">Receives the red check ids with their detail.</param>
/// <returns>The number of red checks; 0 = the guard passes.</returns>
function ExtractorGuardRun(const pRepo: string; out pVersion, pHash, pFailed: string): Integer;  // dl:ok primitive-obsession@dedc -- REVIEWED 2026-12-24 SELFLZ26: parts of one call of a test helper, named at the parameter

/// <summary>Copies what the guard reads (src\**\*.pas and the baseline) from this checkout into a scratch root.</summary>
/// <param name="pDest">Scratch root; created when missing, files in it are overwritten.</param>
procedure ExtractorGuardStage(const pDest: string);

/// <summary>The guard's code-only reducer: comments dropped, directives and strings kept, whitespace and comment runs collapsed to one space.</summary>
/// <param name="pText">Pascal source text.</param>
/// <returns>The reduced, trimmed text.</returns>
function ExtractorCodeOnly(const pText: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.Hash,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.T4fs1.TextMemo,
  DLT.Paths;

const
  StoragePas = 'src\storage\DRagLint.Storage.SQLite.pas';
  CodeOnlyRx =
    '(''''''(?=[ \t]*\r?\n)[\s\S]*?\r?\n[ \t]*''''''|''[^''\r\n]*'')' +
    '|(\{\$[^}]*\}|\(\*\$[\s\S]*?\*\))' +
    '|((?:\s|//[^\r\n]*|\{(?!\$)[^}]*\}|\(\*(?!\$)[\s\S]*?\*\))+)';
  { 1.69 EXT169-PIN: + PutInactiveIncludes / PairIncludeImplHalf / GetIncludeHostUnit (STORE2), as the runner lists them; 1.69 PP-INC: + PutIncludeRegions / IncRegionSig }
  EmitRoutines: array[0..30] of string = ('UpsertSymbol', 'UpsertReference', 'UpsertDiBinding', 'UpsertStringLiteral', 'UpsertChunk', 'UpsertSymbolDoc', 'PutSymbolFacts',
    'PutEffectFacts', 'InsertCompilerFinding', 'UpsertUnitUse', 'WriteMemberAccess', 'PutDataFlows', 'PutFileFacts', 'PutProjectSettings', 'PutDfmNav', 'PutExtFacts',
    'PutIncVariants', 'PutCondFacts', 'PutInactiveIncludes', 'PutIncludeRegions', 'IncRegionSig', 'PairIncludeImplHalf', 'GetIncludeHostUnit', 'ExtFactsSql', 'ExtUpsertSql', 'SymbolFingerprintFields', 'FieldsDigest', 'LoadSymbolClaims', 'FinishSymbolClaims', 'PrepareStatements',
    'Migrate');
  { 1.69 EXT169-PIN: + WriteClassRefArgs (classref_args, written only by ResolveDispatch: resolver surface) }
  NotEmit: array[0..4] of string = ('UpsertCallEdge', 'WriteExternalStores', 'WriteRefHostBindings', 'PutProjectCopies', 'WriteClassRefArgs');
  ReconcileRel = 'src\index\DRagLint.Index.Reconcile.pas';
  BaselineRel = 'tests\extractor-version.baseline';
  /// <summary>stderr prefix of a line DLBattery.exe shows even when the test passes.</summary>
  NotePrefix = 'DLT.Note: ';
type
  /// <summary>One routine of the storage unit: its header line and name, and its text to the next header.</summary>
  TRoutine = record
    /// <summary>0-based header line.</summary>
    Line: Integer;
    /// <summary>The routine name.</summary>
    Name: string;
    /// <summary>The text from the header to the line before the next header, LF-joined.</summary>
    Text: string;
  end;

  /// <summary>Holds the match evaluator (TMatchEvaluator is a method of object).</summary>
  TEvalHolder = class
  public
    /// <summary>One match: whitespace / comments become one space, strings and directives are kept.</summary>
    /// <param name="pM">The match.</param>
    /// <returns>The replacement text.</returns>
    function Eval(const pM: TMatch): string;
  end;

/// <summary>The replacement of one match: whitespace / comments become one space, strings and directives are kept.</summary>
function TEvalHolder.Eval(const pM: TMatch): string;
begin
  Result:= (if (pM.Groups.Count > 3) and pM.Groups[3].Success then ' ' else pM.Value);  // dl:ok magic-literal@7643 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
end;

/// <summary>The runner's ConvertTo-PascalCodeOnly.</summary>
function ReduceToCode(const pText: string): string;
begin
  if pText = '' then
    Exit('');
  var H: TEvalHolder:= TEvalHolder.Create;
  try
    Result:= TRegEx.Replace(pText, CodeOnlyRx, H.Eval).Trim;
  finally
    H.Free;
  end;
end;

var
  GCodeOnly: TDLTextMemo = nil;

function CodeOnly(const pText: string): string;
begin
  if not Assigned(GCodeOnly) then GCodeOnly:= TDLTextMemo.Create(ReduceToCode);
  Result:= GCodeOnly.Get(pText);
end;

/// <summary>Sorts by the guard's one fixed order: ordinal on the lower-cased text ('_' and '.' before letters, no locale).</summary>
procedure SortSurface(pL: TList<string>);
begin
  pL.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer begin Result:= CompareStr(LowerCase(pA), LowerCase(pB)); end));
end;
/// <summary>The lines of a file (CRLF, LF or CR terminated), as [IO.File]::ReadAllLines.</summary>
function ReadLines(const pPath: string): TArray<string>;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.UTF8).Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then
    SetLength(Result, Length(Result) - 1);
end;

/// <summary>The runner's Get-TopLevelRoutines.</summary>
function TopLevelRoutines(const pPath: string): TArray<TRoutine>;
begin
  Result:= nil;
  var L: TArray<string>:= ReadLines(pPath);
  var InImpl: Boolean:= False;
  for var I: Integer:= 0 to High(L) do
  begin
    if not InImpl then
    begin
      if TRegEx.IsMatch(L[I], '^implementation\s*$', [roIgnoreCase]) then
        InImpl:= True;
      Continue;
    end;
    var M: TMatch:= TRegEx.Match(L[I], '^(function|procedure|constructor|destructor)\s+([A-Za-z0-9_]+\.)?([A-Za-z0-9_]+)', [roIgnoreCase]);
    if M.Success then
    begin
      var R: TRoutine;
      R.Line:= I;
      R.Name:= M.Groups[3].Value;
      R.Text:= '';
      Result:= Result + [R];
    end;
  end;
  for var K: Integer:= 0 to High(Result) do
  begin
    var Last: Integer:= (if K + 1 <= High(Result) then Result[K + 1].Line - 1 else High(L));
    var SB: TStringBuilder:= TStringBuilder.Create;
    try
      for var I: Integer:= Result[K].Line to Last do
      begin
        if I > Result[K].Line then
          SB.Append(#10);
        SB.Append(L[I]);
      end;
      Result[K].Text:= SB.ToString;
    finally
      SB.Free;
    end;
  end;
end;

/// <summary>The runner's Get-ConstSpans: NAME + LF + code of every *_COLS / *_PARAMS declaration span.</summary>
function ConstSpans(const pPath: string): TList<string>;
begin
  Result:= TList<string>.Create;
  var L: TArray<string>:= ReadLines(pPath);
  var I: Integer:= 0;
  while I <= High(L) do
  begin
    var M: TMatch:= TRegEx.Match(L[I], '^\s*([A-Z][A-Z0-9_]*(_COLS|_PARAMS))\s*(:[^=]*)?=(?!=)');
    if M.Success then
    begin
      var J: Integer:= I;
      while (J < High(L)) and not TRegEx.IsMatch(L[J], ';\s*(//.*)?$') do
        Inc(J);
      var SB: TStringBuilder:= TStringBuilder.Create;
      try
        for var K: Integer:= I to J do
        begin
          if K > I then
            SB.Append(#10);
          SB.Append(L[K]);
        end;
        Result.Add(M.Groups[1].Value + #10 + CodeOnly(SB.ToString));
      finally
        SB.Free;
      end;
      I:= J;
    end;
    Inc(I);
  end;
end;

/// <summary>Case-insensitive membership in a string array (PowerShell -contains).</summary>
function InArr(const pArr: array of string; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if SameText(S, pItem) then
      Exit(True);
end;

/// <summary>The DEFER-UNTIL|yyyy-MM-dd|hash|reason arm: a dated postponement pinned to one hash.</summary>
/// <param name="pLine">The baseline line.</param>
/// <param name="pHash">The current surface hash.</param>
/// <param name="pDetail">Receives why it applies or not.</param>
/// <returns>True while the date is valid and not past and the hash is the current one.</returns>
function DeferHolds(const pLine, pHash: string; out pDetail: string): Boolean;
begin
  var M: TMatch:= TRegEx.Match(pLine.Trim, '^DEFER-UNTIL\|\s*([^|]*?)\s*\|\s*([^|]*?)\s*(?:\|(.*))?$', [roIgnoreCase]);
  if not M.Success then
  begin
    pDetail:= 'the DEFER-UNTIL line is not DEFER-UNTIL|yyyy-MM-dd|hash|reason';
    Exit(False);
  end;
  var DueText: string:= M.Groups[1].Value;
  var Due: TDateTime:= 0;
  var D: TMatch:= TRegEx.Match(DueText, '^(\d{4})-(\d{2})-(\d{2})$');
  if not D.Success or not TryEncodeDate(StrToInt(D.Groups[1].Value), StrToInt(D.Groups[2].Value), StrToInt(D.Groups[3].Value), Due) then
  begin
    pDetail:= 'the DEFER-UNTIL date is not a valid yyyy-MM-dd: ' + DueText;
    Exit(False);
  end;
  if M.Groups[2].Value <> pHash then
  begin
    pDetail:= 'the DEFER-UNTIL line does not cover the CURRENT extraction surface: it changed again since the deferral was recorded -- bump, or re-record it deliberately';
    Exit(False);
  end;
  Result:= Date <= Due;
  pDetail:= (if Result then 'extraction changed; bump DEFERRED until ' + DueText else 'DEFER-UNTIL ' + DueText + ' has EXPIRED: the bump is now overdue');
end;

/// <summary>The checks of the guard on the tree under pRepo; pVersion / pHash receive the declared version and the surface hash, pNote the re-pin line when the surface changed with a bump (else empty).</summary>
procedure RunChecks(const pRepo: string; pRec: TC4Rec; out pVersion, pHash, pNote: string);
begin
  pHash:= '';
  pNote:= '';
  var Repo: string:= ExcludeTrailingPathDelimiter(pRepo);
  var Baseline: string:= TPath.Combine(Repo, BaselineRel);
  var ModelPas: string:= TPath.Combine(Repo, 'src\core\DRagLint.Core.Model.pas');
  var Version: string:= '';
  var VM: TMatch:= TRegEx.Match(TFile.ReadAllText(ModelPas), 'DRAGLINT_EXTRACTOR_VERSION\s*=\s*''([^'']+)''', [roIgnoreCase]);
  pRec.Add('DRAGLINT_EXTRACTOR_VERSION is declared', VM.Success, ModelPas);
  if VM.Success then
    Version:= VM.Groups[1].Value;
  pVersion:= Version;
  var Files: TList<string>:= TList<string>.Create;
  var CodeCache: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Rel: TList<string>:= TList<string>.Create;
  try
    for var R: string in ['src\parser', 'src\preprocess', 'src\index'] do
      if TDirectory.Exists(TPath.Combine(Repo, R)) then
        for var F: string in TDirectory.GetFiles(TPath.Combine(Repo, R), '*.pas', TSearchOption.soAllDirectories) do
          Files.Add(F);
    Files.Add(TPath.Combine(Repo, 'src\core\DRagLint.Core.Indexer.pas'));
    Files.Add(TPath.Combine(Repo, 'src\doc\DRagLint.Doc.SymbolFacts.pas'));
    for var A: string in ['DRagLint.Analysis.Cfg.pas', 'DRagLint.Analysis.DataFlow.pas', 'DRagLint.Analysis.Flow.Lattices.pas'] do
      Files.Add(TPath.Combine(Repo, 'src\analysis\' + A));
    Files.Add(TPath.Combine(Repo, 'src\storage\DRagLint.Storage.FileMembership.pas'));
    Files.Add(TPath.Combine(Repo, 'src\storage\DRagLint.Storage.Schema.pas'));
    for var I: Integer:= Files.Count - 1 downto 0 do
      if SameText(Files[I].Substring(Repo.Length + 1), ReconcileRel) then
        Files.Delete(I);
    var ExclUsers: string:= '';
    var UnitRx: string:= '\b' + TRegEx.Escape('DRagLint.Index.Reconcile') + '\b';
    for var F: string in Files do
    begin
      if not CodeCache.ContainsKey(F) then
        CodeCache.Add(F, CodeOnly(TFile.ReadAllText(F, TEncoding.UTF8)));
      if TRegEx.IsMatch(CodeCache[F], UnitRx, [roIgnoreCase]) then
        ExclUsers:= ExclUsers + (if ExclUsers = '' then '' else '; ') + ExtractFileName(F) + ' -> ' + ReconcileRel;
    end;
    pRec.Add('no hashed unit uses a unit excluded as not-extraction', ExclUsers = '', ExclUsers + '  -- remove it from the not-extraction list');
    for var F: string in Files do
      Rel.Add(F.Substring(Repo.Length + 1));
    var StorageRoutines: TArray<TRoutine>:= TopLevelRoutines(TPath.Combine(Repo, StoragePas));
    var EmitMissing: string:= '';
    for var N: string in EmitRoutines do
    begin
      var Hit: Boolean:= False;
      for var R: TRoutine in StorageRoutines do
        if SameText(R.Name, N) then
          Hit:= True;
      if not Hit then
        EmitMissing:= EmitMissing + (if EmitMissing = '' then '' else ', ') + N;
    end;
    pRec.Add('every storage emit routine resolves to real source', EmitMissing = '', EmitMissing);
    var Unlisted: string:= '';
    for var R: TRoutine in StorageRoutines do
      if TRegEx.IsMatch(R.Name, '^(Upsert|Put|Insert|Write)', [roIgnoreCase]) and not InArr(EmitRoutines, R.Name) and not InArr(NotEmit, R.Name) then
        Unlisted:= Unlisted + (if Unlisted = '' then '' else ', ') + R.Name;
    pRec.Add(EXTRACTOR_GUARD_DRIFT, Unlisted = '', Unlisted + '  -- add to the emit list, or to not-emit with a reason');
    pRec.Add('the extraction surface is non-empty', Rel.Count > 5, IntToStr(Rel.Count) + ' file(s)');
    pRec.Add('the surface holds Storage.FileMembership.pas (StrsTrim decides stored TEXT)', Rel.Contains('src\storage\DRagLint.Storage.FileMembership.pas'));
    pRec.Add('the surface holds Storage.Schema.pas (the DDL of every stored table)', Rel.Contains('src\storage\DRagLint.Storage.Schema.pas'));
    var Consts: TList<string>:= ConstSpans(TPath.Combine(Repo, StoragePas));
    try
      var ConstNames: string:= '';
      for var C: string in Consts do
        ConstNames:= ConstNames + C.Substring(0, C.IndexOf(#10)) + ',';
      pRec.Add('the column-list constants are hashed (*_COLS / *_PARAMS by declaration span)', ConstNames.Contains('EXT_SE_COLS,') and ConstNames.Contains('SYMBOL_FACTS_BASE_COLS,'),
        IntToStr(Consts.Count) + ' constant(s)');
      // ---- the digest
      SortSurface(Rel);
      SortSurface(Consts);
      var SortedEmit: TList<string>:= TList<string>.Create;
      try
        SortedEmit.AddRange(EmitRoutines);
        SortSurface(SortedEmit);
        var Sha: THashSHA2:= THashSHA2.Create;
        for var Rp: string in Rel do
        begin
          Sha.Update(TEncoding.ASCII.GetBytes(Rp));
          Sha.Update(TEncoding.ASCII.GetBytes(CodeCache[TPath.Combine(Repo, Rp)]));
        end;
        for var N: string in SortedEmit do
          for var R: TRoutine in StorageRoutines do
            if SameText(R.Name, N) then
              Sha.Update(TEncoding.ASCII.GetBytes(StoragePas + '::' + N + #10 + CodeOnly(R.Text)));
        for var C: string in Consts do
          Sha.Update(TEncoding.ASCII.GetBytes(StoragePas + '::const::' + C));
        pHash:= Sha.HashAsString.ToLower;
      finally
        SortedEmit.Free;
      end;
      // ---- the baseline
      var Active: TList<string>:= TList<string>.Create;
      var Defer: TList<string>:= TList<string>.Create;
      try
        if TFile.Exists(Baseline) then
          for var L: string in ReadLines(Baseline) do
            if (L <> '') and not L.Trim.StartsWith('#') then
              if TRegEx.IsMatch(L, '^\s*DEFER-UNTIL\|', [roIgnoreCase]) then
                Defer.Add(L)
              else
                Active.Add(L);
        pRec.Add('baseline carries exactly ONE active line', Active.Count = 1, IntToStr(Active.Count) + ' found -- an appended line silently disarms this guard');
        pRec.Add('baseline carries at most ONE DEFER-UNTIL line', Defer.Count <= 1, IntToStr(Defer.Count) + ' found -- only the first is read, so a second is a silent no-op');
        var Verdict: Boolean:= False;
        var Detail: string:= '';
        if Active.Count = 1 then
        begin
          var Stored: string:= Active[0].Trim;
          var Bar: Integer:= Stored.IndexOf('|');
          var Sv: string:= (if Bar >= 0 then Stored.Substring(0, Bar) else Stored);
          var Sh: string:= (if Bar >= 0 then Stored.Substring(Bar + 1) else '');
          Verdict:= True;
          if Sh = pHash then
            Detail:= 'extraction surface unchanged, version=' + Version
          else if Sv <> Version then
          begin
            Detail:= 'extraction changed AND the version was bumped: ' + Sv + ' -> ' + Version;
            pNote:= Detail + '; update the baseline to: ' + Version + '|' + pHash;
          end
          else
          begin
            Detail:= 'no DEFER-UNTIL line';
            Verdict:= (Defer.Count > 0) and DeferHolds(Defer[0], pHash, Detail);
            if not Verdict then
              Detail:= 'extraction changed but DRAGLINT_EXTRACTOR_VERSION did NOT: still ''' + Version + ''' -- bump it in src\core\DRagLint.Core.Model.pas and set the baseline line to <new version>|' + pHash
                + ', or every existing index keeps STALE parses silently (' + Detail + ')';
          end;
        end;
        pRec.Add('baseline verdict: extraction surface unchanged, or changed AND bumped, or DEFERRED', Verdict, Detail);
      finally
        Defer.Free;
        Active.Free;
      end;
    finally
      Consts.Free;
    end;
    // ---- the product version must NOT be in the fingerprint
    var Cli: string:= TFile.ReadAllText(TPath.Combine(Repo, 'src\cli\DRagLint.CLI.pas'), TEncoding.UTF8);
    // The BODY, not the `forward;` declaration 1.70 added near the top of the unit (as the PS runner's pattern):
    // matching the forward line made the block a stretch of unrelated code and the check below read it as a regression.
    var FpBlock: string:= TRegEx.Match(Cli, 'function IndexerFingerprint\([^)]*\)\s*:\s*string;(?!\s*forward;).*?end;', [roSingleLine]).Value;
    pRec.Add('the fingerprint uses the EXTRACTOR version', TRegEx.IsMatch(FpBlock, 'DRAGLINT_EXTRACTOR_VERSION', [roIgnoreCase]), 'if this regresses to VERSION, every release re-parses everything again');
    var FpCode: string:= TRegEx.Replace(FpBlock, '(?s)\{.*?\}|//[^\n]*', '');
    pRec.Add('the fingerprint block was found', FpBlock <> '', 'IndexerFingerprint not located in DRagLint.CLI.pas');
    pRec.Add('the fingerprint does NOT use the product version', (FpBlock <> '') and not TRegEx.IsMatch(FpCode, '\bDRAGLINT_VERSION\b', [roIgnoreCase]),
      'a fingerprint carrying DRAGLINT_VERSION re-parses every index on every release');
  finally
    Rel.Free;
    CodeCache.Free;
    Files.Free;
  end;
end;

function ExtractorGuardRun(const pRepo: string; out pVersion, pHash, pFailed: string): Integer;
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

procedure ExtractorGuardStage(const pDest: string);
begin
  var Src: string:= TDLPaths.Repo('src');
  for var F: string in TDirectory.GetFiles(Src, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Dst: string:= TPath.Combine(TPath.Combine(pDest, 'src'), F.Substring(Src.Length + 1));
    TDirectory.CreateDirectory(ExtractFileDir(Dst));
    TFile.Copy(F, Dst, True);
  end;
  TDirectory.CreateDirectory(TPath.Combine(pDest, 'tests'));
  TFile.Copy(TDLPaths.Repo(BaselineRel), TPath.Combine(pDest, BaselineRel), True);
end;

function ExtractorCodeOnly(const pText: string): string;
begin
  Result:= CodeOnly(pText);
end;

procedure TDLT4fs1ExtractorVersionGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var V, H, Note: string;
  RunChecks(TDLPaths.RepoRoot, FRec, V, H, Note);
  if Note <> '' then
    System.Writeln(ErrOutput, NotePrefix + Note);
end;
procedure TDLT4fs1ExtractorVersionGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1ExtractorVersionGuardTest.T1ExtractorGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtractorGuardCheck', ['DRAGLINT_EXTRACTOR_VERSION is declared', 'no hashed unit uses a unit excluded as not-extraction',
    'every storage emit routine resolves to real source', 'no storage writer is outside the emit list', 'the extraction surface is non-empty',
    'the surface holds Storage.FileMembership.pas (StrsTrim decides stored TEXT)', 'the surface holds Storage.Schema.pas (the DDL of every stored table)',
    'the column-list constants are hashed (*_COLS / *_PARAMS by declaration span)', 'baseline carries exactly ONE active line', 'baseline carries at most ONE DEFER-UNTIL line',
    'baseline verdict: extraction surface unchanged, or changed AND bumped, or DEFERRED', 'the fingerprint uses the EXTRACTOR version', 'the fingerprint block was found',
    'the fingerprint does NOT use the product version']);
  TDUnitX.RegisterTestFixture(TDLT4fs1ExtractorVersionGuardTest);

finalization
  FreeAndNil(GCodeOnly);

end.
