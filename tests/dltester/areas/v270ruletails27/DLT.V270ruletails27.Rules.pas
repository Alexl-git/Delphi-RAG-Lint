unit DLT.V270ruletails27.Rules;

/// <summary>2.7 lane RULETAILS27: createprocess-unquoted-path, sql-injection-concat, object-leak and speculative-generality
/// report exactly the lines their fixture units mark.</summary>
/// <remarks>tests\lint-project\ruletails27 is indexed into a new work folder and linted with lint-all --rule. A line marked
/// // HIT must carry the rule, every other line must not, so each test holds the exemption and its counter-examples.
/// Category v270ruletails27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the four rules.</summary>
  [TestFixture]
  [Category('v270ruletails27')]
  TDLTV270RuleTailsTest = class
  public
    /// <summary>createprocess-unquoted-path is silent for a variable that holds a command line, ComSpec, an 8.3 path and a
    /// quoted path in a variable; it still reports a program variable (Cmd + ' ' + Params too) and another environment
    /// variable.</summary>
    [Test]
    procedure CommandLineStarts;
    /// <summary>sql-injection-concat is silent for a parameter of an implementation-section routine when every call passes
    /// constant text; an interface routine, one unproven call, an address taken, a written parameter and a routine nobody
    /// calls are reported.</summary>
    [Test]
    procedure SqlCallersOfPrivateRoutine;
    /// <summary>object-leak reports a lost object whose class names an ancestor in this unit; a TThread heir and a
    /// TInterfacedObject heir stay silent.</summary>
    [Test]
    procedure LostObjectWithAncestorInUnit;
    /// <summary>speculative-generality is silent for an exception base that is raised or caught, a reference-counted handle
    /// in use and a used interface whose implementor has heirs; a plain base, an exception base or interface nothing names,
    /// one with no reference count and one implemented in another unit are reported.</summary>
    [Test]
    procedure SingleHeirExemptions;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\lint-project\ruletails27';
  HIT_MARK = '// HIT';
  SHOWN_CHARS = 200;
/// <summary>The finding lines of pRule in unit pUnit of a lint-all --json answer (a bare array), as a sorted comma list.</summary>
function FindingLines(const pJson, pRule, pUnit: string): string;  // dl:ok duplicate-code@56e3 -- REVIEWED 2026-12-24 RULETAILS27: fixture set-up of one test area; areas share no code but the common units
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith(pUnit + '.pas', True) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
      Lines.Sort;
      var Parts: TList<string>:= TList<string>.Create;
      try
        for var L: Integer in Lines do Parts.Add(IntToStr(L));
        Result:= string.Join(',', Parts.ToArray);
      finally
        Parts.Free;
      end;
    finally
      Lines.Free;
    end;
  finally
    Doc.Free;
  end;
end;

/// <summary>The line numbers of the HIT marks of a fixture unit, as a comma list.</summary>
function HitLines(const pFixture, pUnit: string): string;
begin
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(pFixture + '\' + pUnit + '.pas'));  // dl:ok taint-path-traversal@9923 -- REVIEWED 2026-12-24 RULETAILS27: the path is a fixture of this repository, read only
  var Hits: TArray<string>:= nil;
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(HIT_MARK) then Hits:= Hits + [IntToStr(I + 1)];
  Result:= string.Join(',', Hits);
  Assert.IsTrue(Result <> '', 'fixture has HIT marks');
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all; pRule <> '' adds --rule pRule.</summary>
function LintFixture(const pWork, pFixture, pRule: string): string;  // dl:ok duplicate-code@5345 -- REVIEWED 2026-12-24 RULETAILS27: fixture set-up of one test area; areas share no code but the common units
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo(pFixture), Src);
  var Cfg: string:= TPath.Combine(pWork, 'empty.json');
  TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'm.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db], pWork);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg, '--rules-dir', TDLPaths.Repo('rules')];
  if pRule <> '' then Args:= Args + ['--rule', pRule];
  Result:= TDLEngine.Run(Args, pWork).StdOut;
end;

/// <summary>Asserts that pRule reports exactly the HIT lines of pUnit.</summary>
procedure CheckHitLines(const pRule, pUnit: string);
begin
  var Work: string:= TDLWorkDir.New('v270ruletails27');
  try
    Assert.AreEqual(HitLines(FIXTURE, pUnit), FindingLines(LintFixture(Work, FIXTURE, pRule), pRule, pUnit),
      pRule + ': finding lines vs HIT lines of ' + pUnit);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: createprocess-unquoted-path
procedure TDLTV270RuleTailsTest.CommandLineStarts;
begin
  CheckHitLines('createprocess-unquoted-path', 'uRtCmd');
end;

// positive-control: sql-injection-concat
procedure TDLTV270RuleTailsTest.SqlCallersOfPrivateRoutine;
begin
  CheckHitLines('sql-injection-concat', 'uRtSql');
end;

// positive-control: object-leak
procedure TDLTV270RuleTailsTest.LostObjectWithAncestorInUnit;
begin
  CheckHitLines('object-leak', 'uRtLeak');
end;

// positive-control: speculative-generality
procedure TDLTV270RuleTailsTest.SingleHeirExemptions;
begin
  CheckHitLines('speculative-generality', 'uRtSpec');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270RuleTailsTest);

end.
