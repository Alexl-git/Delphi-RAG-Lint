unit DLT.T4fs5.ProjectDbResolve;

/// <summary>Twin of run_project_db_resolve.ps1: `resolve-dbs --project &lt;file.dproj&gt;` resolves a project file to the ONE index that owns it (two sibling projects in one folder each get their OWN db and the folder section never captures a project; an unnamed project resolves to nothing, exit 2, stdout empty, no folder fallback; a project claimed by two sections is REFUSED naming both; case and `..` segments do not matter; --json carries the section), and `resolve-dbs --in &lt;file&gt;` (the READ path) leads with the ACTIVE project's db, keeps the folder db as a second entry, falls back to the folder db with no or an ambiguous active project, orders by real index MEMBERSHIP (the db that holds the file leads; a tie goes to the active project; no holder leaves the order; never drops a candidate) and the membership probe leaves both a rollback-journal db and a WAL db in the journal mode they had.</summary>
/// <remarks>34 checks as the runner (1:1). A spawned engine WITHOUT a drag-lint.json (the runner's Get-HermeticEngine) with `--config` naming a scratch manifest; the real project DBs are built by the real indexer (single-file index walks). The runner's DlSqlite is replaced by FireDAC SQLite for the one rollback-journal fixture (PD.sqlite) and by the SQLite header (byte 18: 1 = rollback journal, 2 = WAL) for the journal-mode reads, so reading a db can never change its mode. The runner's python-free logic needs no port. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_project_db_resolve.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5ProjectDbResolveTest = class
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
    procedure T1ProjectDbResolveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Fixtures: array[0..3] of string = ('Alpha', 'Beta', 'Gamma', 'Delta');
  RollbackSchema =
    'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);' +
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''12'');' +
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE, mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL, parsed_at INTEGER NOT NULL, language TEXT NOT NULL);';
  HeaderJournalByte = 18;
  HeaderWal = 2;
  HeaderRollback = 1;

type
  TResolve = record
    Code: Integer;
    Stdout: string;
    Stderr: string;
  end;

function JoinLines(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

function NonBlankLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L.Trim <> '' then Result:= Result + [L.TrimRight];
end;

function EndsLike(const pText, pSuffix: string): Boolean;
begin
  Result:= EndsText(pSuffix, pText);
end;

function HasText(const pText, pPart: string): Boolean;
begin
  Result:= ContainsText(pText, pPart);
end;

{ The journal mode from the SQLite file header (neutral: reading never converts the file). }
function HeaderMode(const pDb: string): Integer;
begin
  Result:= 0;
  var S: TFileStream:= TFileStream.Create(pDb, fmOpenRead or fmShareDenyNone);
  try
    var Buf: TBytes;
    SetLength(Buf, HeaderJournalByte + 1);
    if S.Read(Buf, Length(Buf)) = Length(Buf) then Result:= Buf[HeaderJournalByte];
  finally
    S.Free;
  end;
end;

function DriveUpper(const pPath: string): string;
begin
  Result:= TPath.GetFullPath(pPath);
  if (Length(Result) > 1) and (Result[2] = ':') then Result[1]:= UpCase(Result[1]);
end;

procedure MakeRollbackDb(const pDb: string; const pFiles: array of string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.Params.Values['JournalMode']:= 'Delete';
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(RollbackSchema);
    var I: Integer:= 0;
    for var F: string in pFiles do
    begin
      Inc(I);
      C.ExecSQL('INSERT INTO files(id, path, mtime_unix, sha256, parsed_at, language) VALUES (' + IntToStr(I) + ', ''' + DriveUpper(F).Replace('''', '''''') + ''', 0, '''', 0, ''pascal'')');
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT4fs5ProjectDbResolveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-projres');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    var Shared: string:= Fx.P('shared');
    TDirectory.CreateDirectory(Shared);
    for var P: string in Fixtures do TFile.WriteAllText(TPath.Combine(Shared, P + '.dproj'), '<Project/>', TEncoding.ASCII);
    var SharedJson: string:= Shared.Replace('\', '\\');
    var OutJson: string:= Work.Replace('\', '\\');
    var Cfg: string:= Fx.P('drag-lint.json');
    TFile.WriteAllText(Cfg, '{' + #13#10 + '  "settings": { "defaultPlatform": "Win64" },' + #13#10 + '  "indexes": {' + #13#10 + '    "outDir": "' + OutJson + '",' + #13#10 +
      '    "sections": [' + #13#10 + '      { "name": "Union", "db": "Union.sqlite", "include": ["' + SharedJson + '"] },' + #13#10 +
      '      { "name": "Alpha", "db": "Alpha.sqlite", "include": ["' + SharedJson + '\\Alpha.dproj"] },' + #13#10 +
      '      { "name": "Beta",  "db": "Beta.sqlite",  "include": ["' + SharedJson + '\\Beta.dproj"] },' + #13#10 +
      '      { "name": "DupOne", "db": "DupOne.sqlite", "include": ["' + SharedJson + '\\Delta.dproj"] },' + #13#10 +
      '      { "name": "DupTwo", "db": "DupTwo.sqlite", "include": ["' + SharedJson + '\\Delta.dproj"] }' + #13#10 + '    ]' + #13#10 + '  }' + #13#10 + '}' + #13#10, TEncoding.ASCII);

    var ResolveProject: TFunc<string, Boolean, TResolve>:= function(pProj: string; pJson: Boolean): TResolve
      begin
        var A: TArray<string>:= ['resolve-dbs', '--project', pProj, '--config', Cfg];
        if pJson then A:= A + ['--json'];
        var R: TDLProcResult:= TDLProcess.Run(Eng, A, Work);
        Result.Code:= R.ExitCode;
        Result.Stdout:= R.StdOut;
        Result.Stderr:= R.StdErr;
      end;
    var ResolveRead: TFunc<string, string, string, TArray<string>>:= function(pFile, pProj, pCfg: string): TArray<string>
      begin
        var A: TArray<string>:= ['resolve-dbs', '--in', pFile, '--config', pCfg];
        if pProj <> '' then A:= A + ['--project', pProj];
        Result:= NonBlankLines(TDLProcess.Run(Eng, A, Work).StdOut);
      end;

    // 1/2: siblings in one folder each get their OWN db
    var A: TResolve:= ResolveProject(TPath.Combine(Shared, 'Alpha.dproj'), False);
    FRec.Add('Alpha.dproj exits 0', A.Code = 0, 'exit=' + IntToStr(A.Code) + ' ' + A.Stderr);
    FRec.Add('Alpha.dproj resolves to Alpha.sqlite', EndsLike(A.Stdout.Trim, 'Alpha.sqlite'), A.Stdout.Trim);
    var B: TResolve:= ResolveProject(TPath.Combine(Shared, 'Beta.dproj'), False);
    FRec.Add('Beta.dproj exits 0', B.Code = 0, 'exit=' + IntToStr(B.Code) + ' ' + B.Stderr);
    FRec.Add('Beta.dproj resolves to its OWN db, not the first section in the folder', EndsLike(B.Stdout.Trim, 'Beta.sqlite'), B.Stdout.Trim);
    FRec.Add('the folder section (Union) did not capture either project', not HasText(A.Stdout, 'Union.sqlite') and not HasText(B.Stdout, 'Union.sqlite'));

    // 3: unmatched project resolves to NOTHING, no fallback
    var G: TResolve:= ResolveProject(TPath.Combine(Shared, 'Gamma.dproj'), False);
    FRec.Add('unmatched project exits 2', G.Code = 2, 'exit=' + IntToStr(G.Code));
    FRec.Add('unmatched project prints NO db on stdout', G.Stdout.Trim = '', G.Stdout);
    FRec.Add('unmatched project does NOT fall back to the folder section db', not HasText(G.Stdout, 'Union.sqlite'));
    FRec.Add('unmatched project explains itself on stderr', HasText(G.Stderr, 'no manifest section includes'), G.Stderr.Trim);

    // 4: ambiguity is REFUSED, and names the claimants
    var D: TResolve:= ResolveProject(TPath.Combine(Shared, 'Delta.dproj'), False);
    FRec.Add('doubly-claimed project exits 2', D.Code = 2, 'exit=' + IntToStr(D.Code));
    FRec.Add('doubly-claimed project prints NO db on stdout', D.Stdout.Trim = '', D.Stdout);
    FRec.Add('doubly-claimed project names BOTH claiming sections', HasText(D.Stderr, 'DupOne') and HasText(D.Stderr, 'DupTwo'), D.Stderr.Trim);
    FRec.Add('doubly-claimed project refuses rather than picking one', HasText(D.Stderr, 'refusing') and not HasText(D.Stdout, 'DupOne.sqlite'));

    // 5: path normalisation
    TDirectory.CreateDirectory(TPath.Combine(Shared, 'sub'));
    var N: TResolve:= ResolveProject(TPath.Combine(Shared, 'sub\..\ALPHA.DPROJ'), False);
    FRec.Add('match survives case differences and a ".." segment', (N.Code = 0) and EndsLike(N.Stdout.Trim, 'Alpha.sqlite'), 'exit=' + IntToStr(N.Code) + ' ' + N.Stdout.Trim);

    // 6b: READ resolution prefers the ACTIVE PROJECT
    var SharedPas: string:= TPath.Combine(Shared, 'Common.pas');
    TFile.WriteAllText(SharedPas, 'unit Common;', TEncoding.ASCII);
    var RAlpha: TArray<string>:= ResolveRead(SharedPas, TPath.Combine(Shared, 'Alpha.dproj'), Cfg);
    FRec.Add('read: shared-folder .pas resolves to the ACTIVE project db FIRST', (Length(RAlpha) >= 1) and EndsLike(RAlpha[0], 'Alpha.sqlite'), JoinLines(RAlpha));
    var RBeta: TArray<string>:= ResolveRead(SharedPas, TPath.Combine(Shared, 'Beta.dproj'), Cfg);
    FRec.Add('read: the SAME .pas follows the active project when it changes', (Length(RBeta) >= 1) and EndsLike(RBeta[0], 'Beta.sqlite'), JoinLines(RBeta));
    FRec.Add('read: the folder db is KEPT as a fallback entry, not replaced', HasText(string.Join(';', RAlpha), 'Union.sqlite'), JoinLines(RAlpha));
    var RNone: TArray<string>:= ResolveRead(SharedPas, '', Cfg);
    FRec.Add('read: with NO active project it falls back to the folder db alone', (Length(RNone) = 1) and EndsLike(RNone[0], 'Union.sqlite'), JoinLines(RNone));
    var Outside: string:= Fx.P('elsewhere\Lib.pas');
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Outside));
    TFile.WriteAllText(Outside, 'unit Lib;', TEncoding.ASCII);
    var ROut: TArray<string>:= ResolveRead(Outside, TPath.Combine(Shared, 'Alpha.dproj'), Cfg);
    FRec.Add('read: a file outside the active project still yields the project db', (Length(ROut) >= 1) and EndsLike(ROut[0], 'Alpha.sqlite'), JoinLines(ROut));
    var ROutNone: TArray<string>:= ResolveRead(Outside, '', Cfg);
    FRec.Add('read: outside file with no active project yields nothing (no bogus match)', Length(ROutNone) = 0, JoinLines(ROutNone));
    var AmbRun: TDLProcResult:= TDLProcess.Run(Eng, ['resolve-dbs', '--in', SharedPas, '--config', Cfg, '--project', TPath.Combine(Shared, 'Delta.dproj')], Work);
    var RAmb: TArray<string>:= NonBlankLines(AmbRun.StdOut);
    FRec.Add('read: an ambiguous active project falls back to the folder db, not a refusal', (AmbRun.ExitCode = 0) and (Length(RAmb) = 1) and EndsLike(RAmb[0], 'Union.sqlite'),
      'exit=' + IntToStr(AmbRun.ExitCode) + ' ' + JoinLines(RAmb));

    // 6c: ordering by real INDEX MEMBERSHIP
    var MemDir: string:= Fx.P('mem');
    TDirectory.CreateDirectory(MemDir);
    for var U: string in ['AlphaOnly', 'BetaOnly', 'Shared', 'Stranger'] do
      TFile.WriteAllText(TPath.Combine(MemDir, U + '.pas'), 'unit ' + U + ';'#13#10'interface'#13#10'implementation'#13#10'end.', TEncoding.ASCII);
    for var P: string in ['PA', 'PB'] do TFile.WriteAllText(TPath.Combine(MemDir, P + '.dproj'), '<Project/>', TEncoding.ASCII);
    var DbA: string:= TT4fDb.Guard(Fx.P('PA.sqlite'));
    var DbB: string:= TT4fDb.Guard(Fx.P('PB.sqlite'));
    TDLProcess.Run(Eng, ['index', TPath.Combine(MemDir, 'AlphaOnly.pas'), '--db', DbA], Work);
    TDLProcess.Run(Eng, ['index', TPath.Combine(MemDir, 'Shared.pas'), '--db', DbA], Work);
    TDLProcess.Run(Eng, ['index', TPath.Combine(MemDir, 'BetaOnly.pas'), '--db', DbB], Work);
    TDLProcess.Run(Eng, ['index', TPath.Combine(MemDir, 'Shared.pas'), '--db', DbB], Work);
    FRec.Add('membership fixture: both project DBs were built', TFile.Exists(DbA) and TFile.Exists(DbB));
    var NewMem: TFunc<string, string, string, string>:= function(pTag, pFirst, pSecond: string): string
      begin
        var J: string:= MemDir.Replace('\', '\\');
        Result:= Fx.P('mem-' + pTag + '.json');
        TFile.WriteAllText(Result, '{' + #13#10 + '  "settings": { "defaultPlatform": "Win64" },' + #13#10 + '  "indexes": {' + #13#10 + '    "outDir": "' + OutJson + '",' + #13#10 +
          '    "sections": [' + #13#10 + '      { "name": "' + pFirst + '",  "db": "' + pFirst + '.sqlite",  "include": ["' + J + '\\' + pFirst + '.dproj"] },' + #13#10 +
          '      { "name": "' + pSecond + '", "db": "' + pSecond + '.sqlite", "include": ["' + J + '\\' + pSecond + '.dproj"] }' + #13#10 + '    ]' + #13#10 + '  }' + #13#10 + '}' + #13#10, TEncoding.ASCII);
      end;
    var MemCfgA: string:= NewMem('a', 'PA', 'PB');
    var MemCfgB: string:= NewMem('b', 'PB', 'PA');
    var MA: TArray<string>:= ResolveRead(TPath.Combine(MemDir, 'AlphaOnly.pas'), TPath.Combine(MemDir, 'PB.dproj'), MemCfgA);
    FRec.Add('membership: the db that CONTAINS the file leads, even when the other project is active', (Length(MA) >= 1) and EndsLike(MA[0], 'PA.sqlite'), JoinLines(MA));
    var MB: TArray<string>:= ResolveRead(TPath.Combine(MemDir, 'BetaOnly.pas'), TPath.Combine(MemDir, 'PA.dproj'), MemCfgB);
    FRec.Add('membership: and symmetrically the other way round', (Length(MB) >= 1) and EndsLike(MB[0], 'PB.sqlite'), JoinLines(MB));
    var MT1: TArray<string>:= ResolveRead(TPath.Combine(MemDir, 'Shared.pas'), TPath.Combine(MemDir, 'PB.dproj'), MemCfgA);
    FRec.Add('membership tie: a file in BOTH dbs resolves to the ACTIVE project (PB)', (Length(MT1) = 2) and EndsLike(MT1[0], 'PB.sqlite'), JoinLines(MT1));
    var MT2: TArray<string>:= ResolveRead(TPath.Combine(MemDir, 'Shared.pas'), TPath.Combine(MemDir, 'PA.dproj'), MemCfgB);
    FRec.Add('membership tie: same file, other project active, other db (PA)', (Length(MT2) = 2) and EndsLike(MT2[0], 'PA.sqlite'), JoinLines(MT2));
    var MN: TArray<string>:= ResolveRead(TPath.Combine(MemDir, 'Stranger.pas'), TPath.Combine(MemDir, 'PB.dproj'), MemCfgA);
    FRec.Add('membership: with NO db containing the file, the active-project order is unchanged', (Length(MN) = 2) and EndsLike(MN[0], 'PB.sqlite'), JoinLines(MN));
    FRec.Add('membership: reordering is a permutation -- no candidate is dropped', (Length(MA) = 2) and (Length(MB) = 2), 'A=' + IntToStr(Length(MA)) + ' B=' + IntToStr(Length(MB)));

    // 6d: the membership probe does not REWRITE the database it probes
    var DbD: string:= TT4fDb.Guard(Fx.P('PD.sqlite'));
    MakeRollbackDb(DbD, [TPath.Combine(MemDir, 'AlphaOnly.pas')]);
    TFile.WriteAllText(TPath.Combine(MemDir, 'PD.dproj'), '<Project/>', TEncoding.ASCII);
    var MemCfgD: string:= NewMem('d', 'PD', 'PB');
    var JmDBefore: Integer:= HeaderMode(DbD);
    var JmBBefore: Integer:= HeaderMode(DbB);
    FRec.Add('6d fixture: PD.sqlite starts as a ROLLBACK journal (delete)', JmDBefore = HeaderRollback, 'header byte=' + IntToStr(JmDBefore));
    FRec.Add('6d fixture: PB.sqlite (written by the real indexer) starts as WAL', JmBBefore = HeaderWal, 'header byte=' + IntToStr(JmBBefore));
    var MD: TArray<string>:= ResolveRead(TPath.Combine(MemDir, 'AlphaOnly.pas'), TPath.Combine(MemDir, 'PB.dproj'), MemCfgD);
    FRec.Add('6d control: the probe RAN on PD -- the rollback-journal db that holds the file leads over the active project', (Length(MD) >= 1) and EndsLike(MD[0], 'PD.sqlite'), JoinLines(MD));
    FRec.Add('6d: probing a rollback-journal db leaves it a rollback journal (was: delete -> wal)', HeaderMode(DbD) = HeaderRollback, 'header byte before=' + IntToStr(JmDBefore) + ' after=' + IntToStr(HeaderMode(DbD)));
    FRec.Add('6d: probing a WAL db leaves it WAL (the direction the "drop the param" fix would break)', HeaderMode(DbB) = HeaderWal, 'header byte before=' + IntToStr(JmBBefore) + ' after=' + IntToStr(HeaderMode(DbB)));

    // 6: --json carries the section name
    var J: TResolve:= ResolveProject(TPath.Combine(Shared, 'Alpha.dproj'), True);
    var Obj: TJSONValue:= TJSONObject.ParseJSONValue(J.Stdout);
    try
      var Ok: Boolean:= (Obj is TJSONObject) and (TJSONObject(Obj).GetValue('section') <> nil) and (TJSONObject(Obj).GetValue('section').Value = 'Alpha') and
        (TJSONObject(Obj).GetValue('db') <> nil) and EndsLike(TJSONObject(Obj).GetValue('db').Value, 'Alpha.sqlite');
      FRec.Add('--json emits an object with section + db', Ok, J.Stdout.Trim);
    finally
      Obj.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5ProjectDbResolveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5ProjectDbResolveTest.T1ProjectDbResolveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProjectDbResolveCheck', ['Alpha.dproj exits 0', 'Alpha.dproj resolves to Alpha.sqlite', 'Beta.dproj exits 0', 'Beta.dproj resolves to its OWN db, not the first section in the folder',
    'the folder section (Union) did not capture either project', 'unmatched project exits 2', 'unmatched project prints NO db on stdout', 'unmatched project does NOT fall back to the folder section db',
    'unmatched project explains itself on stderr', 'doubly-claimed project exits 2', 'doubly-claimed project prints NO db on stdout', 'doubly-claimed project names BOTH claiming sections',
    'doubly-claimed project refuses rather than picking one', 'match survives case differences and a ".." segment', 'read: shared-folder .pas resolves to the ACTIVE project db FIRST',
    'read: the SAME .pas follows the active project when it changes', 'read: the folder db is KEPT as a fallback entry, not replaced', 'read: with NO active project it falls back to the folder db alone',
    'read: a file outside the active project still yields the project db', 'read: outside file with no active project yields nothing (no bogus match)',
    'read: an ambiguous active project falls back to the folder db, not a refusal', 'membership fixture: both project DBs were built',
    'membership: the db that CONTAINS the file leads, even when the other project is active', 'membership: and symmetrically the other way round',
    'membership tie: a file in BOTH dbs resolves to the ACTIVE project (PB)', 'membership tie: same file, other project active, other db (PA)',
    'membership: with NO db containing the file, the active-project order is unchanged', 'membership: reordering is a permutation -- no candidate is dropped',
    '6d fixture: PD.sqlite starts as a ROLLBACK journal (delete)', '6d fixture: PB.sqlite (written by the real indexer) starts as WAL',
    '6d control: the probe RAN on PD -- the rollback-journal db that holds the file leads over the active project',
    '6d: probing a rollback-journal db leaves it a rollback journal (was: delete -> wal)', '6d: probing a WAL db leaves it WAL (the direction the "drop the param" fix would break)',
    '--json emits an object with section + db']);
  TDUnitX.RegisterTestFixture(TDLT4fs5ProjectDbResolveTest);

end.
