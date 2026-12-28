unit DLT.V250ormblobsave25.RoundTrip;

/// <summary>2.5 lane ORMBLOBSAVE25: a generated _SERVER unit (legacy save form) saves and loads text BLOB and SMALLINT columns.</summary>
/// <remarks>
/// <para>Region 9A prepares the query, which types the parameter ftWideMemo / ftSmallInt. Up to 2.4 region 9 then wrote .AsString:= /
/// .AsInteger:=, whose setter changes the type, and FireDAC refused every Save: -338 "Param type changed". Now it is .Value:=.</para>
/// <para>fixture\schema.sql.txt seeds the repository; the units are compiled with fixture\BlobSave25.dpr.txt and run on a private
/// embedded Firebird 4 database. The scratch folder is a TC4Fx, deleted in TearDownFixture. Category v250ormblobsave25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step or the probe build fails.</summary>
  EOrmBlobSave25Setup = class(Exception);

  /// <summary>Text BLOB / SMALLINT parameters of the generated data services (lane ORMBLOBSAVE25).</summary>
  [TestFixture]
  [Category('v250ormblobsave25')]
  TDLV250OrmBlobSave25 = class
  strict private
    FSetupError: string;
    FFx: TC4Fx;
    FEmbed: string;
    FProbe: string;
    FNew: string;
    FOldLog: string;
    FOldExit: Integer;
    FOldAfter: string;
    FHandLog: string;
    FHandAfter: string;
    FPlusLog: string;
    FCurrentLog: string;
    procedure Generate;
    procedure RunUpdate;
    procedure RunProbe;
  public
    /// <summary>Generates the units, runs the update-orm scenarios and the probe; an error is kept in FSetupError and each test
    /// asserts it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>Region 9 writes .Value:= for a text BLOB and a SMALLINT column, region 8K for a SMALLINT key; a SMALLINT line has a
    /// range check before it (FireDAC would cut the number).</summary>
    [Test] procedure ParametersKeepTheirType;
    /// <summary>Control: INTEGER, BIGINT, BOOLEAN, DOUBLE PRECISION, VARCHAR and binary BLOB columns keep their line.</summary>
    [Test] procedure OtherColumnsAreUnchanged;
    /// <summary>Insert, update, wide characters, a text over 64 KB, an empty text, NULL, both SMALLINT limits, a value over the
    /// limit (refused) and a SMALLINT key (embedded Firebird 4; passes as SKIP when none is installed).</summary>
    [Test] procedure RoundTrip;
    /// <summary>update-orm takes the old .AsString:= / .AsInteger:= lines of an unhashed region as generator output: exit 0 with
    /// --apply, no REFUSED line, the unit then equals the newly generated one.</summary>
    [Test] procedure OldLinesAreRegenerated;
    /// <summary>A text BLOB line set to .AsMemo:= by hand is reported (REFUSED region 9) and --apply leaves the line as it is.</summary>
    [Test] procedure HandSetAsMemoIsReportedAndKept;
    /// <summary>Control: a hand-changed value behind the old accessor (`Obj.RANK + 1`) is still hand code.</summary>
    [Test] procedure ControlHandValueStaysRefused;
    /// <summary>With --save-form current every column takes .Value:=, so an old .AsString:= line of a VARCHAR column proves
    /// nothing about its origin: region 9 is refused, as before 2.5.</summary>
    [Test] procedure CurrentFormKeepsOldLinesRefused;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc;

const
  FIXTURE = 'tests\dltester\areas\v250ormblobsave25\fixture';
  STUB_DIR = 'tests\fieldrepo\ormgen';
  SCHEMA = 'schema.sql';
  REPO = 'r.dlrepo';
  OLD_UNIT = 'old\uOLD25_SERVER.PAS';
  MSG_LEN = 1200;
  RUN_TIMEOUT_MS = 60000;
  PAT_HASH = ' hash=[0-9a-f]{16}';
  PAT_RANGE_LINE = ' *if SmallInt\(.*\r?\n';
  REFUSED_9 = 'REFUSED region 9, hand code';
  LINE_NOTES = 'QRYSave.Params[2].Value:= Obj.NOTES.Text;';
  LINE_RANK = 'QRYSave.Params[3].Value:= Obj.RANK ;';
  { a service unit of the older shape: the regions update-orm regenerates, nothing else }
  OLD_TEXT = 'unit uOLD25_SERVER;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'procedure Load;' + #13#10 + 'begin' + #13#10 +
    '    {$REGION ''DB-RAD 8''}' + #13#10 + '    {$ENDREGION ''DB-RAD 8''}' + #13#10 + 'end;' + #13#10 + 'procedure Save;' + #13#10 + 'begin' + #13#10 +
    '    {$REGION ''DB-RAD 9''}' + #13#10 + '    {$ENDREGION ''DB-RAD 9''}' + #13#10 + 'end;' + #13#10 + 'end.' + #13#10;
  STEPS: array [0 .. 11] of string = (
    'BTX25|insert|12|same',
    'BTX25|wide|7|same',
    'BTX25|long|83893|same',
    'BTX25|empty|0|same',
    'BTX25|null|0|0',
    'SML25|insert|123|123',
    'SML25|low|-32768|-32768',
    'SML25|high|32767|32767',
    'SML25|toobig|LOG exception: Unexpected error in SML25 Save: Range check error' + #13#10 + '32767|refused',
    'SKY25|insert|1|7',
    'SKY25|update|1|8',
    'SKY25|toobig|LOG exception: Unexpected error in SKY25 Load: Range check error' + #13#10 + '1|refused');

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmBlobSave25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + RightStr(pR.Both, MSG_LEN));
end;

function ServerUnit(const pTable: string): string;
begin
  Result:= 'srv\u' + pTable + '_SERVER.PAS';
end;

procedure TDLV250OrmBlobSave25.Generate;
begin
  Check(TT3.Go(FFx, ['repo', 'init', '--repo', FFx.P(REPO)]), 'repo init');
  Check(TT3.Go(FFx, ['repo', 'seed-fb', '--ddl', FFx.P(SCHEMA), '--repo', FFx.P(REPO), '--apply']), 'repo seed-fb');
  for var D: string in ['orm', 'srv', 'cli', 'old'] do
    TDirectory.CreateDirectory(FFx.P(D));
  Check(TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
  Check(TT3.Go(FFx, ['repo', 'gen-dataservice', '--repo', FFx.P(REPO), '--server-dir', FFx.P('srv'), '--client-dir', FFx.P('cli'),
    '--code-dir', FFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice');
end;

{ update-orm of the older unit shape: the empty regions filled, then the lines as generated up to 2.4 and two hand-made ones }
procedure TDLV250OrmBlobSave25.RunUpdate;
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('orm'), '--server-dir', FFx.P('old'),
    '--table', 'OLD25', '--no-backup', '--no-manifest'];
  FFx.Put(OLD_UNIT, OLD_TEXT);
  Check(TT3.Go(FFx, Args + ['--apply', '--overwrite-edited', 'all']), 'update-orm of the empty regions');
  FNew:= FFx.Text(OLD_UNIT);
  var Old: string:= TRegEx.Replace(FNew, PAT_HASH, '');
  Old:= TRegEx.Replace(Old, '\.(?:Value|AsString)(:= Obj\.NOTES\.Text)', '.AsString$1');
  Old:= TRegEx.Replace(Old, PAT_RANGE_LINE, '');
  Old:= TRegEx.Replace(Old, '\.(?:Value|AsInteger)(:= Obj\.(?:ID|RANK)\b)', '.AsInteger$1');
  FFx.Put(OLD_UNIT, Old.Replace('.AsInteger:= Obj.RANK', '.AsInteger:= Obj.RANK + 1'));
  FPlusLog:= TT3.Go(FFx, Args).Both;
  FFx.Put(OLD_UNIT, Old.Replace('.AsString:= Obj.NOTES.Text', '.AsMemo:= Obj.NOTES.Text'));
  FHandLog:= TT3.Go(FFx, Args + ['--apply']).Both;
  FHandAfter:= FFx.Text(OLD_UNIT);
  { the text BLOB line in its current form: a refusal can only come from the .AsString / .AsInteger lines }
  FFx.Put(OLD_UNIT, Old.Replace('.AsString:= Obj.NOTES.Text', '.AsWideMemo:= Obj.NOTES.Text'));
  FCurrentLog:= TT3.Go(FFx, Args + ['--save-form', 'current']).Both;
  FFx.Put(OLD_UNIT, Old);
  var R: TDLProcResult:= TT3.Go(FFx, Args + ['--apply']);
  FOldLog:= R.Both;
  FOldExit:= R.ExitCode;
  FOldAfter:= FFx.Text(OLD_UNIT);
end;

{ compiles the probe program against the generated units and runs it on a new embedded database }
procedure TDLV250OrmBlobSave25.RunProbe;
begin
  FEmbed:= TT4eDcc.FirebirdEmbed(FFx.P('fbembed'));
  if FEmbed = '' then
    Exit;
  if not TT4eDcc.Available then
    raise EOrmBlobSave25Setup.Create('no compiler: ' + T4E_RSVARS);
  var Work: string:= FFx.P('probe');
  TDirectory.CreateDirectory(Work);
  FFx.Put('probe\BlobSave25.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\BlobSave25.dpr.txt')));
  var Search: string:= FFx.P('orm') + ';' + FFx.P('srv') + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'BlobSave25.dpr', '-Q -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' + Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EOrmBlobSave25Setup.Create('dcc64: ' + RightStr(Build, MSG_LEN));
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  var SavedPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
  SetEnvironmentVariable('PATH', PChar(FEmbed + ';' + SavedPath));
  SetEnvironmentVariable('DL_ORMTEST_FBLIB', PChar(TPath.Combine(FEmbed, 'fbclient.dll')));
  SetEnvironmentVariable('DL_ORMTEST_FDB', PChar(FFx.P('probe.fdb')));
  SetEnvironmentVariable('DL_ORMTEST_DDL', PChar(FFx.P(SCHEMA)));
  try
    FProbe:= TDLProcess.Run(TPath.Combine(Work, 'bin\BlobSave25.exe'), [], Work, RUN_TIMEOUT_MS).Both;
  finally
    SetEnvironmentVariable('DL_ORMTEST_FBLIB', nil);
    SetEnvironmentVariable('DL_ORMTEST_FDB', nil);
    SetEnvironmentVariable('DL_ORMTEST_DDL', nil);
    SetEnvironmentVariable('PATH', PChar(SavedPath));
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
  end;
end;

procedure TDLV250OrmBlobSave25.SetupFixture;
begin
  try
    FFx:= TC4Fx.Create('v250ormblobsave25');
    FFx.Put(SCHEMA, TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\schema.sql.txt')));
    Generate;
    RunUpdate;
    RunProbe;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v250 ORMBLOBSAVE25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV250OrmBlobSave25.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250OrmBlobSave25.ParametersKeepTheirType;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FFx.Text(ServerUnit('BTX25')), 'FQrySave.Params[0].Value:= pObj.C.Text;', 'text BLOB');
  Assert.Contains(FFx.Text(ServerUnit('SML25')), 'FQrySave.Params[0].Value:= pObj.C ;', 'SMALLINT');
  Assert.Contains(FFx.Text(ServerUnit('SML25')), 'if SmallInt(pObj.C) <> pObj.C then'#13#10'      begin'#13#10'        System.Error(reRangeError);', 'SMALLINT, range');
  Assert.Contains(FFx.Text(ServerUnit('SKY25')), 'FQryLoad.ParamByName(''C'').Value:= pObj.C;', 'SMALLINT key, region 8K');
  Assert.Contains(FNew, LINE_NOTES, 'text BLOB, older unit shape');
  Assert.Contains(FNew, LINE_RANK, 'SMALLINT, older unit shape');
end;

procedure TDLV250OrmBlobSave25.OtherColumnsAreUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Text: string:= FFx.Text(ServerUnit('MIX25'));
  for var Line: string in ['FQrySave.Params[0].AsFloat:= pObj.AMOUNT ;', 'FQrySave.Params[1].AsLargeInt:= pObj.BIG ;',
    'FQrySave.Params[2].AsBoolean:= pObj.FLAG ;', 'FQrySave.Params[3].AsInteger:= pObj.ID ;', 'FQrySave.Params[4].AsString:= pObj.NAME ;',
    'FQrySave.Params[5], pObj.PIC);', 'FQryLoad.ParamByName(''ID'').AsInteger:= pObj.ID;'] do
    Assert.Contains(Text, Line);
end;

procedure TDLV250OrmBlobSave25.RoundTrip;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  for var Step: string in STEPS do
    Assert.Contains(FProbe, Step + #13#10, Step + ': ' + Copy(FProbe, 1, MSG_LEN));
end;

procedure TDLV250OrmBlobSave25.OldLinesAreRegenerated;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FOldLog.Contains('REFUSED'), Copy(FOldLog, 1, MSG_LEN));
  Assert.AreEqual(0, FOldExit, Copy(FOldLog, 1, MSG_LEN));
  Assert.Contains(FOldAfter, LINE_NOTES);
  Assert.Contains(FOldAfter, LINE_RANK);
  Assert.AreEqual(FNew, FOldAfter, False);
  { 2.10: the first uses clause of a section stands right after its keyword, once }
  Assert.IsTrue(FNew.Contains('implementation'#13#10'uses'#13#10'  System.Classes;'#13#10#13#10'procedure Load;'), Copy(FNew, 1, MSG_LEN));
end;

procedure TDLV250OrmBlobSave25.HandSetAsMemoIsReportedAndKept;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FHandLog, REFUSED_9);
  Assert.Contains(FHandAfter, 'QRYSave.Params[2].AsMemo:= Obj.NOTES.Text;');
end;

procedure TDLV250OrmBlobSave25.ControlHandValueStaysRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FPlusLog, REFUSED_9);
end;

procedure TDLV250OrmBlobSave25.CurrentFormKeepsOldLinesRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FCurrentLog, REFUSED_9);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmBlobSave25);

end.
