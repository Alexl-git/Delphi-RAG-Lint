unit DLT.V270newrule27c.Rules;

/// <summary>The four 2.7 rules nil-then-used, property-reads-other-field, bare-free-in-finally and member-hides-ancestor-member.</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs with an empty config.
/// A line marked // HIT must carry the rule; every other line must not. The unmarked lines are the negative controls: Free, a class
/// method, a helper member and a method that tests Self on a nil reference; accessors that are methods; Free inside a with;
/// private members of another unit, reintroduce, overload, typed views and interface methods. Category v270newrule27c.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and default state of the four rules.</summary>
  [TestFixture]
  [Category('v270newrule27c')]
  TDLTV270NewRule27CTest = class
  public
    /// <summary>nil-then-used reports exactly the HIT lines of uNilUsed.</summary>
    [Test]
    procedure NilThenUsedHitLinesOnly;
    /// <summary>property-reads-other-field reports exactly the HIT lines of uPropFields.</summary>
    [Test]
    procedure PropertyFieldsHitLinesOnly;
    /// <summary>bare-free-in-finally reports exactly the HIT lines of uBareFree.</summary>
    [Test]
    procedure BareFreeHitLinesOnly;
    /// <summary>member-hides-ancestor-member reports exactly the HIT lines of uMemberHides.</summary>
    [Test]
    procedure MemberHidesHitLinesOnly;
    /// <summary>All four are OFF by default: lint-all without --rule reports none of the HIT lines.</summary>
    [Test]
    procedure DefaultState;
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
  AREA        = 'v270newrule27c';
  RULE_NIL    = 'nil-then-used';
  RULE_PROP   = 'property-reads-other-field';
  RULE_FREE   = 'bare-free-in-finally';
  RULE_HIDES  = 'member-hides-ancestor-member';
  FIX_NIL     = 'tests\lint-project\nilused';
  FIX_PROP    = 'tests\lint-project\propfields';
  FIX_FREE    = 'tests\lint-project\barefree';
  FIX_HIDES   = 'tests\lint-project\memberhides';
  UNIT_NIL    = 'uNilUsed';
  UNIT_PROP   = 'uPropFields';
  UNIT_FREE   = 'uBareFree';
  UNIT_HIDES  = 'uMemberHides';
  HIT_MARK    = '// HIT';
  SHOWN_CHARS = 200;
/// <summary>The numbers of pLines as strings.</summary>
function ToStrings(pLines: TList<Integer>): TArray<string>;
begin
  SetLength(Result, pLines.Count);
  for var I: Integer:= 0 to pLines.Count - 1 do Result[I]:= IntToStr(pLines[I]);
end;

/// <summary>The finding lines of pRule in unit pUnit of a lint-all --json answer (a bare array), as a sorted comma list.</summary>
function FindingLines(const pJson, pRule, pUnit: string): string;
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
      Result:= string.Join(',', ToStrings(Lines));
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
  var Marks: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(pFixture + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(HIT_MARK) then Marks:= Marks + [IntToStr(I + 1)];
  Result:= string.Join(',', Marks);
  Assert.IsTrue(Result <> '', 'fixture has HIT marks');
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all; pRule <> '' adds --rule pRule.</summary>
function LintFixture(const pWork, pFixture, pRule: string): string;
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

/// <summary>The finding lines of pRule must be the HIT lines of pUnit; pNamed False leaves out --rule.</summary>
procedure CheckLines(const pFixture, pUnit, pRule, pExpected: string; pNamed: Boolean);
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    Assert.AreEqual(pExpected, FindingLines(LintFixture(Work, pFixture, if pNamed then pRule else ''), pRule, pUnit), pRule + ': finding lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: nil-then-used
procedure TDLTV270NewRule27CTest.NilThenUsedHitLinesOnly;
begin
  CheckLines(FIX_NIL, UNIT_NIL, RULE_NIL, HitLines(FIX_NIL, UNIT_NIL), True);
end;

// positive-control: property-reads-other-field
procedure TDLTV270NewRule27CTest.PropertyFieldsHitLinesOnly;
begin
  CheckLines(FIX_PROP, UNIT_PROP, RULE_PROP, HitLines(FIX_PROP, UNIT_PROP), True);
end;

// positive-control: bare-free-in-finally
procedure TDLTV270NewRule27CTest.BareFreeHitLinesOnly;
begin
  CheckLines(FIX_FREE, UNIT_FREE, RULE_FREE, HitLines(FIX_FREE, UNIT_FREE), True);
end;

// positive-control: member-hides-ancestor-member
procedure TDLTV270NewRule27CTest.MemberHidesHitLinesOnly;
begin
  CheckLines(FIX_HIDES, UNIT_HIDES, RULE_HIDES, HitLines(FIX_HIDES, UNIT_HIDES), True);
end;

procedure TDLTV270NewRule27CTest.DefaultState;
begin
  CheckLines(FIX_NIL, UNIT_NIL, RULE_NIL, '', False);
  CheckLines(FIX_PROP, UNIT_PROP, RULE_PROP, '', False);
  CheckLines(FIX_FREE, UNIT_FREE, RULE_FREE, '', False);
  CheckLines(FIX_HIDES, UNIT_HIDES, RULE_HIDES, '', False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270NewRule27CTest);

end.
