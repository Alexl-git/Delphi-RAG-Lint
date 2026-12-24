unit DLT.V260orminst26.Service;

/// <summary>2.6 ORMINST26: instants through the generated data services on a private embedded Firebird. An instant that was
/// not edited is saved as it is stored (Firebird's 0.1 ms and a region name included, FireDAC gives neither), an edit is
/// written, an unset value is the column default under every Windows date format, and a table without an instant keeps its
/// save statement.</summary>
/// <remarks>Category v260orminst26. Without a domain binding: the type alone decides. ORM base units: the stand-ins of
/// tests\fieldrepo\ormgen.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260ormbind26.Common;

type
  /// <summary>Load and Save of TDataService_SAVE26_SERVER and TDataService_PAIR26_SERVER.</summary>
  [TestFixture]
  [Category('v260orminst26')]
  TDLV260OrmInst26Service = class
  strict private
    FSetupError: string;
    FRig: TBindRig;
    FOutput: string;
    FCurrentOutput: string;
    function RunProgram(const pDir, pDefine: string): string;
    procedure Check(const pLine: string);
  public
    /// <summary>Generates the units, compiles fixture\InstSave.dpr.txt and runs it, once per save form.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Load and Save without an edit of the instant keep 12:00:00.1234, as an offset and as a region name.</summary>
    [Test] procedure UneditedInstantIsNotCut;
    /// <summary>An edit by one millisecond, up or down, or of the offset alone, is written.</summary>
    [Test] procedure EditIsWritten;
    /// <summary>01:10 -05:00 and 01:10 -06:00 stay two values one hour apart, with their offsets.</summary>
    [Test] procedure AutumnHourStaysTwoValues;
    /// <summary>A new object saves the default of its columns under en-US, de-DE and sv-SE.</summary>
    [Test] procedure UnsetIsTheDefault;
    /// <summary>The other column types survive the insert and the update; a text blob in the current save form.</summary>
    [Test] procedure OtherColumnsSurvive;
    /// <summary>A two-column key behind other columns: the right row is written, the other one is untouched.</summary>
    [Test] procedure CompositeKey;
    /// <summary>The parameters keep the order of the column list, so a kept hand-edited region 9 or 9A still fits.</summary>
    [Test] procedure ParametersKeepColumnOrder;
    /// <summary>Region 3 holds a constant for a default in UTC and for one with an offset.</summary>
    [Test] procedure DefaultIsAConstant;
    /// <summary>--save-form current: a zero record is stored as NULL, any other value through AsSQLTimeStampOffset.</summary>
    [Test] procedure CurrentSaveForm;
    /// <summary>Control (GREEN before too): a table with a plain TIMESTAMP only keeps UPDATE OR INSERT.</summary>
    [Test] procedure ControlPlainTableUnchanged;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, System.StrUtils, Winapi.Windows, DLT.Paths, DLT.Process, DLT.T4e.Dcc;

const
  AREA = 'v260orminst26';
  STUB_DIR = 'tests\fieldrepo\ormgen';
  RUN_TIMEOUT_MS = 120000;
  S_PAS = 'gen\srv\uSAVE26_SERVER.PAS';

procedure SetEnv(const pName, pValue: string);
begin
  SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue));
end;

{ the output of InstSave compiled against the units of pDir }
function TDLV260OrmInst26Service.RunProgram(const pDir, pDefine: string): string;
begin
  if not TT4eDcc.Available then
    raise EOrmBind26Setup.Create('no compiler: ' + T4E_RSVARS);
  var Work: string:= FRig.P(pDir + '\probe');
  TDirectory.CreateDirectory(Work);
  TFile.Copy(FRig.P('InstSave.dpr.txt'), TPath.Combine(Work, 'InstSave.dpr'));
  var Search: string:= FRig.P(pDir + '\orm') + ';' + FRig.P(pDir + '\srv') + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'InstSave.dpr', '-Q -D' + pDefine + ' -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' +
    Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EOrmBind26Setup.Create('dcc64 InstSave: ' + RightStr(Build, MSG_LEN));
  var Embed: string:= TT4eDcc.FirebirdEmbed(FRig.P(pDir + '\fbembed'));
  if Embed = '' then
    raise EOrmBind26Setup.Create('environment: no Firebird 4 installed');
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  SetEnv('FIREBIRD', Embed);
  SetEnv('DL_ORMTEST_FBLIB', TPath.Combine(Embed, 'fbclient.dll'));
  SetEnv('DL_ORMTEST_FDB', FRig.P(pDir + '\save.fdb'));
  SetEnv('DL_ORMTEST_DDL', FRig.P('save.sql'));
  try
    Result:= TDLProcess.Run(TPath.Combine(Work, 'bin\InstSave.exe'), [], Work, RUN_TIMEOUT_MS).Both;
  finally
    SetEnv('FIREBIRD', SavedFb);
    SetEnv('DL_ORMTEST_FBLIB', '');
    SetEnv('DL_ORMTEST_FDB', '');
    SetEnv('DL_ORMTEST_DDL', '');
  end;
end;

procedure TDLV260OrmInst26Service.SetupFixture;
begin
  try
    FRig:= TBindRig.Create(AREA + 's', AREA, 'save.sql');
    FRig.Generate('gen', []);
    FRig.Generate('cur', ['--save-form', 'current']);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v260 ORMINST26: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
  if FSetupError <> '' then
    Exit;
  try
    FOutput:= RunProgram('gen', 'LEGACY');
    FCurrentOutput:= RunProgram('cur', 'CURRENT');
  except  // dl:ok try-except-swallowed@c397 -- REVIEWED 2026-12-23 v260 ORMINST26: not swallowed: the tests of the program compare FOutput and show it
    on E: Exception do
    begin
      FCurrentOutput:= E.ClassName + ': ' + E.Message;
      if FOutput = '' then
        FOutput:= FCurrentOutput;
    end;
  end;
end;

procedure TDLV260OrmInst26Service.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

procedure TDLV260OrmInst26Service.Check(const pLine: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var Output: string in [FOutput, FCurrentOutput] do
    Assert.IsTrue((#10 + Output.Replace(#13, '')).Contains(#10 + pLine + #10), pLine + ' not in: ' + RightStr(Output, 2 * MSG_LEN));
end;

procedure TDLV260OrmInst26Service.UneditedInstantIsNotCut;
begin
  Check('KEEP_OFFSET|2027-07-01 12:00:00.1234 -05:00');
  Check('KEEP_REGION|2027-07-01 12:00:00.1234 America/Chicago');
  Check('KEEP_OTHER|2027-07-01 12:00:00.1234 -05:00|edited');
end;

procedure TDLV260OrmInst26Service.EditIsWritten;
begin
  Check('EDIT_UP|2027-07-01 12:00:00.1240 -05:00');
  Check('EDIT_DOWN|2027-07-01 12:00:00.1220 -05:00');
  Check('EDIT_ZONE|2027-07-01 17:00:00.1230 +00:00');
end;

procedure TDLV260OrmInst26Service.AutumnHourStaysTwoValues;
begin
  Check('AUTUMN-5|2027-11-07 01:10:00.0000 -05:00|TRUE');
  Check('AUTUMN-6|2027-11-07 01:10:00.0000 -06:00|TRUE');
  Check('AUTUMN_GAP|60');
end;

procedure TDLV260OrmInst26Service.UnsetIsTheDefault;
begin
  for var F: string in ['en-US', 'de-DE', 'sv-SE'] do
    Check('UNSET ' + F + '|1899-12-30 00:00:00.0000 +00:00|2026-01-02 03:04:05.1230 -03:30');
end;

procedure TDLV260OrmInst26Service.OtherColumnsSurvive;
begin
  Check('COLUMNS1|TRUE|1');
  Check('COLUMNS2|TRUE|1');
  Assert.Contains(FCurrentOutput, 'MEMO1|TRUE');
  Assert.Contains(FCurrentOutput, 'MEMO2|TRUE');
end;

procedure TDLV260OrmInst26Service.CompositeKey;
begin
  Check('PAIR|2027-07-01 12:00:00.1234 +05:30 K 55 7,2027-07-01 12:00:00.1239 +05:30 K 6 8');
end;

procedure TDLV260OrmInst26Service.ParametersKeepColumnOrder;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Region: string:= TRegEx.Match(FRig.Text(S_PAS), 'DB-RAD 9A(.*?)\{\$ENDREGION', [roSingleLine]).Value;
  var Names: string:= '';
  for var M: TMatch in TRegEx.Matches(Region, ':([A-Z]\w*)') do
    if not (',' + Names + ',').Contains(',' + M.Groups[1].Value + ',') then
      Names:= Names + (if Names = '' then '' else ',') + M.Groups[1].Value;  // dl:ok concat-in-loop -- REVIEWED 2026-12-23 v260 ORMINST26: eight names of one statement
  Assert.AreEqual('AT1,BIG,CODE,CREATED,ID,OFF_AT,TITLE,WEIGHT', Names);
end;

procedure TDLV260OrmInst26Service.DefaultIsAConstant;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var U: string:= FRig.Text('gen\orm\uSAVE26.PAS');
  Assert.IsTrue(TRegEx.IsMatch(U, 'fAT1\s*:= DateTimeToSQLTimeStampOffset\(0, 0, 0\);'), 'AT1');
  Assert.IsTrue(TRegEx.IsMatch(U,
    'fOFF_AT\s*:= DateTimeToSQLTimeStampOffset\(EncodeDate\(2026, 1, 2\) \+ EncodeTime\(3, 4, 5, 123\), -3, 30\);'), 'OFF_AT');
end;

procedure TDLV260OrmInst26Service.CurrentSaveForm;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var S: string:= FRig.Text('cur\srv\uSAVE26_SERVER.PAS');
  Assert.IsTrue(TRegEx.IsMatch(S, 'if pObj\.AT1\.Year = 0 then FQrySave\.Params\[0\]\.Clear\s+else FQrySave\.Params\[0\]\.AsSQLTimeStampOffset:= pObj\.AT1;'),
    'AT1');
  Assert.IsFalse(S.Contains('.Value:= pObj.AT1'), '.Value of a record does not compile');
end;

procedure TDLV260OrmInst26Service.ControlPlainTableUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var S: string:= FRig.Text('gen\srv\uPLAIN26_SERVER.PAS');
  Assert.Contains(S, 'UPDATE OR INSERT INTO PLAIN26');
  Assert.Contains(S, 'VALUES (:CREATED, :ID)');
  Assert.Contains(S, 'FQrySave.Params[0].AsSQLTimeStamp:= pObj.CREATED;');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmInst26Service);

end.