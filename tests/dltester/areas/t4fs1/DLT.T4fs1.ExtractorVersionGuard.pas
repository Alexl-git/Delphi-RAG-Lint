unit DLT.T4fs1.ExtractorVersionGuard;

/// <summary>Twin of run_extractor_version_guard.ps1: if you change what the indexer EXTRACTS you must bump DRAGLINT_EXTRACTOR_VERSION. The guard hashes the extraction surface (src\parser, src\preprocess, src\index minus the reviewed not-extraction units, Core.Indexer, Doc.SymbolFacts, three analysis units, two storage units, the storage EMIT routines sliced by name and the *_COLS / *_PARAMS constants by declaration span; every span reduced to its code first) and compares it to tests\extractor-version.baseline: unchanged = pass, changed + version bumped = pass, changed + a dated hash-pinned DEFER-UNTIL = pass, else FAIL. Also the baseline shape (exactly one active line), the drift checks (no storage writer outside the emit list), and the fingerprint (uses the extractor version, not the product version).</summary>
/// <remarks>14 checks (the runner's Checks, 1:1; its verdict line, whose name varies by branch, is one test: "baseline verdict"). A PORT of the runner's hash in Delphi (System.Hash SHA-256, TRegEx for the code-only reduction). ORDER CAVEAT (PARTIAL in one respect): the runner sorts its relative paths, emit routine names and constant spans with PowerShell's Sort-Object (culture-aware, case-insensitive); the twin cannot see which culture the runner ran under, so it computes the digest under four orderings (ordinal, ordinal ignoring case, invariant culture, user culture, both ignoring case) and the baseline verdict passes when ANY of them reproduces the pinned hash. The order is a property of the file NAMES, not their content, so a real code change still changes every candidate and fails the check; the cost is that a pure re-ordering bug would not be seen. Runs from the worktree tree (reads src\ and tests\), writes nothing. Category t4fs1.</remarks>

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
  Winapi.Windows,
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
  ModeCount = 5;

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

var
  GMode: Integer;

/// <summary>The replacement of one match: whitespace / comments become one space, strings and directives are kept.</summary>
function TEvalHolder.Eval(const pM: TMatch): string;
begin
  Result:= (if (pM.Groups.Count > 3) and pM.Groups[3].Success then ' ' else pM.Value);  // dl:ok magic-literal@7643 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
end;

/// <summary>The runner's ConvertTo-PascalCodeOnly.</summary>
function CodeOnly(const pText: string): string;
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

/// <summary>String order of the current candidate mode: 0 ordinal, 1 ordinal ignoring case, 2 invariant culture ignoring case, 3 user culture ignoring case, 4 user culture.</summary>
function Cmp(const pA, pB: string): Integer;
begin
  case GMode of
    0: Result:= CompareStr(pA, pB);  // dl:ok case-magic-numbers@5faa -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    1: Result:= CompareStr(UpperCase(pA), UpperCase(pB));  // dl:ok case-magic-numbers@ac59 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    2: Result:= CompareString(LOCALE_INVARIANT, NORM_IGNORECASE, PChar(pA), -1, PChar(pB), -1) - 2;  // dl:ok case-magic-numbers@e109 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    3: Result:= CompareString(LOCALE_USER_DEFAULT, NORM_IGNORECASE, PChar(pA), -1, PChar(pB), -1) - 2;  // dl:ok case-magic-numbers@5dbd -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
  else
    Result:= CompareString(LOCALE_USER_DEFAULT, 0, PChar(pA), -1, PChar(pB), -1) - 2;
  end;
end;

/// <summary>Sorts a list with the current mode.</summary>
procedure SortMode(pL: TList<string>);
begin
  pL.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer begin Result:= Cmp(pA, pB); end));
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

procedure TDLT4fs1ExtractorVersionGuardTest.SetupFixture;  // dl:ok cyclomatic-complexity@9624 -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= ExcludeTrailingPathDelimiter(TDLPaths.RepoRoot);
  var Baseline: string:= TPath.Combine(Repo, 'tests\extractor-version.baseline');
  var ModelPas: string:= TPath.Combine(Repo, 'src\core\DRagLint.Core.Model.pas');
  var Version: string:= '';
  var VM: TMatch:= TRegEx.Match(TFile.ReadAllText(ModelPas), 'DRAGLINT_EXTRACTOR_VERSION\s*=\s*''([^'']+)''', [roIgnoreCase]);
  FRec.Add('DRAGLINT_EXTRACTOR_VERSION is declared', VM.Success, ModelPas);
  if VM.Success then
    Version:= VM.Groups[1].Value;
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
    FRec.Add('no hashed unit uses a unit excluded as not-extraction', ExclUsers = '', ExclUsers + '  -- remove it from the not-extraction list');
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
    FRec.Add('every storage emit routine resolves to real source', EmitMissing = '', EmitMissing);
    var Unlisted: string:= '';
    for var R: TRoutine in StorageRoutines do
      if TRegEx.IsMatch(R.Name, '^(Upsert|Put|Insert|Write)', [roIgnoreCase]) and not InArr(EmitRoutines, R.Name) and not InArr(NotEmit, R.Name) then
        Unlisted:= Unlisted + (if Unlisted = '' then '' else ', ') + R.Name;
    FRec.Add('no storage writer is outside the emit list', Unlisted = '', Unlisted + '  -- add to the emit list, or to not-emit with a reason');
    FRec.Add('the extraction surface is non-empty', Rel.Count > 5, IntToStr(Rel.Count) + ' file(s)');  // dl:ok magic-literal@36fa -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    FRec.Add('the surface holds Storage.FileMembership.pas (StrsTrim decides stored TEXT)', Rel.Contains('src\storage\DRagLint.Storage.FileMembership.pas'));
    FRec.Add('the surface holds Storage.Schema.pas (the DDL of every stored table)', Rel.Contains('src\storage\DRagLint.Storage.Schema.pas'));
    var Consts: TList<string>:= ConstSpans(TPath.Combine(Repo, StoragePas));
    try
      var ConstNames: string:= '';
      for var C: string in Consts do
        ConstNames:= ConstNames + C.Substring(0, C.IndexOf(#10)) + ',';
      FRec.Add('the column-list constants are hashed (*_COLS / *_PARAMS by declaration span)', ConstNames.Contains('EXT_SE_COLS,') and ConstNames.Contains('SYMBOL_FACTS_BASE_COLS,'),
        IntToStr(Consts.Count) + ' constant(s)');
      // ---- the digest under every candidate order
      var Digests: TArray<string>:= nil;
      for var Mode: Integer:= 0 to ModeCount - 1 do
      begin
        GMode:= Mode;
        var SortedRel: TList<string>:= TList<string>.Create;
        var SortedEmit: TList<string>:= TList<string>.Create;
        var SortedConst: TList<string>:= TList<string>.Create;
        try
          SortedRel.AddRange(Rel);
          SortMode(SortedRel);
          for var N: string in EmitRoutines do
            SortedEmit.Add(N);
          SortMode(SortedEmit);
          SortedConst.AddRange(Consts);
          SortMode(SortedConst);
          var Sha: THashSHA2:= THashSHA2.Create;
          for var Rp: string in SortedRel do
          begin
            var Full: string:= TPath.Combine(Repo, Rp);
            var Code: string:= (if CodeCache.ContainsKey(Full) then CodeCache[Full] else CodeOnly(TFile.ReadAllText(Full, TEncoding.UTF8)));
            Sha.Update(TEncoding.ASCII.GetBytes(Rp));
            Sha.Update(TEncoding.ASCII.GetBytes(Code));
          end;
          for var N: string in SortedEmit do
            for var R: TRoutine in StorageRoutines do
              if SameText(R.Name, N) then
                Sha.Update(TEncoding.ASCII.GetBytes(StoragePas + '::' + N + #10 + CodeOnly(R.Text)));
          for var C: string in SortedConst do
            Sha.Update(TEncoding.ASCII.GetBytes(StoragePas + '::const::' + C));
          Digests:= Digests + [Sha.HashAsString.ToLower];
        finally
          SortedConst.Free;
          SortedEmit.Free;
          SortedRel.Free;
        end;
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
        FRec.Add('baseline carries exactly ONE active line', Active.Count = 1, IntToStr(Active.Count) + ' found -- an appended line silently disarms this guard');
        FRec.Add('baseline carries at most ONE DEFER-UNTIL line', Defer.Count <= 1, IntToStr(Defer.Count) + ' found -- only the first is read, so a second is a silent no-op');
        var Verdict: Boolean:= False;
        var Detail: string:= '';
        if Active.Count = 1 then
        begin
          var Stored: string:= Active[0].Trim;
          var Bar: Integer:= Stored.IndexOf('|');
          var Sv: string:= (if Bar >= 0 then Stored.Substring(0, Bar) else Stored);
          var Sh: string:= (if Bar >= 0 then Stored.Substring(Bar + 1) else '');
          var Match: Boolean:= False;
          for var D: string in Digests do
            if D = Sh then
              Match:= True;
          if Match then
          begin
            Verdict:= True;
            Detail:= 'extraction surface unchanged, version=' + Version;
          end
          else if Sv <> Version then
          begin
            Verdict:= True;
            Detail:= 'extraction changed AND the version was bumped: ' + Sv + ' -> ' + Version;
          end
          else
          begin
            Detail:= 'extraction changed but DRAGLINT_EXTRACTOR_VERSION did NOT: still ''' + Version + ''' -- bump it, or every existing index keeps STALE parses silently; baseline hash ' + Sh +
              ' candidates ' + string.Join(' ', Digests);
            if Defer.Count >= 1 then
            begin
              var Parts: TArray<string>:= Defer[0].Trim.Split(['|'], 4);  // dl:ok magic-literal@c743 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
              var DDate: TDateTime;
              var Parsed: Boolean:= (Length(Parts) >= 3) and TryStrToDate(Parts[1].Trim, DDate, TFormatSettings.Invariant);  // dl:ok magic-literal@c011 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
              var DHash: string:= (if Length(Parts) >= 3 then Parts[2].Trim else '');  // dl:ok magic-literal@019e -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
              var DMatch: Boolean:= False;
              for var D: string in Digests do
                if D = DHash then
                  DMatch:= True;
              if Parsed and DMatch and (Trunc(Now) <= Trunc(DDate)) then
              begin
                Verdict:= True;
                Detail:= 'extraction changed; bump DEFERRED until ' + Parts[1].Trim;
              end;
            end;
          end;
        end;
        FRec.Add('baseline verdict: extraction surface unchanged, or changed AND bumped, or DEFERRED', Verdict, Detail);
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
    FRec.Add('the fingerprint uses the EXTRACTOR version', TRegEx.IsMatch(FpBlock, 'DRAGLINT_EXTRACTOR_VERSION', [roIgnoreCase]), 'if this regresses to VERSION, every release re-parses everything again');
    var FpCode: string:= TRegEx.Replace(FpBlock, '(?s)\{.*?\}|//[^\n]*', '');
    FRec.Add('the fingerprint block was found', Length(FpBlock) > 0, 'IndexerFingerprint not located in DRagLint.CLI.pas');  // dl:ok length-zero-compare@5a55 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    FRec.Add('the fingerprint does NOT use the product version', (Length(FpBlock) > 0) and not TRegEx.IsMatch(FpCode, '\bDRAGLINT_VERSION\b', [roIgnoreCase]),  // dl:ok length-zero-compare@348b -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
      'a fingerprint carrying DRAGLINT_VERSION re-parses every index on every release');
  finally
    Rel.Free;
    CodeCache.Free;
    Files.Free;
  end;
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

end.
