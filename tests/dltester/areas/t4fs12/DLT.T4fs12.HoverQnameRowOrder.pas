unit DLT.T4fs12.HoverQnameRowOrder;

/// <summary>Twin of run_hover_qname_row_order.ps1 (register K29, Task 4f fix round 1): `hover --qname` row selection. One qualified name owns several `symbols` rows and every caller takes the first, so the ORDER BY of the by-qname lookup decides. Two natural Delphi shapes are indexed (a FORWARD-DECLARED class whose stub has the lower line, an OVERLOAD PAIR whose ABSTRACT member comes first) and the rows are read straight out of the DB (`sql --json`): the tie-breakers alone must reach the WRONG row first (the de-vacuator), and hover must answer the REAL declaration / the row with a body and its mined return; a single-row symbol is the control.</summary>
/// <remarks>Twin of run_hover_qname_row_order.ps1. 14 checks as the runner, same order and conditions; every expected line is read back off the fixture text by regex, as the runner does. The runner's DlSqlite row reader is replaced by the engine's `sql --json` (TT3.Sql). Every engine call is a spawned engine on a scratch index. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_qname_row_order.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12HoverQnameRowOrderTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HoverQnameRowOrderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.TwinKit;

const
  IdS1Order = 'PRECONDITION: the fixture spells the stub ABOVE the body';
  IdS1Two = 'PRECONDITION: the index holds exactly TWO rows for qrowfix.TThing';
  IdS1One = 'PRECONDITION: exactly ONE of those rows is a forward-declaration stub (empty heritage, single line) and ONE is a real declaration';
  IdS1Which = 'PRECONDITION: the stub row is the one the fixture declares first, and the real row is the body';
  IdS1Tie = 'PRECONDITION: the TIE-BREAKERS ALONE (file_id, start_line, id) reach the STUB first -- so the leading predicate is what decides';
  IdS1Hover = 'K29: hover --qname on a forward-declared class answers the REAL declaration, not the stub';
  IdS2Order = 'PRECONDITION: the fixture declares the ABSTRACT overload above the implemented one';
  IdS2Two = 'PRECONDITION: the index holds exactly TWO rows for qrowfix.TThing.Doubled';
  IdS2One = 'PRECONDITION: exactly ONE of them carries an implementation span and ONE does not';
  IdS2Tie = 'PRECONDITION: the TIE-BREAKERS ALONE reach the BODYLESS row first -- so the impl term is what decides';
  IdS2Hover = 'K29: hover --qname on an overload pair answers the row that HAS a body';
  IdS2Facts = 'K29: that row brings its body''s facts with it -- the mined return is "FValue * 2"';
  IdCOne = 'PRECONDITION: qrowfix.THolder owns exactly ONE row (no ordering to do)';
  IdCHover = 'CONTROL: hover --qname still answers a symbol that owns a single row';
  RowsSelect = 'SELECT id, file_id, kind, heritage, start_line, end_line, impl_start_line FROM symbols WHERE qualified_name = ''%s'' ORDER BY file_id, start_line, id';

type
  TSymRow = record
    StartLine: Integer;
    EndLine: Integer;
    Impl: Integer;
    Heritage: string;
    function IsStub: Boolean;
  end;

function TSymRow.IsStub: Boolean;
begin
  Result:= (Heritage.Trim = '') and (EndLine <= StartLine);
end;

function FixtureText: string;
begin
  Result:= string.Join(#10, ['unit qrowfix;', 'interface', 'type',
    '  // Shape 1 -- a FORWARD-DECLARED class. The stub comes first in file order.',
    '  TThing = class;', '  THolder = class', '  private', '    FThing: TThing;', '  public',
    '    property Thing: TThing read FThing;', '  end;', '  TThing = class(TObject)', '  private', '    FValue: Integer;', '  public',
    '    // Shape 2 -- an OVERLOAD PAIR whose ABSTRACT member is declared FIRST, so',
    '    // the row with no implementation is the one file order reaches first.',
    '    function Doubled(A: Integer): Integer; overload; virtual; abstract;',
    '    function Doubled: Integer; overload;', '    property Value: Integer read FValue write FValue;', '  end;',
    'implementation', 'function TThing.Doubled: Integer;', 'begin', '  Result := FValue * 2;', 'end;', 'end.', '']);
end;

function GetRows(pFx: TC4Fx; const pDb, pQName: string): TArray<TSymRow>;
begin
  var T: TTwinRows:= TT3.Sql(pFx, pDb, Format(RowsSelect, [pQName.Replace('''', '''''')]));
  Result:= nil;
  for var I: Integer:= 0 to T.Count - 1 do
  begin
    var R: TSymRow:= Default(TSymRow);
    R.StartLine:= StrToIntDef(T.Cell(I, 'start_line'), 0);
    R.EndLine:= StrToIntDef(T.Cell(I, 'end_line'), 0);
    R.Impl:= StrToIntDef(T.Cell(I, 'impl_start_line'), 0);
    R.Heritage:= T.Cell(I, 'heritage');
    Result:= Result + [R];
  end;
end;

{ The runners' Get-HoverDefLine: -1 when the answer is not JSON. pRaw receives the joined stdout (the runners' dRaw). }
function HoverDefLine(pFx: TC4Fx; const pDb, pQName: string; out pRaw: string; out pReturns: TArray<string>; out pReturnsCount: Integer): Integer;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['hover', '--qname', pQName, '--db', pDb, '--format', 'json']);
  pRaw:= R.StdOut.Replace(#13, '').Replace(#10, '');
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TRegEx.Replace(pRaw, '\s*FTS5 probe:.*$', '', [roIgnoreCase]));
  try
    Result:= -1;
    pReturns:= nil;
    pReturnsCount:= 0;
    if J is TJSONObject then
    begin
      Result:= C4Int(J, 'def_line');
      pReturns:= C4Strs(J, 'returns');
      pReturnsCount:= C4Len(J, 'returns');
    end;
  finally
    J.Free;
  end;
end;

function LineOf(const pSrc: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pSrc) do
    if C4Rx(pSrc[I], pRx) then
      Exit(I + 1);
end;

function Spans(const pRows: TArray<TSymRow>): string;
begin
  Result:= '';
  for var R: TSymRow in pRows do
    Result:= Result + (if Result = '' then '' else ' ') + R.StartLine.ToString + '..' + R.EndLine.ToString;
end;

procedure TDLT4fs12HoverQnameRowOrderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-hoverqname');
  try
    Fx.Put('src\qrowfix.pas', FixtureText);
    var Db: string:= TT4fDb.Guard(Fx.P('q.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Src: TArray<string>:= Fx.Text('src\qrowfix.pas').Replace(#13, '').Split([#10]);
    var Raw: string;
    var Mined: TArray<string>;
    var MinedCount: Integer;

    // Shape 1: a forward-declared class
    var StubLine: Integer:= LineOf(Src, '^\s*TThing = class;\s*$');
    var BodyLine: Integer:= LineOf(Src, '^\s*TThing = class\(TObject\)\s*$');
    FRec.Add(IdS1Order, (StubLine > 0) and (BodyLine > StubLine), 'stub=' + StubLine.ToString + ' body=' + BodyLine.ToString);
    var TRows: TArray<TSymRow>:= GetRows(Fx, Db, 'qrowfix.TThing');
    FRec.Add(IdS1Two, Length(TRows) = 2, 'rows=' + Spans(TRows));
    var Stubs, Reals: TArray<TSymRow>;
    for var R: TSymRow in TRows do
      if R.IsStub then
        Stubs:= Stubs + [R]
      else
        Reals:= Reals + [R];
    FRec.Add(IdS1One, (Length(Stubs) = 1) and (Length(Reals) = 1), 'stub=' + Spans(Stubs) + ' real=' + Spans(Reals));
    FRec.Add(IdS1Which, (Length(Stubs) = 1) and (Stubs[0].StartLine = StubLine) and (Length(Reals) = 1) and (Reals[0].StartLine = BodyLine),
      'stubs=' + Length(Stubs).ToString + ' reals=' + Length(Reals).ToString);
    FRec.Add(IdS1Tie, (Length(TRows) = 2) and (TRows[0].StartLine = StubLine), 'rows=' + Spans(TRows));
    var TDef: Integer:= HoverDefLine(Fx, Db, 'qrowfix.TThing', Raw, Mined, MinedCount);
    FRec.Add(IdS1Hover, TDef = BodyLine, 'def_line=' + TDef.ToString + ' want=' + BodyLine.ToString + ' stub=' + StubLine.ToString);

    // Shape 2: an overload pair whose abstract member comes first
    var AbsLine: Integer:= LineOf(Src, '^\s*function Doubled\(A: Integer\): Integer; overload; virtual; abstract;');  // dl:ok duplicate-code@2f5d -- REVIEWED 2026-12-09 DTEST4F: twin scaffolding shared in shape with sibling twins by design (one runner = one twin unit)
    var ImplLine: Integer:= LineOf(Src, '^\s*function Doubled: Integer; overload;');
    FRec.Add(IdS2Order, (AbsLine > 0) and (ImplLine > AbsLine), 'abstract=' + AbsLine.ToString + ' implemented=' + ImplLine.ToString);
    var DRows: TArray<TSymRow>:= GetRows(Fx, Db, 'qrowfix.TThing.Doubled');
    FRec.Add(IdS2Two, Length(DRows) = 2, 'rows=' + Spans(DRows));
    var NoBody, HasBody: TArray<TSymRow>;
    for var R: TSymRow in DRows do
      if R.Impl <= 0 then
        NoBody:= NoBody + [R]
      else
        HasBody:= HasBody + [R];
    FRec.Add(IdS2One, (Length(NoBody) = 1) and (Length(HasBody) = 1), 'noBody=' + Length(NoBody).ToString + ' hasBody=' + Length(HasBody).ToString);
    FRec.Add(IdS2Tie, (Length(DRows) = 2) and (DRows[0].Impl <= 0), 'rows=' + Spans(DRows));
    var DDef: Integer:= HoverDefLine(Fx, Db, 'qrowfix.TThing.Doubled', Raw, Mined, MinedCount);
    FRec.Add(IdS2Hover, (Length(HasBody) = 1) and (DDef = HasBody[0].StartLine), 'def_line=' + DDef.ToString);
    // the same answer again, for the mined return (the runner's dRaw / dObj)
    HoverDefLine(Fx, Db, 'qrowfix.TThing.Doubled', Raw, Mined, MinedCount);
    FRec.Add(IdS2Facts, (MinedCount = 1) and (Length(Mined) = 1) and SameText(Mined[0], 'FValue * 2'), Raw);

    // Control: an ordinary single-row symbol still answers
    var HRows: TArray<TSymRow>:= GetRows(Fx, Db, 'qrowfix.THolder');
    FRec.Add(IdCOne, Length(HRows) = 1, 'rows=' + Length(HRows).ToString);
    var HDef: Integer:= HoverDefLine(Fx, Db, 'qrowfix.THolder', Raw, Mined, MinedCount);
    FRec.Add(IdCHover, (Length(HRows) = 1) and (HDef = HRows[0].StartLine), 'def_line=' + HDef.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12HoverQnameRowOrderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12HoverQnameRowOrderTest.T1HoverQnameRowOrderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverQnameRowOrderCheck', [IdS1Order, IdS1Two, IdS1One, IdS1Which, IdS1Tie, IdS1Hover, IdS2Order, IdS2Two, IdS2One,
    IdS2Tie, IdS2Hover, IdS2Facts, IdCOne, IdCHover]);
  TDUnitX.RegisterTestFixture(TDLT4fs12HoverQnameRowOrderTest);

end.
