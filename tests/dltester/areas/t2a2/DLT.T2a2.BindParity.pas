unit DLT.T2a2.BindParity;

/// <summary>Every dotted `Recv.Run` call whose receiver has a declared type owning Run ends with a call_edges row to
/// uA.TWorker.Run (field, Self.field, property, public field, parameter, inherited parameter, cast, Result, for-in,
/// local, global, with, call-on-call chain); POSITIVE CONTROL: a receiver of an undeclared type stays unbound and the
/// checker flags exactly that site.</summary>
/// <remarks>Twin of tests\autotest\run_bind_parity.ps1 (16 checks -> 16 tests, same expectations; the 13 asserted
/// sites are TestCase rows). Category t2a2.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_bind_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BindParityTest = class
  strict private
    FWork: string;
    FSites: TDictionary<string, string>;
    function Bound(const pRoutine: string): Boolean;
  public
    /// <summary>Writes the fixture, indexes it, reads every `Run` call site with its bound target.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The checker sees every routine (14 sites).</summary>
    [Test] procedure SeesEverySite;
    /// <summary>Each asserted routine binds to uA.TWorker.Run.</summary>
    /// <param name="pRoutine">Routine under test (the [TestCase] value).</param>
    [Test]
    [TestCase('ViaCast', 'ViaCast')]
    [TestCase('ViaChain', 'ViaChain')]
    [TestCase('ViaField', 'ViaField')]
    [TestCase('ViaFor', 'ViaFor')]
    [TestCase('ViaGlobal', 'ViaGlobal')]
    [TestCase('ViaInherited', 'ViaInherited')]
    [TestCase('ViaLocal', 'ViaLocal')]
    [TestCase('ViaParam', 'ViaParam')]
    [TestCase('ViaProp', 'ViaProp')]
    [TestCase('ViaPub', 'ViaPub')]
    [TestCase('ViaResult', 'ViaResult')]
    [TestCase('ViaSelfField', 'ViaSelfField')]
    [TestCase('ViaWith', 'ViaWith')]
    procedure RoutineBindsToWorkerRun(const pRoutine: string);
    /// <summary>Positive control: ViaUnknown is a Run site with NO edge.</summary>
    [Test] procedure ViaUnknownStaysUnbound;
    /// <summary>Positive control: the checker flags exactly that site when it is asserted.</summary>
    [Test] procedure CheckerFlagsExactlyViaUnknown;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir,
  DLT.FX,
  DLT.T2a2;

const
  TARGET = 'uA.TWorker.Run';
  ASSERTED: array[0..12] of string = ('ViaCast', 'ViaChain', 'ViaField', 'ViaFor', 'ViaGlobal', 'ViaInherited', 'ViaLocal',
    'ViaParam', 'ViaProp', 'ViaPub', 'ViaResult', 'ViaSelfField', 'ViaWith');

function TT2a2BindParityTest.Bound(const pRoutine: string): Boolean;
var
  Got: string;
begin
  Result:= FSites.TryGetValue(pRoutine, Got) and (Got = TARGET);
end;

procedure TT2a2BindParityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2bindparity');
  FSites:= TDictionary<string, string>.Create;
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uA.pas'), TT2.Join([
    'unit uA;',
    '',
    'interface',
    '',
    'type',
    '  TWorker = class',
    '    procedure Run;',
    '    function Next: TWorker;',
    '  end;',
    '',
    '  TKid = class(TWorker)',
    '  end;',
    '',
    '  TOwner = class',
    '  private',
    '    FW: TWorker;',
    '  public',
    '    Pub: TWorker;',
    '    property Prop: TWorker read FW;',
    '    procedure ViaField;',
    '    procedure ViaSelfField;',
    '    procedure ViaProp;',
    '    procedure ViaPub;',
    '    procedure ViaParam(pW: TWorker);',
    '    procedure ViaChain;',
    '    procedure ViaInherited(pK: TKid);',
    '    procedure ViaCast(pO: TObject);',
    '    procedure ViaUnknown(pU: TNoSuchType);',
    '    function ViaResult: TWorker;',
    '    procedure ViaFor(const pL: array of TWorker);',
    '  end;',
    '',
    'var',
    '  GW: TWorker;',
    '',
    'procedure ViaLocal;',
    'procedure ViaGlobal;',
    'procedure ViaWith;',
    '',
    'implementation',
    '',
    'procedure TWorker.Run;',
    'begin',
    'end;',
    '',
    'function TWorker.Next: TWorker;',
    'begin',
    '  Result := Self;',
    'end;',
    '',
    'procedure TOwner.ViaField;',
    'begin',
    '  FW.Run;',
    'end;',
    '',
    'procedure TOwner.ViaSelfField;',
    'begin',
    '  Self.FW.Run;',
    'end;',
    '',
    'procedure TOwner.ViaProp;',
    'begin',
    '  Prop.Run;',
    'end;',
    '',
    'procedure TOwner.ViaPub;',
    'begin',
    '  Pub.Run;',
    'end;',
    '',
    'procedure TOwner.ViaParam(pW: TWorker);',
    'begin',
    '  pW.Run;',
    'end;',
    '',
    'procedure TOwner.ViaChain;',
    'begin',
    '  FW.Next.Run;',
    'end;',
    '',
    'procedure TOwner.ViaInherited(pK: TKid);',
    'begin',
    '  pK.Run;',
    'end;',
    '',
    'procedure TOwner.ViaUnknown(pU: TNoSuchType);',
    'begin',
    '  pU.Run;',
    'end;',
    '',
    'procedure TOwner.ViaCast(pO: TObject);',
    'begin',
    '  TWorker(pO).Run;',
    'end;',
    '',
    'function TOwner.ViaResult: TWorker;',
    'begin',
    '  Result := FW;',
    '  Result.Run;',
    'end;',
    '',
    'procedure TOwner.ViaFor(const pL: array of TWorker);',
    'var',
    '  W: TWorker;',
    'begin',
    '  for W in pL do',
    '    W.Run;',
    'end;',
    '',
    'procedure ViaLocal;',
    'var',
    '  W: TWorker;',
    'begin',
    '  W := TWorker.Create;',
    '  W.Run;',
    'end;',
    '',
    'procedure ViaGlobal;',
    'begin',
    '  GW.Run;',
    'end;',
    '',
    'procedure ViaWith;',
    'var',
    '  W: TWorker;',
    'begin',
    '  with W do',
    '    Run;',
    'end;',
    '',
    'end.'
    ]));
  var Db: string:= TPath.Combine(FWork, 'bp.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db, '--quiet'], FWork);
  var Res: TDLSqlResult:= TFX.Sql(Db, FWork, 'select en.name as n, ifnull((select group_concat(t.qualified_name) from call_edges e ' +
    'join symbols t on t.id=e.target_symbol_id where e.ref_id=r.id),''-'') as t from refs r join symbols en on en.id=r.enclosing_symbol_id ' +
    'where r.kind=''call'' and r.name_text=''Run'' order by en.name');
  for var I: Integer:= 0 to Res.RowCount - 1 do
    FSites.AddOrSetValue(Res.Cell(I, 'n'), Res.Cell(I, 't'));
end;

procedure TT2a2BindParityTest.TearDownFixture;
begin
  FSites.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BindParityTest.SeesEverySite;
begin
  Assert.AreEqual(14, Integer(FSites.Count), 'sites');
end;

procedure TT2a2BindParityTest.RoutineBindsToWorkerRun(const pRoutine: string);
var
  Got: string;
begin
  FSites.TryGetValue(pRoutine, Got);
  Assert.IsTrue(Bound(pRoutine), pRoutine + ' binds to ' + TARGET + '; got=' + Got);
end;

procedure TT2a2BindParityTest.ViaUnknownStaysUnbound;
var
  Got: string;
begin
  Assert.IsTrue(FSites.TryGetValue('ViaUnknown', Got) and (Got = '-'), 'ViaUnknown got=' + Got);
end;

procedure TT2a2BindParityTest.CheckerFlagsExactlyViaUnknown;
begin
  var Bad: TArray<string>:= nil;
  for var R: string in ASSERTED do
    if not Bound(R) then
      Bad:= Bad + [R];
  if not Bound('ViaUnknown') then
    Bad:= Bad + ['ViaUnknown'];
  Assert.IsTrue((Length(Bad) = 1) and (Bad[0] = 'ViaUnknown'), 'unbound=' + string.Join(',', Bad));
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BindParityTest);

end.
