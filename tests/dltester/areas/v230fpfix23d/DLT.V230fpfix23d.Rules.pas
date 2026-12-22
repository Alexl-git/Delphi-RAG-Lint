unit DLT.V230fpfix23d.Rules;

/// <summary>2.3 FPFIX23D: three false-positive patterns of the all-rules self-lint (SELFLZ22 candidates 6, 7, 8).
/// used-as-enum ignores a subject read from the tree-sitter NodeType tag (an external grammar value cannot become a
/// project enum); unused-loop-variable ignores a counter bounded by a named upper-case constant whose body leaves
/// early (Exit / Break: an iteration cap on a pointer walk); ignored-must-use-result no longer reports
/// TDictionary.TryGetValue (a miss leaves Default(V), the "value or zero" idiom).</summary>
/// <remarks>One fixture project, one lint-all with the rules enabled. Controls: a project field compared with the
/// same literals still gets used-as-enum; a loop with a literal bound, a constant bound without early exit, or a
/// lower-case bound still gets unused-loop-variable; TryStrToInt still gets ignored-must-use-result.
/// Category v230fpfix23d.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of one unit, one lint-all.</summary>
  [TestFixture]
  [Category('v230fpfix23d')]
  TDLV230FpFix23dRulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pRule, pText: string): Integer;
    function LineHits(const pRule, pSnippet: string): Integer;
  public
    /// <summary>Writes the unit, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A node-type tag compared with literals is no enum candidate.</summary>
    [Test] procedure NodeTypeTag_Silent;
    /// <summary>Control: a project field compared with literals is reported.</summary>
    [Test] procedure ProjectField_Reported;
    /// <summary>A constant-bounded guard counter with an Exit in the body is silent.</summary>
    [Test] procedure GuardWithExit_Silent;
    /// <summary>A constant-bounded guard counter with a Break in the body is silent.</summary>
    [Test] procedure GuardWithBreak_Silent;
    /// <summary>Control: a literal bound is reported.</summary>
    [Test] procedure LiteralBound_Reported;
    /// <summary>Control: a constant bound without Exit / Break is reported.</summary>
    [Test] procedure ConstantNoExit_Reported;
    /// <summary>Control: a lower-case bound with an Exit is reported.</summary>
    [Test] procedure VariableBoundWithExit_Reported;
    /// <summary>A TDictionary TryGetValue statement is silent.</summary>
    [Test] procedure TryGetValue_Silent;
    /// <summary>Control: TryStrToInt as a statement is reported.</summary>
    [Test] procedure TryStrToInt_Reported;
  end;

implementation

uses
  System.SysUtils;

const
  CR = #13#10;
  FIX_UNIT =
    'unit uFix;' + CR + 'interface' + CR + 'uses System.Generics.Collections;' + CR +
    'type' + CR +
    '  TTag = class' + CR + '  public' + CR + '    NodeType: string;' + CR + '    Next: TTag;' + CR + '  end;' + CR +
    '  TFix = class' + CR + '  private' + CR + '    FMode: string;' + CR + '  public' + CR +
    '    function Tag(N: TTag): Integer;' + CR +                                           { L9 }
    '    procedure SetMode(pOpen: Boolean);' + CR +
    '    function ModeText: string;' + CR +
    '    function Walk(N: TTag; pLimit: Integer): Integer;' + CR +
    '    function Dict(D: TDictionary<string, Integer>): Integer;' + CR +
    '  end;' + CR +
    'const' + CR + '  MAX_DEPTH = 8;' + CR +
    'implementation' + CR +
    'uses System.SysUtils;' + CR +
    'function TFix.Tag(N: TTag): Integer;' + CR + 'begin' + CR +
    '  Result:= 0;' + CR +
    '  if N.NodeType = ''try'' then Result:= 1;' + CR +
    '  if N.NodeType = ''lambda'' then Result:= 2;' + CR +
    'end;' + CR +
    'procedure TFix.SetMode(pOpen: Boolean);' + CR + 'begin' + CR +
    '  if pOpen then FMode:= ''OP'' else FMode:= ''CL'';' + CR +
    'end;' + CR +
    'function TFix.ModeText: string;' + CR + 'begin' + CR +
    '  if FMode = ''OP'' then Result:= ''open'' else Result:= ''closed'';' + CR +
    'end;' + CR +
    'function TFix.Walk(N: TTag; pLimit: Integer): Integer;' + CR + 'var' + CR + '  G, H, K, M: Integer;' + CR + '  C: TTag;' + CR + 'begin' + CR +
    '  Result:= 0;' + CR +
    '  C:= N;' + CR +
    '  for G:= 1 to MAX_DEPTH do' + CR +                                                    { GuardWithExit }
    '  begin' + CR + '    C:= C.Next;' + CR + '    if C = nil then Exit;' + CR + '  end;' + CR +
    '  for H:= 1 to MAX_DEPTH do' + CR +                                                    { GuardWithBreak }
    '  begin' + CR + '    C:= C.Next;' + CR + '    if C = nil then Break;' + CR + '  end;' + CR +
    '  for K:= 1 to 5 do' + CR + '    Inc(Result);' + CR +                                 { LiteralBound }
    '  for M:= 1 to MAX_DEPTH do' + CR + '    Inc(Result);' + CR +                         { ConstantNoExit }
    '  for var P:= 1 to pLimit do' + CR +                                                   { VariableBoundWithExit }
    '  begin' + CR + '    C:= C.Next;' + CR + '    if C = nil then Exit;' + CR + '  end;' + CR +
    'end;' + CR +
    'function TFix.Dict(D: TDictionary<string, Integer>): Integer;' + CR + 'var' + CR + '  V, W: Integer;' + CR + 'begin' + CR +
    '  V:= 0;' + CR + '  W:= 0;' + CR +
    '  D.TryGetValue(''a'', V);' + CR +                                                    { TryGetValue }
    '  TryStrToInt(''1'', W);' + CR +                                                      { TryStrToInt }
    '  Result:= V + W;' + CR +
    'end;' + CR + 'end.' + CR;

{ TDLV230FpFix23dRulesTest }

procedure TDLV230FpFix23dRulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230fpfix23d');
  FFx.Put('src\uFix.pas', FIX_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--enable', 'used-as-enum,unused-loop-variable', '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV230FpFix23dRulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV230FpFix23dRulesTest.Hits(const pRule, pText: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
    if (F.Rule = pRule) and F.Msg.Contains(pText) then Inc(Result);
end;

function TDLV230FpFix23dRulesTest.LineHits(const pRule, pSnippet: string): Integer;
begin
  var LPos: Integer:= Pos(pSnippet, FIX_UNIT);
  Assert.IsTrue(LPos > 0, 'snippet not in the fixture: ' + pSnippet);
  var LLine: Integer:= 1;
  for var I: Integer:= 1 to LPos - 1 do
    if FIX_UNIT[I] = #10 then Inc(LLine);
  Result:= 0;
  for var F: TTwinFind in FAll do
    if (F.Rule = pRule) and (F.Line = LLine) then Inc(Result);
end;

procedure TDLV230FpFix23dRulesTest.NodeTypeTag_Silent;
begin
  Assert.AreEqual(0, Hits('used-as-enum', 'NodeType'));
end;

procedure TDLV230FpFix23dRulesTest.ProjectField_Reported;
begin
  Assert.IsTrue(Hits('used-as-enum', 'FMode') > 0);
end;

procedure TDLV230FpFix23dRulesTest.GuardWithExit_Silent;
begin
  Assert.AreEqual(0, Hits('unused-loop-variable', '"G"'));
end;

procedure TDLV230FpFix23dRulesTest.GuardWithBreak_Silent;
begin
  Assert.AreEqual(0, Hits('unused-loop-variable', '"H"'));
end;

procedure TDLV230FpFix23dRulesTest.LiteralBound_Reported;
begin
  Assert.AreEqual(1, Hits('unused-loop-variable', '"K"'));
end;

procedure TDLV230FpFix23dRulesTest.ConstantNoExit_Reported;
begin
  Assert.AreEqual(1, Hits('unused-loop-variable', '"M"'));
end;

procedure TDLV230FpFix23dRulesTest.VariableBoundWithExit_Reported;
begin
  Assert.AreEqual(1, Hits('unused-loop-variable', '"P"'));
end;

procedure TDLV230FpFix23dRulesTest.TryGetValue_Silent;
begin
  Assert.AreEqual(0, LineHits('ignored-must-use-result', '  D.TryGetValue'));
end;

procedure TDLV230FpFix23dRulesTest.TryStrToInt_Reported;
begin
  Assert.AreEqual(1, LineHits('ignored-must-use-result', '  TryStrToInt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230FpFix23dRulesTest);

end.
