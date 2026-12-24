unit DLT.V260ormdur26.Duration;

/// <summary>2.6 ORMDUR26: a DOUBLE domain of days bound to System.TimeSpan.TTimeSpan. The database, the dataset field and
/// the binary stream keep Double days; the object shows a TTimeSpan; load and save without an edit keep every bit.</summary>
/// <remarks>Built on the binding of ORMBIND26 (TBindRig, option --domain-bind). Category v260ormdur26.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260ormbind26.Common;

type
  /// <summary>Durations as TTimeSpan.</summary>
  [TestFixture]
  [Category('v260ormdur26')]
  TDLV260OrmDur26 = class
  strict private
    FSetupError: string;
    FRig: TBindRig;
  public
    /// <summary>Generates the units without (base) and with the saved binding (bound).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every column of the domain is a TTimeSpan; DurTrip compiles and its values come back bit for bit.</summary>
    [Test] procedure RoundTripBitExact;
    /// <summary>Both columns of the domain are bound, a DOUBLE column outside it stays double.</summary>
    [Test] procedure OnlyColumnsOfTheDomain;
    /// <summary>`repo ddl` writes the domain and its columns; seed-fb of that gives the same bound unit.</summary>
    [Test] procedure DdlRoundTripKeepsDomain;
    /// <summary>Control (GREEN before too): without a binding the properties are double.</summary>
    [Test] procedure ControlWithoutBindingDouble;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Process;

const
  AREA = 'v260ormdur26';
  BIND = 'D_DURATION:type=System.TimeSpan.TTimeSpan;read=uBindFx.DaysToSpan;write=uBindFx.SpanToDays;same=uBindFx.SameSpan';
  U_PAS = '\orm\uDUR26.PAS';

function IsProperty(const pText, pColumn, pType: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\bproperty ' + pColumn + '\s*:\s*' + pType + '\b', [roIgnoreCase]);
end;

procedure TDLV260OrmDur26.SetupFixture;
begin
  try
    FRig:= TBindRig.Create(AREA, AREA, 'dur.sql');
    FRig.Generate('base', []);
    FRig.Generate('bound', [OPT_BIND, BIND, '--save']);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v260 ORMDESIGN26: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV260OrmDur26.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

procedure TDLV260OrmDur26.RoundTripBitExact;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', FRig.CompileAndRun('bound', 'DurTrip'));
end;

procedure TDLV260OrmDur26.OnlyColumnsOfTheDomain;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var U: string:= FRig.Text('bound' + U_PAS);
  Assert.IsTrue(IsProperty(U, 'RUN_TIME', 'TTimeSpan'), 'RUN_TIME');
  Assert.IsTrue(IsProperty(U, 'SETUP_TIME', 'TTimeSpan'), 'SETUP_TIME');
  Assert.IsTrue(IsProperty(U, 'PLAIN', 'double'), 'PLAIN');
end;

procedure TDLV260OrmDur26.DdlRoundTripKeepsDomain;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var R: TDLProcResult:= FRig.Verb('ddl', ['--output', FRig.P('ddl')]);
  Assert.AreEqual(0, R.ExitCode, 'repo ddl: ' + Copy(R.Both, 1, MSG_LEN));
  var Parts: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(FRig.P('ddl'), '*.sql') do
    Parts:= Parts + [TFile.ReadAllText(F)];
  var Script: string:= string.Join(#13#10, Parts);
  Assert.IsTrue(TRegEx.IsMatch(Script, 'CREATE DOMAIN "?D_DURATION"? AS DOUBLE PRECISION'), Copy(Script, 1, MSG_LEN));
  FRig.Fx.Put('again.sql', Script);
  R:= FRig.Verb('seed-fb', ['--ddl', FRig.P('again.sql'), '--apply']);
  Assert.AreEqual(0, R.ExitCode, 'seed-fb: ' + Copy(R.Both, 1, MSG_LEN));
  FRig.Generate('again', []);
  Assert.IsTrue(IsProperty(FRig.Text('again' + U_PAS), 'RUN_TIME', 'TTimeSpan'), 'the binding is lost after a DDL round trip');
  Assert.AreEqual(FRig.Text('bound' + U_PAS), FRig.Text('again' + U_PAS));
end;

procedure TDLV260OrmDur26.ControlWithoutBindingDouble;
begin
  Assert.IsNotNull(FRig, FSetupError);
  Assert.IsTrue(IsProperty(FRig.Text('base' + U_PAS), 'RUN_TIME', 'double'), 'RUN_TIME');
  Assert.IsTrue(IsProperty(FRig.Text('base' + U_PAS), 'PLAIN', 'double'), 'PLAIN');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmDur26);

end.
