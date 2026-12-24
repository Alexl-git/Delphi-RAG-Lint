unit DLT.V260newrule264.Rules;

/// <summary>createprocess-unquoted-path (2.6 NEWRULE26-4, default OFF).</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs with an empty config.
/// A line marked // HIT must carry the rule; every other line must not (the negative controls: quoted program, AnsiQuotedStr, non-nil lpApplicationName, space-free constant path, ShellExecute, a bare variable). Category v260newrule264.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and default state of the rule.</summary>
  [TestFixture]
  [Category('v260newrule264')]
  TDLTV260NewRule264Test = class
  public
    /// <summary>createprocess-unquoted-path reports exactly the HIT lines of uCreateProcQuote.</summary>
    [Test]
    procedure CreateProcQuoteHitLinesOnly;
    /// <summary>lint-all without --rule reports nothing (the rule ships OFF).</summary>
    [Test]
    procedure OffByDefault;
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
  RULE_CPQ = 'createprocess-unquoted-path';
  FIX_CPQ   = 'tests\lint-project\createprocquote';
  UNIT_CPQ  = 'uCreateProcQuote';
  HIT_MARK     = '// HIT';
  SHOWN_CHARS  = 200;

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
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(pFixture + '\' + pUnit + '.pas'));
  var Hits: TArray<string>:= nil;
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(HIT_MARK) then Hits:= Hits + [IntToStr(I + 1)];
  Result:= string.Join(',', Hits);
  Assert.IsTrue(Result <> '', 'fixture has HIT marks');
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all; pRule <> '' adds --rule pRule.</summary>
function LintFixture(const pWork, pFixture, pRule: string): string;  // dl:ok duplicate-code@5345 -- REVIEWED 2026-12-24 SELFLZ26: fixture set-up of one test area; areas share no code but the common units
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

// positive-control: createprocess-unquoted-path
procedure TDLTV260NewRule264Test.CreateProcQuoteHitLinesOnly;
begin
  var Work: string:= TDLWorkDir.New('v260newrule264');
  try
    Assert.AreEqual(HitLines(FIX_CPQ, UNIT_CPQ), FindingLines(LintFixture(Work, FIX_CPQ, RULE_CPQ), RULE_CPQ, UNIT_CPQ),
      RULE_CPQ + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV260NewRule264Test.OffByDefault;
begin
  var Work: string:= TDLWorkDir.New('v260newrule264');
  try
    Assert.AreEqual('', FindingLines(LintFixture(Work, FIX_CPQ, ''), RULE_CPQ, UNIT_CPQ), RULE_CPQ + ' must not run unless named');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260NewRule264Test);

end.
