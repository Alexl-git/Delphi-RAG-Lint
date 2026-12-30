unit DLT.V280palgap28.Rules;

/// <summary>Rules that got wider in 2.8, and a new one, on the project tests\lint-project\analysergaps.</summary>
/// <remarks>A line marked // HIT must carry the rule of its unit in the lint of the unit with the index and in lint-all; every other line must not. The unmarked lines are the counter-cases: a forward that is
/// needed, a recursion that can end, a routine of the unit with the name of an RTL one, bit tests, an array whose length can change.
/// Category v280palgap28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the widened rules and the new one.</summary>
  [TestFixture]
  [Category('v280palgap28')]
  TDLTV280PalGapTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    procedure CheckUnit(const pUnit, pRule, pMark: string);
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the OFF rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>unneeded-forward-declaration reports a routine forward in the interface section, and one nothing needs.</summary>
    [Test]
    procedure ForwardOfARoutine;
    /// <summary>unconditional-recursion follows if..else, try and statements that cannot leave the routine.</summary>
    [Test]
    procedure RecursionOnEveryBranch;
    /// <summary>rtl-result-discarded reports a text, path or date function whose result is dropped.</summary>
    [Test]
    procedure DroppedRtlResult;
    /// <summary>boolean-comparison-precedence reports proven Boolean operands, not bit tests.</summary>
    [Test]
    procedure ComparedBooleans;
    /// <summary>local-shadows-field reports a local with the name of a property.</summary>
    [Test]
    procedure LocalHidesProperty;
    /// <summary>constant-index-out-of-range knows the length a constant SetLength gave.</summary>
    [Test]
    procedure IndexAfterSetLength;
    /// <summary>public-field reports a field of a class that has no ancestor and no visibility word.</summary>
    [Test]
    procedure FieldWithoutVisibility;
    /// <summary>member-hides-ancestor-member reports a helper method that hides a virtual one.</summary>
    [Test]
    procedure HelperHidesVirtual;
    /// <summary>start-value-lost-in-trygetvalue reports a start value that is no default; silent for a default, a tested result, a value
    /// read or written in between, and a TryGetValue of another class.</summary>
    [Test]
    procedure StartValueLost;
    /// <summary>dfm-tab-order-not-visual reports one step back per container, and none for columns, docked, hidden or skipped controls, nor for a panel in which nothing takes the focus.</summary>
    [Test]
    procedure TabGoesBack;
    /// <summary>A lint-all without --enable does not report the new rules, but for dfm-tab-order-not-visual, ON since 2.13.</summary>
    [Test]
    procedure NewRulesAreOff;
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
  AREA         = 'v280palgap28';
  FIXTURE      = 'tests\lint-project\analysergaps';
  RULE_DROPPED = 'rtl-result-discarded';
  RULE_START   = 'start-value-lost-in-trygetvalue';
  RULE_HIDES   = 'member-hides-ancestor-member';
  RULE_TAB     = 'dfm-tab-order-not-visual';
  { TabOrder of edSecond in pnlColumn, of edLeft in pnlRow and of pnlWithEdit in pnlFilled }
  TAB_LINES    = '32,53,238';
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;

/// <summary>The finding lines of pRule in pUnit + pExt of a findings array, sorted, each line once, as a comma list.</summary>
function FindingLines(const pJson, pRule, pUnit: string; const pExt: string = '.pas'): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      var Line: Integer:= F.GetValue<Integer>('start_line', 0);
      if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pUnit + pExt, True) and not Lines.Contains(Line) then
        Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= '';
    for var Line: Integer in Lines do Result:= Result + (if Result = '' then '' else ',') + IntToStr(Line);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The numbers of the lines of pUnit that carry pMark, as a comma list.</summary>
function MarkedLines(const pUnit, pMark: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(pMark) then Result:= Result + (if Result = '' then '' else ',') + IntToStr(I + 1);
  Assert.IsTrue(Result <> '', pUnit + ' has marks ' + pMark);
end;

function LintAllArgs(const pWork: string): TArray<string>;
begin
  Result:= ['lint-all', '--db', TPath.Combine(pWork, 'm.sqlite'), '--json', '--quiet', '--library-db', 'none', '--config', TPath.Combine(pWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TDLTV280PalGapTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= TDLEngine.Run(LintAllArgs(FWork) + ['--enable', string.Join(',', [RULE_DROPPED, RULE_START, RULE_HIDES, RULE_TAB])], FWork).StdOut;
end;

procedure TDLTV280PalGapTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280PalGapTest.CheckUnit(const pUnit, pRule, pMark: string);
begin
  var Expected: string:= MarkedLines(pUnit, pMark);
  var Alone: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + pUnit + '.pas'), '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--rule', pRule, '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.AreEqual(Expected, FindingLines(Alone, pRule, pUnit), pRule + ': lint of the unit alone');
  Assert.AreEqual(Expected, FindingLines(FAll, pRule, pUnit), pRule + ': lint-all');
end;

procedure TDLTV280PalGapTest.ForwardOfARoutine;
begin
  CheckUnit('uForwards', 'unneeded-forward-declaration', MARK_HIT);
end;

procedure TDLTV280PalGapTest.RecursionOnEveryBranch;
begin
  CheckUnit('uRecurse', 'unconditional-recursion', MARK_HIT);
end;

procedure TDLTV280PalGapTest.DroppedRtlResult;
begin
  // positive-control: rtl-result-discarded
  CheckUnit('uDropped', RULE_DROPPED, MARK_HIT);
end;

procedure TDLTV280PalGapTest.ComparedBooleans;
begin
  CheckUnit('uCompared', 'boolean-comparison-precedence', MARK_HIT);
end;

procedure TDLTV280PalGapTest.LocalHidesProperty;
begin
  CheckUnit('uHidden', 'local-shadows-field', MARK_HIT);
end;

procedure TDLTV280PalGapTest.IndexAfterSetLength;
begin
  CheckUnit('uSized', 'constant-index-out-of-range', MARK_HIT);
end;

procedure TDLTV280PalGapTest.FieldWithoutVisibility;
begin
  CheckUnit('uOpenClass', 'public-field', MARK_HIT);
end;

procedure TDLTV280PalGapTest.HelperHidesVirtual;
begin
  CheckUnit('uOpenClass', RULE_HIDES, '// HIDE');
end;

procedure TDLTV280PalGapTest.StartValueLost;
begin
  // positive-control: start-value-lost-in-trygetvalue
  CheckUnit('uStartValue', RULE_START, MARK_HIT);
end;

procedure TDLTV280PalGapTest.TabGoesBack;
begin
  // positive-control: dfm-tab-order-not-visual
  Assert.AreEqual(TAB_LINES, FindingLines(FAll, RULE_TAB, 'uTabForm', '.dfm'), RULE_TAB);
end;

// positive-control: DroppedRtlResult, StartValueLost and TabGoesBack see the findings of the same project with the rules named
procedure TDLTV280PalGapTest.NewRulesAreOff;
begin
  var Plain: string:= TDLEngine.Run(LintAllArgs(FWork), FWork).StdOut;
  Assert.AreEqual('', FindingLines(Plain, RULE_DROPPED, 'uDropped'), RULE_DROPPED);
  Assert.AreEqual('', FindingLines(Plain, RULE_START, 'uStartValue'), RULE_START);
  Assert.AreEqual(TAB_LINES, FindingLines(Plain, RULE_TAB, 'uTabForm', '.dfm'), RULE_TAB + ' is ON since 2.13');
  Assert.IsTrue(FindingLines(Plain, 'unconditional-recursion', 'uRecurse') <> '', 'the default run reports something');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280PalGapTest);

end.
