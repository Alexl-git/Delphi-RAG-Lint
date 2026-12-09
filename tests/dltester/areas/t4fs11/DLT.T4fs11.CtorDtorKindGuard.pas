unit DLT.T4fs11.CtorDtorKindGuard;

/// <summary>Twin of run_ctor_dtor_kind_guard.ps1 (DTEST4F slice 11, 1.68/1.69, under the parity gate): a constructor declared inside a class must be indexed as kind constructor and a destructor as kind destructor. Fixture CtorKinds.pas (TWidget with Create / Destroy / Reset / Describe plus the unit-level constructor MakeLoose) is indexed once; CASE A the class members Create / Destroy, CASE B the unit-level MakeLoose, CASE C the positive control: a class procedure and a class function stay kind method.</summary>
/// <remarks>Twin of run_ctor_dtor_kind_guard.ps1, check for check (6 labels, loop-free): `fixture indexed`, the two CASE A kinds, the CASE B kind, the two CASE C kinds. The kind of a name is the first `query --name X --db DB --json` row whose name equals X (stdout only, as the runner discards stderr); '&lt;no json&gt;' / '&lt;not found&gt;' as in the runner. Spawns the engine on a scratch DB; no real DB. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ctor_dtor_kind_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CtorDtorKindGuardTest = class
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
    procedure T1CtorKindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdFix = 'fixture indexed';
  IdCreate = 'TWidget.Create is kind=constructor';
  IdDestroy = 'TWidget.Destroy is kind=destructor';
  IdLoose = 'MakeLoose is kind=constructor';
  IdReset = 'a class procedure is still kind=method';
  IdDescribe = 'a class function  is still kind=method';
  Src = 'unit CtorKinds;'#10#10'interface'#10#10'type'#10'  TWidget = class'#10'    public'#10'      constructor Create(const AName: string);'#10 +
    '      destructor  Destroy; override;'#10'      procedure   Reset;'#10'      function    Describe: string;'#10'  end;'#10#10 +
    'constructor MakeLoose(AValue: Integer);'#10#10'implementation'#10#10'constructor TWidget.Create(const AName: string);'#10'begin'#10'end;'#10#10 +
    'destructor TWidget.Destroy;'#10'begin'#10'  inherited;'#10'end;'#10#10'procedure TWidget.Reset;'#10'begin'#10'end;'#10#10 +
    'function TWidget.Describe: string;'#10'begin'#10'  Result := '''';'#10'end;'#10#10'constructor MakeLoose(AValue: Integer);'#10'begin'#10'end;'#10#10'end.'#10;

/// <summary>The runners' KindOf: the kind of the first query row named pName ('&lt;no json&gt;' / '&lt;not found&gt;' as in the runner).</summary>
function KindOf(pFx: TC4Fx; const pDb, pName: string): string;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']);
  var Text: string:= R.StdOut.Trim;
  var Start: Integer:= Text.IndexOf('[');
  var Brace: Integer:= Text.IndexOf('{');
  if (Start < 0) or ((Brace >= 0) and (Brace < Start)) then
    Start:= Brace;
  var J: TJSONValue:= (if Start >= 0 then TJSONObject.ParseJSONValue(Text.Substring(Start)) else nil);
  try
    if J = nil then
      Exit('<no json>');
    Result:= '<not found>';
    var Count: Integer:= (if J is TJSONArray then TJSONArray(J).Count else 1);
    for var I: Integer:= 0 to Count - 1 do
    begin
      var Row: TJSONValue:= (if J is TJSONArray then TJSONArray(J).Items[I] else J);
      if SameText(Row.GetValue<string>('name', ''), pName) then
        Exit(Row.GetValue<string>('kind', ''));
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4fs11CtorDtorKindGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-ctorkind');
  try
    Fx.Put('CtorKinds.pas', Src);
    var Db: string:= TT4fDb.Guard(Fx.P('ctorkinds.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('CtorKinds.pas'), '--db', Db]);
    FRec.Add(IdFix, TFile.Exists(Db), Db);
    if not TFile.Exists(Db) then
      Exit;
    var KCreate: string:= KindOf(Fx, Db, 'Create');
    var KDestroy: string:= KindOf(Fx, Db, 'Destroy');
    FRec.Add(IdCreate, KCreate = 'constructor', 'got: ' + KCreate);
    FRec.Add(IdDestroy, KDestroy = 'destructor', 'got: ' + KDestroy);
    var KLoose: string:= KindOf(Fx, Db, 'MakeLoose');
    FRec.Add(IdLoose, KLoose = 'constructor', 'got: ' + KLoose);
    var KReset: string:= KindOf(Fx, Db, 'Reset');
    var KDescribe: string:= KindOf(Fx, Db, 'Describe');
    FRec.Add(IdReset, KReset = 'method', 'got: ' + KReset);
    FRec.Add(IdDescribe, KDescribe = 'method', 'got: ' + KDescribe);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CtorDtorKindGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CtorDtorKindGuardTest.T1CtorKindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CtorKindCheck', [IdFix, IdCreate, IdDestroy, IdLoose, IdReset, IdDescribe]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CtorDtorKindGuardTest);

end.
