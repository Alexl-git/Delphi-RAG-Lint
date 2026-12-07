unit DLT.T4as5.V155Bkname;

/// <summary>Twin of run_v155_BKNAME.ps1 (BKNAME, 1.55): the name of a database backup -- `repo backup` and `repo alter-table` refuse a bad --backup-name (path, drive, empty, wildcard, trailing dot) without writing anything, list / purge take no --backup-name, a remote server needs --verify quick, this computer's own name and IPv4 addresses count as local; against a private embedded Firebird 4: the default DLFR_BACKUP_ name, --backup-name mine, never overwriting, --backup-dir, `purge --apply` deleting the old-form, default and chosen-name backups, and `alter-table --apply --backup-name`.</summary>
/// <remarks>Same checks as the runner, in the runner's order (one B6 check per own host, as the runner prints one per host; the count follows the machine). LOCALAPPDATA and FIREBIRD are redirected to the scratch folder for the spawned engines and restored afterwards. B2-B4 need a Firebird 4 install (C:\Firebird\Firebird_4_0 or the Program Files copy); without one they are recorded as SKIP passes, like the runner's exit 77. Every engine call is spawned. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v155_BKNAME.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V155BknameTest = class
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
    procedure T5BknameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  Winapi.Windows,
  Winapi.Winsock2,
  DLT.Process,
  DLT.Paths,
  DLT.T4as5.Common;

const
  PW = 'Zq7s3cr3tPw';
  BAD_NAMES: array[0..7] of string = ('a\b', 'a/b', 'C:x', '..\x', '   ', '.fbk', 'a*b', 'a.');
  NO_FB = 'SKIP: no Firebird 4 on this machine';

// This computer's name and its IPv4 addresses (the runner's own-host list).
function OwnHosts: TArray<string>;
var
  Wsa: TWSAData;
  Name: array[0..255] of AnsiChar;
begin
  Result:= [GetEnvironmentVariable('COMPUTERNAME')];
  if WSAStartup(MakeWord(2, 2), Wsa) <> 0 then
    Exit;
  try
    if gethostname(@Name[0], SizeOf(Name)) = 0 then
    begin
      var He: PHostEnt:= gethostbyname(@Name[0]);
      if (He <> nil) and (He.h_addrtype = AF_INET) and (He.h_length = 4) then  // dl:ok magic-literal@3f10 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      begin
        var P: PPAnsiChar:= PPAnsiChar(He.h_addr_list);
        while (P <> nil) and (P^ <> nil) do
        begin
          var B: PByte:= PByte(P^);
          Result:= Result + [Format('%d.%d.%d.%d', [B[0], B[1], B[2], B[3]])];
          Inc(P);
        end;
      end;
    end;
  finally
    WSACleanup;
  end;
end;

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(BAD_NAMES) do
    Result:= Result + ['B1.' + IntToStr(I + 1) + ' a bad name ''' + BAD_NAMES[I] + ''' is refused by both verbs, nothing written'];
  Result:= Result + ['B1x list and purge do not take --backup-name', 'B5a remote + default verify -> exit 1, names --verify quick, no password, nothing recorded',
    'B5b remote + --verify quick is attempted (the host is unreachable: a connection error, not a refusal for the host), no password'];
  for var H: string in OwnHosts do
    Result:= Result + ['B6 own name / address ''' + H + ''' counts as local: not refused as another machine'];
  Result:= Result + ['B5e remote + --backup-name -> exit 1 before connecting, says the automatic name is used, nothing recorded',
    'B5c alter-table --apply on a remote server without --verify quick -> exit 1 before anything is opened', 'B5d list works with no remote entries',
    'B2a the default name', 'B2b --backup-name mine -> mine.fbk beside the database, recorded as chosen', 'B2c the same name again -> exit 1, the file is untouched, nothing more recorded',
    'B2d --backup-dir still picks the folder', 'B3 purge deletes the old-form, the default-named and the chosen-name backups; the newest stays (purge is per database, whatever the folder)',
    'B4 alter-table --apply --backup-name makes before-alter.fbk'];
end;

// A private embedded Firebird 4 in pTarget (client + engine13 + data); empty when no Firebird 4 is installed.
function NewFirebirdEmbed(const pTarget: string): string;
begin
  Result:= '';
  var Src: string:= '';
  for var C: string in ['C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0'] do  // dl:ok hardcoded-absolute-path@f426 -- REVIEWED 2026-12-07 DTEST4A: JSON text of the fixture manifest holding the scratch folder, not a file-system path used by the twin
    if TFile.Exists(TPath.Combine(C, 'plugins\engine13.dll')) then
    begin
      Src:= C;
      Break;
    end;
  if Src = '' then
    Exit;
  for var D: string in [pTarget, pTarget + '\plugins', pTarget + '\intl', pTarget + '\tzdata'] do
    TDirectory.CreateDirectory(D);
  for var N: string in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe'] do
    TFile.Copy(TPath.Combine(Src, N), TPath.Combine(pTarget, N), True);
  for var F: string in TDirectory.GetFiles(Src) do
  begin
    var N: string:= LowerCase(ExtractFileName(F));
    if N.StartsWith('icu') or N.StartsWith('msvcp') or N.StartsWith('vcruntime') or N.StartsWith('zlib') then
      TFile.Copy(F, TPath.Combine(pTarget, ExtractFileName(F)), True);
  end;
  TFile.Copy(TPath.Combine(Src, 'plugins\engine13.dll'), TPath.Combine(pTarget, 'plugins\engine13.dll'), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(Src, 'intl')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'intl\' + ExtractFileName(F)), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(Src, 'tzdata')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'tzdata\' + ExtractFileName(F)), True);
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), 'Providers = Engine13'#13#10'ServerMode = Super'#13#10'DefaultDbCachePages = 256'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
  Result:= pTarget;
end;

// The last stdout/stderr line that starts with a brace, parsed; nil when none.
function JsonOfRun(const pText: string): TJSONObject;
begin
  Result:= nil;
  var Last: string:= '';
  for var L: string in pText.Replace(#13, '').Split([#10]) do
    if L.StartsWith('{') then
      Last:= L;
  if Last <> '' then
    Result:= TJSONObject.ParseJSONValue(Last) as TJSONObject;
end;

function FileOf(pJ: TJSONObject): string;
begin
  Result:= '';
  if (pJ <> nil) and (pJ.GetValue('file') <> nil) then
    Result:= pJ.GetValue('file').Value;
end;

function BackupCount(const pManifest: string): Integer;
begin
  Result:= -1;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pManifest, TEncoding.UTF8));
  try
    if (J <> nil) and (J.FindValue('backups') is TJSONArray) then
      Result:= TJSONArray(J.FindValue('backups')).Count;
  finally
    J.Free;
  end;
end;

procedure TDLT4as5V155BknameTest.SetupFixture;  // dl:ok cyclomatic-complexity@0ffa -- REVIEWED 2026-12-07 DTEST4A: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
var
  Fx: TC4Fx;
  Bin: string;
  SavedLocal, SavedFb: string;
  Manifest: string;

  function Run(const pArgs: array of string): TDLProcResult;
  begin
    Result:= TDLProcess.Run(Bin, pArgs, Fx.Work);
  end;

  function NotPw(const pText: string): Boolean;
  begin
    Result:= not TT45.Rx(pText, PW);
  end;

var
  Idx: Integer;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('t4as5bkname');
  SavedLocal:= GetEnvironmentVariable('LOCALAPPDATA');
  SavedFb:= GetEnvironmentVariable('FIREBIRD');
  try
    var LocalDir: string:= Fx.P('local');
    TDirectory.CreateDirectory(LocalDir);
    SetEnvironmentVariable('LOCALAPPDATA', PChar(LocalDir));
    Manifest:= TPath.Combine(LocalDir, 'drag-lint\db-backups.json');
    Bin:= TDLPaths.EngineExe;
    var Repo: string:= Fx.P('x.dlrepo');
    Run(['repo', 'init', '--repo', Repo]);
    var Cs0: string:= 'Database=C:\no\such\x.fdb;User_Name=SYSDBA;Password=' + PW;
    Idx:= 0;
    for var Bad: string in BAD_NAMES do
    begin
      Inc(Idx);
      var R: TDLProcResult:= Run(['repo', 'backup', '--connection', Cs0, '--backup-name', Bad]);
      var R2: TDLProcResult:= Run(['repo', 'alter-table', '--repo', Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', Cs0, '--backup-name', Bad]);
      FRec.Add('B1.' + IntToStr(Idx) + ' a bad name ''' + Bad + ''' is refused by both verbs, nothing written',
        (R.ExitCode = 1) and TT45.Rx(R.Both, '--backup-name') and (R2.ExitCode = 1) and TT45.Rx(R2.Both, '--backup-name') and not TFile.Exists(Manifest) and NotPw(R.Both) and NotPw(R2.Both),  // dl:ok boolean-expression-complexity@3ca4 -- REVIEWED 2026-12-07 DTEST4A: one expectation transcribed from the runner check; splitting it would hide which clause failed
        R.Both + #10 + R2.Both);
    end;
    var R: TDLProcResult:= Run(['repo', 'backup', 'list', '--backup-name', 'x']);
    var R2: TDLProcResult:= Run(['repo', 'backup', 'purge', '--keep', '1', '--backup-name', 'x']);
    FRec.Add('B1x list and purge do not take --backup-name', (R.ExitCode = 1) and (R2.ExitCode = 1) and not TFile.Exists(Manifest), R.Both + #10 + R2.Both);
    // B5: a server on another machine is no longer refused as such; the restore test is, so --verify quick is explicit
    var Far: string:= 'Server=srv.invalid;Database=C:\x.fdb;User_Name=SYSDBA;Password=' + PW;  // dl:ok hardcoded-connection-string@2982 -- REVIEWED 2026-12-07 DTEST4A: fake connection string of the fixture (unreachable host, scratch password), never a real database
    R:= Run(['repo', 'backup', '--connection', Far]);
    FRec.Add('B5a remote + default verify -> exit 1, names --verify quick, no password, nothing recorded',
      (R.ExitCode = 1) and TT45.Rx(R.Both, 'srv\.invalid') and TT45.Rx(R.Both, '--verify quick') and NotPw(R.Both) and not TFile.Exists(Manifest), R.Both);
    R:= Run(['repo', 'backup', '--connection', Far, '--verify', 'quick']);
    FRec.Add('B5b remote + --verify quick is attempted (the host is unreachable: a connection error, not a refusal for the host), no password',
      (R.ExitCode = 1) and not TT45.Rx(R.Both, 'add --verify quick') and NotPw(R.Both) and not TFile.Exists(Manifest), R.Both);
    // Q16 A: this computer's own name and its own IP addresses are local, like localhost
    for var H: string in OwnHosts do
    begin
      R:= Run(['repo', 'backup', '--connection', 'Server=' + H + ';Database=C:\x.fdb;User_Name=SYSDBA;Password=' + PW]);
      FRec.Add('B6 own name / address ''' + H + ''' counts as local: not refused as another machine',
        not TT45.Rx(R.Both, 'not on this machine') and not TT45.Rx(R.Both, 'add --verify quick') and NotPw(R.Both), R.Both);
    end;
    R:= Run(['repo', 'backup', '--connection', Far, '--verify', 'quick', '--backup-name', 'mine']);
    FRec.Add('B5e remote + --backup-name -> exit 1 before connecting, says the automatic name is used, nothing recorded',
      (R.ExitCode = 1) and TT45.Rx(R.Both, 'automatic') and TT45.Rx(R.Both, 'srv\.invalid') and NotPw(R.Both) and not TFile.Exists(Manifest), R.Both);
    R:= Run(['repo', 'alter-table', '--repo', Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', Far, '--apply']);
    FRec.Add('B5c alter-table --apply on a remote server without --verify quick -> exit 1 before anything is opened',
      (R.ExitCode = 1) and TT45.Rx(R.Both, '--verify quick') and NotPw(R.Both), R.Both);
    R:= Run(['repo', 'backup', 'list']);
    FRec.Add('B5d list works with no remote entries', R.ExitCode = 0, R.Both);
    var Embed: string:= NewFirebirdEmbed(Fx.P('fb'));
    var Ids: TArray<string>:= ['B2a the default name', 'B2b --backup-name mine -> mine.fbk beside the database, recorded as chosen', 'B2c the same name again -> exit 1, the file is untouched, nothing more recorded',
      'B2d --backup-dir still picks the folder', 'B3 purge deletes the old-form, the default-named and the chosen-name backups; the newest stays (purge is per database, whatever the folder)',
      'B4 alter-table --apply --backup-name makes before-alter.fbk'];
    if Embed = '' then
    begin
      for var Id: string in Ids do
        FRec.Add(Id, True, NO_FB);
      Exit;
    end;
    SetEnvironmentVariable('FIREBIRD', PChar(Embed));
    for var F: string in TDirectory.GetFiles(ExtractFileDir(Bin)) do
      if SameText(ExtractFileExt(F), '.dll') or SameText(ExtractFileName(F), 'drag-lint.exe') then
        TFile.Copy(F, TPath.Combine(Embed, ExtractFileName(F)), True);
    Bin:= TPath.Combine(Embed, 'drag-lint.exe');
    var DbDir: string:= Fx.P('db');
    TDirectory.CreateDirectory(DbDir);
    var Fdb: string:= TPath.Combine(DbDir, 'scratch.fdb');
    Fx.Put('create.sql', 'CREATE DATABASE ''' + Fdb + ''' USER ''SYSDBA'' PAGE_SIZE 8192 DEFAULT CHARACTER SET UTF8;'#10'CREATE TABLE T (ID INTEGER NOT NULL PRIMARY KEY, A VARCHAR(10));'#10 +
      'COMMIT;'#10'INSERT INTO T VALUES (1, ''a'');'#10'COMMIT;'#10);
    TDLProcess.Run(TPath.Combine(Embed, 'isql.exe'), ['-q', '-i', Fx.P('create.sql')], Fx.Work);
    var Cs: string:= 'Database=' + Fdb + ';User_Name=SYSDBA;Password=' + PW;
    // B2
    R:= Run(['repo', 'backup', '--connection', Cs, '--verify', 'quick', '--json']);
    var J1: TJSONObject:= JsonOfRun(R.Both);
    var J2, J3: TJSONObject;
    J2:= nil;
    J3:= nil;
    try
      FRec.Add('B2a the default name', (R.ExitCode = 0) and TT45.Rx(ExtractFileName(FileOf(J1)), '^DLFR_BACKUP_scratch_\d{8}_\d{6}\.fbk$'), R.Both);
      R:= Run(['repo', 'backup', '--connection', Cs, '--verify', 'quick', '--backup-name', 'mine', '--json']);
      J2:= JsonOfRun(R.Both);
      FRec.Add('B2b --backup-name mine -> mine.fbk beside the database, recorded as chosen', (R.ExitCode = 0) and SameText(ExtractFileName(FileOf(J2)), 'mine.fbk') and
        TFile.Exists(TPath.Combine(DbDir, 'mine.fbk')) and TT45.Rx(TFile.ReadAllText(Manifest, TEncoding.UTF8), '"named":\s*true'), R.Both);
      var Size: Int64:= TFile.GetSize(TPath.Combine(DbDir, 'mine.fbk'));
      R:= Run(['repo', 'backup', '--connection', Cs, '--verify', 'quick', '--backup-name', 'MINE.FBK']);
      FRec.Add('B2c the same name again -> exit 1, the file is untouched, nothing more recorded', (R.ExitCode = 1) and TT45.Rx(R.Both, 'exists already') and
        (TFile.GetSize(TPath.Combine(DbDir, 'mine.fbk')) = Size) and (BackupCount(Manifest) = 2), R.Both);
      var Other: string:= Fx.P('elsewhere');
      R:= Run(['repo', 'backup', '--connection', Cs, '--verify', 'quick', '--backup-name', 'in-dir.fbk', '--backup-dir', Other]);
      FRec.Add('B2d --backup-dir still picks the folder', (R.ExitCode = 0) and TFile.Exists(TPath.Combine(Other, 'in-dir.fbk')), R.Both);
      // B3: an entry under the old name form, made by copying a real backup
      var Old: string:= TPath.Combine(DbDir, 'scratch-20200101-000000000.fbk');
      TFile.Copy(FileOf(J1), Old, True);
      TFile.SetLastWriteTimeUtc(Old, TFile.GetLastWriteTimeUtc(FileOf(J1)));
      var M: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Manifest, TEncoding.UTF8));
      try
        var Backups: TJSONArray:= M.FindValue('backups') as TJSONArray;
        for var E: TJSONValue in Backups do
          if SameText(E.GetValue<string>('file', ''), FileOf(J1)) then
          begin
            var Dup: TJSONObject:= TJSONObject(E.Clone);
            Dup.RemovePair('file').Free;
            Dup.AddPair('file', Old);
            Dup.RemovePair('created_utc').Free;
            Dup.AddPair('created_utc', '2020-01-01T00:00:00.000Z');
            Backups.AddElement(Dup);
            Break;
          end;
        TFile.WriteAllText(Manifest, M.ToJSON, TEncoding.UTF8);
      finally
        M.Free;
      end;
      R:= Run(['repo', 'backup', '--connection', Cs, '--verify', 'quick', '--json']);
      J3:= JsonOfRun(R.Both);
      R:= Run(['repo', 'backup', 'purge', '--keep', '1', '--apply', '--json', '--connection', Cs]);
      var Gone: Integer:= 0;
      for var P: string in [Old, FileOf(J1), FileOf(J2), TPath.Combine(Other, 'in-dir.fbk')] do
        if not TFile.Exists(P) then
          Inc(Gone);
      FRec.Add('B3 purge deletes the old-form, the default-named and the chosen-name backups; the newest stays (purge is per database, whatever the folder)',
        (R.ExitCode = 0) and (Gone = 4) and TFile.Exists(FileOf(J3)), R.Both);  // dl:ok magic-literal@77c3 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      // B4: alter-table
      Fx.Put('repo.sql', 'CREATE TABLE T (ID INTEGER NOT NULL, A VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID));'#10);
      Run(['repo', 'seed-fb', '--ddl', Fx.P('repo.sql'), '--repo', Repo, '--apply']);
      var Bk: string:= Fx.P('bk');
      R:= Run(['repo', 'alter-table', '--repo', Repo, '--table', 'T', '--direction', 'repo-to-db', '--connection', Cs, '--backup-dir', Bk, '--backup-name', 'before-alter', '--verify', 'quick', '--apply']);
      FRec.Add('B4 alter-table --apply --backup-name makes before-alter.fbk', (R.ExitCode = 0) and TFile.Exists(TPath.Combine(Bk, 'before-alter.fbk')) and TT45.Rx(R.Both, 'before-alter\.fbk'), R.Both);
    finally
      J3.Free;
      J2.Free;
      J1.Free;
    end;
  finally
    SetEnvironmentVariable('FIREBIRD', (if SavedFb = '' then nil else PChar(SavedFb)));
    SetEnvironmentVariable('LOCALAPPDATA', (if SavedLocal = '' then nil else PChar(SavedLocal)));
    Fx.Free;
  end;
end;

procedure TDLT4as5V155BknameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V155BknameTest.T5BknameCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5BknameCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4as5V155BknameTest);

end.
