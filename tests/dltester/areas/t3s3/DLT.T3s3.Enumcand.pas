unit DLT.T3s3.Enumcand;

/// <summary>Twin of run_v164_enumcand.ps1. 1.64 lane ENUMCAND (PLAN-163 addendum E1 + E5, ORM3 enum tools) on tests\fixtures\v164\enumcand: the rule used-as-enum (hint, OFF by default; three `// FIRE` lines, EnumNeg near misses silent, message names the closed set 'A', 'R', 'X' and the column, a #67'L' char-code literal counts as 'CL'), the verb `repo enum-candidates` (code sites + the DFM value list, JSON and text, --fields, a missing index is exit 1, one-value candidates dropped, --repo reads the repository column type) and, with a private embedded Firebird 4 the test creates, the database section (column type from RDB$ metadata, distinct values and counts, NULLs, the out-of-set value, a refused connection key, read-only).</summary>
/// <remarks>Same 32 checks as the runner (E5 10, E1 9, INT-FIX-A 4, Firebird 9 -> 32 tests). The Firebird section is the runner's only allowed SKIP, and only without an installed Firebird 4 (C:\Firebird\Firebird_4_0 or C:\Program Files\Firebird\Firebird_4_0 with plugins\engine13.dll): its nine tests are then Assert.Pass('SKIP...') (SKIP-ONLY in TWINNED.txt). The embedded copy lives in the scratch folder (client + engine13 + isql, Providers = Engine13, so no server or alias is reachable); FIREBIRD and PATH are set for the spawned isql / engine calls of that section only and restored. One adaptation: the runner pipes `SELECT COUNT(*) FROM ORDERS;` into isql on stdin, the twin passes it as `isql -i count.sql` (TDLProcess has no stdin). Fixture tests\fixtures\v164\enumcand is copied into a scratch folder; every engine call is SPAWNED. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_enumcand.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3EnumcandTest = class
  strict private
    FRec: TC4Rec;
    FNoFb: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1EnumcandCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T3s3.Common,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s2.Common;

const
  Rule = 'used-as-enum';
  FbHomes: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl-hyg:ok an installed Firebird 4 the runner copies files FROM (read only); nothing is written there, the embedded copy lives in the scratch folder  // dl:ok hardcoded-absolute-path@f07e -- REVIEWED 2026-12-05 DTEST3: the installed Firebird 4 home the runner copies files from read-only (its New-FirebirdEmbed source); nothing is written there, the embedded copy lives in the scratch folder

/// <summary>The first candidate of an enum-candidates answer whose identity matches (exact or, with a leading "*", by suffix).</summary>
function Cand(pJ: TJSONValue; const pIdentity: string): TJSONObject;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'candidates') do
    if (pIdentity.StartsWith('*') and EndsText(pIdentity.Substring(1), C4Str(O, 'identity'))) or SameText(C4Str(O, 'identity'), pIdentity) then
      Exit(O);
end;

/// <summary>The array of an answer member joined with commas (the runner's `$x.values -join ','`).</summary>
function Join(pO: TJSONValue; const pPath: string): string;
begin
  Result:= string.Join(',', C4Strs(pO, pPath));
end;

/// <summary>The first object of a member that is an array or a single object (the runner's `@($x.dfm) | Select-Object -First 1`).</summary>
function FirstOf(pO: TJSONValue; const pPath: string): TJSONObject;
begin
  Result:= nil;
  var A: TArray<TJSONObject>:= C4Objs(pO, pPath);
  if Length(A) > 0 then
    Result:= A[0]
  else if (pO <> nil) and (pO.FindValue(pPath) is TJSONObject) then
    Result:= TJSONObject(pO.FindValue(pPath));
end;

/// <summary>The first column of a candidate that belongs to the ORDERS table.</summary>
function OrdersColumn(pCand: TJSONValue): TJSONObject;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pCand, 'columns') do
    if SameText(C4Str(O, 'table'), 'ORDERS') then
      Exit(O);
end;

/// <summary>"value=count" of every object of a member, space joined (the runner's dbValues / outOfSet text).</summary>
function Pairs(pO: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  for var O: TJSONObject in C4Objs(pO, pPath) do
    Result:= Result + (if Result = '' then '' else ' ') + C4Str(O, 'value') + '=' + C4Str(O, 'count');
end;

/// <summary>The score of a candidate (0 when absent).</summary>
function ScoreOf(pO: TJSONValue): Double;
begin
  Result:= StrToFloatDef(C4Str(pO, 'score'), 0, TFormatSettings.Invariant);
end;

/// <summary>An installed Firebird 4 home (with plugins\engine13.dll); '' when none (the runner's New-FirebirdEmbed source).</summary>
function FbHome: string;
begin
  Result:= '';
  for var H: string in FbHomes do
    if TFile.Exists(H + '\plugins\engine13.dll') then
      Exit(H);
end;

/// <summary>The runner's New-FirebirdEmbed: a private embedded Firebird 4 in a scratch folder (client, engine13, isql, a conf with Providers = Engine13).</summary>
procedure MakeEmbed(const pHome, pTarget: string);
begin
  for var D: string in [pTarget, pTarget + '\plugins', pTarget + '\intl', pTarget + '\tzdata'] do
    TDirectory.CreateDirectory(D);
  for var N: string in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe'] do
    TFile.Copy(pHome + '\' + N, pTarget + '\' + N, True);
  for var F: string in TDirectory.GetFiles(pHome) do
    if TRegEx.IsMatch(ExtractFileName(F), '^(icu|msvcp|vcruntime|zlib)', [roIgnoreCase]) then
      TFile.Copy(F, pTarget + '\' + ExtractFileName(F), True);
  TFile.Copy(pHome + '\plugins\engine13.dll', pTarget + '\plugins\engine13.dll', True);
  for var F: string in TDirectory.GetFiles(pHome + '\intl') do
    TFile.Copy(F, pTarget + '\intl\' + ExtractFileName(F), True);
  for var F: string in TDirectory.GetFiles(pHome + '\tzdata') do
    TFile.Copy(F, pTarget + '\tzdata\' + ExtractFileName(F), True);
  TFile.WriteAllText(pTarget + '\firebird.conf', 'Providers = Engine13'#13#10'ServerMode = Super'#13#10'DefaultDbCachePages = 256'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(pTarget + '\databases.conf', '', TEncoding.ASCII);
end;

/// <summary>The database section of the runner (E1-D0 .. E1-D8) against a database the twin creates in the embedded copy.</summary>
procedure CheckDatabase(pRec: TC4Rec; pFx: TC4Fx; const pDb, pEmbed: string; pStatus: TJSONObject);
begin
  var Fdb: string:= pFx.P('enum.fdb');
  var Rows: TArray<string>:= ['(1,''A'',1)', '(2,''A'',1)', '(3,''A'',2)', '(4,''R'',3)', '(5,''R'',3)', '(6,''X'',4)', '(7,''Z'',4)', '(8,NULL,1)'];
  var Sql: string:= 'SET SQL DIALECT 3;'#13#10'CREATE DATABASE ''' + Fdb + ''' USER ''SYSDBA'' PASSWORD ''masterkey'' DEFAULT CHARACTER SET UTF8;'#13#10 +
    'CREATE TABLE ORDERS (ID INTEGER NOT NULL PRIMARY KEY, STATUS CHAR(1), KIND SMALLINT, NOTE VARCHAR(40));'#13#10;
  for var R: string in Rows do
    Sql:= Sql + 'INSERT INTO ORDERS (ID, STATUS, KIND) VALUES ' + R + ';'#13#10;
  pFx.Put('make.sql', Sql + 'COMMIT;'#13#10);
  TDLProcess.Run(pEmbed + '\isql.exe', ['-q', '-i', pFx.P('make.sql')], pFx.Work, 120000);  // dl:ok large-magic-number@5bd8, magic-literal@5bd8 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  pRec.Add('E1-D0 the test database was created', TFile.Exists(Fdb), '');
  var Conn: string:= 'Database=' + Fdb + ';User_Name=SYSDBA;Password=masterkey;CharacterSet=UTF8';  // dl:ok hardcoded-connection-string@b634 -- REVIEWED 2026-12-05 DTEST3: the SYSDBA login of a private embedded Firebird database the test itself creates in its scratch folder (as the runner); not a project or user database
  var Jd: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pDb, '--connection', Conn, '--json']).StdOut);
  try
    var S2: TJSONObject:= Cand(Jd, 'FIELD:STATUS');
    var Col: TJSONObject:= OrdersColumn(S2);
    pRec.Add('E1-D1 STATUS column ORDERS CHAR(1) from the database', (Col <> nil) and (C4Str(Col, 'sqlType') = 'CHAR(1)') and (C4Str(Col, 'source') = 'database') and C4IsTrue(Col, 'dbChecked'),
      '(' + (if Col = nil then '' else Col.ToJSON) + ')');
    var Vals: string:= (if Col = nil then '' else Pairs(Col, 'dbValues'));
    pRec.Add('E1-D2 distinct values most rows first: A=3 R=2 X=1 Z=1, NULL=1', (Vals = 'A=3 R=2 X=1 Z=1') and (Col <> nil) and (C4Str(Col, 'dbNulls') = '1'), '(' + Vals + '; nulls ' + (if Col = nil then '' else C4Str(Col, 'dbNulls')) + ')');
    var Oos: string:= (if Col = nil then '' else Pairs(Col, 'outOfSet'));
    pRec.Add('E1-D3 the value outside the code / DFM set is reported: Z=1', Oos = 'Z=1', '(' + Oos + ')');
    pRec.Add('E1-D4 type + db evidence raise the score above the code-only run', (S2 <> nil) and (pStatus <> nil) and (ScoreOf(S2) > ScoreOf(pStatus)), '(' + FloatToStr(ScoreOf(S2), TFormatSettings.Invariant) + ' vs ' + FloatToStr(ScoreOf(pStatus), TFormatSettings.Invariant) + ')');
    var K2: TJSONObject:= Cand(Jd, 'FIELD:KIND');
    var Kc: TJSONObject:= OrdersColumn(K2);
    pRec.Add('E1-D5 KIND column SMALLINT, values 1..4, nothing out of set', (Kc <> nil) and (C4Str(Kc, 'sqlType') = 'SMALLINT') and (C4Len(Kc, 'dbValues') = 4) and (C4Len(Kc, 'outOfSet') = 0),  // dl:ok magic-literal@611d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      '(' + (if Kc = nil then '' else Kc.ToJSON) + ')');
  finally
    Jd.Free;
  end;
  var Td: string:= TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pDb, '--connection', Conn, '--fields', 'STATUS']).StdOut;
  pRec.Add('E1-D6 text names the out-of-set value', C4Rx(Td, 'OUT OF SET ''Z''=1'), '(' + Td + ')');
  var RcBad: Integer:= TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pDb, '--connection', 'Database=' + Fdb + ';CreateDatabase=Yes']).ExitCode;
  pRec.Add('E1-D7 a refused connection key (CreateDatabase) is exit 1 and opens nothing', RcBad = 1, '(rc ' + IntToStr(RcBad) + ')');
  pFx.Put('count.sql', 'SELECT COUNT(*) FROM ORDERS;'#13#10);
  var Rows2: string:= TDLProcess.Run(pEmbed + '\isql.exe', ['-q', '-u', 'SYSDBA', '-p', 'masterkey', '-i', pFx.P('count.sql'), Fdb], pFx.Work, 120000).Both;  // dl:ok large-magic-number@f2e7, magic-literal@f2e7 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  pRec.Add('E1-D8 the database still holds its 8 rows (read-only run)', C4Rx(Rows2, '\b8\b'), '(' + Rows2 + ')');
end;

/// <summary>E5 of the runner: THE RULE used-as-enum, DEFAULT OFF and CATALOG (10 checks).</summary>
procedure CheckRule(pRec: TC4Rec; pFx: TC4Fx; const pSrc, pDb, pCfg: string);
begin
  var Want: TArray<string>:= TT3s3.Wanted(pSrc, Rule);
  var Found: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfg, '--rule', Rule]);
  var Got: TArray<string>:= TTwinKit.Keys(Found);
  pRec.Add(Rule + ' has firing controls (3)', Length(Want) = 3, '(' + IntToStr(Length(Want)) + ')');  // dl:ok magic-literal@8a05 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  for var W: string in ['EnumPos.pas:33 ' + Rule, 'EnumPos.pas:52 ' + Rule, 'EnumPos.pas:61 ' + Rule] do
    pRec.Add('fires ' + W, TTwinKit.Has(Got, W), '(got: ' + TTwinKit.Join(Got) + ')');
  pRec.Add(Rule + ' is silent elsewhere (EnumNeg near misses included)', Length(TTwinKit.Minus(Got, Want)) = 0, TTwinKit.Join(TTwinKit.Minus(Got, Want)));
  var St: TArray<TTwinFind>:= nil;
  var Cl: Integer:= 0;
  for var F: TTwinFind in Found do
  begin
    if C4Rx(F.Msg, 'STATUS') then
      St:= St + [F];
    if C4Rx(F.Msg, '''OP'', ''CL''') then
      Inc(Cl);
  end;
  pRec.Add('E5-M the STATUS finding names the closed set ''A'', ''R'', ''X'' and the column', (Length(St) > 0) and C4Rx(St[0].Msg, '''A'', ''R'', ''X''') and C4Rx(St[0].Msg, 'column STATUS: D_BYTETAG') and (St[0].Severity = 'hint'),
    '(' + (if Length(St) > 0 then St[0].Msg else '') + ')');
  pRec.Add('E5-C a #67''L'' char-code literal counts as ''CL''', Cl = 1, '(' + IntToStr(Cl) + ')');
  var One: Integer:= 0;
  for var F: TTwinFind in TT3.Finds(pFx, ['lint', pSrc + '\EnumPos.pas', '--db', pDb, '--config', pCfg, '--rule', Rule]) do
    if SameText(F.Rule, Rule) then
      Inc(One);
  pRec.Add('E5-L lint <file> --rule reports the same three', One = 3, '(' + IntToStr(One) + ')');  // dl:ok magic-literal@f9c3 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  // DEFAULT OFF + CATALOG
  var All: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint-all', '--db', pDb, '--config', pCfg]);
  var Leak: Integer:= 0;
  for var F: TTwinFind in All do
    if SameText(F.Rule, Rule) then
      Inc(Leak);
  pRec.Add(Rule + ' does not fire without --rule / --enable (the plain run did report other rules)', (Leak = 0) and (Length(All) > 0), '(' + IntToStr(Length(All)) + ' findings, ' + IntToStr(Leak) + ' leaked)');
  var N: Integer;
  var Cat, Sev, Enabled, Raw: string;
  TT3s3.CatalogRow(pFx, Rule, N, Cat, Sev, Enabled, Raw);
  pRec.Add('rules lists ' + Rule + ' as a refactoring hint, OFF by default', (N = 1) and (Cat = 'refactoring') and (Sev = 'hint') and SameText(Enabled, 'false'), '(' + Raw + ')');
end;

/// <summary>E1 of the runner, code + DFM part (E1-0 .. E1-8): the answer of `repo enum-candidates --json` and its text and error forms.</summary>
procedure CheckCandidates(pRec: TC4Rec; pFx: TC4Fx; const pDb: string; pJ: TJSONValue);
begin
  pRec.Add('E1-0 --json answers, format enum-candidates/1, 2 units scanned', (pJ <> nil) and (C4Str(pJ, 'format') = 'enum-candidates/1') and (C4Str(pJ, 'units') = '2'), '(' + (if pJ = nil then '' else pJ.ToJSON) + ')');
  var Status: TJSONObject:= Cand(pJ, 'FIELD:STATUS');
  var Dl: TJSONObject:= (if Status = nil then nil else FirstOf(Status, 'dfm'));
  pRec.Add('E1-1 FIELD:STATUS is HIGH with values A, R, X (code + dfm + name)', (Status <> nil) and (C4Str(Status, 'confidence') = 'high') and (Join(Status, 'values') = 'A,R,X') and (C4Str(Status, 'literalKind') = 'text') and (C4Len(Status, 'sites') = 5),  // dl:ok magic-literal@e6d1 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    '(' + (if Status = nil then '' else Status.ToJSON) + ')');
  pRec.Add('E1-2 its DFM list: rgStatus TDBRadioGroup, values A,R,X, captions Active,Retired,Expired', (Dl <> nil) and (C4Str(Dl, 'component') = 'rgStatus') and (Join(Dl, 'values') = 'A,R,X') and (Join(Dl, 'captions') = 'Active,Retired,Expired'),
    '(' + (if Dl = nil then '' else Dl.ToJSON) + ')');
  var Kind: TJSONObject:= Cand(pJ, 'FIELD:KIND');
  pRec.Add('E1-3 FIELD:KIND (persistent QKIND through its DFM FieldName): integer 1,2,3,4', (Kind <> nil) and (C4Str(Kind, 'literalKind') = 'integer') and (Join(Kind, 'codeValues') = '1,2,3,4'),
    '(' + (if Kind = nil then '' else Kind.ToJSON) + ')');
  var Mode: TJSONObject:= Cand(pJ, '*FMode');
  var Ids: string:= '';
  var Bad: string:= '';
  for var O: TJSONObject in C4Objs(pJ, 'candidates') do
  begin
    Ids:= Ids + (if Ids = '' then '' else ', ') + C4Str(O, 'identity');
    if C4Rx(C4Str(O, 'identity'), '(FCount|FName|FCode|FFlag|FLevel|FBig|AOther)$') then
      Bad:= Bad + (if Bad = '' then '' else ', ') + C4Str(O, 'identity');
  end;
  pRec.Add('E1-4 the field FMode (resolved symbol) with OP, CL', (Mode <> nil) and StartsText('SYM:', C4Str(Mode, 'identity')) and (Join(Mode, 'codeValues') = 'OP,CL'), '(ids: ' + Ids + ')');
  pRec.Add('E1-5 no near miss of EnumNeg is a candidate', Bad = '', Bad);
  var Jf: TJSONValue:= TT3s2.Json(TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pDb, '--fields', 'kind', '--json']).StdOut);
  try
    var Fo: TArray<TJSONObject>:= C4Objs(Jf, 'candidates');
    pRec.Add('E1-6 --fields kind keeps exactly FIELD:KIND', (Jf <> nil) and (Length(Fo) = 1) and (C4Str(Fo[0], 'identity') = 'FIELD:KIND'), '()');
  finally
    Jf.Free;
  end;
  var Txt: string:= TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pDb]).StdOut;
  pRec.Add('E1-7 text: HIGH line for FIELD:STATUS and the dfm line', C4Rx(Txt, 'HIGH\s+FIELD:STATUS\s+values ''A'', ''R'', ''X''') and C4Rx(Txt, 'dfm .*EnumPos\.dfm:\d+ rgStatus: TDBRadioGroup A, R, X'), '(' + Txt + ')');
  var Rc: Integer:= TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pFx.P('none.sqlite')]).ExitCode;
  pRec.Add('E1-8 a missing index is exit 1', Rc = 1, '(rc ' + IntToStr(Rc) + ')');
end;

/// <summary>INT-FIX-A of the runner (E1-9, E1-9c, E1-10, E1-11): one-value candidates are dropped, `--repo` reads the repository column type.</summary>
procedure CheckRepo(pRec: TC4Rec; pFx: TC4Fx; const pDb: string; pJ: TJSONValue);
begin
  pRec.Add('E1-9 a one-value candidate (FIELD:ONLY_CODE, one DFM value Y) is dropped: an enum needs 2 distinct values', (pJ <> nil) and (Cand(pJ, 'FIELD:ONLY_CODE') = nil), '()');
  pRec.Add('E1-9c control: the two-value candidates are still there (STATUS, KIND)', (Cand(pJ, 'FIELD:STATUS') <> nil) and (Cand(pJ, 'FIELD:KIND') <> nil), '');
  var RepoFile: string:= pFx.P('r.dlrepo');
  pFx.Put('s.sql', 'CREATE TABLE ORDERS (ID INTEGER NOT NULL PRIMARY KEY, STATUS CHAR(1), KIND SMALLINT);');
  TT3.Go(pFx, ['repo', 'init', '--repo', RepoFile]);
  TT3.Go(pFx, ['repo', 'seed-fb', '--ddl', pFx.P('s.sql'), '--repo', RepoFile, '--apply']);
  var RunR: TDLProcResult:= TT3.Go(pFx, ['repo', 'enum-candidates', '--db', pDb, '--repo', RepoFile, '--json']);
  var Jr: TJSONValue:= TT3s2.Json(RunR.Both);
  try
    pRec.Add('E1-10 --repo <x.dlrepo> reads the boolean ISENUM column: exit 0, valid JSON', (RunR.ExitCode = 0) and (Jr <> nil) and (C4Str(Jr, 'format') = 'enum-candidates/1'), '(rc ' + IntToStr(RunR.ExitCode) + ') ' + RunR.Both);
    var Cr: TJSONObject:= OrdersColumn(Cand(Jr, 'FIELD:STATUS'));
    pRec.Add('E1-11 the repository column type reaches the candidate: ORDERS CHAR(1), not ISENUM yet', (Cr <> nil) and (C4Str(Cr, 'sqlType') = 'CHAR(1)') and not C4IsTrue(Cr, 'isEnum'),
      '(' + (if Cr = nil then '' else Cr.ToJSON) + ')');
  finally
    Jr.Free;
  end;
end;

/// <summary>The database section of the runner with FIREBIRD and PATH pointing at the embedded copy for its spawned calls only (restored afterwards).</summary>
procedure RunDatabase(pRec: TC4Rec; pFx: TC4Fx; const pDb, pHome: string; pStatus: TJSONObject);
begin
  var Embed: string:= pFx.P('fb');
  MakeEmbed(pHome, Embed);
  var OldFb: string:= GetEnvironmentVariable('FIREBIRD');
  var OldPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('FIREBIRD', PChar(Embed));
  SetEnvironmentVariable('PATH', PChar(Embed + ';' + OldPath));
  try
    CheckDatabase(pRec, pFx, pDb, Embed, pStatus);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
    SetEnvironmentVariable('FIREBIRD', (if OldFb = '' then nil else PChar(OldFb)));
  end;
end;

procedure TDLT3s3EnumcandTest.SetupFixture;
begin
  // positive-control: used-as-enum
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3enumcand');
  try
    Fx.CopyFixture('tests\fixtures\v164\enumcand', 'src');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    CheckRule(FRec, Fx, Fx.P('src'), Db, Fx.P('cfg.json'));
    var J: TJSONValue:= TT3s2.Json(TT3.Go(Fx, ['repo', 'enum-candidates', '--db', Db, '--json']).StdOut);
    try
      CheckCandidates(FRec, Fx, Db, J);
      CheckRepo(FRec, Fx, Db, J);
      var Home: string:= FbHome;
      FNoFb:= Home = '';
      if not FNoFb then
        RunDatabase(FRec, Fx, Db, Home, Cand(J, 'FIELD:STATUS'));
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3EnumcandTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3EnumcandTest.T1EnumcandCheck(const pId: string);
begin
  if FNoFb and StartsText('E1-D', pId) then
    Assert.Pass('SKIP: no Firebird 4 installed: the database section did not run (as the runner)');
  FRec.AssertCheck(pId);
end;

// positive-control: used-as-enum

initialization
  TC4Registry.Add('T1EnumcandCheck', ['used-as-enum has firing controls (3)', 'fires EnumPos.pas:33 used-as-enum', 'fires EnumPos.pas:52 used-as-enum',
    'fires EnumPos.pas:61 used-as-enum', 'used-as-enum is silent elsewhere (EnumNeg near misses included)',
    'E5-M the STATUS finding names the closed set ''A'', ''R'', ''X'' and the column', 'E5-C a #67''L'' char-code literal counts as ''CL''',
    'E5-L lint <file> --rule reports the same three', 'used-as-enum does not fire without --rule / --enable (the plain run did report other rules)',
    'rules lists used-as-enum as a refactoring hint, OFF by default', 'E1-0 --json answers, format enum-candidates/1, 2 units scanned',
    'E1-1 FIELD:STATUS is HIGH with values A, R, X (code + dfm + name)',
    'E1-2 its DFM list: rgStatus TDBRadioGroup, values A,R,X, captions Active,Retired,Expired',
    'E1-3 FIELD:KIND (persistent QKIND through its DFM FieldName): integer 1,2,3,4', 'E1-4 the field FMode (resolved symbol) with OP, CL',
    'E1-5 no near miss of EnumNeg is a candidate', 'E1-6 --fields kind keeps exactly FIELD:KIND',
    'E1-7 text: HIGH line for FIELD:STATUS and the dfm line', 'E1-8 a missing index is exit 1',
    'E1-9 a one-value candidate (FIELD:ONLY_CODE, one DFM value Y) is dropped: an enum needs 2 distinct values',
    'E1-9c control: the two-value candidates are still there (STATUS, KIND)',
    'E1-10 --repo <x.dlrepo> reads the boolean ISENUM column: exit 0, valid JSON',
    'E1-11 the repository column type reaches the candidate: ORDERS CHAR(1), not ISENUM yet', 'E1-D0 the test database was created',
    'E1-D1 STATUS column ORDERS CHAR(1) from the database', 'E1-D2 distinct values most rows first: A=3 R=2 X=1 Z=1, NULL=1',
    'E1-D3 the value outside the code / DFM set is reported: Z=1', 'E1-D4 type + db evidence raise the score above the code-only run',
    'E1-D5 KIND column SMALLINT, values 1..4, nothing out of set', 'E1-D6 text names the out-of-set value',
    'E1-D7 a refused connection key (CreateDatabase) is exit 1 and opens nothing', 'E1-D8 the database still holds its 8 rows (read-only run)']);
  TDUnitX.RegisterTestFixture(TDLT3s3EnumcandTest);

end.