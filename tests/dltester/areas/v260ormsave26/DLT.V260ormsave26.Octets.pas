unit DLT.V260ormsave26.Octets;

/// <summary>2.6 lane ORMSAVE26: generated data services save and load text in CHAR / VARCHAR CHARACTER SET OCTETS columns and
/// VARBINARY columns, as data and as a key, in both save forms.</summary>
/// <remarks>
/// <para>FireDAC types the parameter of such a column ftBytes / ftVarBytes. The generator wrote .AsString:= for text and the project's
/// SetBytes (ftBytes) for VARBINARY, which change the type: -338. The read .AsString of a bytes field takes two bytes as one
/// character. Now text is saved with .Value:= behind a check that the ANSI code page has every character, and read with
/// .AsAnsiString; VARBINARY is saved with .Value:=. BINARY(n) keeps SetBytes.</para>
/// <para>fixture\schema.sql.txt seeds the repository; fixture\Octets26.dpr.txt runs on a private embedded Firebird 4 database, saving
/// in one process and loading in the next. The expected bytes are those of code page 1252. Area v260intorm26 has the same types
/// one by one. The scratch folder is a TC4Fx, deleted in TearDownFixture. Category v260ormsave26.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step or the probe build fails.</summary>
  EOrmSave26Setup = class(Exception);

  /// <summary>OCTETS text and VARBINARY parameters of the generated data services.</summary>
  [TestFixture]
  [Category('v260ormsave26')]
  TDLV260OrmSave26 = class
  strict private
    FSetupError: string;
    FFx: TC4Fx;
    FEmbed: string;
    FLegacy: string;
    FCurrent: string;
    FNew: string;
    FOldLog: string;
    FOldExit: Integer;
    FOldAfter: string;
    FHandLog: string;
    FHandAfter: string;
    FCurrentLog: string;
    FCurrentExit: Integer;
    function Probe(const pForm: string): string;
    procedure RunUpdate;
    procedure Expect(const pLines: array of string);
  public
    /// <summary>Generates the units, runs the update-orm scenarios and the probe in both save forms; an error is kept in
    /// FSetupError and each test asserts it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>The stored bytes of an insert and an update: one byte per character, zero and high bytes included.</summary>
    [Test] procedure SaveStoresTheBytes;
    /// <summary>A separate process reads the same text and bytes back; a CHAR(8) comes without its zero bytes.</summary>
    [Test] procedure LoadGivesTheSameValue;
    /// <summary>An empty text and an empty array are stored as an empty value, not NULL, so a NOT NULL column takes them.</summary>
    [Test] procedure EmptyIsAnEmptyValue;
    /// <summary>A character outside the ANSI code page, a text or an array over the column size: refused, the row is unchanged.</summary>
    [Test] procedure ValueThatDoesNotFitIsRefused;
    /// <summary>A key of VARCHAR OCTETS, VARBINARY and CHAR(8) OCTETS finds, updates and tells apart its rows.</summary>
    [Test] procedure KeyOfThreeColumns;
    /// <summary>Control (GREEN before too): BINARY(n) keeps SetBytes, a VARCHAR column its .AsString lines.</summary>
    [Test] procedure ControlOtherColumnsKeepTheirLines;
    /// <summary>update-orm takes the older lines (.AsString and SetBytes) of regions without a hash as generator output: no
    /// REFUSED line, and the unit then equals the newly generated one.</summary>
    [Test] procedure OldLinesAreRegenerated;
    /// <summary>The older SetBytes line of a VARBINARY column is generator output under --save-form current too.</summary>
    [Test] procedure OldBytesLineInCurrentForm;
    /// <summary>A line set to .AsVarByteStr:= by hand is reported (REFUSED region 9) and --apply leaves it as it is.</summary>
    [Test] procedure HandLineIsReportedAndKept;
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
  FIXTURE = 'tests\dltester\areas\v260ormsave26\fixture';
  STUB_DIR = 'tests\fieldrepo\ormgen';
  SCHEMA = 'schema.sql';
  REPO = 'r.dlrepo';
  OLD_UNIT = 'old\uOCT26_SERVER.PAS';
  FORM_LEGACY = 'legacy';
  FORM_CURRENT = 'current';
  MSG_LEN = 2500;
  RUN_TIMEOUT_MS = 60000;
  PAT_HASH = ' hash=[0-9a-f]{16}';
  PAT_ANSI_CHECK = ' *if string\(AnsiString\(.*\r?\n';
  LINE_BYTES = 'QRYSave.Params[7].Value:= Obj.VB ;';
  { a service unit of the older shape: the regions update-orm regenerates, nothing else }
  OLD_TEXT = 'unit uOCT26_SERVER;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'procedure Load;' + #13#10 + 'begin' + #13#10 +
    '    {$REGION ''DB-RAD 8''}' + #13#10 + '    {$ENDREGION ''DB-RAD 8''}' + #13#10 + 'end;' + #13#10 + 'procedure Save;' + #13#10 + 'begin' + #13#10 +
    '    {$REGION ''DB-RAD 9''}' + #13#10 + '    {$ENDREGION ''DB-RAD 9''}' + #13#10 + 'end;' + #13#10 + 'end.' + #13#10;

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmSave26Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + RightStr(pR.Both, MSG_LEN));
end;

{ the output of both runs of the probe for one save form, '' = no Firebird here }
function TDLV260OrmSave26.Probe(const pForm: string): string;
begin
  var Srv: string:= FFx.P('srv_' + pForm);
  TDirectory.CreateDirectory(Srv);
  Check(TT3.Go(FFx, ['repo', 'gen-dataservice', '--repo', FFx.P(REPO), '--server-dir', Srv, '--client-dir', FFx.P('cli'), '--code-dir', FFx.P('orm'),
    '--save-form', pForm, '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice ' + pForm);
  if FEmbed = '' then
    Exit('');
  var Work: string:= FFx.P('probe_' + pForm);
  TDirectory.CreateDirectory(Work);
  FFx.Put('probe_' + pForm + '\Octets26.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\Octets26.dpr.txt')));  // dl:ok duplicate-code@e961 -- REVIEWED 2026-12-24 SELFLZ26: fixture set-up of one test area; areas share no code but the common units
  var Search: string:= FFx.P('orm') + ';' + Srv + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'Octets26.dpr', '-Q -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' + Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EOrmSave26Setup.Create('dcc64 ' + pForm + ': ' + RightStr(Build, MSG_LEN));
  SetEnvironmentVariable('DL_ORMTEST_FDB', PChar(FFx.P(pForm + '.fdb')));
  var Exe: string:= TPath.Combine(Work, 'bin\Octets26.exe');
  Result:= TDLProcess.Run(Exe, [], Work, RUN_TIMEOUT_MS).Both;
  Result:= Result + TDLProcess.Run(Exe, ['load'], Work, RUN_TIMEOUT_MS).Both;
end;

{ update-orm of the older unit shape: the empty regions filled, then the lines as generated up to 2.5 and one hand-made line }
procedure TDLV260OrmSave26.RunUpdate;
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('orm'), '--server-dir', FFx.P('old'),
    '--table', 'OCT26', '--no-backup', '--no-manifest'];
  FFx.Put(OLD_UNIT, OLD_TEXT);
  Check(TT3.Go(FFx, Args + ['--apply', '--overwrite-edited', 'all']), 'update-orm of the empty regions');
  FNew:= FFx.Text(OLD_UNIT);
  var Old: string:= TRegEx.Replace(FNew, PAT_HASH, '');
  Old:= TRegEx.Replace(Old, PAT_ANSI_CHECK, '');
  Old:= TRegEx.Replace(Old, 'string\((QRYLoad\.Fields\[\d+\])\.AsAnsiString\)(?:\.TrimRight\(\[#0\]\))?', '$1.AsString');
  Old:= TRegEx.Replace(Old, '(QRYSave\.Params\[\d+\])\.Value:= (Obj\.VBN?) ;', 'SetBytes($1, $2);');
  { every column has .Value:= in this form, so in region 9 only the SetBytes line is older }
  FFx.Put(OLD_UNIT, TRegEx.Replace(Old, '(Params\[\d+\])\.As(?:Integer|String)(:= Obj\.(?:ID|NAME) ;)', '$1.Value$2'));
  var R: TDLProcResult:= TT3.Go(FFx, Args + ['--save-form', FORM_CURRENT, '--apply']);
  FCurrentLog:= R.Both;
  FCurrentExit:= R.ExitCode;
  Old:= TRegEx.Replace(Old, '\.Value(:= Obj\.(?:C8|C10|D12|V20) ;)', '.AsString$1');
  FFx.Put(OLD_UNIT, TRegEx.Replace(Old, 'SetBytes\((QRYSave\.Params\[\d+\]), (Obj\.VB)\);', '$1.AsVarByteStr:= PackBytes($2);'));
  FHandLog:= TT3.Go(FFx, Args + ['--apply']).Both;
  FHandAfter:= FFx.Text(OLD_UNIT);
  FFx.Put(OLD_UNIT, Old);
  R:= TT3.Go(FFx, Args + ['--apply']);
  FOldLog:= R.Both;
  FOldExit:= R.ExitCode;
  FOldAfter:= FFx.Text(OLD_UNIT);
end;

procedure TDLV260OrmSave26.SetupFixture;
begin
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  var SavedPath: string:= GetEnvironmentVariable('PATH');
  try
    try
      FFx:= TC4Fx.Create('v260ormsave26');
      FFx.Put(SCHEMA, TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\schema.sql.txt')));
      Check(TT3.Go(FFx, ['repo', 'init', '--repo', FFx.P(REPO)]), 'repo init');
      Check(TT3.Go(FFx, ['repo', 'seed-fb', '--ddl', FFx.P(SCHEMA), '--repo', FFx.P(REPO), '--apply']), 'repo seed-fb');
      for var D: string in ['orm', 'cli', 'old'] do
        TDirectory.CreateDirectory(FFx.P(D));
      Check(TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
      RunUpdate;
      FEmbed:= TT4eDcc.FirebirdEmbed(FFx.P('fbembed'));  // dl:ok duplicate-code@12ec -- REVIEWED 2026-12-24 SELFLZ26: fixture set-up of one test area; areas share no code but the common units
      if FEmbed <> '' then
      begin
        SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
        SetEnvironmentVariable('PATH', PChar(FEmbed + ';' + SavedPath));
        SetEnvironmentVariable('DL_ORMTEST_FBLIB', PChar(TPath.Combine(FEmbed, 'fbclient.dll')));
        SetEnvironmentVariable('DL_ORMTEST_DDL', PChar(FFx.P(SCHEMA)));
      end;
      FLegacy:= Probe(FORM_LEGACY);
      FCurrent:= Probe(FORM_CURRENT);
    except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v260 ORMSAVE26: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
      on E: Exception do
        FSetupError:= E.ClassName + ': ' + E.Message;
    end;
  finally
    SetEnvironmentVariable('DL_ORMTEST_FBLIB', nil);
    SetEnvironmentVariable('DL_ORMTEST_FDB', nil);
    SetEnvironmentVariable('DL_ORMTEST_DDL', nil);
    SetEnvironmentVariable('PATH', PChar(SavedPath));
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
  end;
end;

procedure TDLV260OrmSave26.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ every line in the output of both save forms }
procedure TDLV260OrmSave26.Expect(const pLines: array of string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  for var Output: string in [FLegacy, FCurrent] do
    for var Line: string in pLines do
      Assert.IsTrue((#10 + Output.Replace(#13, '')).Contains(#10 + Line + #10), Line + ' not in: ' + Copy(Output, 1, MSG_LEN));
end;

procedure TDLV260OrmSave26.SaveStoresTheBytes;
begin
  Expect(['SAVE insert|saved|41420000000000000000|4142000000000000|4142|4142|4142|4142|4142000000000000',
    'SAVE high|saved|E9808100000000000000|E980810000000000|E98081|E98081|00FF800D00|00FF800D00|00FF800D00000000',
    'SAVE full|saved|41424344454647480000|4142434445464748|4142434445464748|4142434445464748|0102030405060708|0102030405060708|0102030405060708',
    'SAVE update|saved|4E455700000000000000|4E45570000000000|4E4557|4E4557|0807|0807|0807000000000000']);
end;

procedure TDLV260OrmSave26.LoadGivesTheSameValue;
begin
  Expect(['insert|00410042|00410042|00410042|00410042|4142|4142|4142000000000000|n',
    'high|00E920AC0081|00E920AC0081|00E920AC0081|00E920AC0081|00FF800D00|00FF800D00|00FF800D00000000|n',
    'full|00410042004300440045004600470048|00410042004300440045004600470048|00410042004300440045004600470048|00410042004300440045004600470048|' +
    '0102030405060708|0102030405060708|0102030405060708|n',
    'update|004E00450057|004E00450057|004E00450057|004E00450057|0807|0807|0807000000000000|n']);
end;

procedure TDLV260OrmSave26.EmptyIsAnEmptyValue;
begin
  Expect(['SAVE empty|saved|00000000000000000000|0000000000000000|||||0000000000000000', 'empty|||||||0000000000000000|n']);
end;

procedure TDLV260OrmSave26.ValueThatDoesNotFitIsRefused;
const
  UNCHANGED = '|4E455700000000000000|4E45570000000000|4E4557|4E4557|0807|0807|0807000000000000';
begin
  Expect(['LONGBYTES|refused|0807', 'LONGTEXT|refused|4E45570000000000']);
  for var Output: string in [FLegacy, FCurrent] do
    for var Step: string in ['lossy', 'lossy2'] do
      Assert.IsTrue(TRegEx.IsMatch(Output, 'SAVE ' + Step + '\|refused C10: the text has a character outside the ANSI code page[^|]*' + TRegEx.Escape(UNCHANGED)), Step + ': ' + Copy(Output, 1, MSG_LEN));
end;

procedure TDLV260OrmSave26.KeyOfThreeColumns;
begin
  Expect(['KEYS|4', 'KEY zero|11', 'KEY updated|22', 'KEY full|13', 'KEY high|14', 'KEY missing|no row ']);
end;

procedure TDLV260OrmSave26.ControlOtherColumnsKeepTheirLines;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Text: string:= FFx.Text('srv_legacy\uOCT26_SERVER.PAS');
  for var Line: string in ['SetBytes(FQrySave.Params[0], pObj.B8);', 'FQrySave.Params[5].AsString:= pObj.NAME ;', 'pObj.NAME:= FQryLoad.Fields[5].AsString ;'] do
    Assert.Contains(Text, Line);
end;

procedure TDLV260OrmSave26.OldLinesAreRegenerated;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FOldLog.Contains('REFUSED'), Copy(FOldLog, 1, MSG_LEN));
  Assert.AreEqual(0, FOldExit, Copy(FOldLog, 1, MSG_LEN));
  Assert.Contains(FOldAfter, LINE_BYTES);
  Assert.AreEqual(FNew, FOldAfter, False);
end;

procedure TDLV260OrmSave26.OldBytesLineInCurrentForm;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FCurrentLog.Contains('REFUSED'), Copy(FCurrentLog, 1, MSG_LEN));
  Assert.AreEqual(0, FCurrentExit, Copy(FCurrentLog, 1, MSG_LEN));
end;

procedure TDLV260OrmSave26.HandLineIsReportedAndKept;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FHandLog, 'REFUSED region 9, hand code');
  Assert.Contains(FHandAfter, 'QRYSave.Params[7].AsVarByteStr:= PackBytes(Obj.VB);');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmSave26);

end.