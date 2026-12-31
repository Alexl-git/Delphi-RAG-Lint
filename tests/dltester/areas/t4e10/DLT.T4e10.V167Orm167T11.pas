unit DLT.T4e10.V167Orm167T11;

/// <summary>Twin of run_v167_ORM167_T11.ps1: lane ORM167 (ORM redo T11), `repo gen-orm-tests` writes per table Test.BinRoundTrip.&lt;T&gt;.pas (a second fixture TOrmObject&lt;T&gt;Tests: MStreams, Component stream, Assign, interface Assign, Initialize) and per keyed table Test.ServerLoad.&lt;T&gt;.pas (Load miss, NULL columns). T1-T5 text checks; R1-R3 compile the object tests with the stubs and DUnitX, run them and four mutants of uNUL; S1-S4 compile the SERVER tests, run them on a private embedded Firebird 4 and run two mutants.</summary>
/// <remarks>FIXDCC: seven gated dcc64 compiles (R1, R3 mutant, S1, S3 mutant, S4 mutant) through TT4e10.GatedBat (one TT4eDcc.Slot each); the embedded Firebird is TT4eDcc.FirebirdEmbed in a scratch folder (none installed -> S2a / S3 / S4 pass as SKIP, as the sibling twins do; the runner fails S2). rsvars missing -> every check from R1a on is SKIP. The runner's -SkipCompile switch is not twinned. 17 checks -> 17 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_ORM167_T11.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V167Orm167T11Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10Orm167T11Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s10.Common,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  CASE_IDS: array[0..16] of string = ('T1a', 'T1b', 'T2', 'T3', 'T5', 'T4', 'R1a', 'R1b', 'R2', 'R3a', 'R3b', 'R3c', 'R3d', 'S1', 'S2a', 'S3', 'S4');
  STAMP = '2026-12-06T00:00:00Z';
  FIELD_ROWS = 100;
  WIDE_COLUMNS = 70;
  TABLES = 'BINALL,EN,DT,NOCOL,NUL,TKEY,WIDE';
  MAX_LINE = 1020;
  ASCII_MAX = 127;
  MUTANT_LINES = 4;
  CLEAR_REPLACES = 3;
  OBJ_DPR = 'OrmT11TestsRun.dpr';
  SRV_DPR = 'OrmServerTestsRun.dpr';

function Ids: TArray<string>;
begin
  Result:= [];
  for var S: string in CASE_IDS do
    Result:= Result + [S];
end;

/// the runners' Field(): one DL_FIELDS_INFO block, LF terminated, NULL_FLAG after ENUMTYPE
function Fld(const pTable, pName, pVarType, pAsType, pPk, pIsEnum, pEnumType: string; const pCalc: string = 'false'; const pNullFlag: string = ''): string;  // dl:ok too-many-parameters@c570 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: helper signature mirrors the runner fixture arguments
begin
  Result:= '[DL_FIELDS_INFO ' + pTable + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10 +
    'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + pPk + #10'CUSTOM_TYPE=false'#10'ISCALCULATED=' + pCalc + #10'ISLOOKUP=false'#10 +
    'ISENUM=' + pIsEnum + #10'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10;
  if pEnumType <> '' then
    Result:= Result + 'ENUMTYPE=' + pEnumType + #10;
  if pNullFlag <> '' then
    Result:= Result + 'NULL_FLAG=' + pNullFlag + #10;
  Result:= Result + #10;
end;

function CellRows: string;
begin
  var Cols: TArray<TArray<string>>:= [['AMOUNT', 'TBcd', 'AsFMTBCD'], ['BIG', 'Int64', 'AsLargeInt'], ['BLOB', 'TBytes', 'AsBytes'],
    ['FLAG', 'Boolean', 'AsBoolean'], ['IMAGE', 'TABZMemoryStream', 'AsBlob'], ['LINES', 'TStringList', 'AsString'],
    ['MOMENT', 'TDateTime', 'AsDateTime'], ['PIC', 'TPicture', 'AsBlob'], ['RATE', 'Double', 'AsFloat'], ['SMALL', 'SmallInt', 'AsSmallInt'],
    ['STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp'], ['STAMPZ', 'TSQLTimeStampOffset', 'AsSQLTimeStampOffset'], ['TINY', 'Byte', 'AsByte'],
    ['TITLE', 'string', 'AsString']];
  Result:= Fld('BINALL', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') + Fld('BINALL', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus');
  for var C: TArray<string> in Cols do
    Result:= Result + Fld('BINALL', C[0], C[1], C[2], 'false', 'false', '');  // dl:ok concat-in-loop@2bce -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  Result:= Result + Fld('EN', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') + Fld('EN', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus') +
    Fld('DT', 'ID', 'Integer', 'AsInteger', 'true', 'false', '') + Fld('DT', 'CLOCK', 'TTime', 'AsTime', 'false', 'false', '') +
    Fld('DT', 'DAY', 'TDate', 'AsDate', 'false', 'false', '') + Fld('NOCOL', 'ONLYCALC', 'string', 'AsString', 'false', 'false', '', 'true') +
    Fld('NUL', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', 'false', '1') + Fld('NUL', 'SEEN', 'TDateTime', 'AsDateTime', 'false', 'false', '') +
    Fld('NUL', 'NAME', 'string', 'AsString', 'false', 'false', '') + Fld('NUL', 'QTY', 'Integer', 'AsInteger', 'false', 'false', '', 'false', '1') +
    Fld('NUL', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus') + Fld('TKEY', 'STAMP', 'TDateTime', 'AsDateTime', 'true', 'false', '') +
    Fld('TKEY', 'VAL', 'Integer', 'AsInteger', 'false', 'false', '') + Fld('WIDE', 'ID', 'Integer', 'AsInteger', 'true', 'false', '');
  for var I: Integer:= 1 to WIDE_COLUMNS do
    Result:= Result + Fld('WIDE', 'COLUMN_' + I.ToString.PadLeft(2, '0'), 'Integer', 'AsInteger', 'false', 'false', '');  // dl:ok concat-in-loop@9a1c -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
end;

/// the runners' Compile(): dcc64 over one program, stubs and generated units on the unit path; returns the log text
function Compile(const pWork, pDpr, pBin, pTag, pPath: string): string;
begin
  TDirectory.CreateDirectory(pBin);
  Result:= TT4e10.GatedBat(pWork, 'compile-' + pTag + '.bat', ['dcc64 -B -Q -NU"' + pBin + '" -E"' + pBin + '" -U"' + pPath +
    '" -NSSystem;Winapi;System.Win;Data;Vcl "' + pDpr + '"']).StdOut.Replace(#13#10, #10);
end;

function Errors(const pLog: string): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var L: string in pLog.Split([#10]) do
    if C4Rx(L, 'Error|Fatal') and (N < 8) then  // dl:ok magic-literal@9610 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    begin
      Result:= Result + (if Result = '' then '' else ' | ') + L;
      Inc(N);
    end;
end;

function RunTests(const pExe: string): string;
begin
  Result:= TDLProcess.Run(pExe, [], TPath.GetDirectoryName(pExe)).Both.Replace(#13#10, #10);
end;

function FailedWith(const pOut, pTest, pRegex: string): Boolean;
begin
  Result:= C4Rx(pOut, '(?s)' + TRegEx.Escape(pTest) + '.{0,400}?' + pRegex);
end;

{ Every different error first, then the tail: when the database is not created, all later tests say only "end of the file" and the tail hid the reason. }
function Ctx(const pOut: string): string;
begin
  var Seen: TStringList:= TStringList.Create;
  try
    for var M: TMatch in TRegEx.Matches(pOut, '(?m)^\s*Message: ([^\r\n]*)') do
      if Seen.IndexOf(M.Groups[1].Value.Trim) < 0 then Seen.Add(M.Groups[1].Value.Trim);
    Result:= 'errors: ' + string.Join(' | ', Seen.ToStringArray) + ' tail: ';
  finally
    Seen.Free;
  end;
  Result:= Result + TT4e10.Tail(pOut, 6);
end;

/// one region mutation: drops the line of column pCol from the region DB-RAD pRegion
function DropColumn(const pText, pRegion, pCol: string): string;
begin
  Result:= TRegEx.Replace(pText, '^(\{\$REGION ''DB-RAD ' + pRegion + '[^\r\n]*\r\n(?:(?!\{\$ENDREGION)[^\r\n]*\r\n)*?)[^\r\n]*\bf' + pCol +
    '\b[^\r\n]*\r\n', '$1', [roMultiLine]);
end;

procedure TextChecks(pRec: TC4Rec; pFx: TC4Fx; const pRp, pTd: string);  // dl:ok cyclomatic-complexity@4c19 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  var Obj: TArray<string>:= [];
  var Srv: TArray<string>:= [];
  for var T: string in ['BINALL', 'EN', 'DT', 'NOCOL', 'NUL', 'TKEY', 'WIDE'] do
    Obj:= Obj + ['Test.BinRoundTrip.' + T + '.pas'];
  for var T: string in ['BINALL', 'EN', 'DT', 'NUL', 'WIDE'] do
    Srv:= Srv + ['Test.ServerLoad.' + T + '.pas'];
  var R: TOrmRun:= TT10.Run(pFx, ['repo', 'gen-orm-tests', '--stream-form', 'both', '--repo', pRp, '--tests-dir', pTd, '--table', TABLES, '--apply', '--no-backup']);
  var Have: Integer:= 0;
  for var U: string in Obj + Srv do
    if TFile.Exists(TPath.Combine(pTd, U)) then
      Inc(Have);
  pRec.Add('T1a', (R.Code = 0) and (Have = 12) and C4Rx(R.Out, 'repo gen-orm-tests: 12 new, 0 changed, 0 unchanged, 2 skipped; 12 written'), R.Out);  // dl:ok magic-literal@99a6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pRec.Add('T1b', C4Rx(R.Out, '(?m)^skipped .*Test\.ServerLoad\.NOCOL\.pas: no SERVER Load test: the table has no key column')
    and C4Rx(R.Out, '(?m)^skipped .*Test\.ServerLoad\.TKEY\.pas: no SERVER Load test: key column STAMP is not an integer or a string \(VAR_TYPE TDateTime\)')
    and not TFile.Exists(TPath.Combine(pTd, 'Test.ServerLoad.TKEY.pas')), R.Out);
  var Tn: string:= TT10.ReadText(TPath.Combine(pTd, 'Test.BinRoundTrip.NUL.pas'));
  var Intf: string:= TRegEx.Match(Tn, '\binterface\b(.*?)\bimplementation\b', [roSingleLine]).Groups[1].Value;
  var Six: Integer:= 0;
  for var P: string in ['MStreamsRoundTrip', 'ComponentRoundTrip', 'AssignCopiesEveryColumn', 'AssignSharesNoObject', 'AssignInterfaceIsDeepCopy',
    'InitializeResetsEveryColumn'] do
    if C4Rx(Intf, '(?m)^    procedure ' + P + ';\r$') then
      Inc(Six);
  var KeyIntf: string:= TRegEx.Match(TT10.ReadText(TPath.Combine(pTd, 'Test.BinRoundTrip.TKEY.pas')), '\binterface\b(.*?)\bimplementation\b',
    [roSingleLine]).Groups[1].Value;
  pRec.Add('T2', C4Rx(Intf, 'TOrmFixtureNUL = class') and C4Rx(Intf, '(?m)^    class procedure Fill\(pObj: TmcNUL\); static;\r$')  // dl:ok boolean-expression-complexity@5618 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and C4Rx(Intf, '(?m)^    class function FirstDiff\(pA, pB: TmcNUL\): string; static;\r$') and C4Rx(Intf, 'TOrmObjectNULTests = class') and (Six = 6)  // dl:ok magic-literal@0958 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    and C4Rx(Tn, 'TDUnitX\.RegisterTestFixture\(TOrmObjectNULTests\);')
    and not C4Rx(TT10.ReadText(TPath.Combine(pTd, 'Test.BinRoundTrip.NOCOL.pas')), 'TOrmFixture') and not C4Rx(KeyIntf, 'TOrmFixture'), Intf);
  var Sn: string:= TT10.ReadText(TPath.Combine(pTd, 'Test.ServerLoad.NUL.pas'));
  pRec.Add('T3', Sn.Contains('SQL_DELETE = ''DELETE FROM NUL WHERE ID = :P0'';')  // dl:ok boolean-expression-complexity@9f7c -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and Sn.Contains('SQL_SET_NULL = ''UPDATE NUL SET NAME = NULL, SEEN = NULL, STATUS = NULL WHERE ID = :P0'';')
    and Sn.Contains('SQL_NULLS = ''SELECT NAME IS NULL, SEEN IS NULL, STATUS IS NULL FROM NUL WHERE ID = :P0'';')
    and Sn.Contains('NULL_COLUMNS: TArray<string> = [''NAME'', ''SEEN'', ''STATUS''];') and Sn.Contains('ExecSQL(SQL_SET_NULL, [pFilled.ID]);')
    and not C4Rx(Sn, 'QTY') and Sn.Contains('[Category(''OrmNull'')]') and not C4Rx(Sn, '\+ KEY_WHERE|'' \+ pColumn')
    and C4Rx(TT10.ReadText(TPath.Combine(pTd, 'Test.ServerLoad.EN.pas')), '(?s)NullSurvivesLoadSave'), Sn);
  var Wn: string:= TT10.ReadText(TPath.Combine(pTd, 'Test.ServerLoad.WIDE.pas'));
  var Long: Integer:= 0;
  var SetLines: Integer:= 0;
  for var L: string in Wn.Split([#13#10]) do
  begin
    if Length(L) > MAX_LINE then
      Inc(Long);
    if C4Rx(L, '^  SQL_SET_NULL = ''UPDATE WIDE SET COLUMN_01 = NULL, .*'' \+$') then
      Inc(SetLines);
  end;
  pRec.Add('T5', (Long = 0) and (SetLines = 1) and C4Rx(Wn, '(?s)SQL_SET_NULL = .*COLUMN_70 = NULL WHERE ID = :P0'';\r\n')  // dl:ok boolean-expression-complexity@8961 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and C4Rx(Wn, '(?m)^  SQL_NULLS = ''SELECT COLUMN_01 IS NULL, .*'' \+\r$') and not C4Rx(Wn, 'dl:ok') and C4Rx(Wn, '''COLUMN_70''\];'),
    'long=' + Long.ToString + ' set=' + SetLines.ToString);
  var Bad: string:= '';
  for var U: string in Obj + Srv do
  begin
    var F: string:= TPath.Combine(pTd, U);
    if not TFile.Exists(F) then
      Continue;
    var B: TBytes:= TFile.ReadAllBytes(F);
    var Isbad: Boolean:= TRegEx.IsMatch(TEncoding.ASCII.GetString(B), '(?<!\r)\n');
    for var X: Byte in B do
      if X > ASCII_MAX then
        Isbad:= True;
    if Isbad then
      Bad:= Bad + U + ', ';
  end;
  pRec.Add('T4', Bad = '', Bad);
end;

procedure ObjectTests(pRec: TC4Rec; pFx: TC4Fx; const pStubs, pO, pTd: string);
begin
  var Bin: string:= pFx.P('bin');
  var Cl: string:= Compile(pFx.Work, TPath.Combine(pStubs, OBJ_DPR), Bin, 'obj', pStubs + ';' + pO + ';' + pTd);
  pRec.Add('R1a', C4Rx(Cl, 'BUILD_EXITCODE=0'), Errors(Cl));
  var Gmsg: Integer:= 0;
  for var L: string in Cl.Split([#10]) do
    if C4Rx(L, 'Test\.BinRoundTrip\.\w+\.pas\(\d+\).*(Hint|Warning)') then
      Inc(Gmsg);
  pRec.Add('R1b', C4Rx(Cl, 'BUILD_EXITCODE=0') and (Gmsg = 0), Gmsg.ToString + ' hint/warning lines');
  var Exe: string:= TPath.Combine(Bin, 'OrmT11TestsRun.exe');
  if TFile.Exists(Exe) then
  begin
    var Rr: string:= RunTests(Exe);
    pRec.Add('R2', C4Rx(Rr, '(?m)^\d+ passed, 0 failed\r?$') and TT10.ReadText(TPath.Combine(pTd, 'Test.BinRoundTrip.BINALL.pas')).Contains('procedure ComponentRoundTrip'), Ctx(Rr));
  end
  else
    pRec.Add('R2', False, 'OrmT11TestsRun built ' + Exe);
  // the mutants: one column dropped from each of regions 4, 5, 3 and 11 of uNUL
  var U: string:= TT10.ReadText(TPath.Combine(pO, 'uNUL.PAS'));
  var Mu: string:= DropColumn(DropColumn(DropColumn(DropColumn(U, '4', 'QTY'), '5', 'SEEN'), '3', 'NAME'), '11', 'STATUS');
  var Mo: string:= pFx.P('mutant');
  TDirectory.CreateDirectory(Mo);
  TT10.WriteText(TPath.Combine(Mo, 'uNUL.PAS'), Mu);
  var Mbin: string:= pFx.P('mbin');
  var Mcl: string:= Compile(pFx.Work, TPath.Combine(pStubs, OBJ_DPR), Mbin, 'mutant', Mo + ';' + pStubs + ';' + pO + ';' + pTd);
  var Mexe: string:= TPath.Combine(Mbin, 'OrmT11TestsRun.exe');
  var Dropped: Integer:= TRegEx.Matches(U, '\r\n').Count - TRegEx.Matches(Mu, '\r\n').Count;
  if (Dropped = MUTANT_LINES) and C4Rx(Mcl, 'BUILD_EXITCODE=0') and TFile.Exists(Mexe) then
  begin
    var Rr: string:= RunTests(Mexe);
    pRec.Add('R3a', FailedWith(Rr, 'TOrmObjectNULTests.AssignCopiesEveryColumn', 'did not copy: QTY'), Ctx(Rr));
    pRec.Add('R3b', FailedWith(Rr, 'TOrmObjectNULTests.AssignInterfaceIsDeepCopy', 'did not copy: SEEN'), Ctx(Rr));
    pRec.Add('R3c', FailedWith(Rr, 'TOrmObjectNULTests.InitializeResetsEveryColumn', 'new object: NAME'), Ctx(Rr));
    pRec.Add('R3d', FailedWith(Rr, 'TOrmObjectNULTests.MStreamsRoundTrip', 'differs: STATUS'), Ctx(Rr));
  end
  else
    for var S: string in ['R3a', 'R3b', 'R3c', 'R3d'] do
      pRec.Add(S, False, 'the mutant was built (4 lines dropped): dropped=' + Dropped.ToString + ' ' + Errors(Mcl));
end;

/// runs a SERVER test exe with the private embedded Firebird in the environment. Its lock folder stays the one all Firebirds of
/// the computer share: with another one Firebird refuses to start beside a running server ('Wrong file for memory mapping')
function RunServer(const pExe, pEmbed, pFdb, pDdl: string): string;
begin
  try
    TT4e10.SetEnv('DL_ORMTEST_FBLIB', TPath.Combine(pEmbed, 'fbclient.dll'));
    TT4e10.SetEnv('DL_ORMTEST_FDB', pFdb);
    TT4e10.SetEnv('DL_ORMTEST_DDL', pDdl);
    Result:= RunTests(pExe);
  finally
    TT4e10.SetEnv('DL_ORMTEST_FBLIB', '');
    TT4e10.SetEnv('DL_ORMTEST_FDB', '');
    TT4e10.SetEnv('DL_ORMTEST_DDL', '');
  end;
end;

/// a mutant copy of one generated unit (pName under pDir\pTag), compiled with the SERVER test program and run
function ServerMutant(pFx: TC4Fx; const pStubs, pO, pSrv, pTd, pTag, pName, pText, pEmbed, pFdb, pDdl: string; out pBuilt: Boolean): string;  // dl:ok too-many-parameters@96f2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: helper signature mirrors the runner fixture arguments
begin
  var Md: string:= pFx.P(pTag);
  TDirectory.CreateDirectory(Md);
  TT10.WriteText(TPath.Combine(Md, pName), pText);
  var Bin: string:= pFx.P(pTag + 'bin');
  var Cl: string:= Compile(pFx.Work, TPath.Combine(pStubs, SRV_DPR), Bin, pTag, Md + ';' + pStubs + ';' + pO + ';' + pSrv + ';' + pTd);
  var Exe: string:= TPath.Combine(Bin, 'OrmServerTestsRun.exe');
  pBuilt:= C4Rx(Cl, 'BUILD_EXITCODE=0') and TFile.Exists(Exe);
  Result:= (if pBuilt then RunServer(Exe, pEmbed, pFdb, pDdl) else Errors(Cl));
end;

procedure ServerTests(pRec: TC4Rec; pFx: TC4Fx; const pStubs, pO, pSrv, pTd: string);
begin
  var Embed: string:= TT4eDcc.FirebirdEmbed(pFx.P('fb'));
  var Sbin: string:= pFx.P('sbin');
  var Cl: string:= Compile(pFx.Work, TPath.Combine(pStubs, SRV_DPR), Sbin, 'srv', pStubs + ';' + pO + ';' + pSrv + ';' + pTd);
  pRec.Add('S1', C4Rx(Cl, 'BUILD_EXITCODE=0'), Errors(Cl));
  var Sexe: string:= TPath.Combine(Sbin, 'OrmServerTestsRun.exe');
  if Embed = '' then
  begin
    for var S: string in ['S2a', 'S3', 'S4'] do
      pRec.Add(S, True, 'SKIP: no Firebird 4 on this machine');
    Exit;
  end;
  if not TFile.Exists(Sexe) then
  begin
    for var S: string in ['S2a', 'S3', 'S4'] do
      pRec.Add(S, False, 'OrmServerTestsRun built ' + Sexe);
    Exit;
  end;
  var Ddl: string:= pFx.P('orm.ddl');
  TFile.WriteAllText(Ddl, 'CREATE TABLE EN (ID INTEGER NOT NULL PRIMARY KEY, STATUS SMALLINT)'#13#10 +
    'CREATE TABLE NUL (ID INTEGER NOT NULL PRIMARY KEY, NAME VARCHAR(60), QTY INTEGER NOT NULL, SEEN TIMESTAMP, STATUS SMALLINT)'#13#10, TEncoding.ASCII);
  var Fdb: string:= pFx.P('orm.fdb');
  var Rr: string:= RunServer(Sexe, Embed, Fdb, Ddl);
  pRec.Add('S2a', C4Rx(Rr, '(?m)^22 passed, 2 failed\r?$') and FailedWith(Rr, 'TServerLoadNULTests.NullSurvivesLoadSave', 'NULL column NAME')
    and FailedWith(Rr, 'TServerLoadENTests.NullSurvivesLoadSave', 'NULL column STATUS'), Ctx(Rr));
  // S3: a Load that reads the (empty) row on a miss as well
  var Base: string:= TT10.ReadText(TPath.Combine(pSrv, 'uMicServerDataService.PAS'));
  var Mb: string:= Base.Replace('      Result:= not FQryLoad.IsEmpty;'#13#10'      if Result then'#13#10'        ReadRow(pObj);',
    '      Result:= not FQryLoad.IsEmpty;'#13#10'      ReadRow(pObj);');
  var Built: Boolean;
  { a database of its own for each mutant: one broken file is one red check }
  var Out3: string:= ServerMutant(pFx, pStubs, pO, pSrv, pTd, 'srvmutant', 'uMicServerDataService.PAS', Mb, Embed, pFx.P('orm3.fdb'), Ddl, Built);
  pRec.Add('S3', (Mb <> Base) and Built and FailedWith(Out3, 'TServerLoadNULTests.LoadMissLeavesObjectUnchanged', 'changed column')
    and FailedWith(Out3, 'TServerLoadENTests.LoadMissLeavesObjectUnchanged', 'changed column'), 'changed=' + (Mb <> Base).ToString + ' ' + Ctx(Out3));
  // S4 (the NULL test can pass): a uNUL_SERVER whose WriteParams binds NULL for an empty column
  var Su: string:= TT10.ReadText(TPath.Combine(pSrv, 'uNUL_SERVER.PAS'));
  var Sg: string:= Su.Replace('FQrySave.Params[1].Value:= pObj.NAME ;',
    'if pObj.NAME = '''' then FQrySave.Params[1].Clear else FQrySave.Params[1].Value:= pObj.NAME ;')
    .Replace('FQrySave.Params[3].Value:= pObj.SEEN ;', 'if pObj.SEEN = 0 then FQrySave.Params[3].Clear else FQrySave.Params[3].Value:= pObj.SEEN ;')
    .Replace('Set1Byte(FQrySave.Params[4], pObj.STATUS.ToByte);',
    'if pObj.STATUS.ToByte = 0 then FQrySave.Params[4].Clear else Set1Byte(FQrySave.Params[4], pObj.STATUS.ToByte);');
  var NRepl: Integer:= TRegEx.Matches(Sg, '\.Clear else ').Count;
  var Out4: string:= ServerMutant(pFx, pStubs, pO, pSrv, pTd, 'srvnull', 'uNUL_SERVER.PAS', Sg, Embed, pFx.P('orm4.fdb'), Ddl, Built);
  pRec.Add('S4', (NRepl = CLEAR_REPLACES) and Built and C4Rx(Out4, '(?m)^23 passed, 1 failed\r?$')
    and FailedWith(Out4, 'TServerLoadENTests.NullSurvivesLoadSave', 'NULL column STATUS')
    and not FailedWith(Out4, 'TServerLoadNULTests.NullSurvivesLoadSave', 'NULL column'), 'replaced=' + NRepl.ToString + ' ' + Ctx(Out4));
end;

procedure TDLT4e10V167Orm167T11Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e10orm167t11');
  var Mine: TArray<string>:= Ids;
  try
    try
      var Stubs: string:= TDLPaths.Repo('tests\fieldrepo\ormgen');
      var Rp: string:= TT10.MakeRepo(Fx, CellRows, FIELD_ROWS, STAMP);
      var O: string:= Fx.P('orm');
      var Srv: string:= Fx.P('srv');
      var Cli: string:= Fx.P('cli');
      var Td: string:= Fx.P('tests');
      for var D: string in [O, Srv, Cli, Td] do
        TDirectory.CreateDirectory(D);
      var R: TOrmRun:= TT10.Run(Fx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', Rp, '--code-dir', O, '--table', TABLES, '--apply', '--no-backup']);
      if (R.Code <> 0) or not TFile.Exists(TPath.Combine(O, 'uNUL.PAS')) then
        raise ET4e10.Create('gen-orm failed: ' + R.Out);
      R:= TT10.Run(Fx, ['repo', 'gen-dataservice', '--stream-form', 'both', '--repo', Rp, '--server-dir', Srv, '--client-dir', Cli, '--code-dir', O, '--table', 'EN,NUL',
        '--save-form', 'current', '--apply', '--no-backup']);
      if (R.Code <> 0) or not TFile.Exists(TPath.Combine(Srv, 'uNUL_SERVER.PAS')) then
        raise ET4e10.Create('gen-dataservice failed: ' + R.Out);
      TextChecks(FRec, Fx, Rp, Td);
      if not TT4eDcc.Available then
      begin
        for var K: Integer:= FRec.Count to High(Mine) do
          FRec.Add(Mine[K], True, 'SKIP: no rsvars');
        Exit;
      end;
      ObjectTests(FRec, Fx, Stubs, O, Td);
      ServerTests(FRec, Fx, Stubs, O, Srv, Td);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10V167Orm167T11Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V167Orm167T11Test.TT4e10Orm167T11Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Orm167T11Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V167Orm167T11Test);

end.
