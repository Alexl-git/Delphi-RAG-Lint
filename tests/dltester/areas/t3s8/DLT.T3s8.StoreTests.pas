unit DLT.T3s8.StoreTests;

/// <summary>Twin of tests\lint-store\run_store_tests.ps1: the TDD harness for STORE-BACKED drag-lint rules. Each case directory under tests\lint-store (one with an expected.txt) is INDEXED into a throwaway SQLite store and the store-bearing check path is run against it (`check-ast FILE --db --format json` per .pas of the case, or one `lint-all --db --json` when the case's case.json says mode lint-all, with the case's config.json when it has one); every directive of expected.txt must hold: `rule file:line` / `rule line` (a finding MUST be there), `!rule file:line` / `!rule file` / `!rule` (it must NOT), `none` (zero findings of any rule).</summary>
/// <remarks>One test per case directory (the runner has no Check lines; it prints one PASS / FAIL per case): 17 cases today, enumerated from the repo when the unit initialises, so a new case becomes a new test. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, stdout only as the runner discards stderr). The runner copies rules\ next to the exe first; the lane engine already carries the same rules (identical to the repo's rules folder) and a twin must never write into the engine folder, so that staging is not twinned. The case folders are indexed in place (read-only, as the runner does), the stores live in the scratch folder under the run root. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_store_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8StoreTestsTest = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per case directory of tests\lint-store.</summary>
    /// <param name="pId">Case directory name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StoreCase(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common;

const
  STORE_REL = 'tests\lint-store';

type
  /// <summary>One finding tagged with its owning .pas basename.</summary>
  TFind = record
    Rule: string;
    Line: Integer;
    FileName: string;
  end;

/// <summary>The case directories that have an expected.txt (the runner's `continue` skips the rest), sorted by name.</summary>
function CaseNames: TArray<string>;
begin
  Result:= nil;
  try
    for var D: string in TDirectory.GetDirectories(TDLPaths.Repo(STORE_REL)) do
      if TFile.Exists(TPath.Combine(D, 'expected.txt')) then
        Result:= Result + [TPath.GetFileName(D)];
    TArray.Sort<string>(Result);
  except
    on Exception do
      Result:= nil;
  end;
end;

/// <summary>The runner's Parse-Findings: slice from the first '[' of stdout and read rule, start_line and file_path / file.</summary>
function ParseFindings(const pStdOut, pFallbackFile: string; pTagFromPath: Boolean): TArray<TFind>;
begin
  Result:= nil;
  var B: Integer:= pStdOut.IndexOf('[');
  if B < 0 then
    Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  try
    if Doc is TJSONArray then
      for var E: TJSONValue in TJSONArray(Doc) do
      begin
        var F: TFind:= Default(TFind);
        var Path: string;
        E.TryGetValue<string>('rule', F.Rule);
        E.TryGetValue<Integer>('start_line', F.Line);
        if not E.TryGetValue<string>('file_path', Path) then
          E.TryGetValue<string>('file', Path);
        F.FileName:= (if pTagFromPath then (if Path <> '' then TPath.GetFileName(Path) else '') else pFallbackFile);
        Result:= Result + [F];
      end;
  finally
    Doc.Free;
  end;
end;

/// <summary>Whether a set of keys holds an entry.</summary>
function Seen(pKeys: TDictionary<string, Boolean>; const pKey: string): Boolean;
begin
  Result:= pKeys.ContainsKey(pKey);
end;

/// <summary>The runner's directive evaluation: the problems of one case.</summary>
function Problems(const pExpected: TArray<string>; const pFinds: TArray<TFind>; const pOnlyFile: string): TArray<string>;
begin
  Result:= nil;
  var Triples: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Rules: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var RuleFile: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Actual: string:= '';
    for var F: TFind in pFinds do
    begin
      Triples.AddOrSetValue(Format('%s:%s:%d', [F.Rule, F.FileName, F.Line]), True);
      Rules.AddOrSetValue(F.Rule, True);
      RuleFile.AddOrSetValue(F.Rule + ':' + F.FileName, True);
      Actual:= Actual + (if Actual = '' then '' else ', ') + Format('%s:%s:%d', [F.Rule, F.FileName, F.Line]);
    end;
    for var D: string in pExpected do
    begin
      var T: string:= Trim(D);
      if (T = '') or T.StartsWith('#') then
        Continue;
      if T = 'none' then
      begin
        if Length(pFinds) > 0 then
          Result:= Result + [Format('expected NO findings, got %d: %s', [Length(pFinds), Actual])];
        Continue;
      end;
      var Absent: Boolean:= T.StartsWith('!');
      if Absent then
        T:= Trim(T.Substring(1));
      var Parts: TArray<string>:= TRegEx.Split(T, '\s+');
      var Rid: string:= Parts[0];
      var Loc: string:= (if Length(Parts) >= 2 then Parts[1] else '');
      var File_: string:= '';
      var Line: string:= '';
      var M: TMatch:= TRegEx.Match(Loc, '^(.+\.pas):(\d+)$');
      if M.Success then
      begin
        File_:= M.Groups[1].Value;
        Line:= M.Groups[2].Value;
      end
      else if TRegEx.IsMatch(Loc, '^\d+$') then
      begin
        File_:= pOnlyFile;
        Line:= Loc;
      end
      else if Loc <> '' then
        File_:= Loc;
      if Absent then
      begin
        if Line <> '' then
        begin
          if Seen(Triples, Format('%s:%s:%s', [Rid, File_, Line])) then
            Result:= Result + [Format('rule ''%s'' should NOT fire at %s:%s but did', [Rid, File_, Line])];
        end
        else if File_ <> '' then
        begin
          if Seen(RuleFile, Rid + ':' + File_) then
            Result:= Result + [Format('rule ''%s'' should NOT fire in %s but did', [Rid, File_])];
        end
        else if Seen(Rules, Rid) then
          Result:= Result + [Format('rule ''%s'' should NOT fire but did', [Rid])];
      end
      else
      begin
        if Line = '' then
        begin
          Result:= Result + [Format('bad directive (need file:line): ''%s''', [D])];
          Continue;
        end;
        if not Seen(Triples, Format('%s:%s:%s', [Rid, File_, Line])) then
          Result:= Result + [Format('missing expected ''%s'' at %s:%s', [Rid, File_, Line])];
      end;
    end;
    if (Length(Result) > 0) and (Actual = '') then
      Actual:= '(none)';
    if Length(Result) > 0 then
      Result:= Result + ['actual: ' + Actual];
  finally
    RuleFile.Free;
    Rules.Free;
    Triples.Free;
  end;
end;

procedure TDLT3s8StoreTestsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('t3s8store');
end;

procedure TDLT3s8StoreTestsTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLT3s8StoreTestsTest.T1StoreCase(const pId: string);
begin
  var CaseDir: string:= TDLPaths.Repo(STORE_REL + '\' + pId);
  var CfgFile: string:= TPath.Combine(CaseDir, 'config.json');
  var CaseFile: string:= TPath.Combine(CaseDir, 'case.json');
  var Mode: string:= 'check-ast';
  var Subject: string:= '';
  if TFile.Exists(CaseFile) then
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(CaseFile));
    try
      if J <> nil then
      begin
        var S: string;
        if J.TryGetValue<string>('mode', S) and (S <> '') then
          Mode:= S;
        if J.TryGetValue<string>('subject', S) and (S <> '') then
          Subject:= S;
      end;
    finally
      J.Free;
    end;
  end;

  // index the case dir into a throwaway store
  var Db: string:= FFx.P('lintstore_' + pId + '.sqlite');
  TT3.Go(FFx, ['index', CaseDir, '--db', Db]);

  // collect findings, each tagged with its owning .pas basename
  var Finds: TArray<TFind>:= nil;
  var PasFiles: TArray<string>:= nil;
  for var F: string in TDirectory.GetFiles(CaseDir, '*.pas') do
    PasFiles:= PasFiles + [F];
  TArray.Sort<string>(PasFiles);
  if Mode = 'lint-all' then
  begin
    var A: TArray<string>:= ['lint-all', '--db', Db, '--json'];
    if TFile.Exists(CfgFile) then
      A:= A + ['--config', CfgFile];
    Finds:= ParseFindings(TT3.Go(FFx, A).StdOut, '', True);
  end
  else
    for var Pas: string in PasFiles do
    begin
      if (Subject <> '') and not SameText(TPath.GetFileName(Pas), Subject) then
        Continue;
      var A: TArray<string>:= ['check-ast', Pas, '--db', Db, '--format', 'json'];
      if TFile.Exists(CfgFile) then
        A:= A + ['--config', CfgFile];
      Finds:= Finds + ParseFindings(TT3.Go(FFx, A).StdOut, TPath.GetFileName(Pas), False);
    end;

  // single-subject shorthand: if exactly one .pas was checked, allow "<rule> <line>"
  var OnlyFile: string:= '';
  if Subject <> '' then
    OnlyFile:= Subject
  else if Length(PasFiles) = 1 then
    OnlyFile:= TPath.GetFileName(PasFiles[0]);
  var Probs: TArray<string>:= Problems(TFile.ReadAllLines(TPath.Combine(CaseDir, 'expected.txt')), Finds, OnlyFile);
  Assert.IsTrue(Length(Probs) = 0, 'store case ' + pId + ': ' + string.Join(' | ', Probs));
end;

initialization
  TC4Registry.Add('T1StoreCase', CaseNames);  // dl:ok heavy-initialization@0838 -- REVIEWED 2026-12-06 DTEST3: lists the case directories of tests\lint-store (read only) so each case registers as one test; any failure falls back to no tests, which the area count shows
  TDUnitX.RegisterTestFixture(TDLT3s8StoreTestsTest);

end.
