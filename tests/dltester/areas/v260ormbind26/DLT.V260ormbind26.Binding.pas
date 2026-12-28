unit DLT.V260ormbind26.Binding;

/// <summary>2.6 ORMBIND26: `--domain-bind "&lt;DOMAIN&gt;:&lt;key&gt;=&lt;value&gt;;..." [--save]`, the saved binding of a domain:
/// Delphi type, read / write / same functions, optional reset function and save routine. The domain D_X_TEST is invented:
/// no domain name is known to the generator.</summary>
/// <remarks>
/// <para>Shape of a CONVERTED column (type + read + write + same): the field keeps the stored type (Double), the property
/// has the bound type and converts in Get / Set, and the public property &lt;COLUMN&gt;_Stored gives the stored value to the
/// load, save and copy regions, so nothing is converted there.</para>
/// <para>Each scratch folder is a TBindRig freed in TearDownFixture. Category v260ormbind26.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260ormbind26.Common;

type
  /// <summary>The saved domain binding, engine runs shared by the tests.</summary>
  [TestFixture]
  [Category('v260ormbind26')]
  TDLV260OrmBind26 = class
  strict private
    FSetupError: string;
    FRig: TBindRig;
    FPlain: TBindRig;
    procedure RunSetup;
    procedure Ready;
    procedure Refused(const pBind, pNamed: string);
  public
    /// <summary>Generates the plain units (dir base) and the bound ones (dir bound, saved); an error is kept and every
    /// test asserts it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>Property, getter and setter have the bound type in the class and in the interface; the field stays Double.</summary>
    [Test] procedure PropertyHasBoundType;
    /// <summary>The unit of the type and the unit of the functions are in the uses clauses.</summary>
    [Test] procedure UsesNameTypeAndFunctionUnits;
    /// <summary>The getter converts with read; the setter leaves an equal value alone (no Modified), else writes.</summary>
    [Test] procedure AccessorsConvert;
    /// <summary>Load and save move the stored value (SPENT_Stored, AsFloat), never the converted one.</summary>
    [Test] procedure LoadAndSaveUseStoredValue;
    /// <summary>Assign and AssignTo copy the stored value.</summary>
    [Test] procedure CopiesUseStoredValue;
    /// <summary>Regions 10, 11 and 19 (the binary streams) are byte-identical to the unbound unit.</summary>
    [Test] procedure StreamRegionsUnchanged;
    /// <summary>A save routine replaces the parameter line of its own domain only.</summary>
    [Test] procedure SaveRoutineOnlyForItsDomain;
    /// <summary>The generated round-trip test compares with the same function.</summary>
    [Test] procedure TestGeneratorUsesSame;
    /// <summary>Saved: a later update-orm WITHOUT the option changes nothing, exit 0, no REFUSED.</summary>
    [Test] procedure SavedBindingSurvivesUpdateWithoutOption;
    /// <summary>Saved: the binding is still used after a refresh-schema that writes a change, and after backup + restore.</summary>
    [Test] procedure SavedBindingSurvivesRefreshBackupRestore;
    /// <summary>Saved in a repository of an older schema: migrate keeps it.</summary>
    [Test] procedure SavedBindingSurvivesMigrate;
    /// <summary>--save without --apply stores nothing.</summary>
    [Test] procedure DryRunSavesNothing;
    /// <summary>`repo info --json` has the array domainBindings with domain and binding.</summary>
    [Test] procedure InfoJsonListsBinding;
    /// <summary>A reset function gives a new object its value, instead of the column default.</summary>
    [Test] procedure ResetFunctionWinsOverDefault;
    /// <summary>A unit with the reset function or the save routine of a domain nobody binds any more: REFUSED naming the
    /// routine and the option, exit 5, unit untouched.</summary>
    [Test] procedure UnknownResetAndSaveAreNeverRevertedSilently; // dl:ok feature-envy -- REVIEWED 2026-12-23 v260 ORMBIND26: a test drives the rig it owns; the assertions belong to the test
    /// <summary>A converted binding is refused for a key column, beside a column &lt;COLUMN&gt;_STORED and for a type that is
    /// no plain value; each message names the column.</summary>
    [Test] procedure ConvertedBindingRefusedByColumn;
    /// <summary>The stored setting timestamp_bind clashes with a save routine as the option does, also in gen-orm.</summary>
    [Test] procedure ClashWithTimestampSettingRefused;
    /// <summary>An enumeration column keeps its enumeration type; one note line names it.</summary>
    [Test] procedure EnumColumnIgnoresBinding;
    /// <summary>adopt-regions and upgrade-orm-headers refuse the option; gen-orm-tests refuses --save.</summary>
    [Test] procedure OptionRefusedWhereItMeansNothing;
    /// <summary>`repo info` lists the saved binding by its domain.</summary>
    [Test] procedure InfoListsBinding;
    /// <summary>`&lt;DOMAIN&gt;:none --save --apply` gives every region of the plain units back (a settings change
    /// only; a unit left in the uses clause is allowed), and a later run without the option is not refused.</summary>
    [Test] procedure NoneSavedGivesPlainUnitsBack;
    /// <summary>No binding known (never saved, no option) and a unit that has one: REFUSED, naming the option, exit 5,
    /// unit untouched.</summary>
    [Test] procedure UnknownBindingIsNeverRevertedSilently; // dl:ok feature-envy@4442 -- REVIEWED 2026-12-23 v260 ORMDESIGN26: a test drives the rig it owns; the assertions belong to the test
    /// <summary>A binding that is not complete, names an unknown key, an unknown domain or a key column is refused by
    /// name.</summary>
    [Test] procedure BadBindingsRefusedByName;
    /// <summary>A save routine for a TIMESTAMP domain together with --timestamp-bind is refused, naming both.</summary>
    [Test] procedure ClashWithTimestampBindRefused;
    /// <summary>Control: a table without a bound domain is byte-identical, and PLAIN stays double.</summary>
    [Test] procedure ControlOtherColumnsUnchanged;
    /// <summary>Control: no source file of the engine names one of ORM3's domains.</summary>
    [Test] procedure ControlNoDomainNameInSource;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, FireDAC.Comp.Client, DRagLint.FieldRepo.Schema, DLT.Paths, DLT.Process,
  DLT.WorkDir;

const
  { the older stream form beside the binary one: regions 10 / 11 are compared too }
  FORM_BOTH: TArray<string> = ['--stream-form', 'both'];
  AREA = 'v260ormbind26';
  SPAN_BIND = 'D_X_TEST:type=System.TimeSpan.TTimeSpan;read=uBindFx.DaysToSpan;write=uBindFx.SpanToDays;same=uBindFx.SameSpan';
  WHEN_BIND = 'D_X_WHEN:save=uBindFx.SaveStamp';
  RESET_KEY = 'reset=uBindFx.NoDays';
  { the schema before the current one: migrate has a step to do }
  OLD_SCHEMA = REPO_SCHEMA_VERSION - 1;
  U_PAS = '\orm\uXBIND26.PAS';
  I_PAS = '\orm\iXBIND26.PAS';
  S_PAS = '\srv\uXBIND26_SERVER.PAS';

{ the text of DB-RAD region pId, without its marker lines }
function Region(const pText, pId: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?s)\{\$REGION ''DB-RAD ' + pId + '(?: hash=\w+)?''\}(.*?)\{\$ENDREGION ''DB-RAD ' + pId + '''\}');
  Assert.IsTrue(M.Success, 'no region ' + pId);
  Result:= M.Groups[1].Value;
end;

procedure Has(const pText, pPattern, pWhat: string);
begin
  Assert.IsTrue(TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]), pWhat + ': ' + Copy(pText, 1, MSG_LEN));
end;

{ gen-orm gives every new interface a GUID of its own }
function NoGuid(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\[''\{[0-9A-F-]{36}\}''\]', '[GUID]');
end;

procedure TDLV260OrmBind26.RunSetup;
begin
  FPlain:= TBindRig.Create('v260ormbindp', AREA, 'bind.sql');
  FPlain.Generate('base', FORM_BOTH);
  FRig:= TBindRig.Create('v260ormbindb', AREA, 'bind.sql');
  FRig.Generate('base', FORM_BOTH);
  FRig.Generate('bound', FORM_BOTH + [OPT_BIND, SPAN_BIND, OPT_BIND, WHEN_BIND, '--save']);
end;

procedure TDLV260OrmBind26.SetupFixture;
begin
  try
    RunSetup;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v260 ORMDESIGN26: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV260OrmBind26.TearDownFixture;
begin
  FreeAndNil(FRig);
  FreeAndNil(FPlain);
end;

{ the setup ran, and the option did something: without this every "nothing else changed" test would pass on an engine that
  ignores the option }
procedure TDLV260OrmBind26.Ready;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreNotEqual(FRig.Text('base' + U_PAS), FRig.Text('bound' + U_PAS), OPT_BIND + ' was ignored');
end;

procedure TDLV260OrmBind26.PropertyHasBoundType;
begin
  Ready;
  var U: string:= FRig.Text('bound' + U_PAS);
  Has(Region(U, '1'), '^\s*fSPENT\s*:\s*double\s*;', 'field');
  Has(Region(U, '1A'), 'function GetSPENT\s*:\s*TTimeSpan;', 'getter');
  Has(Region(U, '1A'), 'procedure SetSPENT\(const Value: TTimeSpan\);', 'setter');
  Has(Region(U, '2'), 'property SPENT\s*:\s*TTimeSpan\s+read GetSPENT\s+write SetSPENT', 'class property');
  Has(Region(U, '2'), 'property SPENT_Stored\s*:\s*double\s+read GetSPENT_Stored\s+write SetSPENT_Stored', 'stored property');
  Has(Region(FRig.Text('bound' + I_PAS), '2'), 'property SPENT\s*:\s*TTimeSpan\b', 'interface property');
  Has(Region(FRig.Text('bound' + I_PAS), '2'), 'property SPENT_Stored\s*:\s*double\b', 'interface stored property');
end;

procedure TDLV260OrmBind26.UsesNameTypeAndFunctionUnits;
begin
  Ready;
  Has(FRig.Text('bound' + I_PAS), '\buses\b[^;]*\bSystem\.TimeSpan\b', 'interface unit');
  Has(FRig.Text('bound' + U_PAS), '\buses\b[^;]*\bSystem\.TimeSpan\b', 'class unit');
  Has(FRig.Text('bound' + U_PAS), '\bimplementation\s+uses\b[^;]*\buBindFx\b', 'functions');
  Has(FRig.Text('bound' + S_PAS), '\bimplementation\s+uses\b[^;]*\buBindFx\b', 'save routine');
end;

procedure TDLV260OrmBind26.AccessorsConvert;
begin
  Ready;
  var R7: string:= Region(FRig.Text('bound' + U_PAS), '7');
  Has(R7, 'GetSPENT: TTimeSpan;\s+begin\s+Result:= DaysToSpan\(fSPENT\);\s+end;', 'getter');
  Has(R7, 'SetSPENT\(const Value: TTimeSpan\);\s+begin\s+if SameSpan\(Value, DaysToSpan\(fSPENT\)\) then\s+begin\s+Exit;\s+end;\s+' +
    'fSPENT:= SpanToDays\(Value\);\s+fModified:= True;\s+end;', 'setter');
end;

procedure TDLV260OrmBind26.LoadAndSaveUseStoredValue;
begin
  Ready;
  var S: string:= FRig.Text('bound' + S_PAS);
  Has(Region(S, '8'), 'pObj\.SPENT_Stored:= FQryLoad\.Fields\[\d+\]\.AsFloat', 'load');
  Has(Region(S, '9'), 'FQrySave\.Params\[\d+\]\.AsFloat:= pObj\.SPENT_Stored', 'save');
end;

procedure TDLV260OrmBind26.CopiesUseStoredValue;
begin
  Ready;
  var U: string:= FRig.Text('bound' + U_PAS);
  Has(Region(U, '4'), 'Self\.fSPENT\s*:= LSource\.SPENT_Stored', 'Assign (object)');
  Has(Region(U, '5'), 'fSPENT\s*:= Value\.SPENT_Stored', 'Assign (interface)');
  Has(Region(U, '6'), 'LDest\.SPENT_Stored\s*:= Self\.fSPENT', 'AssignTo');
end;

procedure TDLV260OrmBind26.StreamRegionsUnchanged;
begin
  Ready;
  for var Id: string in ['10', '11', '18', '19'] do
    Assert.AreEqual(Region(FRig.Text('base' + U_PAS), Id), Region(FRig.Text('bound' + U_PAS), Id), 'region ' + Id);
end;

procedure TDLV260OrmBind26.SaveRoutineOnlyForItsDomain;
begin
  Ready;
  var R9: string:= Region(FRig.Text('bound' + S_PAS), '9');
  Has(R9, 'SaveStamp\(FQrySave\.Params\[\d+\], pObj\.STARTED\);', 'bound domain');
  Has(R9, 'FQrySave\.Params\[\d+\]\.AsSQLTimeStamp:= pObj\.STOPPED;', 'column without the domain');
end;

procedure TDLV260OrmBind26.TestGeneratorUsesSame;
begin
  Ready;
  TDirectory.CreateDirectory(FRig.P('tests'));
  var R: TDLProcResult:= FRig.Verb('gen-orm-tests', ['--tests-dir', FRig.P('tests'), '--table', 'XBIND26', '--apply', '--no-backup']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  var T: string:= FRig.Text('tests\Test.BinRoundTrip.XBIND26.pas');
  Has(T, 'SameSpan\(pA\.SPENT, pB\.SPENT\)', 'bound compare');
  Has(T, 'SameDouble\(pA\.SPENT_Stored, pB\.SPENT_Stored\)', 'stored value, bit for bit');
end;

procedure TDLV260OrmBind26.SavedBindingSurvivesUpdateWithoutOption;
begin
  Ready;
  var Before: string:= FRig.Text('bound' + U_PAS) + FRig.Text('bound' + S_PAS);
  var R: TDLProcResult:= FRig.Update('bound', ['--apply']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.IsFalse(R.Both.Contains('REFUSED'), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Before, FRig.Text('bound' + U_PAS) + FRig.Text('bound' + S_PAS));
end;

procedure TDLV260OrmBind26.SavedBindingSurvivesRefreshBackupRestore;
begin
  Ready;
  var Bound: string:= FRig.Text('bound' + U_PAS);
  TFile.WriteAllText(FRig.P('bind2.sql'), FRig.Text('bind.sql') + 'CREATE TABLE XNEW26 (ID INTEGER NOT NULL, CONSTRAINT PK_XNEW26 PRIMARY KEY (ID));');
  var Fresh: TDLProcResult:= FRig.Verb('refresh-schema', ['--ddl', FRig.P('bind2.sql'), '--apply']);
  Assert.AreEqual(0, Fresh.ExitCode, 'refresh-schema: ' + Copy(Fresh.Both, 1, MSG_LEN));
  Has(Fresh.Both, 'XNEW26', 'control: refresh-schema had a change to write');
  FRig.Generate('fresh', FORM_BOTH);
  Assert.AreEqual(Bound, FRig.Text('fresh' + U_PAS), 'after refresh-schema');
  var Saved: TDLProcResult:= FRig.Verb('backup', ['--output', FRig.P('b.txt')]);
  Assert.AreEqual(0, Saved.ExitCode, 'backup: ' + Copy(Saved.Both, 1, MSG_LEN));
  var Restored: TDLProcResult:= FRig.Verb('restore', ['--in', FRig.P('b.txt'), '--replace']);
  Assert.AreEqual(0, Restored.ExitCode, 'restore: ' + Copy(Restored.Both, 1, MSG_LEN));
  FRig.Generate('restored', FORM_BOTH);
  Assert.AreEqual(Bound, FRig.Text('restored' + U_PAS), 'after backup and restore');
end;

procedure TDLV260OrmBind26.SavedBindingSurvivesMigrate;
var
  Conn: TFDConnection;
begin
  Ready;
  var Work: string:= TDLWorkDir.New('v260ormbindm');
  try
    var Old: string:= TPath.Combine(Work, 'old.dlrepo');
    CreateRepository(Old, OLD_SCHEMA);
    Conn:= OpenRepository(Old, False);
    try
      SetRepoMeta(Conn, 'domain_bind:D_X_WHEN', 'save=uBindFx.SaveStamp');
    finally
      Conn.Free;
    end;
    var R: TDLProcResult:= FRig.VerbOn(Old, 'migrate', ['--apply']);
    Assert.AreEqual(0, R.ExitCode, 'migrate: ' + Copy(R.Both, 1, MSG_LEN));
    var Info: string:= FRig.VerbOn(Old, 'info', []).Both;
    Has(Info, 'schema\D*' + IntToStr(REPO_SCHEMA_VERSION), 'control: migrated');
    Has(Info, '^domain binding: D_X_WHEN = save=uBindFx\.SaveStamp', 'binding');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLV260OrmBind26.DryRunSavesNothing;
begin
  Ready;
  var Before: string:= FPlain.Verb('info', []).Both;
  var R: TDLProcResult:= FPlain.Update('base', [OPT_BIND, WHEN_BIND, '--save']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Before, FPlain.Verb('info', []).Both, 'the dry run stored something');
end;

procedure TDLV260OrmBind26.InfoJsonListsBinding;
begin
  Ready;
  Has(FRig.Verb('info', ['--json']).Both, '"domainBindings":\[\{"domain":"D_X_TEST","binding":"type=System\.TimeSpan\.TTimeSpan;', 'repo info --json');
end;

procedure TDLV260OrmBind26.ResetFunctionWinsOverDefault;
begin
  Ready;
  FRig.Generate('reset', FORM_BOTH + [OPT_BIND, SPAN_BIND + ';' + RESET_KEY]);
  Has(Region(FRig.Text('bound' + U_PAS), '3'), '^\s*fSPENT\s*:=\s*0', 'control: without reset the default');
  var R3: string:= Region(FRig.Text('reset' + U_PAS), '3');
  Has(R3, '^\s*fSPENT\s*:=\s*NoDays;', 'reset');
  Assert.AreEqual(1, TRegEx.Matches(R3, '\bfSPENT\b').Count, 'SPENT is set once');
end;

procedure TDLV260OrmBind26.UnknownResetAndSaveAreNeverRevertedSilently;
var
  Rig: TBindRig;
begin
  Ready;
  Rig:= TBindRig.Create('v260ormbindr', AREA, 'bind.sql');
  try
    Rig.Generate('w', FORM_BOTH + [OPT_BIND, 'D_X_TEST:save=uBindFx.SaveDays;' + RESET_KEY]);
    var Before: string:= Rig.Text('w' + U_PAS) + Rig.Text('w' + S_PAS);
    var R: TDLProcResult:= Rig.Update('w', ['--apply']);
    Assert.AreEqual(5, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Has(R.Both, 'uXBIND26\.PAS.*REFUSED.*SPENT.*NoDays.*' + OPT_BIND, 'reset');
    Has(R.Both, 'uXBIND26_SERVER\.PAS.*REFUSED.*SPENT.*SaveDays.*' + OPT_BIND, 'save');
    Assert.AreEqual(Before, Rig.Text('w' + U_PAS) + Rig.Text('w' + S_PAS), 'a refused unit changed');
    R:= Rig.Update('w', [OPT_BIND, 'D_X_TEST:none', '--apply']);
    Assert.AreEqual(0, R.ExitCode, 'none: ' + Copy(R.Both, 1, MSG_LEN));
    Assert.IsFalse(Rig.Text('w' + S_PAS).Contains('SaveDays('), 'none kept the save routine');
  finally
    Rig.Free;
  end;
end;

procedure TDLV260OrmBind26.ConvertedBindingRefusedByColumn;
begin
  Ready;
  Refused(SPAN_BIND.Replace('D_X_TEST', 'D_X_KEY'), 'XODD26.ID');
  Refused(SPAN_BIND.Replace('D_X_TEST', 'D_X_NEAR'), 'NEARBY_STORED');
  Refused(SPAN_BIND.Replace('D_X_TEST', 'D_X_NAME'), 'XODD26.TITLE');
end;

procedure TDLV260OrmBind26.ClashWithTimestampSettingRefused;
var
  Rig: TBindRig;
begin
  Ready;
  Rig:= TBindRig.Create('v260ormbinds', AREA, 'bind.sql');
  try
    Rig.Generate('w', FORM_BOTH);
    var Saved: TDLProcResult:= Rig.Update('w', ['--timestamp-bind', 'uBindFx.SaveStamp', '--save', '--apply']);
    Assert.AreEqual(0, Saved.ExitCode, 'control: the setting alone works: ' + Copy(Saved.Both, 1, MSG_LEN));
    for var Sub: string in ['gen-orm', 'update-orm'] do
    begin
      var R: TDLProcResult:= Rig.Verb(Sub, ['--code-dir', Rig.P('w\orm'), OPT_BIND, WHEN_BIND]);
      Assert.AreNotEqual(0, R.ExitCode, Sub + ' accepted the clash');
      Has(R.Both, 'D_X_WHEN.*timestamp_bind', Sub);
    end;
  finally
    Rig.Free;
  end;
end;

procedure TDLV260OrmBind26.EnumColumnIgnoresBinding;
var
  Conn: TFDConnection;
  Rig: TBindRig;
begin
  Ready;
  Rig:= TBindRig.Create('v260ormbinde', AREA, 'bind.sql');
  try
    Conn:= OpenRepository(Rig.Repo, False);
    try
      Conn.ExecSQL('UPDATE DL_FIELDS_INFO SET ISENUM = 1, ENUMTYPE = ''TOddKind'' WHERE FIELD_NAME = ''KIND''');
    finally
      Conn.Free;
    end;
    var Bind: string:= SPAN_BIND.Replace('D_X_TEST', 'D_X_KIND');
    var R: TDLProcResult:= Rig.Verb('gen-orm', ['--code-dir', Rig.P(''), '--table', 'XODD26', OPT_BIND, Bind]);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Has(R.Both, '^note: .*D_X_KIND.*XODD26\.KIND', 'note');
    Rig.Generate('w', FORM_BOTH + [OPT_BIND, Bind]);
    Has(Region(Rig.Text('w\orm\uXODD26.PAS'), '2'), 'property KIND\s*:\s*TOddKind\b', 'property');
  finally
    Rig.Free;
  end;
end;

procedure TDLV260OrmBind26.OptionRefusedWhereItMeansNothing;
begin
  Ready;
  for var Sub: string in ['adopt-regions', 'upgrade-orm-headers'] do
  begin
    var R: TDLProcResult:= FRig.Verb(Sub, ['--code-dir', FRig.P('base\orm'), OPT_BIND, WHEN_BIND]);
    Assert.AreNotEqual(0, R.ExitCode, Sub + ' accepted ' + OPT_BIND);
    Has(R.Both, OPT_BIND, Sub);
  end;
  var T: TDLProcResult:= FRig.Verb('gen-orm-tests', ['--tests-dir', FRig.P(''), OPT_BIND, WHEN_BIND, '--save']);
  Assert.AreNotEqual(0, T.ExitCode, 'gen-orm-tests accepted --save');
  Has(T.Both, '--save', 'gen-orm-tests');
end;

procedure TDLV260OrmBind26.InfoListsBinding;
begin
  Ready;
  Has(FRig.Verb('info', []).Both, '^domain binding: D_X_TEST\b.*System\.TimeSpan\.TTimeSpan', 'repo info');
end;

procedure TDLV260OrmBind26.NoneSavedGivesPlainUnitsBack;
var
  Rig: TBindRig;
begin
  Ready;
  Rig:= TBindRig.Create('v260ormbindn', AREA, 'bind.sql');
  try
    Rig.Generate('w', FORM_BOTH + [OPT_BIND, SPAN_BIND, '--save']);
    var R: TDLProcResult:= Rig.Update('w', [OPT_BIND, 'D_X_TEST:none', '--save', '--apply']);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    for var Id: string in ['1', '1A', '2', '3', '4', '5', '6', '7', '10', '11', '16', '17', '18', '19'] do
      Assert.AreEqual(Region(FPlain.Text('base' + U_PAS), Id), Region(Rig.Text('w' + U_PAS), Id), 'region ' + Id);
    Assert.AreEqual(Region(FPlain.Text('base' + I_PAS), '2'), Region(Rig.Text('w' + I_PAS), '2'), 'interface');
    for var Id: string in ['8', '9'] do
      Assert.AreEqual(Region(FPlain.Text('base' + S_PAS), Id), Region(Rig.Text('w' + S_PAS), Id), 'region ' + Id);
    var Later: TDLProcResult:= Rig.Update('w', ['--apply']);
    Assert.AreEqual(0, Later.ExitCode, 'a later run: ' + Copy(Later.Both, 1, MSG_LEN));
  finally
    Rig.Free;
  end;
end;

procedure TDLV260OrmBind26.UnknownBindingIsNeverRevertedSilently;
var
  Rig: TBindRig;
begin
  Ready;
  Rig:= TBindRig.Create('v260ormbindu', AREA, 'bind.sql');
  try
    Rig.Generate('w', FORM_BOTH + [OPT_BIND, SPAN_BIND]);
    var Before: string:= Rig.Text('w' + U_PAS);
    var R: TDLProcResult:= Rig.Update('w', ['--apply']);
    Assert.AreEqual(5, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Has(R.Both, 'REFUSED.*SPENT.*' + OPT_BIND, 'message');
    Assert.AreEqual(Before, Rig.Text('w' + U_PAS), 'the refused unit changed');
  finally
    Rig.Free;
  end;
end;

procedure TDLV260OrmBind26.Refused(const pBind, pNamed: string);
begin
  var R: TDLProcResult:= FRig.Update('base', [OPT_BIND, pBind]);
  Assert.AreNotEqual(0, R.ExitCode, pBind + ' was accepted');
  Assert.IsTrue(R.Both.Contains(pNamed), pBind + ' does not name ' + pNamed + ': ' + Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmBind26.BadBindingsRefusedByName;
begin
  Ready;
  Refused('D_X_TEST:type=System.TimeSpan.TTimeSpan;read=uBindFx.DaysToSpan', 'write');
  Refused('D_X_TEST:colour=red', 'colour');
  Refused('D_NOT_THERE:save=uBindFx.SaveStamp', 'D_NOT_THERE');
  Refused('D_X_TEST:save=uBindFx.Save Stamp', 'Save Stamp');
end;

procedure TDLV260OrmBind26.ClashWithTimestampBindRefused;
begin
  Ready;
  var R: TDLProcResult:= FRig.Update('base', [OPT_BIND, WHEN_BIND, '--timestamp-bind', 'uBindFx.SaveStamp']);
  Assert.AreNotEqual(0, R.ExitCode, 'accepted');
  Has(R.Both, 'D_X_WHEN.*--timestamp-bind|--timestamp-bind.*D_X_WHEN', 'message');
end;

procedure TDLV260OrmBind26.ControlOtherColumnsUnchanged;
begin
  Ready;
  for var F: string in ['\orm\uXFREE26.PAS', '\orm\iXFREE26.PAS', '\srv\uXFREE26_SERVER.PAS'] do
    Assert.AreEqual(NoGuid(FRig.Text('base' + F)), NoGuid(FRig.Text('bound' + F)), F);
  Has(Region(FRig.Text('bound' + U_PAS), '2'), 'property PLAIN\s*:\s*double\b', 'PLAIN');
end;

procedure TDLV260OrmBind26.ControlNoDomainNameInSource;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories);
  Assert.IsTrue(Length(Files) > 100, 'no source files found');
  var Names: TRegEx:= TRegEx.Create('\bD_(DURATION|INSTANT)\b');
  for var F: string in Files do
    Assert.IsFalse(Names.IsMatch(TFile.ReadAllText(F)), F);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmBind26);

end.
