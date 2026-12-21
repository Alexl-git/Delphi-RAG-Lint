unit DLT.T5as4.FixableCatalog;

/// <summary>Twin of run_fixable_catalog.ps1: `rules --json` marks the autofixable rules fixable=true (25 named ones, cyclomatic-complexity fixable=false, uppercase-compare-always-false severity=error) and the set equals tests\autofix\fixable-ids.txt.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (ids c01..c28: c01..c20 fixable=true in the runner's order, c21 the severity, c22 unused-local, c23 cyclomatic-complexity=false, c24 local-field-prefix, c25 raise-bare-exception, c26 nothing listed is missing, c27 no fixable rule is unlisted, c28 no duplicate ids). The engine is spawned (TT4.RulesJson, the engine's own rules). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_fixable_catalog.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4FixableCatalogTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Reads the rules catalogue and fixable-ids.txt once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('self-assignment fixable=true', 'c01')]
    [TestCase('redundant-parentheses fixable=true', 'c02')]
    [TestCase('redundant-cast fixable=true', 'c03')]
    [TestCase('redundant-not-not fixable=true', 'c04')]
    [TestCase('redundant-as-tobject fixable=true', 'c05')]
    [TestCase('boolean-comparison-true fixable=true', 'c06')]
    [TestCase('reserved-word-casing fixable=true', 'c07')]
    [TestCase('redundant-assigned-free fixable=true', 'c08')]
    [TestCase('off-by-one-count fixable=true', 'c09')]
    [TestCase('doc-drift fixable=true', 'c10')]
    [TestCase('missing-doc fixable=true', 'c11')]
    [TestCase('method-pascalcase fixable=true', 'c12')]
    [TestCase('local-var-casing fixable=true', 'c13')]
    [TestCase('const-casing fixable=true', 'c14')]
    [TestCase('field-name-prefix fixable=true', 'c15')]
    [TestCase('param-name-prefix fixable=true', 'c16')]
    [TestCase('type-name-prefix fixable=true', 'c17')]
    [TestCase('nil-comparison fixable=true', 'c18')]
    [TestCase('uppercase-compare fixable=true', 'c19')]
    [TestCase('uppercase-compare-always-false fixable=true', 'c20')]
    [TestCase('uppercase-compare-always-false severity=error', 'c21')]
    [TestCase('unused-local fixable=true', 'c22')]
    [TestCase('cyclomatic-complexity fixable=false', 'c23')]
    [TestCase('local-field-prefix fixable=true', 'c24')]
    [TestCase('raise-bare-exception fixable=true', 'c25')]
    [TestCase('every id in fixable-ids.txt is fixable', 'c26')]
    [TestCase('no fixable rule is absent from fixable-ids.txt', 'c27')]
    [TestCase('fixable-ids.txt has no duplicate ids', 'c28')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T5as4.Common;

const
  FIXABLE_LIST: array[1..20] of string = (
    'self-assignment',
    'redundant-parentheses',
    'redundant-cast',
    'redundant-not-not',
    'redundant-as-tobject',
    'boolean-comparison-true',
    'reserved-word-casing',
    'redundant-assigned-free',
    'off-by-one-count',
    'doc-drift',
    'missing-doc',
    'method-pascalcase',
    'local-var-casing',
    'const-casing',
    'field-name-prefix',
    'param-name-prefix',
    'type-name-prefix',
    'nil-comparison',
    'uppercase-compare',
    'uppercase-compare-always-false');
  ID_SEVERITY = 'uppercase-compare-always-false';
  ID_UNUSED_LOCAL = 'unused-local';
  ID_CYCLOMATIC = 'cyclomatic-complexity';
  ID_LOCAL_FIELD = 'local-field-prefix';
  ID_RAISE_BARE = 'raise-bare-exception';
  IDS_FILE = 'tests\autofix\fixable-ids.txt';

procedure TDLT5as4FixableCatalogTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: TJSONObject:= TT4.RulesJson('');
  try
    for var I: Integer:= 1 to High(FIXABLE_LIST) do
      FRec.Add(Format('c%.2d', [I]), TT4.FlagIs(TT4.RuleOf(Root, FIXABLE_LIST[I]), 'fixable', True), FIXABLE_LIST[I]);
    FRec.Add('c21', TT4.Str(TT4.RuleOf(Root, ID_SEVERITY), 'default_severity') = 'error');
    FRec.Add('c22', TT4.FlagIs(TT4.RuleOf(Root, ID_UNUSED_LOCAL), 'fixable', True));
    FRec.Add('c23', TT4.FlagIs(TT4.RuleOf(Root, ID_CYCLOMATIC), 'fixable', False));
    FRec.Add('c24', TT4.FlagIs(TT4.RuleOf(Root, ID_LOCAL_FIELD), 'fixable', True));
    FRec.Add('c25', TT4.FlagIs(TT4.RuleOf(Root, ID_RAISE_BARE), 'fixable', True));
    var Want: TList<string>:= TList<string>.Create;
    var Got: TList<string>:= TList<string>.Create;
    var Uniq: TList<string>:= TList<string>.Create;
    try
      for var Ln: string in TFile.ReadAllLines(TDLPaths.Repo(IDS_FILE), TEncoding.ANSI) do
      begin
        var T: string:= Ln.Trim;
        if (T <> '') and not T.StartsWith('#') then
          Want.Add(T);
      end;
      var Arr: TJSONArray:= Root.GetValue('rules') as TJSONArray;
      if Arr <> nil then
        for var V: TJSONValue in Arr do
          if TT4.FlagIs(V as TJSONObject, 'fixable', True) then
            Got.Add(V.GetValue<string>('id', ''));
      var Missing: string:= '';
      for var W: string in Want do
        if not Got.Contains(W) then
          Missing:= Missing + (if Missing = '' then '' else ', ') + W;
      var Extra: string:= '';
      for var G: string in Got do
        if not Want.Contains(G) then
          Extra:= Extra + (if Extra = '' then '' else ', ') + G;
      for var W: string in Want do
        if not Uniq.Contains(W) then
          Uniq.Add(W);
      FRec.Add('c26', Missing = '', 'missing: ' + Missing);
      FRec.Add('c27', Extra = '', 'extra: ' + Extra);
      FRec.Add('c28', Uniq.Count = Want.Count);
    finally
      Uniq.Free;
      Got.Free;
      Want.Free;
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLT5as4FixableCatalogTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4FixableCatalogTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4FixableCatalogTest);

end.
