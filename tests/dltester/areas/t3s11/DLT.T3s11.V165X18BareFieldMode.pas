unit DLT.T3s11.V165X18BareFieldMode;

/// <summary>Twin of run_v165_X18_bare_field_mode.ps1 (1.65 EXT165-W2 row X18): a field / property of the method's own class accessed BARE (`Inc(FCount)`, `FX := 1`) or through Self (`Self.FCount := 3`) carries refs.access_mode like a dotted member access (X6-1). Values: read | write | readwrite | var | addr. Fixture tests\fixtures\v165\x18-bare-field-mode\uBare.pas: ten positive sites (lines 32 .. 65) and five negatives that must stay NULL (a local, a parameter that hides a field, a local of a free routine named like a field, the `Self` read itself).</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (ids = the runner's Check names). The fixture folder is copied into a scratch folder and indexed by a SPAWNED engine (DLT.T3s3.Common TT3s3); the refs come from `sql --json`, whose rows are positional (mapped on the column names). A NULL access_mode is asked for explicitly (`access_mode IS NULL`), because the JSON mapping turns NULL into an empty cell. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_X18_bare_field_mode.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11V165X18BareFieldModeTest = class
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
    procedure T1X18Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;

type
  /// <summary>One expected site of the runner: fixture line, name and the access mode (or '?' for the subscript store).</summary>
  TSite = record
    Ln: Integer;
    Nm: string;
    Am: string;
  end;

const
  ID_QUERY = 'X18 query answers';
  WANT: array[0..9] of TSite = (
    (Ln: 32; Nm: 'FCount'; Am: 'readwrite'), (Ln: 33; Nm: 'FX'; Am: 'write'), (Ln: 34; Nm: 'FFlag'; Am: 'read'),
    (Ln: 36; Nm: 'FTotal'; Am: 'var'), (Ln: 37; Nm: 'FX'; Am: 'addr'), (Ln: 38; Nm: 'FTotal'; Am: 'readwrite'),
    (Ln: 39; Nm: 'FCount'; Am: 'write'), (Ln: 40; Nm: 'FFlag'; Am: 'read'), (Ln: 42; Nm: 'Count'; Am: 'write'),
    (Ln: 65; Nm: 'FArr'; Am: '?'));
  NONE: array[0..4] of TSite = (
    (Ln: 35; Nm: 'b'; Am: ''), (Ln: 37; Nm: 'p'; Am: ''), (Ln: 39; Nm: 'Self'; Am: ''), (Ln: 47; Nm: 'FX'; Am: ''),
    (Ln: 54; Nm: 'FCount'; Am: ''));
  QUERY = 'SELECT start_line AS ln, start_col AS col, kind AS k, name_text AS nm, access_mode AS am, access_mode IS NULL AS anull FROM refs ' +
    'WHERE kind IN (''read'', ''write'') AND start_line BETWEEN 30 AND 66';

function IdWant(const pS: TSite): string;
begin
  Result:= 'X18 line ' + IntToStr(pS.Ln) + ' ' + pS.Nm + ' = ' + pS.Am;
end;

function IdNone(const pS: TSite): string;
begin
  Result:= 'negative line ' + IntToStr(pS.Ln) + ' ' + pS.Nm + ' stays NULL';
end;

/// <summary>The runner's At: the single row at a line with a name, or -1 when there are none or several.</summary>
function At(const pR: TTwinRows; pLn: Integer; const pNm: string): Integer;
begin
  var X: TArray<Integer>:= pR.Idx(['ln', IntToStr(pLn), 'nm', pNm]);
  Result:= (if Length(X) = 1 then X[0] else -1);
end;

procedure TDLT3s11V165X18BareFieldModeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11x18');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v165\x18-bare-field-mode', 'x18');
    var Ok: Boolean;
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, QUERY, Ok);
    FRec.Add(ID_QUERY, Ok, '');
    for var S: TSite in WANT do
    begin
      var X: Integer:= At(R, S.Ln, S.Nm);
      FRec.Add(IdWant(S), (X >= 0) and (R.Cell(X, 'am') = S.Am), 'got=' + (if X >= 0 then R.Cell(X, 'am') else 'no row'));
    end;
    for var S: TSite in NONE do
    begin
      var X: Integer:= At(R, S.Ln, S.Nm);
      FRec.Add(IdNone(S), (X >= 0) and (R.Cell(X, 'anull') = '1'), 'got=' + (if X >= 0 then R.Cell(X, 'am') else 'no row'));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11V165X18BareFieldModeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11V165X18BareFieldModeTest.T1X18Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_QUERY];
  for var S: TSite in WANT do
    Ids:= Ids + [IdWant(S)];
  for var S: TSite in NONE do
    Ids:= Ids + [IdNone(S)];
  TC4Registry.Add('T1X18Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s11V165X18BareFieldModeTest);

end.
