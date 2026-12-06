unit DLT.T3s8.LibraryAncestryRules;

/// <summary>Twin of run_library_ancestry_rules.ps1 (1.45 F1): the ancestry-dependent rules with a type whose ancestry is in the LIBRARY. On the fixture tests\lint-project\library-ancestry (a library folder indexed into lib.sqlite, a project folder indexed with --library-db lib.sqlite) `lint-all --library-db LIB` reports exactly the BOTH + LIB-ONLY marker lines, `lint-all --library-db none` exactly the BOTH + LIB-SILENT lines (the control: the drop needs the store), and `lint FILE --rule R --library-db LIB` the same as lint-all (a --rule run opens the store too); a named library that does not exist is refused, exit 2, naming the path.</summary>
/// <remarks>57 runner checks -> 57 tests, 1:1 (ids = the runner's Check names): 3 setup checks, 13 families x 4 (lint-all with the library, lint-all none, the two runs differ, lint FILE --rule) and the 2 refusal checks. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout only, the runner discards stderr; merged for the refusal). The library here is the FIXTURE library folder indexed into a scratch DB, never a library DB of the machine. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_ancestry_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8LibraryAncestryRulesTest = class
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
    procedure T1AncestryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  ENABLE_RULES = 'ui-access-in-thread-typed,default-encoding-io,interface-object-mixing';
  EXIT_REFUSED = 2;
  KIND_WITH = 0;
  KIND_NONE = 1;
  KIND_DIFF = 2;
  KIND_ONE = 3;
  FAM_FMT: array[0..3] of string = ('[%0:s] %1:s lint-all with library', '[%0:s] %1:s lint-all --library-db none (control)', '[%0:s] the two runs differ', '[%0:s] %1:s lint <file> --rule with library');
  ID_BUILT = 'both indexes built';
  ID_WITH_ANSWERED = 'lint-all with the library answered';
  ID_NONE_ANSWERED = 'lint-all with none answered';
  ID_REFUSE_EXIT = 'a named library that does not exist refuses (exit 2)';
  ID_REFUSE_NAMES = 'the refusal names the path';

type
  /// <summary>A family of the runner's table: marker tag and the rule it exercises.</summary>
  TFamily = record
    Fam: string;
    Rule: string;
  end;

/// <summary>One family row.</summary>
function Fm(const pFam, pRule: string): TFamily;
begin
  Result.Fam:= pFam;
  Result.Rule:= pRule;
end;

/// <summary>The runner's family -> rule table, in its order.</summary>
function Families: TArray<TFamily>;
begin
  Result:= [
    Fm('DS', 'dataset-open-without-close'), Fm('LOCK', 'wait-while-holding-lock'), Fm('THREAD', 'exception-escapes-thread'),
    Fm('NET', 'network-client-without-timeout'), Fm('ENC', 'default-encoding-io'), Fm('EXC', 'exception-constructed-but-not-raised'),
    Fm('SLEEP', 'sleep-in-vcl'), Fm('FBN', 'field-by-name-in-loop'), Fm('DDL', 'double-dictionary-lookup'),
    Fm('UBA', 'used-before-assignment'), Fm('UI', 'ui-access-in-thread-typed'), Fm('MIX', 'interface-object-mixing'),
    Fm('CTOR', 'constructor-call-on-instance')];
end;

/// <summary>Check id of one of the four per-family checks (kind KIND_WITH .. KIND_ONE).</summary>
function FamId(const pF: TFamily; pKind: Integer): string;
begin
  Result:= Format(FAM_FMT[pKind], [pF.Fam, pF.Rule]);
end;

/// <summary>The runner's Parse-Findings + Lines: the distinct start lines of the rule's findings on uLibUse, sorted, comma joined.</summary>
function LinesOfRule(const pStdOut, pRule: string): string;
begin
  Result:= '';
  var B: Integer:= pStdOut.IndexOf('[');
  if B < 0 then
    Exit;
  var Set_: TList<Integer>:= TList<Integer>.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  try
    if Doc is TJSONArray then
      for var E: TJSONValue in TJSONArray(Doc) do
      begin
        var Rule: string;
        var Path: string;
        var Line: Integer;
        if not (E.TryGetValue<string>('rule', Rule) and E.TryGetValue<string>('file_path', Path) and E.TryGetValue<Integer>('start_line', Line)) then
          Continue;
        if (Rule = pRule) and Path.Contains('uLibUse') and not Set_.Contains(Line) then
          Set_.Add(Line);
      end;
    Set_.Sort;
    for var L: Integer in Set_ do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
  finally
    Doc.Free;
    Set_.Free;
  end;
end;

/// <summary>Number of findings in a stdout (the runner's Parse-Findings count).</summary>
function FindingCount(const pStdOut: string): Integer;
begin
  Result:= 0;
  var B: Integer:= pStdOut.IndexOf('[');
  if B < 0 then
    Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  try
    if Doc is TJSONArray then
      Result:= TJSONArray(Doc).Count;
  finally
    Doc.Free;
  end;
end;

/// <summary>The runner's Markers: the sorted distinct 1-based lines of the unit that carry `// KIND-FAM` for any of the kinds.</summary>
function Markers(const pUnit, pFam: string; const pKinds: array of string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pUnit);
  var Found: TList<Integer>:= TList<Integer>.Create;
  try
    for var K: string in pKinds do
      for var I: Integer:= 0 to High(Lines) do
        if TRegEx.IsMatch(Lines[I], '// ' + TRegEx.Escape(K) + '-' + pFam + '\b', [roIgnoreCase]) and not Found.Contains(I + 1) then
          Found.Add(I + 1);
    Found.Sort;
    for var L: Integer in Found do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
  finally
    Found.Free;
  end;
end;

procedure TDLT3s8LibraryAncestryRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s8libanc');
  try
    var LibSrc: string:= Fx.P('lib');
    var PrjSrc: string:= Fx.P('proj');
    TDirectory.CreateDirectory(LibSrc);
    TDirectory.CreateDirectory(PrjSrc);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\lint-project\library-ancestry\lib'), '*.pas') do
      TFile.Copy(F, TPath.Combine(LibSrc, TPath.GetFileName(F)));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\lint-project\library-ancestry\proj'), '*.pas') do
      TFile.Copy(F, TPath.Combine(PrjSrc, TPath.GetFileName(F)));
    var Unit_: string:= TPath.Combine(PrjSrc, 'uLibUse.pas');
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('proj.sqlite');
    var Cfg: string:= Fx.P('empty.json');
    TFile.WriteAllText(Cfg, '{}');

    TT3.Go(Fx, ['index', LibSrc, '--db', Lib]);
    TT3.Go(Fx, ['index', PrjSrc, '--db', Db, '--library-db', Lib]);
    FRec.Add(ID_BUILT, TFile.Exists(Lib) and TFile.Exists(Db), '');

    var Head: TArray<string>:= ['lint-all'];
    var Common: TArray<string>:= Head + ['--db', Db, '--json', '--quiet', '--config', Cfg, '--enable', ENABLE_RULES];
    var WithLib: string:= TT3.Go(Fx, Common + ['--library-db', Lib]).StdOut;
    var NoLib: string:= TT3.Go(Fx, Common + ['--library-db', 'none']).StdOut;
    FRec.Add(ID_WITH_ANSWERED, FindingCount(WithLib) > 0, 'no findings at all');
    FRec.Add(ID_NONE_ANSWERED, FindingCount(NoLib) > 0, 'no findings at all');

    for var F: TFamily in Families do
    begin
      var WantWith: string:= Markers(Unit_, F.Fam, ['BOTH', 'LIB-ONLY']);
      var WantNone: string:= Markers(Unit_, F.Fam, ['BOTH', 'LIB-SILENT']);
      var GotWith: string:= LinesOfRule(WithLib, F.Rule);
      var GotNone: string:= LinesOfRule(NoLib, F.Rule);
      FRec.Add(FamId(F, KIND_WITH), GotWith = WantWith, Format('want [%s] got [%s]', [WantWith, GotWith]));
      FRec.Add(FamId(F, KIND_NONE), GotNone = WantNone, Format('want [%s] got [%s]', [WantNone, GotNone]));
      FRec.Add(FamId(F, KIND_DIFF), WantWith <> WantNone, 'fixture proves nothing');
      var One: string:= TT3.Go(Fx, ['lint', Unit_, '--db', Db, '--json', '--quiet', '--config', Cfg, '--library-db', Lib, '--rule', F.Rule, '--enable', ENABLE_RULES]).StdOut;
      var GotOne: string:= LinesOfRule(One, F.Rule);
      FRec.Add(FamId(F, KIND_ONE), GotOne = WantWith, Format('want [%s] got [%s]', [WantWith, GotOne]));
    end;

    // The flag: a named library that is missing refuses.
    var Missing: string:= Fx.P('no-such-library.sqlite');
    var Res: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', Missing, '--json', '--quiet', '--config', Cfg]);
    FRec.Add(ID_REFUSE_EXIT, Res.ExitCode = EXIT_REFUSED, 'exit ' + IntToStr(Res.ExitCode));
    FRec.Add(ID_REFUSE_NAMES, Res.Both.Contains('no-such-library'), Res.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s8LibraryAncestryRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8LibraryAncestryRulesTest.T1AncestryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The 57 check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [ID_BUILT, ID_WITH_ANSWERED, ID_NONE_ANSWERED];
  for var F: TFamily in Families do
    Result:= Result + [FamId(F, KIND_WITH), FamId(F, KIND_NONE), FamId(F, KIND_DIFF), FamId(F, KIND_ONE)];
  Result:= Result + [ID_REFUSE_EXIT, ID_REFUSE_NAMES];
end;

initialization
  TC4Registry.Add('T1AncestryCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT3s8LibraryAncestryRulesTest);

end.
