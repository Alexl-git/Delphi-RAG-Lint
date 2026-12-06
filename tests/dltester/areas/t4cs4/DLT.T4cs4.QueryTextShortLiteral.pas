unit DLT.T4cs4.QueryTextShortLiteral;

/// <summary>Twin of run_query_text_short_literal.ps1 (B-27): `query --text null --limit 3` still returns the 'null' string literal although five earlier comment rows exist; a Pascal-quoted --substring "'null'" matches the unquoted stored text; positive controls: unlimited = 5 comments + 1 literal, --kind comment = 5 comment rows.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1. Every call is a spawned engine; only stdout rows containing "[pas/" count, as the runner's filter. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_text_short_literal.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4QueryTextShortLiteralTest = class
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
    procedure T1ShortLiteralCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DLT.T3s1.Common;

const
  ROWS_ALL = 6;
  ROWS_COMMENT = 5;
  ONE_LITERAL = 1;
  ID_LIMIT3 = '--limit 3 returns the null literal';
  ID_SUBSTR = '--substring ''null'' returns the literal';
  ID_UNLIM = 'unlimited: 5 comments + 1 literal = 6 rows';
  ID_COMMENT = '--kind comment: 5 rows, all comments';

/// <summary>The runner's Q: the stdout rows of `query ... --db --source pas` that carry a [pas/ tag.</summary>
function QueryRows(pFx: TC4Fx; const pDb: string; const pArgs: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['query'];
  for var X: string in pArgs do
    A:= A + [X];
  A:= A + ['--db', pDb, '--source', 'pas'];
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= TT3.Go(pFx, A).StdOut;
    Result:= nil;
    for var L: string in Lines do
      if L.Contains('[pas/') then
        Result:= Result + [L];
  finally
    Lines.Free;
  end;
end;

function JoinRows(const pRows: TArray<string>): string;
begin
  Result:= string.Join(' | ', pRows);
end;

procedure TDLT4cs4QueryTextShortLiteralTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4shortlit');
  try
    Fx.Put('fx\aComments.pas', '''
      unit aComments;
      interface
      procedure A1;
      implementation
      procedure A1;
      begin
        // first: a null here
        // second: a null here
        // third: a null here
        // fourth: a null here
        // fifth: a null here
      end;
      end.
      ''');
    Fx.Put('fx\bLiteral.pas', '''
      unit bLiteral;
      interface
      function B1: string;
      implementation
      function B1: string;
      begin
        Result := 'null';
      end;
      end.
      ''');
    var Db: string:= Fx.P('fx\fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var R: TArray<string>:= QueryRows(Fx, Db, ['--text', 'null', '--limit', '3']);
    var Hits: Integer:= 0;
    for var L: string in R do
      if C4Rx(L, '\[pas/literal\]\s+null\s') then
        Inc(Hits);
    FRec.Add(ID_LIMIT3, Hits >= 1, JoinRows(R));
    R:= QueryRows(Fx, Db, ['--text', QuotedStr('null'), '--substring', '--limit', '10']);
    Hits:= 0;
    for var L: string in R do
      if C4Rx(L, 'bLiteral\.pas.*\[pas/literal\]') then
        Inc(Hits);
    FRec.Add(ID_SUBSTR, Hits = ONE_LITERAL, JoinRows(R));
    R:= QueryRows(Fx, Db, ['--text', 'null', '--limit', '100']);
    FRec.Add(ID_UNLIM, Length(R) = ROWS_ALL, 'count=' + IntToStr(Length(R)));
    R:= QueryRows(Fx, Db, ['--text', 'null', '--kind', 'comment', '--limit', '100']);
    var NotComment: Integer:= 0;
    for var L: string in R do
      if not C4Rx(L, '\[pas/comment\]') then
        Inc(NotComment);
    FRec.Add(ID_COMMENT, (Length(R) = ROWS_COMMENT) and (NotComment = 0), JoinRows(R));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4QueryTextShortLiteralTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4QueryTextShortLiteralTest.T1ShortLiteralCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ShortLiteralCheck', [ID_LIMIT3, ID_SUBSTR, ID_UNLIM, ID_COMMENT]);
  TDUnitX.RegisterTestFixture(TDLT4cs4QueryTextShortLiteralTest);

end.
