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
    /// <summary>The server unit loads and saves &lt;column&gt;_Stored through AsFloat; the regions of the binary stream are
    /// those of the unbound unit.</summary>
    [Test] procedure DatabaseAndStreamStayDouble;
    /// <summary>`&lt;DOMAIN&gt;:none --save`, then a run without the option: every unit is byte for byte the unbound one.</summary>
    [Test] procedure RemovedBindingGivesDoubleBack;
    /// <summary>`repo ddl` writes the domain and its columns. refresh-schema of that script keeps the saved binding; seed-fb of
    /// it into an empty repository gives the same script again and, with the option, the same unit.</summary>
    /// <remarks>A binding is a repository setting, no DDL: a new repository needs the option once.</remarks>
    [Test] procedure DdlRoundTripKeepsDomain;
    /// <summary>Control (GREEN before too): without a binding the properties are double.</summary>
    [Test] procedure ControlWithoutBindingDouble;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Process;

const
  { the older stream form beside the binary one: regions 10 / 11 are compared too }
  FORM_BOTH: TArray<string> = ['--stream-form', 'both'];
  AREA = 'v260ormdur26';
  BIND = 'D_DURATION:type=System.TimeSpan.TTimeSpan;read=uBindFx.DaysToSpan;write=uBindFx.SpanToDays;same=uBindFx.SameSpan';
  U_PAS = '\orm\uDUR26.PAS';
  S_PAS = '\srv\uDUR26_SERVER.PAS';

function IsProperty(const pText, pColumn, pType: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\bproperty ' + pColumn + '\s*:\s*' + pType + '\b', [roIgnoreCase]);
end;

{ the text of one DB-RAD region, markers included }
function Region(const pText, pId: string): string;
begin
  Result:= TRegEx.Match(pText, '\{\$REGION ''DB-RAD ' + pId + ' hash.*?\{\$ENDREGION ''DB-RAD ' + pId + '''\}', [roSingleLine]).Value;
  Assert.AreNotEqual('', Result, 'no region ' + pId);
end;

{ an interface unit gets a new GUID in every run }
function NoGuid(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\[''\{[0-9A-F-]+\}''\]', '');
end;

procedure TDLV260OrmDur26.SetupFixture;
begin
  try
    FRig:= TBindRig.Create(AREA, AREA, 'dur.sql');
    FRig.Generate('base', FORM_BOTH);
    FRig.Generate('bound', FORM_BOTH + [OPT_BIND, BIND, '--save']);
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

procedure TDLV260OrmDur26.DatabaseAndStreamStayDouble;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var S: string:= FRig.Text('bound' + S_PAS);
  for var Column: string in ['RUN_TIME', 'SETUP_TIME'] do
  begin
    Assert.IsTrue(TRegEx.IsMatch(Region(S, '8'), 'pObj\.' + Column + '_Stored:= FQryLoad\.Fields\[\d\]\.AsFloat'), 'load ' + Column);
    Assert.IsTrue(TRegEx.IsMatch(Region(S, '9'), 'FQrySave\.Params\[\d\]\.AsFloat:= pObj\.' + Column + '_Stored'), 'save ' + Column);
  end;
  for var Id: string in ['1', '10', '11', '18', '19'] do
    Assert.AreEqual(Region(FRig.Text('base' + U_PAS), Id), Region(FRig.Text('bound' + U_PAS), Id), 'region ' + Id);
end;

procedure TDLV260OrmDur26.RemovedBindingGivesDoubleBack;
var
  Rig: TBindRig;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Rig:= TBindRig.Create(AREA + 'n', AREA, 'dur.sql');
  try
    Rig.Generate('bound', FORM_BOTH + [OPT_BIND, BIND, '--save']);
    Assert.IsTrue(IsProperty(Rig.Text('bound' + U_PAS), 'RUN_TIME', 'TTimeSpan'), 'control: bound first');
    Rig.Generate('off', FORM_BOTH + [OPT_BIND, 'D_DURATION:none', '--save']);
    Rig.Generate('later', FORM_BOTH);
    for var Dir: string in ['off', 'later'] do
      for var F: string in [U_PAS, '\orm\iDUR26.PAS', S_PAS, '\cli\uDUR26_CLIENT.PAS'] do
        Assert.AreEqual(NoGuid(FRig.Text('base' + F)), NoGuid(Rig.Text(Dir + F)), Dir + F);
  finally
    Rig.Free;
  end;
end;

{ repo ddl of pRepo into the folder pDir; every script joined, without the header line that names the repository file }
function Ddl(pRig: TBindRig; const pRepo, pDir: string): string;
begin
  var R: TDLProcResult:= pRig.VerbOn(pRepo, 'ddl', ['--output', pRig.P(pDir)]);
  Assert.AreEqual(0, R.ExitCode, 'repo ddl: ' + Copy(R.Both, 1, MSG_LEN));
  var Parts: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(pRig.P(pDir), '*.sql') do
    Parts:= Parts + [TFile.ReadAllText(F)];
  Result:= TRegEx.Replace(string.Join(#13#10, Parts), '(?m)^-- repository: .*$', '');
end;

procedure TDLV260OrmDur26.DdlRoundTripKeepsDomain;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Script: string:= Ddl(FRig, FRig.Repo, 'ddl');
  Assert.IsTrue(TRegEx.IsMatch(Script, 'CREATE DOMAIN "?D_DURATION"? AS DOUBLE PRECISION'), Copy(Script, 1, MSG_LEN));
  FRig.Fx.Put('again.sql', Script);
  var R: TDLProcResult:= FRig.Verb('refresh-schema', ['--ddl', FRig.P('again.sql'), '--apply']);
  Assert.AreEqual(0, R.ExitCode, 'refresh-schema: ' + Copy(R.Both, 1, MSG_LEN));
  FRig.Generate('again', FORM_BOTH);
  Assert.IsTrue(IsProperty(FRig.Text('again' + U_PAS), 'RUN_TIME', 'TTimeSpan'), 'the binding is lost after a DDL round trip');
  Assert.AreEqual(FRig.Text('bound' + U_PAS), FRig.Text('again' + U_PAS));

  var Second: string:= FRig.P('second.dlrepo');
  R:= FRig.VerbOn(Second, 'init', []);  // dl:ok split-variable@62be -- REVIEWED 2026-12-24 SELFLZ26: the result of the call above, asserted on the next line
  Assert.AreEqual(0, R.ExitCode, 'repo init: ' + Copy(R.Both, 1, MSG_LEN));
  R:= FRig.VerbOn(Second, 'seed-fb', ['--ddl', FRig.P('again.sql'), '--apply']);  // dl:ok split-variable@7cb6 -- REVIEWED 2026-12-24 SELFLZ26: the result of the call above, asserted on the next line
  Assert.AreEqual(0, R.ExitCode, 'seed-fb: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Script, Ddl(FRig, Second, 'ddl2'), 'the script of the second repository');
  TDirectory.CreateDirectory(FRig.P('second\orm'));
  R:= FRig.VerbOn(Second, 'gen-orm', FORM_BOTH + ['--code-dir', FRig.P('second\orm'), '--apply', '--no-backup', '--no-manifest', OPT_BIND, BIND]);  // dl:ok split-variable@d722 -- REVIEWED 2026-12-24 SELFLZ26: the result of the call above, asserted on the next line
  Assert.AreEqual(0, R.ExitCode, 'gen-orm: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(FRig.Text('bound' + U_PAS), FRig.Text('second' + U_PAS), 'the unit of the second repository');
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
