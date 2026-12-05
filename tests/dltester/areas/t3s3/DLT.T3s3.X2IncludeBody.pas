unit DLT.T3s3.X2IncludeBody;

/// <summary>Twin of run_v163_X2_include_body.ps1. 1.63 EXT163-PP row X2 (CONTRACTS-163 C1): an include that supplies a routine BODY or an EXPRESSION must not break the host's parse (symbol list equal to the inline twin, no line shift); a declaration-position include stays clean; comma-ending includes (B1) and the 1.65 X8 / X9 shapes keep their symbols and counts.</summary>
/// <remarks>Same 16 checks as the runner (positive control, X2 x2, symbols equal, W survives, negative x2, B1 x3 + symbols, X8/X9 x2, arg_count, no DLINC symbol, enum members -> 16 tests). Fixture tests\fixtures\v163\x2-include-body (inc, inline, neg, comma, ext165) is copied into a scratch folder per case and indexed by a SPAWNED engine; the host-file DIAG parse-error lines come from the index log. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X2_include_body.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X2IncludeBodyTest = class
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
    procedure T1X2IncludeBodyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common;



procedure TDLT3s3X2IncludeBodyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x2includebody');
  try
    const FxRel = 'tests\fixtures\v163\x2-include-body\';
    var Inc: TT3Idx:= TT3s3.Idx(Fx, FxRel + 'inc', 'inc');
    var Inl: TT3Idx:= TT3s3.Idx(Fx, FxRel + 'inline', 'inline');
    var Neg: TT3Idx:= TT3s3.Idx(Fx, FxRel + 'neg', 'neg');
    FRec.Add('positive control: inline hosts parse-errors=0', C4Rx(Inl.Summary, 'parse-errors=0'), Inl.Summary);
    for var H: string in ['uBodyHost.pas', 'uExprHost.pas'] do
      FRec.Add('X2 ' + H + ' no parse error with the include', TT3s3.ParseErrorOf(Inc.Log, H) = '', TT3s3.ParseErrorOf(Inc.Log, H));
    const HostSyms = 'SELECT s.qualified_name AS qn, s.kind AS k, s.start_line AS ln FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%Host.pas'' ORDER BY s.qualified_name, s.kind, s.start_line';
    var A: string:= TT3s3.Cols(TT3s3.Q(Fx, Inc.Db, HostSyms), ['qn', 'k', 'ln'], '/', ',');
    var B: string:= TT3s3.Cols(TT3s3.Q(Fx, Inl.Db, HostSyms), ['qn', 'k', 'ln'], '/', ',');
    FRec.Add('X2 host symbols equal the inline twin (no loss, no line shift)', SameText(A, B), 'inc=[' + A + '] inline=[' + B + ']');
    FRec.Add('X2 uExprHost.W survives the expression include', C4Rx(A, 'uExprHost\.W/const/7'), '');
    FRec.Add('negative: declaration-position include stays parse-errors=0', C4Rx(Neg.Summary, 'parse-errors=0'), Neg.Summary);
    var D: string:= TT3s3.Col(TT3s3.Q(Fx, Neg.Db, 'SELECT start_line AS ln FROM symbols WHERE qualified_name = ''uDeclHost.AfterDecl'''), 'ln');
    FRec.Add('negative: uDeclHost.AfterDecl stays at line 7', D = '7', 'got=' + D);
    var Cm: TT3Idx:= TT3s3.Idx(Fx, FxRel + 'comma', 'comma');
    for var H: string in ['uEnumHost.pas', 'uArgHost.pas', 'uArrHost.pas'] do
      FRec.Add('B1 ' + H + ': comma-ending include is no parse error', TT3s3.ParseErrorOf(Cm.Log, H) = '', TT3s3.ParseErrorOf(Cm.Log, H));
    var C: string:= TT3s3.Col(TT3s3.Q(Fx, Cm.Db, 'SELECT qualified_name AS qn FROM symbols WHERE qualified_name IN (''uEnumHost.TColorX.clBlue'',''uEnumHost.AfterEnum'',''uArgHost.AfterArgs'',''uArrHost.AfterArr'') ORDER BY 1'), 'qn');
    FRec.Add('B1 symbols after the comma includes survive', SameText(C, 'uArgHost.AfterArgs,uArrHost.AfterArr,uEnumHost.AfterEnum,uEnumHost.TColorX.clBlue'), 'got=[' + C + ']');
    var E5: TT3Idx:= TT3s3.Idx(Fx, FxRel + 'ext165', 'ext165');
    for var H: string in ['uMultiHost.pas', 'uListHost.pas'] do
      FRec.Add('X8/X9 ' + H + ': no parse error', TT3s3.ParseErrorOf(E5.Log, H) = '', TT3s3.ParseErrorOf(E5.Log, H));
    var Ac: string:= TT3s3.Col(TT3s3.Q(Fx, E5.Db, 'SELECT c.arg_count AS n FROM call_arg_counts c JOIN files f ON f.id = c.file_id WHERE f.path LIKE ''%uMultiHost.pas'' AND c.call_line = 12'), 'n');
    FRec.Add('X8 Foo({$I two.inc}) arg_count is 2', Ac = '2', 'got=[' + Ac + ']');
    var Dl: string:= TT3s3.Col(TT3s3.Q(Fx, E5.Db, 'SELECT qualified_name AS qn FROM symbols WHERE name LIKE ''DLINC%'''), 'qn');
    FRec.Add('X9 no DLINC placeholder symbol', Dl = '', 'got=[' + Dl + ']');
    var En: string:= TT3s3.Col(TT3s3.Q(Fx, E5.Db, 'SELECT s.name AS n FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%uListHost.pas'' AND s.kind = ''enum_value'' ORDER BY 1'), 'n');
    FRec.Add('X9 enum members are exactly clA,clBlue,clRed', SameText(En, 'clA,clBlue,clRed'), 'got=[' + En + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X2IncludeBodyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X2IncludeBodyTest.T1X2IncludeBodyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X2IncludeBodyCheck', ['positive control: inline hosts parse-errors=0', 'X2 uBodyHost.pas no parse error with the include',
    'X2 uExprHost.pas no parse error with the include', 'X2 host symbols equal the inline twin (no loss, no line shift)',
    'X2 uExprHost.W survives the expression include', 'negative: declaration-position include stays parse-errors=0',
    'negative: uDeclHost.AfterDecl stays at line 7', 'B1 uEnumHost.pas: comma-ending include is no parse error',
    'B1 uArgHost.pas: comma-ending include is no parse error', 'B1 uArrHost.pas: comma-ending include is no parse error',
    'B1 symbols after the comma includes survive', 'X8/X9 uMultiHost.pas: no parse error', 'X8/X9 uListHost.pas: no parse error',
    'X8 Foo({$I two.inc}) arg_count is 2', 'X9 no DLINC placeholder symbol', 'X9 enum members are exactly clA,clBlue,clRed']);
  TDUnitX.RegisterTestFixture(TDLT3s3X2IncludeBodyTest);

end.