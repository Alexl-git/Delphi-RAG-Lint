unit DLT.V171fpsweepa.Rows;

/// <summary>False-positive sweep of the ORM server verdict rows: cyclomatic-complexity is silent on a
/// flat constant table (a case whose every arm stores one constant value, or leaves with Exit(constant)),
/// such a case counting as one decision against the threshold. Pins beside it the rows that were already
/// right: hardcoded-connection-string on log text, ignored-must-use-result on a discarded RemoveDir /
/// DeleteFile. Positive controls: a dispatcher case, a table with one branching arm, a small table beside
/// 31 ifs and arms that call a function still fire; a real connection string still fires.</summary>
/// <remarks>Fixtures areas\v171fpsweepa\fixtures; lines are found by their // T1 .. markers. The engine
/// runs in-process (TTwinKit.Lint). Category v171fpsweepa.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>cyclomatic-complexity constant-table, connection-string and must-use-result checks.</summary>
  [TestFixture]
  [Category('v171fpsweepa')]
  TDLTV171fpsweepaRowsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Lints the fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure SweepCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.TwinKit;

type
  TRow = record
    Marker: string;
    Want  : Integer;
    Id    : string;
  end;

const
  CDir = 'tests\dltester\areas\v171fpsweepa\fixtures\';
  CTableRows: array[0..6] of TRow = (
    (Marker: '// T1'; Want: 0; Id: 'T1 enum-to-string case table is silent'),
    (Marker: '// T2'; Want: 0; Id: 'T2 case table of Exit(constant) is silent'),
    (Marker: '// T3'; Want: 0; Id: 'T3 case table into a record field beside an if is silent'),
    (Marker: '// C1'; Want: 0; Id: 'C1 a dispatcher case is one decision (2.18)'),
    (Marker: '// C2'; Want: 0; Id: 'C2 a table beside one branching arm is one decision (2.18)'),
    (Marker: '// C3'; Want: 1; Id: 'C3 control: 31 ifs beside a small table still fire'),
    (Marker: '// C4'; Want: 0; Id: 'C4 arms that call a function are one decision (2.18)'));
  CConnRows: array[0..2] of TRow = (
    (Marker: '// L1'; Want: 0; Id: 'L1 log text naming keywords without a value is silent'),
    (Marker: '// L2'; Want: 0; Id: 'L2 Format log text with placeholders is silent'),
    (Marker: '// L3'; Want: 1; Id: 'L3 control: a literal with a password value fires'));
  CMustRows: array[0..2] of TRow = (
    (Marker: '// M1'; Want: 1; Id: 'M1 RemoveDir discarded in a retry loop fires'),
    (Marker: '// M2'; Want: 1; Id: 'M2 DeleteFile discarded inside try/except fires'),
    (Marker: '// M3'; Want: 0; Id: 'M3 a tested DeleteFile is silent'));

/// <summary>The 1-based line of the fixture text that carries the marker pMarker.</summary>
function MarkerLine(const pText, pMarker: string): Integer;
begin
  Result:= 0;
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pText;
    for var I: Integer:= 0 to L.Count - 1 do
      if L[I].Contains(pMarker) then
        Exit(I + 1);
  finally
    L.Free;
  end;
end;

/// <summary>Lints fixture pName with pRule alone and records one check per row.</summary>
procedure CheckRows(pFx: TC4Fx; pRec: TC4Rec; const pName, pRule: string; const pRows: array of TRow);
begin
  var Txt: string:= TFile.ReadAllText(TDLPaths.Repo(CDir + pName + '.txt'), TEncoding.ASCII);
  pFx.Put(pName + '.pas', Txt);
  var All: TArray<TTwinFind>:= TTwinKit.Lint(pFx, ['lint', pFx.P(pName + '.pas'), '--rule', pRule, '--enable', pRule]);
  for var Row: TRow in pRows do
  begin
    var Line: Integer:= MarkerLine(Txt, Row.Marker);
    var Hits: Integer:= 0;
    for var F: TTwinFind in All do
      if (F.Rule = pRule) and (F.Line = Line) then
        Inc(Hits);
    pRec.Add(Row.Id, (Line > 0) and (Hits = Row.Want), Format('%s findings=%d line=%d hits=%d', [pRule, Length(All), Line, Hits]));
  end;
end;

procedure TDLTV171fpsweepaRowsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v171fpsweepa');
  try
    CheckRows(Fx, FRec, 'uCaseTable', 'cyclomatic-complexity', CTableRows);
    CheckRows(Fx, FRec, 'uLogText', 'hardcoded-connection-string', CConnRows);
    CheckRows(Fx, FRec, 'uMustUse', 'ignored-must-use-result', CMustRows);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV171fpsweepaRowsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV171fpsweepaRowsTest.SweepCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Every check id, in table order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var A: TRow in CTableRows do
    Result:= Result + [A.Id];
  for var B: TRow in CConnRows do
    Result:= Result + [B.Id];
  for var C: TRow in CMustRows do
    Result:= Result + [C.Id];
end;

initialization
  TC4Registry.Add('SweepCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLTV171fpsweepaRowsTest);

end.
