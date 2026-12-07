unit DLT.T4gs2.TypePrefixExceptionNoDb;

/// <summary>Twin of run_type_prefix_exception_no_db.ps1: type-name-prefix recognises an exception class when the index cannot see its ancestry (store-free lint: E-named exception chains give no finding, BadExc is asked for "E", TObject chains still ask for "T", an unknown origin stays silent) and with --db the same answers plus an E-style plain class chain.</summary>
/// <remarks>Same 6 checks as the runner (one test per Check line). The engine is SPAWNED (DLT.T3s1.Common); findings are the text lines of `lint --rule type-name-prefix` matching the rule id. Category t4gs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_type_prefix_exception_no_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs2')]
  TDLT4gs2TypePrefixExceptionNoDbTest = class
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
    procedure T1TypePrefixExceptionNoDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T3s1.Common,
  DLT.T4gs1.Common,
  DLT.T4gs2.Common;

/// <summary>The lines of one lint output that mention the rule.</summary>
function Hits(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    if TT4g.Rx(L, 'type-name-prefix') then
      Result:= Result + [L.TrimRight([#13])];
end;

/// <summary>The hits naming one type in double quotes.</summary>
function About(const pHits: TArray<string>; const pName: string): TArray<string>;
begin
  Result:= nil;
  for var H: string in pHits do
    if TT4g.Rx(H, '"' + pName + '"') then
      Result:= Result + [H];
end;

function Joined(const pHits: TArray<string>): string;
begin
  Result:= string.Join(' | ', pHits);
end;

function Cat(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= pA + pB;
end;

procedure TDLT4gs2TypePrefixExceptionNoDbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs2excnodb');
  try
    Fx.Put('p\Exc.dpr', TT4s.Fix('NoDbExc.dpr.txt'));
    Fx.Put('p\UExc.pas', TT4s.Fix('NoDbUExc.txt'));
    var U: string:= Fx.P('p\UExc.pas');
    var H: TArray<string>:= Hits(TT3.Go(Fx, ['lint', U, '--rule', 'type-name-prefix']).StdOut);
    var ExcFp: TArray<string>:= nil;
    for var N: string in ['EFooError', 'EBarError', 'EAbortLike', 'EQual'] do
      ExcFp:= Cat(ExcFp, About(H, N));
    FRec.Add('1. exception classes with an E name: no finding', Length(ExcFp) = 0, Joined(ExcFp));
    var Bad: TArray<string>:= About(H, 'BadExc');
    FRec.Add('2. BadExc = class(Exception) is asked for "E"',
      (Length(Bad) = 1) and TT4g.Rx(Bad[0], 'Exception class "BadExc" should start with the "E" prefix'), Joined(Bad));
    var W: TArray<string>:= About(H, 'Widget');
    var Ew: TArray<string>:= About(H, 'EWidget');
    FRec.Add('3. CONTROL: Widget and EWidget (class(TObject)) still asked for "T"',
      (Length(W) >= 1) and TT4g.Rx(W[0], '"T" prefix') and (Length(Ew) = 1) and TT4g.Rx(Ew[0], '"T" prefix'),
      'w=' + Joined(W) + ' ew=' + Joined(Ew));
    var Ex: TArray<string>:= About(H, 'EX');
    FRec.Add('4. EX = class(Engine): unknown origin store-free, no verdict (d5c20ad3)', Length(Ex) = 0, Joined(Ex));

    TT3.Go(Fx, ['index', '--project', Fx.P('p\Exc.dpr'), '--db', Fx.P('e.sqlite')]);
    var Hd: TArray<string>:= Hits(TT3.Go(Fx, ['lint', U, '--rule', 'type-name-prefix', '--db', Fx.P('e.sqlite')]).StdOut);
    var ExcDb: TArray<string>:= nil;
    for var N: string in ['EFooError', 'EBarError', 'EAbortLike', 'EQual'] do
      ExcDb:= Cat(ExcDb, About(Hd, N));
    var BadDb: TArray<string>:= About(Hd, 'BadExc');
    FRec.Add('5. CONTROL: with --db the same answers',
      (Length(ExcDb) = 0) and (Length(BadDb) = 1) and TT4g.Rx(BadDb[0], '"E" prefix') and (Length(About(Hd, 'EWidget')) = 1),
      'exc=' + Joined(ExcDb) + ' bad=' + Joined(BadDb));
    var Rd: TArray<string>:= About(Hd, 'TEdiReader');
    var Wr: TArray<string>:= About(Hd, 'EdiWriter');
    FRec.Add('6. with --db: class(EDIParser) where EDIParser = class(TObject) is a plain class',
      (Length(Rd) = 0) and (Length(Wr) = 1) and TT4g.Rx(Wr[0], '"T" prefix'), 'reader=' + Joined(Rd) + ' writer=' + Joined(Wr));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs2TypePrefixExceptionNoDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs2TypePrefixExceptionNoDbTest.T1TypePrefixExceptionNoDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypePrefixExceptionNoDbCheck', ['1. exception classes with an E name: no finding',
    '2. BadExc = class(Exception) is asked for "E"',
    '3. CONTROL: Widget and EWidget (class(TObject)) still asked for "T"',
    '4. EX = class(Engine): unknown origin store-free, no verdict (d5c20ad3)',
    '5. CONTROL: with --db the same answers',
    '6. with --db: class(EDIParser) where EDIParser = class(TObject) is a plain class']);
  TDUnitX.RegisterTestFixture(TDLT4gs2TypePrefixExceptionNoDbTest);

end.
