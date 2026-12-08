unit DLT.T3s9.V165ExtCtor;

/// <summary>Twin of run_v165_EXT_CTOR.ps1 (1.65 lane EXT-CTOR): an attributed routine keeps its kind and class-ness, and an overloaded routine's implementation binds by parameter list (fixture tests\fixtures\v165\extctor: TPick, TGreedy, TPlain, TSolo and the paren unit). N1..N11 are the negatives (attributed constructors stored as 'method', attributed class routines losing is_class_method, a parameterless overload's body going to the last same-name overload); P1..P12 the positive controls; S1 pins the declaration span (start_line of an attributed routine is its first attribute line).</summary>
/// <remarks>26 runner checks -> 26 tests, 1:1 (ids = the runner's Check names): index built, the 15-row instrument, N1..N11, P1..P12, S1. The runner's default scratch folder is a bare C:\TEMP\draglint_v165_extctor_PID; the twin works in a scratch folder under the run root (TDLWorkDir), so nothing is written to a bare C:\TEMP. The engine is a SPAWNED engine (DLT.T3s1.Common TT3.Go; `sql --json --limit 0`, rows are positional arrays). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_EXT_CTOR.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165ExtCtorTest = class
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
    procedure T1ExtCtorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

type
  /// <summary>One `Want` line of the runner: id, row key, column, expected value.</summary>
  TSpec = record
    Id: string;
    Key: string;
    Field: string;
    Expected: string;
  end;

const
  ID_INDEX = 'index built';
  ID_ROWS = 'rows read back (instrument: 15 member routines)';
  ROW_COUNT = 15;
  QUERY = 'SELECT s.qualified_name || ''|'' || COALESCE(s.signature, ''''), s.kind, s.start_line, s.impl_start_line, s.is_class_method, ' +
    '(SELECT COUNT(*) FROM symbol_docs d WHERE d.symbol_id = s.id), (SELECT COUNT(*) FROM attributes a WHERE a.symbol_id = s.id) ' +
    'FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE p.name IN (''TPick'', ''TGreedy'', ''TPlain'', ''TSolo'', ''TParen'')';
  PICK_A = 'CtorUnit.TPick.Create|(const pA: Integer)';
  PICK_AB = 'CtorUnit.TPick.Create|(const pA: Integer; const pB: string)';
  GR_NONE = 'CtorUnit.TGreedy.Create|';
  GR_B = 'CtorUnit.TGreedy.Create|(const pB: string)';
  GO_NONE = 'CtorUnit.TPlain.Go|';
  GO_A = 'CtorUnit.TPlain.Go|(const pA: Integer)';
  PR_NONE = 'ParenUnit.TParen.Create|()';
  PR_B = 'ParenUnit.TParen.Create|(const pB: string)';
  SPECS: array[0..22] of TSpec = (
    (Id: 'N1 [Inject] overloaded constructor is a constructor'; Key: PICK_A; Field: 'Kind'; Expected: 'constructor'),
    (Id: 'N2 [Inject] single constructor is a constructor'; Key: 'CtorUnit.TSolo.Make|(const pA: Integer)'; Field: 'Kind'; Expected: 'constructor'),
    (Id: 'N3 [Inject] class constructor is a constructor'; Key: 'CtorUnit.TSolo.Boot|'; Field: 'Kind'; Expected: 'constructor'),
    (Id: 'N4 [Inject] class constructor keeps is_class_method'; Key: 'CtorUnit.TSolo.Boot|'; Field: 'Cls'; Expected: '1'),
    (Id: 'N5 [Inject] class function keeps is_class_method'; Key: 'CtorUnit.TSolo.Build|: TSolo'; Field: 'Cls'; Expected: '1'),
    (Id: 'N6 parameterless overload ctor binds its own body'; Key: GR_NONE; Field: 'Impl'; Expected: '55'),
    (Id: 'N7 parameter overload ctor binds its own body'; Key: GR_B; Field: 'Impl'; Expected: '60'),
    (Id: 'N8 parameterless overload method binds its own body'; Key: GO_NONE; Field: 'Impl'; Expected: '96'),
    (Id: 'N9 parameter overload method binds its own body'; Key: GO_A; Field: 'Impl'; Expected: '100'),
    (Id: 'N10 empty-parens overload ctor Create() binds its own body'; Key: PR_NONE; Field: 'Impl'; Expected: '16'),
    (Id: 'N11 string overload next to Create() binds its own body'; Key: PR_B; Field: 'Impl'; Expected: '21'),
    (Id: 'P1 plain constructor stays a constructor'; Key: 'CtorUnit.TPlain.Create|(const pA: Integer)'; Field: 'Kind'; Expected: 'constructor'),
    (Id: 'P2 plain constructor impl line'; Key: 'CtorUnit.TPlain.Create|(const pA: Integer)'; Field: 'Impl'; Expected: '65'),
    (Id: 'P3 non-attributed overload ctor stays a constructor'; Key: GR_NONE; Field: 'Kind'; Expected: 'constructor'),
    (Id: 'P4 [Inject] procedure stays a method'; Key: 'CtorUnit.TPlain.Setup|(const pA: Integer)'; Field: 'Kind'; Expected: 'method'),
    (Id: 'P5 [Inject] procedure is not a class method'; Key: 'CtorUnit.TPlain.Setup|(const pA: Integer)'; Field: 'Cls'; Expected: '0'),
    (Id: 'P6 [Inject] class function stays a method'; Key: 'CtorUnit.TSolo.Build|: TSolo'; Field: 'Kind'; Expected: 'method'),
    (Id: 'P7 reverse-order overloads: Run(A) body'; Key: 'CtorUnit.TPlain.Run|(const pA: Integer)'; Field: 'Impl'; Expected: '78'),
    (Id: 'P8 reverse-order overloads: Run(B) body'; Key: 'CtorUnit.TPlain.Run|(const pB: string)'; Field: 'Impl'; Expected: '74'),
    (Id: 'P9 reverse-order attributed overloads: Create(A) body'; Key: PICK_A; Field: 'Impl'; Expected: '50'),
    (Id: 'P10 reverse-order attributed overloads: Create(A,B) body'; Key: PICK_AB; Field: 'Impl'; Expected: '45'),
    (Id: 'P11 doc above the attribute still documents the ctor'; Key: PICK_A; Field: 'Docs'; Expected: '1'),
    (Id: 'P12 attribute row still targets the ctor'; Key: PICK_A; Field: 'Attrs'; Expected: '1'));
  ID_S1 = 'S1 declaration span: start_line = attribute line';
  S1_START = '14';

/// <summary>The column index of a field name in the query above (0 is the key).</summary>
function ColOf(const pField: string): Integer;
begin
  Result:= 1 + IndexStr(pField, ['Kind', 'Start', 'Impl', 'Cls', 'Docs', 'Attrs']);
end;

procedure TDLT3s9V165ExtCtorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9extctor');
  var Rows: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    Fx.CopyFixture('tests\fixtures\v165\extctor', 'fx');
    var Db: string:= Fx.P('fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    FRec.Add(ID_INDEX, TFile.Exists(Db));
    var Got: TTwinRows:= TT9.SqlAll(Fx, Db, QUERY);
    for var R: TArray<string> in Got.Rows do
      Rows.AddOrSetValue(R[0], R);
    FRec.Add(ID_ROWS, Rows.Count = ROW_COUNT, 'got ' + IntToStr(Rows.Count) + ' rows');
    for var S: TSpec in SPECS do
    begin
      var Value: string:= '<no row>';
      var Row: TArray<string>;
      if Rows.TryGetValue(S.Key, Row) then
        Value:= Row[ColOf(S.Field)];
      FRec.Add(S.Id, SameText(Value, S.Expected), Format('%s %s=''%s'', expected ''%s''', [S.Key, S.Field, Value, S.Expected]));
    end;
    var StartVal: string:= '<no row>';
    var StartRow: TArray<string>;
    if Rows.TryGetValue(PICK_A, StartRow) then
      StartVal:= StartRow[ColOf('Start')];
    FRec.Add(ID_S1, SameText(StartVal, S1_START), Format('%s Start=''%s'', expected ''%s''', [PICK_A, StartVal, S1_START]));
  finally
    Rows.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s9V165ExtCtorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165ExtCtorTest.T1ExtCtorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [ID_INDEX, ID_ROWS];
  for var S: TSpec in SPECS do
    Result:= Result + [S.Id];
  Result:= Result + [ID_S1];
end;

initialization
  TC4Registry.Add('T1ExtCtorCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s9V165ExtCtorTest);

end.
