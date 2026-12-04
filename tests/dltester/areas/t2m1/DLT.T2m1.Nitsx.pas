unit DLT.T2m1.Nitsx;

/// <summary>Twin of run_v156_NITSX.ps1: call_literal_args tells the truth (lit_kind of an identifier argument; the decoded value of a string argument as hex) over tests\fixtures\v156-nitsx via sql --json.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_NITSX.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1NitsxTest = class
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
    procedure M1NitsxCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit;

type
  /// <summary>Wanted lit_kind of one Take argument.</summary>
  TKindWant = record
    /// <summary>The argument text.</summary>
    Name: string;
    /// <summary>The wanted lit_kind.</summary>
    Kind: string;
  end;

  /// <summary>Wanted decoded value (as hex) of one Say argument.</summary>
  TValWant = record
    /// <summary>Label of the literal shape.</summary>
    Name: string;
    /// <summary>UTF-8 bytes of the decoded value as hex.</summary>
    Hex: string;
  end;

const
  WantKind: array[0..7] of TKindWant = (
    (Name: 'LOCAL_CONST'; Kind: 'const'), (Name: 'TYPED_CONST'; Kind: 'const'), (Name: 'cGreen'; Kind: 'const'), (Name: 'TMode.mB'; Kind: 'const'),
    (Name: 'Application'; Kind: 'ident'), (Name: 'Screen.ActiveForm'; Kind: 'ident'), (Name: 'OTHER_UNIT_CONST'; Kind: 'ident'), (Name: 'TOther.oX'; Kind: 'ident'));
  WantVal: array[0..5] of TValWant = (
    (Name: 'concat ''A''#13''B'''; Hex: '410D42'),
    (Name: 'doubled quote ''it''''s'''; Hex: '69742773'),
    (Name: 'control only #13#10'; Hex: '0D0A'),
    (Name: 'hex code ''x''#$41'; Hex: '7841'),
    (Name: 'plain'; Hex: '706C61696E'),
    (Name: 'triple-quoted'; Hex: '66697273740D0A20207365636F6E64'));
procedure TDLT2m1NitsxTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mnitsx');
  try
    Fx.CopyFixture('tests\fixtures\v156-nitsx', 'fx');
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    var Rows: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT a.callee_name AS callee, a.lit_kind AS lk, a.value AS val, hex(a.value) AS hx FROM call_literal_args a ORDER BY a.file_id, a.ordinal', '100000');
    var Take: TArray<Integer>:= Rows.Idx(['callee', 'Take']);
    var Say: TArray<Integer>:= Rows.Idx(['callee', 'Say']);
    FRec.Add('control Take(LOCAL_CONST) is a const row', Rows.CountWhere(['callee', 'Take', 'val', 'LOCAL_CONST', 'lk', 'const']) = 1, 'no such row');
    FRec.Add('control Say(plain) is a string row', Rows.CountWhere(['callee', 'Say', 'val', 'plain', 'lk', 'string']) = 1, 'no such row');
    for var I: Integer:= 0 to High(WantKind) do
    begin
      var N: Integer:= Rows.CountWhere(['callee', 'Take', 'val', WantKind[I].Name]);
      var Hit: Integer:= Rows.CountWhere(['callee', 'Take', 'val', WantKind[I].Name, 'lk', WantKind[I].Kind]);
      FRec.Add('N8 Take(' + WantKind[I].Name + ')', (N = 1) and (Hit = 1), 'rows=' + IntToStr(N) + ' with kind ' + WantKind[I].Kind + ': ' + IntToStr(Hit));
    end;
    FRec.Add('N8 Take rows total = 8', Length(Take) = Length(WantKind), 'n=' + IntToStr(Length(Take)));
    var Bad: Integer:= 0;
    for var R: Integer:= 0 to Rows.Count - 1 do
      if not (SameText(Rows.Cell(R, 'lk'), 'string') or SameText(Rows.Cell(R, 'lk'), 'number') or SameText(Rows.Cell(R, 'lk'), 'const') or SameText(Rows.Cell(R, 'lk'), 'ident')) then
        Inc(Bad);
    FRec.Add('N8 lit_kind is one of string / number / const / ident', (Rows.Count > 0) and (Bad = 0), 'bad=' + IntToStr(Bad));
    for var I: Integer:= 0 to High(WantVal) do
      FRec.Add('N9 ' + WantVal[I].Name, Rows.CountWhere(['callee', 'Say', 'lk', 'string', 'hx', WantVal[I].Hex]) >= 1, 'no string row with hex ' + WantVal[I].Hex);
    var NotString: Integer:= 0;
    for var R: Integer in Say do
      if Rows.Cell(R, 'lk') <> 'string' then
        Inc(NotString);
    FRec.Add('N9 Say rows total = 6, all string', (Length(Say) = Length(WantVal)) and (NotString = 0), 'n=' + IntToStr(Length(Say)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1NitsxTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1NitsxTest.M1NitsxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1NitsxCheck', ['index exit 0', 'control Take(LOCAL_CONST) is a const row', 'control Say(plain) is a string row', 'N8 Take(LOCAL_CONST)', 'N8 Take(TYPED_CONST)', 'N8 Take(cGreen)', 'N8 Take(TMode.mB)', 'N8 Take(Application)', 'N8 Take(Screen.ActiveForm)', 'N8 Take(OTHER_UNIT_CONST)', 'N8 Take(TOther.oX)', 'N8 Take rows total = 8', 'N8 lit_kind is one of string / number / const / ident', 'N9 concat ''A''#13''B''', 'N9 doubled quote ''it''''s''', 'N9 control only #13#10', 'N9 hex code ''x''#$41', 'N9 plain', 'N9 triple-quoted', 'N9 Say rows total = 6, all string']);
  TDUnitX.RegisterTestFixture(TDLT2m1NitsxTest);

end.