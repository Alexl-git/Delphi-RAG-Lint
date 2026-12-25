unit DLT.V250fpfix255.Rules;

/// <summary>FPFIX25-5 (2.5, rule FPs of the security group): each check lints one small fixture unit with ONE rule on and counts that
/// rule's findings. FIX checks are the false-positive shapes the rows name and must report 0; TP checks are the positive controls
/// (the neighbouring true shape) and must keep reporting. Rules: hardcoded-ip-address (loopback, version assignment / call),
/// empty-db-password (OSAuthent = Yes in the routine), fixed-random-seed (test-framework unit), hardcoded-connection-string (prose,
/// test unit), sql-injection-concat (named constant), hardcoded-credential (KEY_ const naming a field), sql-like-leading-wildcard
/// (extension suffix filter), world-access-dacl (NULL DACL of an anonymous pipe), named-pipe-default-security (test unit).</summary>
/// <remarks>Every engine call is spawned on a scratch fixture; the engine is TT3.Exe (DLTESTER_ENGINE_EXE selects it, so the same
/// area runs RED on the base engine and GREEN on the fixed one). Category v250fpfix255. taint-sql-injection runs on an indexed
/// one-unit project (lint-all); taint-format-string and taint-deserialization are NOT covered here (see NOTES, TAINTFIELD26). 2.5 FPFIX25-5B: a Format argument in a %d / %u / %x / %f slot is not tainted SQL.
/// 2.5 SQLINJNEG25: the neg / ctl checks pin that one proven part (constant, literal, quoted value) never silences another part.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250fpfix255')]
  TDLV250FpFix255Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check id.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250FpFix255Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  CRLF = #13#10;
  IdTaintQuoted = 'fix ts1 identifier through the quote-doubling QuoteRepoIdent is not tainted SQL: 0';
  IdTaintRaw = 'tp ts2 POSITIVE CONTROL: the raw CLI argument spliced into SQL still fires: 1';
  IdTaintFmtD = 'fix ts3 Format(%d) of the CLI argument prints digits, not SQL text: 0';
  IdTaintFmtS = 'tp ts4 POSITIVE CONTROL: Format(%s) of the CLI argument still fires: 1';
  IdTaintFmtMix = 'tp ts5 POSITIVE CONTROL: Format(%d.%s) with the CLI argument also in the %s slot still fires: 1';
  IdTaintPair = 'neg ts6 QuoteBoth quotes one parameter and splices the other raw: the CLI argument still fires: 1';
  IdTaintMix = 'neg ts7 QuoteRepoIdent(pTable) + pTable: the quoted part does not clean the raw one: 1';
  UNIT_TAIL = 'end.' + CRLF;

type
  TCheck = record
    Id: string;
    Rule: string;
    Text: string;
    Want: Integer;
  end;

function Body(const pUses, pDecls, pStmts: string): string;
begin
  Result:= 'unit u;' + CRLF + 'interface' + CRLF + pUses + 'implementation' + CRLF + pDecls
    + 'procedure P;' + CRLF + 'begin' + CRLF + pStmts + 'end;' + CRLF + UNIT_TAIL;
end;

function Checks: TArray<TCheck>;
const
  TEST_USES = 'uses DUnitX.TestFramework;' + CRLF;
  PIPE_CALL = '  H:= CreateNamedPipe(PChar(N), PIPE_ACCESS_DUPLEX, 0, 1, 512, 512, 0, nil);' + CRLF;
  ANON_PIPE = 'procedure MakePipes;' + CRLF + 'begin' + CRLF + '  FillChar(SA, SizeOf(SA), 0);' + CRLF
    + '  InitializeSecurityDescriptor(@SD, SECURITY_DESCRIPTOR_REVISION);' + CRLF
    + '  SetSecurityDescriptorDacl(@SD, True, nil, False);' + CRLF + '  SA.lpSecurityDescriptor:= @SD;' + CRLF
    + '  CreatePipe(RP, WP, @SA, 0);' + CRLF + 'end;' + CRLF;
  NAMED_MUTEX = 'procedure MakeMutex;' + CRLF + 'begin' + CRLF
    + '  SetSecurityDescriptorDacl(@SD, True, nil, False);' + CRLF + '  SA.lpSecurityDescriptor:= @SD;' + CRLF
    + '  M:= CreateMutex(@SA, False, ''Global\x'');' + CRLF + 'end;' + CRLF;
  LIKE_HEAD = 'type' + CRLF + '  TC = class' + CRLF + '    Q: TFDQuery;' + CRLF + '    procedure M;' + CRLF + '  end;' + CRLF;
  LIKE_PRE = 'procedure TC.M;' + CRLF + 'begin' + CRLF;
  LIKE_POST = 'end;' + CRLF;

  procedure Add(var pList: TArray<TCheck>; const pId, pRule, pText: string; pWant: Integer);
  begin
    var LCheck: TCheck;
    LCheck.Id:= pId;
    LCheck.Rule:= pRule;
    LCheck.Text:= pText;
    LCheck.Want:= pWant;
    pList:= pList + [LCheck];
  end;

begin
  Result:= nil;
  { hardcoded-ip-address }
  Add(Result, 'fix ip1 loopback 127.0.0.1 is no host: 0', 'hardcoded-ip-address', Body('', '', '  Host:= ''127.0.0.1'';' + CRLF), 0);
  Add(Result, 'fix ip2 assignment to FileVersion is a version, not an address: 0', 'hardcoded-ip-address',
    Body('', '', '  FileVersion:= ''1.0.21.0'';' + CRLF), 0);
  Add(Result, 'fix ip3 argument of CheckVersion(..) is a version: 0', 'hardcoded-ip-address',
    Body('', '', '  CheckVersion(X, ''1.0.21.0'');' + CRLF), 0);
  Add(Result, 'tp ip4 POSITIVE CONTROL: Host:= 10.1.2.3 still fires: 1', 'hardcoded-ip-address', Body('', '', '  Host:= ''10.1.2.3'';' + CRLF), 1);
  { empty-db-password }
  Add(Result, 'fix pw1 empty Password beside OSAuthent = Yes (trusted login): 0', 'empty-db-password',
    Body('', '', '  D.Params.Values[''Password'']:= '''';' + CRLF + '  D.Params.Values[''OSAuthent'']:= ''Yes'';' + CRLF + '  D.Open;' + CRLF), 0);
  Add(Result, 'tp pw2 POSITIVE CONTROL: empty Password with no OSAuthent still fires: 1', 'empty-db-password',
    Body('', '', '  D.Params.Values[''Password'']:= '''';' + CRLF + '  D.Open;' + CRLF), 1);
  Add(Result, 'tp pw3 POSITIVE CONTROL: OSAuthent in ANOTHER routine does not excuse this one: 1', 'empty-db-password',
    'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF
    + 'procedure A;' + CRLF + 'begin' + CRLF + '  D.Params.Values[''OSAuthent'']:= ''Yes'';' + CRLF + 'end;' + CRLF
    + 'procedure B;' + CRLF + 'begin' + CRLF + '  D.Params.Values[''Password'']:= '''';' + CRLF + '  D.Open;' + CRLF + 'end;' + CRLF + UNIT_TAIL, 1);
  { fixed-random-seed }
  Add(Result, 'fix rs1 RandSeed in a DUnitX test unit: 0', 'fixed-random-seed', Body(TEST_USES, '', '  RandSeed:= 42;' + CRLF), 0);
  Add(Result, 'tp rs2 POSITIVE CONTROL: RandSeed in a plain unit still fires: 1', 'fixed-random-seed', Body('', '', '  RandSeed:= 42;' + CRLF), 1);
  { hardcoded-connection-string }
  Add(Result, 'fix cs1 notes prose SERVER=not walked: ..: 0', 'hardcoded-connection-string',
    Body('', '', '  N:= ''WRITE=not walked: the trace stopped at [01] | SERVER=not walked: the trace stopped at [01]'';' + CRLF), 0);
  Add(Result, 'fix cs2 Server=LOCALHOST in a DUnitX test unit: 0', 'hardcoded-connection-string',
    Body(TEST_USES, '', '  C:= ''Server=LOCALHOST;Database=x'';' + CRLF), 0);
  Add(Result, 'tp cs3 POSITIVE CONTROL: Password=hunter2 in a plain unit still fires: 1', 'hardcoded-connection-string',
    Body('', '', '  C:= ''Server=prod01;Password=hunter2'';' + CRLF), 1);
  { sql-injection-concat }
  Add(Result, 'fix sc1 ALL_CAPS named constant spliced into SQL: 0', 'sql-injection-concat',
    Body('', '', '  S:= ''UPDATE T SET D = '''''' + MIC_NONE_DATE_SQL;' + CRLF), 0);
  Add(Result, 'tp sc2 POSITIVE CONTROL: a variable spliced into WHERE still fires: 1', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE NAME = '''''' + UserName;' + CRLF), 1);
  { SQLINJNEG25: the whole + chain is judged; one proven part never answers for another }
  Add(Result, 'neg sc3 a constant does not clean the variable after it: 1', 'sql-injection-concat',
    Body('', '', '  C.ExecSQL(''UPDATE T SET A = NULL WHERE '' + SQL_HEAD + Suffix);' + CRLF), 1);
  Add(Result, 'neg sc4 the variable last of five parts, SQL.Text: 1', 'sql-injection-concat',
    Body('', '', '  Q.SQL.Text:= ''SELECT A FROM T WHERE '' + SQL_HEAD + '' AND B = '' + QuotedStr(V) + Suffix;' + CRLF), 1);
  Add(Result, 'neg sc5 the variable between two constants, SQL.Add: 1', 'sql-injection-concat',
    Body('', '', '  Q.SQL.Add(''SELECT A FROM T WHERE '' + SQL_HEAD + Suffix + SQL_TAIL);' + CRLF), 1);
  Add(Result, 'neg sc6 a constant does not clean a property after it: 1', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE B = '' + SQL_HEAD + Edit.Text;' + CRLF), 1);
  Add(Result, 'neg sc7 the variable in brackets after a constant: 1', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE B = '' + SQL_HEAD + ('' x '' + Suffix);' + CRLF), 1);
  Add(Result, 'neg sc8 a parameter spelled like a constant is no constant: 1', 'sql-injection-concat',
    'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure P(const USER_NAME: string);' + CRLF + 'begin' + CRLF
    + '  S:= ''SELECT A FROM T WHERE B = '' + USER_NAME;' + CRLF + 'end;' + CRLF + UNIT_TAIL, 1);
  Add(Result, 'ctl sc9 only literals: 0', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE '' + ''B = 1'' + sLineBreak + '' AND C = 2'';' + CRLF), 0);
  Add(Result, 'ctl sc10 only constants: 0', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE '' + SQL_HEAD + SQL_TAIL;' + CRLF), 0);
  Add(Result, 'ctl sc11 literals and constants: 0', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE '' + SQL_HEAD + '' AND '' + sLineBreak + SQL_TAIL + '' LIMIT 1'';' + CRLF), 0);
  Add(Result, 'ctl sc12 every part sanitised: 0', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE '' + SQL_HEAD + QuotedStr(V) + '' AND C = '' + IntToStr(N);' + CRLF), 0);
  Add(Result, 'neg sc13 a quoted value first does not clean the variable after it: 1', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE B = '' + QuotedStr(V) + Suffix;' + CRLF), 1);
  Add(Result, 'neg sc14 a number first does not clean the property three parts on: 1', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE B = '' + IntToStr(N) + '' AND C = '' + Edit.Text;' + CRLF), 1);
  Add(Result, 'ctl sc15 a number first, then a project quoting call: 0', 'sql-injection-concat',
    Body('', '', '  S:= ''SELECT A FROM T WHERE B = '' + IntToStr(N) + '' AND C = '' + Sq(V);' + CRLF), 0);
  { sql-injection-format }
  Add(Result, 'neg sf1 Format argument: a quoted part does not clean the variable after it: 1', 'sql-injection-format',
    Body('', '', '  Q.SQL.Text:= Format(''SELECT A FROM T WHERE B = %s'', [QuotedStr(V) + Suffix]);' + CRLF), 1);
  Add(Result, 'neg sf2 Format argument: a literal does not clean the variable after it: 1', 'sql-injection-format',
    Body('', '', '  Q.SQL.Add(Format(''SELECT A FROM T WHERE B = %s'', [''x'' + Suffix]));' + CRLF), 1);
  Add(Result, 'neg sf3 Format: a constant argument does not clean the next one: 1', 'sql-injection-format',
    Body('', '', '  C.ExecSQL(Format(''SELECT A FROM T WHERE B = %s AND C = %s'', [SQL_HEAD, Suffix]));' + CRLF), 1);
  Add(Result, 'ctl sf4 Format: constants, literals and quoted parts only: 0', 'sql-injection-format',
    Body('', '', '  Q.SQL.Text:= Format(''SELECT A FROM T WHERE B = %s AND C = %s'', [SQL_HEAD + '' + '', QuotedStr(V + W) + ''x'']);' + CRLF), 0);
  { path-traversal: SQL text is no path, a folder named like a verb is one }
  Add(Result, 'neg pt1 folder Update\ + name is a path: 1', 'path-traversal', Body('', '', '  AssignFile(F, ''Update\'' + N);' + CRLF), 1);
  Add(Result, 'ctl pt2 Open(SELECT .. + T) is SQL: 0', 'path-traversal', Body('', '', '  Q.Open(''SELECT * FROM '' + T);' + CRLF), 0);
  { hardcoded-connection-string / hardcoded-ip-address }
  Add(Result, 'neg cs4 a prose Server value does not clean the Password beside it: 1', 'hardcoded-connection-string',
    Body('', '', '  C:= ''Server=my box;Password=hunter2'';' + CRLF), 1);
  Add(Result, 'neg ip5 Server only ends in ver, it is no version: 1', 'hardcoded-ip-address', Body('', '', '  D.Server:= ''10.1.2.3'';' + CRLF), 1);
  Add(Result, 'neg ip6 ConnectServer(..) is no version call: 1', 'hardcoded-ip-address', Body('', '', '  ConnectServer(''10.1.2.3'');' + CRLF), 1);
  Add(Result, 'ctl ip7 FileVer is a version: 0', 'hardcoded-ip-address', Body('', '', '  FileVer:= ''1.2.3.4'';' + CRLF), 0);
  { hardcoded-credential }
  Add(Result, 'fix hc1 const KEY_SECRET = ''password'' names a JSON key: 0', 'hardcoded-credential',
    'unit u;' + CRLF + 'interface' + CRLF + 'const' + CRLF + '  KEY_SECRET = ''password'';' + CRLF + 'implementation' + CRLF + UNIT_TAIL, 0);
  Add(Result, 'tp hc2 POSITIVE CONTROL: APP_ADMIN_PASSWORD = ''masterkey'' still fires: 1', 'hardcoded-credential',
    'unit u;' + CRLF + 'interface' + CRLF + 'const' + CRLF + '  APP_ADMIN_PASSWORD = ''masterkey'';' + CRLF + 'implementation' + CRLF + UNIT_TAIL, 1);
  { sql-like-leading-wildcard }
  Add(Result, 'fix lk1 LIKE ''%.pas'' is an extension suffix filter: 0', 'sql-like-leading-wildcard',
    'unit u;' + CRLF + 'interface' + CRLF + 'uses FireDAC.Comp.Client;' + CRLF + LIKE_HEAD + 'implementation' + CRLF + LIKE_PRE
    + '  Q.SQL.Text:= ''select A from T where PATH like ''''%.pas'''''';' + CRLF + LIKE_POST + UNIT_TAIL, 0);
  Add(Result, 'tp lk2 POSITIVE CONTROL: LIKE ''%smith%'' still fires: 1', 'sql-like-leading-wildcard',
    'unit u;' + CRLF + 'interface' + CRLF + 'uses FireDAC.Comp.Client;' + CRLF + LIKE_HEAD + 'implementation' + CRLF + LIKE_PRE
    + '  Q.SQL.Text:= ''select A from T where NAME like ''''%smith%'''''';' + CRLF + LIKE_POST + UNIT_TAIL, 1);
  { world-access-dacl }
  Add(Result, 'fix wd1 NULL DACL of an anonymous CreatePipe: 0', 'world-access-dacl',
    'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + ANON_PIPE + UNIT_TAIL, 0);
  Add(Result, 'tp wd2 POSITIVE CONTROL: NULL DACL beside a named mutex still fires: 1', 'world-access-dacl',
    'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + NAMED_MUTEX + UNIT_TAIL, 1);
  { named-pipe-default-security }
  Add(Result, 'fix np1 CreateNamedPipe(.., nil) in a DUnitX test unit: 0', 'named-pipe-default-security',
    Body(TEST_USES, '', PIPE_CALL), 0);
  Add(Result, 'tp np2 POSITIVE CONTROL: the same call in a plain unit still fires: 1', 'named-pipe-default-security', Body('', '', PIPE_CALL), 1);
end;

function CountHits(pFx: TC4Fx; const pName, pRule, pText: string): Integer;
begin
  pFx.Put(pName, pText);
  var Out1: string:= TDLProcess.Run(TT3.Exe, ['lint', pFx.P(pName), '--enable', pRule], pFx.Work).Both;
  Result:= TRegEx.Matches(Out1, '\[\w+\]\s+' + TRegEx.Escape(pRule) + ':').Count;
end;

{ A project whose CLI argument reaches an SQL text through one routine; pExpr is what the routine splices after FROM. The
  project function QuoteRepoIdent doubles the quote character, like the repo identifier quoter of the field repository. }
function TaintFixture(const pExpr: string): string;
begin
  Result:= 'unit TaintFx;' + CRLF + 'interface' + CRLF + 'procedure RunSql;' + CRLF + 'implementation' + CRLF
    + 'uses System.SysUtils, FireDAC.Comp.Client;' + CRLF
    + 'function QuoteRepoIdent(const pName: string): string;' + CRLF + 'begin' + CRLF
    + '  Result:= ''"'' + pName.Replace(''"'', ''""'') + ''"'';' + CRLF + 'end;' + CRLF
    + 'function QuoteBoth(const pName, pTail: string): string;' + CRLF + 'begin' + CRLF
    + '  Result:= ''"'' + pName.Replace(''"'', ''""'') + ''"'' + pTail;' + CRLF + 'end;' + CRLF
    + 'procedure ExecSql(const pTable: string);' + CRLF + 'var' + CRLF + '  Q: TFDQuery;' + CRLF + 'begin' + CRLF
    + '  Q:= TFDQuery.Create(nil);' + CRLF + '  Q.SQL.Text:= ''SELECT 1 FROM '' + ' + pExpr + ';' + CRLF + 'end;' + CRLF
    + 'procedure RunSql;' + CRLF + 'begin' + CRLF + '  ExecSql(ParamStr(1));' + CRLF + 'end;' + CRLF + UNIT_TAIL;
end;

{ Indexes the fixture in its own folder and counts the taint-sql-injection findings of lint-all. }
function TaintHits(pFx: TC4Fx; const pDir, pExpr: string): Integer;
begin
  pFx.Put(pDir + '\TaintFx.pas', TaintFixture(pExpr));
  pFx.Put('empty.json', '{}');
  var LDb: string:= pFx.P(pDir + '.sqlite');
  pFx.Index(pFx.P(pDir), LDb);
  var Out1: string:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', LDb, '--rule', 'taint-sql-injection', '--config', pFx.P('empty.json'),
    '--quiet'], pFx.Work).Both;
  Result:= TRegEx.Matches(Out1, '\[\w+\]\s+taint-sql-injection:').Count;
end;

procedure TDLV250FpFix255Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250-fpfix255');
  try
    var LNo: Integer:= 0;
    for var LCheck: TCheck in Checks do
    begin
      Inc(LNo);
      var N: Integer:= CountHits(Fx, 'c' + IntToStr(LNo) + '.pas', LCheck.Rule, LCheck.Text);
      FRec.Add(LCheck.Id, N = LCheck.Want, 'hits=' + IntToStr(N) + ' want=' + IntToStr(LCheck.Want));  // dl:ok string-equality-comparison@d9a8 -- REVIEWED 2026-12-23 FPFIX25-5: N and LCheck.Want are Integers (FP-CANDIDATES)
    end;
    var LQuoted: Integer:= TaintHits(Fx, 'tq', 'QuoteRepoIdent(pTable)');
    FRec.Add(IdTaintQuoted, LQuoted = 0, 'hits=' + IntToStr(LQuoted) + ' want=0');
    var LRaw: Integer:= TaintHits(Fx, 'tr', 'pTable');
    FRec.Add(IdTaintRaw, LRaw = 1, 'hits=' + IntToStr(LRaw) + ' want=1');
    var LFmtD: Integer:= TaintHits(Fx, 'tfd', 'Format(''%d'', [pTable])');
    FRec.Add(IdTaintFmtD, LFmtD = 0, 'hits=' + IntToStr(LFmtD) + ' want=0');
    var LFmtS: Integer:= TaintHits(Fx, 'tfs', 'Format(''%s'', [pTable])');
    FRec.Add(IdTaintFmtS, LFmtS = 1, 'hits=' + IntToStr(LFmtS) + ' want=1');
    var LFmtMix: Integer:= TaintHits(Fx, 'tfm', 'Format(''%d.%s'', [Length(pTable), pTable])');
    var LPair: Integer:= TaintHits(Fx, 'tpr', 'QuoteBoth(''x'', pTable)');
    FRec.Add(IdTaintPair, LPair = 1, 'hits=' + IntToStr(LPair) + ' want=1');
    var LMix: Integer:= TaintHits(Fx, 'tmx', 'QuoteRepoIdent(pTable) + pTable');
    FRec.Add(IdTaintMix, LMix = 1, 'hits=' + IntToStr(LMix) + ' want=1');
    FRec.Add(IdTaintFmtMix, LFmtMix = 1, 'hits=' + IntToStr(LFmtMix) + ' want=1');
  finally
    Fx.Free;
  end;
end;

procedure TDLV250FpFix255Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250FpFix255Test.V250FpFix255Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var LIds: TArray<string>:= nil;
  for var LCheck: TCheck in Checks do LIds:= LIds + [LCheck.Id];
  LIds:= LIds + [IdTaintQuoted, IdTaintRaw, IdTaintFmtD, IdTaintFmtS, IdTaintFmtMix, IdTaintPair, IdTaintMix];
  TC4Registry.Add('V250FpFix255Check', LIds);
  TDUnitX.RegisterTestFixture(TDLV250FpFix255Test);
end.
