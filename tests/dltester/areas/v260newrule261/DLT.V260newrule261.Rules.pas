unit DLT.V260newrule261.Rules;

/// <summary>bare-reraise-outside-handler and equals-overload-not-override (2.6 NEWRULE26-1, both default OFF).</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs with an empty config.
/// A line marked // HIT must carry the rule; every other line must not (the negative controls: a raise inside an except
/// list, an `on E: X do` body or its else part, a nested if; Equals(TObject) with and without the typed overload, an
/// IEquatable class, a two-parameter Equals, a record). Category v260newrule261.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and default state of the two rules.</summary>
  [TestFixture]
  [Category('v260newrule261')]
  TDLTV260NewRule261Test = class
  public
    /// <summary>bare-reraise-outside-handler reports exactly the HIT lines of uBareReraise.</summary>
    [Test]
    procedure BareReraiseHitLinesOnly;
    /// <summary>equals-overload-not-override reports exactly the HIT lines of uEqualsOverload.</summary>
    [Test]
    procedure EqualsOverloadHitLinesOnly;
    /// <summary>lint-all without --rule reports neither rule (both ship OFF).</summary>
    [Test]
    procedure BothOffByDefault;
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
  RULE_RERAISE = 'bare-reraise-outside-handler';
  RULE_EQUALS  = 'equals-overload-not-override';
  FIX_RERAISE  = 'tests\lint-project\barereraise';
  FIX_EQUALS   = 'tests\lint-project\equalsoverload';
  UNIT_RERAISE = 'uBareReraise';
  UNIT_EQUALS  = 'uEqualsOverload';
  HIT_MARK     = '// HIT';
  SHOWN_CHARS  = 200;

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

// positive-control: bare-reraise-outside-handler
procedure TDLTV260NewRule261Test.BareReraiseHitLinesOnly;
begin
  var Work: string:= TDLWorkDir.New('v260newrule261');
  try
    Assert.AreEqual(HitLines(FIX_RERAISE, UNIT_RERAISE), FindingLines(LintFixture(Work, FIX_RERAISE, RULE_RERAISE), RULE_RERAISE, UNIT_RERAISE),
      RULE_RERAISE + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: equals-overload-not-override
procedure TDLTV260NewRule261Test.EqualsOverloadHitLinesOnly;
begin
  var Work: string:= TDLWorkDir.New('v260newrule261');
  try
    Assert.AreEqual(HitLines(FIX_EQUALS, UNIT_EQUALS), FindingLines(LintFixture(Work, FIX_EQUALS, RULE_EQUALS), RULE_EQUALS, UNIT_EQUALS),
      RULE_EQUALS + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV260NewRule261Test.BothOffByDefault;
begin
  var Work: string:= TDLWorkDir.New('v260newrule261');
  try
    Assert.AreEqual('', FindingLines(LintFixture(Work, FIX_RERAISE, ''), RULE_RERAISE, UNIT_RERAISE), RULE_RERAISE + ' must not run unless named');
  finally
    TDLWorkDir.Drop(Work);
  end;
  Work:= TDLWorkDir.New('v260newrule261');
  try
    Assert.AreEqual('', FindingLines(LintFixture(Work, FIX_EQUALS, ''), RULE_EQUALS, UNIT_EQUALS), RULE_EQUALS + ' must not run unless named');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260NewRule261Test);

end.
