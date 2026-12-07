unit DLT.T4bs6.RgD;

/// <summary>Twin of run_v167_RG_D.ps1 (DTEST4B slice 6, 1.68): database regeneration (repo regen-plan / regen-build / regen-verify) is a PUBLIC verb set. Section P, the public surface: the three --help lines are there and none says internal, the regen-build line says the swap stays an owner step, the registry entry is shipped with questions / access, README.md and docs\AI-USAGE.md carry the verbs without (internal) and list regen-build among the repo subs, the wiki page is not marked internal. Section L, live on a PRIVATE embedded Firebird 4: build into a NEW file, dry run, refusals that leave every database byte-identical, the SWAP CARD only with a verified backup, --json stdout is one object, no verb renames or replaces a database.</summary>
/// <remarks>Same 38 checks as the runner plus its closing count check (39 tests, one per Test-Step). Section L copies the client and engine13 of an installed Firebird 4 (C:\Firebird\Firebird_4_0 or C:\Program Files\Firebird\Firebird_4_0) into the scratch folder with Providers = Engine13 (local files only, no server, no alias); the engine is spawned with FIREBIRD pointing at that copy and the variable is restored afterwards. A machine without Firebird 4 records the L checks as SKIP passes, the runner's exit 77. Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RG_D.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6RgDTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RgDCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.DateUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  FbCandidates: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl:ok hardcoded-absolute-path@f715 -- REVIEWED 2026-12-06 DTEST4B: installed-Firebird probe / registry fixture value copied from the runner, no file is written there
  Subs: array[0..2] of string = ('regen-plan', 'regen-verify', 'regen-build');
  LIds: array[0..23] of string = (
    'L0 repo init + seed-fb --ddl + regen-plan (no source)',
    'L1 POSITIVE CONTROL: --apply builds a NEW file (exit 0)',
    'L2 seed a repository from A + regen-plan --source A',
    'L3 dry run: exit 0 and says DRY RUN',
    'L3 dry run: the target was NOT created',
    'L4 --apply onto a NEW file: exit 0, created',
    'L4 --apply: verified with 0 findings',
    'L4 --apply: prints the owner''s next steps (never replaces; the swap is the owner''s)',
    'L4 --apply: next step 1 = a verified repo backup of the source',
    'L4 --apply: next step 2 = regen-verify --for-swap on this plan directory',
    'L4 --apply: no password echoed in the next steps',
    'L4 the new file holds the source rows (isql, not drag-lint: 2 customers, 2 orders)',
    'L5 refusal: --target = the source -> exit 2',
    'L5 the source A is byte-identical',
    'L6 refusal: --target = an EXISTING database -> exit 2, "exists"',
    'L6 the existing database B is byte-identical',
    'L7 refusal: --discard of a built and verified target -> exit 2',
    'L7 the built target C is still there, byte-identical',
    'L8 refusal: --for-swap without a verified backup -> exit 2, names the backup',
    'L8 no SWAP CARD without a backup',
    'L9 POSITIVE CONTROL: --for-swap with a verified backup -> exit 0, SWAP CARD',
    'L9 the card says drag-lint runs none of its steps',
    'L10 --apply --json: exit 0 and stdout is ONE JSON object',
    'L11 no verb renamed or replaced a database: A, B, C, D at their names, B byte-identical, nothing *pre-regen*');

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

function Conn(const pFile: string): string;
begin
  Result:= 'Database=' + pFile + ';User_Name=SYSDBA;Password=masterkey';  // dl:ok hardcoded-connection-string@22dd -- REVIEWED 2026-12-06 DTEST4B: private embedded Firebird scratch database with the test SYSDBA login, copied from the runner
end;

function FbSource: string;
begin
  Result:= '';
  for var C: string in FbCandidates do
    if TFile.Exists(TPath.Combine(C, 'plugins\engine13.dll')) then
      Exit(C);
end;

procedure NewFirebirdEmbed(const pSrc, pTarget: string);
begin
  for var D: string in [pTarget, TPath.Combine(pTarget, 'plugins'), TPath.Combine(pTarget, 'intl'), TPath.Combine(pTarget, 'tzdata')] do
    TDirectory.CreateDirectory(D);
  for var N: string in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe'] do
    TFile.Copy(TPath.Combine(pSrc, N), TPath.Combine(pTarget, N), True);
  for var F: string in TDirectory.GetFiles(pSrc) do
    if TRegEx.IsMatch(TPath.GetFileName(F), '^(icu|msvcp|vcruntime|zlib)', [roIgnoreCase]) then
      TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(pSrc, 'plugins\engine13.dll'), TPath.Combine(pTarget, 'plugins\engine13.dll'), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, 'intl')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'intl\' + TPath.GetFileName(F)), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, 'tzdata')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'tzdata\' + TPath.GetFileName(F)), True);
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), 'Providers = Engine13'#13#10'ServerMode = Super'#13#10'DefaultDbCachePages = 256'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
end;

function LinesWith(const pText, pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    if Rx(L, pPattern) then
      Result:= Result + [L.TrimRight([#13])];
end;

procedure SectionP(pRec: TC4Rec; pFx: TC4Fx);
begin
  var Help: string:= TT3.Go(pFx, ['--help']).StdOut;
  for var S: string in Subs do
  begin
    var Lines: TArray<string>:= LinesWith(Help, 'drag-lint repo ' + S + '\b');
    pRec.Add('P1 --help lists repo ' + S, Length(Lines) >= 1, '(' + IntToStr(Length(Lines)) + ' line(s))');
    var Bad: Integer:= 0;
    for var L: string in Lines do
      if Rx(L, '\binternal\b|experimental') then
        Inc(Bad);
    pRec.Add('P2 --help line of repo ' + S + ' does not say internal / experimental', (Length(Lines) >= 1) and (Bad = 0), '(' + IntToStr(Bad) + ' such line(s))');
  end;
  var Build: string:= string.Join(' ', LinesWith(Help, 'drag-lint repo regen-build\b'));
  pRec.Add('P3 --help regen-build: never replaces a database, the swap stays an owner step', Rx(Build, 'never replaces') and Rx(Build, 'owner step'));
  var Entry: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('features\entries\repo-regen-db.json')));
  try
    var Status: string:= Entry.GetValue<string>('status', '');
    pRec.Add('P4 registry repo-regen-db: status shipped', Status = 'shipped', '(status ' + Status + ')');
    var Qs: TJSONValue:= Entry.FindValue('questions');
    var Qn: Integer:= (if Qs is TJSONArray then TJSONArray(Qs).Count else 0);
    pRec.Add('P5 registry repo-regen-db: questions and access present', (Qn >= 3) and (Entry.GetValue<string>('access', '') = 'cli-only'));  // dl:ok magic-literal@db2f -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
  finally
    Entry.Free;
  end;
  for var Doc: string in ['README.md', 'docs\AI-USAGE.md'] do
  begin
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo(Doc));
    var Regen: TArray<string>:= LinesWith(Text, 'regen-(plan|build|verify)');
    var Stale: Integer:= 0;
    for var L: string in Regen do
      if Rx(L, '\(internal\)|internal,|experimental: plan') then
        Inc(Stale);
    pRec.Add('P6 ' + Doc + ' names the regen verbs without (internal) / experimental', (Length(Regen) >= 1) and (Stale = 0), '(' + IntToStr(Stale) + ' stale line(s))');
    var Listed: Integer:= 0;
    for var L: string in LinesWith(Text, '^\| `repo( <sub>)?` \|') do
      if L.Contains('`regen-plan`') and Rx(L, '`regen-build`') then
        Inc(Listed);
    pRec.Add('P7 ' + Doc + ' lists regen-build among the repo subs', Listed >= 1);
  end;
  var Wiki: string:= TFile.ReadAllText(TDLPaths.Repo('docs\wiki\repo-regen-db.md'));
  pRec.Add('P8 wiki repo-regen-db: not marked internal, says drag-lint never replaces a live database', not Rx(Wiki, 'Status: \*\*internal') and Rx(Wiki, 'never replaces a live database'));
end;

procedure SectionL(pRec: TC4Rec; pFx: TC4Fx; const pFb: string);
begin
  var Work: string:= pFx.Work;
  var Embed: string:= TPath.Combine(Work, 'fb');
  NewFirebirdEmbed(pFb, Embed);
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  SetEnvironmentVariable('FIREBIRD', PChar(Embed));
  try
    var Ddl: string:= TPath.Combine(Work, 'source.sql');
    TFile.WriteAllText(Ddl, 'CREATE DOMAIN D_CODE AS VARCHAR(20) CHARACTER SET UTF8 NOT NULL;'#13#10
      + 'CREATE SEQUENCE G_ORD;'#13#10
      + 'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, NAME VARCHAR(40) CHARACTER SET UTF8, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID));'#13#10
      + 'CREATE TABLE ORD (ID BIGINT NOT NULL, CUST_ID INTEGER, QTY SMALLINT DEFAULT 0 NOT NULL, PRICE NUMERIC(9,2), CONSTRAINT PK_ORD PRIMARY KEY (ID), CONSTRAINT FK_ORD_CUST FOREIGN KEY (CUST_ID) REFERENCES CUSTOMER (ID));'#13#10
      + 'CREATE INDEX IX_ORD_QTY ON ORD (QTY);'#13#10, TEncoding.ASCII);
    var Isql: string:= TPath.Combine(Embed, 'isql.exe');
    var A: string:= TPath.Combine(Work, 'live-a.fdb');
    var B: string:= TPath.Combine(Work, 'live-b.fdb');
    var C: string:= TPath.Combine(Work, 'regen-c.fdb');
    var D: string:= TPath.Combine(Work, 'regen-d.fdb');
    var R0: string:= TPath.Combine(Work, 'r0.dlrepo');
    var R1: string:= TPath.Combine(Work, 'r1.dlrepo');
    var P0: string:= TPath.Combine(Work, 'plan0');
    var P1: string:= TPath.Combine(Work, 'plan1');
    var RunIsql: TFunc<string, string, TDLProcResult>:=
      function(pDb, pSql: string): TDLProcResult
      begin
        var F: string:= TPath.Combine(Work, 'isql-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '') + '.sql');
        TFile.WriteAllText(F, pSql, TEncoding.ASCII);
        Result:= TDLProcess.Run(Isql, ['-q', '-user', 'SYSDBA', '-password', 'masterkey', '-i', F, pDb], Work, 120000);  // dl:ok large-magic-number@08f2, magic-literal@08f2 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
        TFile.Delete(F);
      end;
    var Ok0: Boolean:= (TT3.Go(pFx, ['repo', 'init', '--repo', R0]).ExitCode = 0)
      and (TT3.Go(pFx, ['repo', 'seed-fb', '--repo', R0, '--ddl', Ddl, '--apply']).ExitCode = 0)
      and (TT3.Go(pFx, ['repo', 'regen-plan', '--repo', R0, '--output', P0]).ExitCode = 0);
    pRec.Add(LIds[0], Ok0);
    var L1: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P0, '--target', Conn(A), '--apply']);
    pRec.Add(LIds[1], (L1.ExitCode = 0) and TFile.Exists(A), '(exit ' + IntToStr(L1.ExitCode) + ')');
    if (L1.ExitCode <> 0) or not TFile.Exists(A) then
      raise EInvalidOperation.Create('L1 built nothing: the live section cannot continue ' + L1.Both);
    var Ins: TDLProcResult:= RunIsql(A, 'INSERT INTO CUSTOMER VALUES (1, ''C1'', ''Alice'');'#13#10'INSERT INTO CUSTOMER VALUES (2, ''C2'', ''Bob'');'#13#10
      + 'INSERT INTO ORD VALUES (10, 1, 3, 9.50);'#13#10'INSERT INTO ORD VALUES (11, 2, 1, 1.25);'#13#10'COMMIT;'#13#10);
    if Ins.ExitCode <> 0 then
      raise EInvalidOperation.Create('isql could not fill A: the live section cannot continue ' + Ins.Both);
    TFile.Copy(A, B);
    var ShaB: string:= Sha(B);  // B is never opened by anything below: every byte must stay
    var Ok2: Boolean:= (TT3.Go(pFx, ['repo', 'init', '--repo', R1]).ExitCode = 0)
      and (TT3.Go(pFx, ['repo', 'seed-fb', '--repo', R1, '--connection', Conn(A), '--apply']).ExitCode = 0)
      and (TT3.Go(pFx, ['repo', 'regen-plan', '--repo', R1, '--source', Conn(A), '--output', P1]).ExitCode = 0);
    pRec.Add(LIds[2], Ok2);
    // Firebird rewrites the header page of any file it attaches, so the source's bytes are compared only across the refusals.
    var L3: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(C)]);
    pRec.Add(LIds[3], (L3.ExitCode = 0) and Rx(L3.Both, 'DRY RUN'), '(exit ' + IntToStr(L3.ExitCode) + ')');
    pRec.Add(LIds[4], not TFile.Exists(C));
    var L4: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(C), '--apply']);
    pRec.Add(LIds[5], (L4.ExitCode = 0) and TFile.Exists(C), '(exit ' + IntToStr(L4.ExitCode) + ')');
    pRec.Add(LIds[6], Rx(L4.Both, 'VERIFIED 0 findings'));
    pRec.Add(LIds[7], Rx(L4.Both, 'next \(owner steps') and Rx(L4.Both, 'never replaces a database'));
    pRec.Add(LIds[8], Rx(L4.Both, 'drag-lint repo backup --connection "<source connection>" --verify full'));
    pRec.Add(LIds[9], L4.Both.Contains('drag-lint repo regen-verify --plan-dir ' + P1 + ' --source "<source connection>" --target "<target connection>" --for-swap'));
    pRec.Add(LIds[10], not Rx(L4.Both, 'next \(owner steps[\s\S]*masterkey'));
    var Cnt: TDLProcResult:= RunIsql(C, 'SELECT ''N='' || ((SELECT COUNT(*) FROM CUSTOMER) * 10 + (SELECT COUNT(*) FROM ORD)) FROM RDB$DATABASE;'#13#10);
    pRec.Add(LIds[11], Rx(Cnt.Both, 'N=22\b'), Cnt.Both.Trim);
    var ShaA: string:= Sha(A);
    var ShaC: string:= Sha(C);
    var L5: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(A), '--apply']);
    pRec.Add(LIds[12], L5.ExitCode = 2, '(exit ' + IntToStr(L5.ExitCode) + ')');
    pRec.Add(LIds[13], Sha(A) = ShaA);
    var L6: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(B), '--apply']);
    pRec.Add(LIds[14], (L6.ExitCode = 2) and Rx(L6.Both, 'exists'), '(exit ' + IntToStr(L6.ExitCode) + ')');
    pRec.Add(LIds[15], Sha(B) = ShaB);
    var L7: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P1, '--target', Conn(C), '--discard']);
    pRec.Add(LIds[16], L7.ExitCode = 2, '(exit ' + IntToStr(L7.ExitCode) + ')');
    pRec.Add(LIds[17], TFile.Exists(C) and (Sha(C) = ShaC));
    var L8: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-verify', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(C), '--for-swap', '--backup-manifest', TPath.Combine(Work, 'no-such-manifest.json')]);
    pRec.Add(LIds[18], (L8.ExitCode = 2) and Rx(L8.Both, 'backup'), '(exit ' + IntToStr(L8.ExitCode) + ')');
    pRec.Add(LIds[19], not Rx(L8.Both, 'SWAP CARD'));
    var Manifest: string:= TPath.Combine(Work, 'db-backups.json');
    var Stamp: string:= FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', TTimeZone.Local.ToUniversalTime(Now) + 1 / 1440);  // dl:ok large-magic-number@8109, magic-literal@8109 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
    var Entry: TJSONObject:= TJSONObject.Create;
    var Root: TJSONObject:= TJSONObject.Create;
    try
      Entry.AddPair('file', TPath.Combine(Work, 'live-a.fbk'));
      Entry.AddPair('database', A);
      Entry.AddPair('size', TJSONNumber.Create(1));
      Entry.AddPair('modified_utc', Stamp);
      Entry.AddPair('created_utc', Stamp);
      Entry.AddPair('verified', 'full');
      var Arr: TJSONArray:= TJSONArray.Create;
      Arr.AddElement(Entry);
      Root.AddPair('version', TJSONNumber.Create(1));
      Root.AddPair('backups', Arr);
      TFile.WriteAllText(Manifest, Root.ToJSON, TEncoding.ASCII);
    finally
      Root.Free;
    end;
    var L9: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-verify', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(C), '--for-swap', '--backup-manifest', Manifest]);
    pRec.Add(LIds[20], (L9.ExitCode = 0) and Rx(L9.Both, 'SWAP CARD \(owner steps'), '(exit ' + IntToStr(L9.ExitCode) + ')');
    pRec.Add(LIds[21], Rx(L9.Both, 'drag-lint runs none of them'));
    var L10: TDLProcResult:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', P1, '--source', Conn(A), '--target', Conn(D), '--apply', '--json']);
    var Parsed: TJSONValue:= nil;
    var Verified: Boolean;
    try
      var Txt: string:= L10.StdOut;
      Parsed:= TJSONObject.ParseJSONValue(Txt);
      Verified:= (Parsed <> nil) and (Parsed.FindValue('verified') <> nil) and (Parsed.FindValue('verified') is TJSONTrue);
    finally
      Parsed.Free;
    end;
    pRec.Add(LIds[22], (L10.ExitCode = 0) and Verified, '(exit ' + IntToStr(L10.ExitCode) + ')');
    pRec.Add(LIds[23], TFile.Exists(A) and TFile.Exists(C) and TFile.Exists(D) and (Sha(B) = ShaB) and (Length(TDirectory.GetFiles(Work, '*pre-regen*')) = 0));
  finally
    SetEnvironmentVariable('FIREBIRD', (if Saved = '' then nil else PChar(Saved)));
  end;
end;

procedure TDLT4bs6RgDTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6rgd');
  try
    SectionP(FRec, Fx);
    var Fb: string:= FbSource;
    if Fb = '' then
      for var Id: string in LIds do
        FRec.Add(Id, True, 'SKIP: no Firebird 4 client on this machine (section L)')
    else
      SectionL(FRec, Fx, Fb);
    FRec.Add('count: 38 checks expected', FRec.Count = 38, '(ran ' + IntToStr(FRec.Count) + ')');  // dl:ok large-magic-number@1369, magic-literal@1369 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6RgDTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6RgDTest.T1RgDCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RgDCheck', [
    'P1 --help lists repo regen-plan',
    'P2 --help line of repo regen-plan does not say internal / experimental',
    'P1 --help lists repo regen-verify',
    'P2 --help line of repo regen-verify does not say internal / experimental',
    'P1 --help lists repo regen-build',
    'P2 --help line of repo regen-build does not say internal / experimental',
    'P3 --help regen-build: never replaces a database, the swap stays an owner step',
    'P4 registry repo-regen-db: status shipped',
    'P5 registry repo-regen-db: questions and access present',
    'P6 README.md names the regen verbs without (internal) / experimental',
    'P7 README.md lists regen-build among the repo subs',
    'P6 docs\AI-USAGE.md names the regen verbs without (internal) / experimental',
    'P7 docs\AI-USAGE.md lists regen-build among the repo subs',
    'P8 wiki repo-regen-db: not marked internal, says drag-lint never replaces a live database',
    'L0 repo init + seed-fb --ddl + regen-plan (no source)',
    'L1 POSITIVE CONTROL: --apply builds a NEW file (exit 0)',
    'L2 seed a repository from A + regen-plan --source A',
    'L3 dry run: exit 0 and says DRY RUN',
    'L3 dry run: the target was NOT created',
    'L4 --apply onto a NEW file: exit 0, created',
    'L4 --apply: verified with 0 findings',
    'L4 --apply: prints the owner''s next steps (never replaces; the swap is the owner''s)',
    'L4 --apply: next step 1 = a verified repo backup of the source',
    'L4 --apply: next step 2 = regen-verify --for-swap on this plan directory',
    'L4 --apply: no password echoed in the next steps',
    'L4 the new file holds the source rows (isql, not drag-lint: 2 customers, 2 orders)',
    'L5 refusal: --target = the source -> exit 2',
    'L5 the source A is byte-identical',
    'L6 refusal: --target = an EXISTING database -> exit 2, "exists"',
    'L6 the existing database B is byte-identical',
    'L7 refusal: --discard of a built and verified target -> exit 2',
    'L7 the built target C is still there, byte-identical',
    'L8 refusal: --for-swap without a verified backup -> exit 2, names the backup',
    'L8 no SWAP CARD without a backup',
    'L9 POSITIVE CONTROL: --for-swap with a verified backup -> exit 0, SWAP CARD',
    'L9 the card says drag-lint runs none of its steps',
    'L10 --apply --json: exit 0 and stdout is ONE JSON object',
    'L11 no verb renamed or replaced a database: A, B, C, D at their names, B byte-identical, nothing *pre-regen*',
    'count: 38 checks expected']);
  TDUnitX.RegisterTestFixture(TDLT4bs6RgDTest);

end.
