unit DLT.T170g.IndexAllNoPrune;

/// <summary>Twin of run_index_all_no_prune.ps1: `--no-prune` on the manifest arm (`index --all`) and the dry look. 1) With --no-prune a file that left the
/// scope but is still on disk SURVIVES in the section DB and the run REPORTS it as "would remove"; 2) without the flag the same run evicts it (so group 1
/// is not vacuous); 3) the flag travels to the spawned children of the parallel path (--jobs 2).</summary>
/// <remarks>All 15 checks of the runner, one test case each (the ids are the runner's messages). The section DB is read with the engine's own sqlite3.dll
/// (TS8Sql). Only a scratch folder is written. Category t170g.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_index_all_no_prune.ps1 twin.</summary>
  [TestFixture]
  [Category('t170g')]
  TDLT170gIndexAllNoPruneTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NoPruneCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CSection = 'NoPruneSection';

procedure WriteProjA(const pProjA: string; pWithMember2: Boolean);
begin
  var Refs: string:= '        <DCCReference Include="Member1.pas"/>';
  if pWithMember2 then
  begin
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pProjA, 'App.dpr'), 'program App;'#10#10'uses'#10'  Member1 in ''Member1.pas'','#10 +
      '  Member2 in ''Member2.pas'';'#10#10'begin'#10'  Member1.RunOne;'#10'  Member2.RunTwo;'#10'end.'#10);
    Refs:= Refs + #10'        <DCCReference Include="Member2.pas"/>';
  end
  else
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pProjA, 'App.dpr'), 'program App;'#10#10'uses'#10'  Member1 in ''Member1.pas'';'#10#10'begin'#10 +
      '  Member1.RunOne;'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pProjA, 'App.dproj'), '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'    <PropertyGroup>'#10'        <MainSource>App.dpr</MainSource>'#10 +
    '        <ProjectVersion>20.3</ProjectVersion>'#10'        <Platform>Win64</Platform>'#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#10'    </PropertyGroup>'#10'    <ItemGroup>'#10 +
    '        <DelphiCompile Include="App.dpr">'#10'            <MainSource>MainSource</MainSource>'#10'        </DelphiCompile>'#10 + Refs + #10 +
    '    </ItemGroup>'#10'</Project>'#10);
end;

/// <summary>Row count of one question about the section DB (the runner's Rows): MISSING-DB or ERROR:... as text when it cannot answer.</summary>
function Rows(const pDb, pWhat: string; const pPat: string = ''): string;  // dl:ok default-parameter@3c1e -- REVIEWED 2026-12-18 TESTCONVG: a test-local helper, every caller is in this unit
begin
  if not TFile.Exists(pDb) then
    Exit('MISSING-DB');
  var Like: string:= '%' + pPat.ToLower.Replace('''', '''''') + '%';
  var Sql: string;
  if pWhat = 'files' then
    Sql:= 'SELECT COUNT(*) FROM files WHERE LOWER(path) LIKE ''' + Like + ''''  // dl:ok sql-injection-concat@1081 -- REVIEWED 2026-12-18 TESTCONVG: scratch test DB, Like is the escaped literal pattern of this test
  else if pWhat = 'symbols' then
    Sql:= 'SELECT COUNT(*) FROM symbols s JOIN files f ON f.id = s.file_id WHERE LOWER(f.path) LIKE ''' + Like + ''''  // dl:ok sql-injection-concat@ea48 -- REVIEWED 2026-12-18 TESTCONVG: scratch test DB, Like is the escaped literal pattern of this test
  else
    Sql:= 'SELECT COUNT(*) FROM symbols WHERE file_id NOT IN (SELECT id FROM files)';
  try
    Result:= TS8Sql.Scalar(pDb, Sql);
  except
    on E: Exception do
      Result:= 'ERROR:' + E.Message;
  end;
end;

/// <summary>True when the output names the file as a suppressed removal (the runner's SaysWouldRemove).</summary>
function SaysWouldRemove(const pText, pLeaf: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, 'would\s+remove', [roIgnoreCase]) and TRegEx.IsMatch(pText, 'no-prune', [roIgnoreCase]) and
    pText.ToLower.Contains(pLeaf.ToLower);
end;

procedure TDLT170gIndexAllNoPruneTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1NoPruneCheck');
  var Work: string:= TDLWorkDir.New('allnoprune');
  try
    var Exe: string:= TT3.HermeticExe;
    var ProjA: string:= TPath.Combine(Work, 'projA');
    TDirectory.CreateDirectory(ProjA);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(ProjA, 'Member1.pas'), 'unit Member1;'#10#10'interface'#10#10'procedure RunOne;'#10#10'implementation'#10#10 +
      'procedure RunOne;'#10'var'#10'  S: string;'#10'begin'#10'  S:= ''zzqqmemberonemarker'';'#10'end;'#10#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(ProjA, 'Member2.pas'), 'unit Member2;'#10#10'interface'#10#10'type'#10'  TSecondThing = class(TObject)'#10 +
      '  public'#10'    procedure Alpha;'#10'  end;'#10#10'procedure RunTwo;'#10#10'implementation'#10#10'procedure TSecondThing.Alpha;'#10'begin'#10'end;'#10#10 +
      'procedure RunTwo;'#10'var'#10'  S: string;'#10'begin'#10'  S:= ''zzqqmembertwomarker'';'#10'end;'#10#10'end.'#10);
    var Cfg: string:= TPath.Combine(Work, 'manifest.drag-lint.json');
    TDLWorkDir.WriteAsciiCrlf(Cfg, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": {'#10'    "outDir": "out",'#10'    "sections": ['#10'      { "name": "' + CSection + '", "db": "np.sqlite", "include": ["projA\\App.dproj"] }'#10 +
      '    ]'#10'  }'#10'}'#10);
    var Db: string:= TPath.Combine(Work, 'out\np.sqlite');

    // ---- 1. --no-prune suppresses eviction on `index --all` AND reports the dry look ----
    WriteProjA(ProjA, True);
    var R: TDLProcResult:= TDLProcess.Run(Exe, ['index', '--all', '--config', Cfg, '--only', CSection, '--jobs', '1'], Work, CTimeoutMs);
    FRec.Add('1a. initial index --all exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('1a. both members indexed', (Rows(Db, 'files', 'member1.pas') = '1') and (Rows(Db, 'files', 'member2.pas') = '1'),
      'm1=' + Rows(Db, 'files', 'member1.pas') + ' m2=' + Rows(Db, 'files', 'member2.pas'));
    var M2Syms: string:= Rows(Db, 'symbols', 'member2.pas');
    FRec.Add('1a. Member2 has symbols', StrToIntDef(M2Syms, 0) > 0, 'symbols=' + M2Syms + ' -- a zero makes 1c vacuous');

    WriteProjA(ProjA, False);
    R:= TDLProcess.Run(Exe, ['index', '--all', '--config', Cfg, '--only', CSection, '--jobs', '1', '--recompile', '--no-prune'], Work, CTimeoutMs);
    FRec.Add('1b. index --all --no-prune exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('1c. --no-prune KEPT the out-of-scope file', Rows(Db, 'files', 'member2.pas') = '1',
      'files rows=' + Rows(Db, 'files', 'member2.pas') + ' -- the flag must reach BuildPlanItem');
    FRec.Add('1c. and its symbols', Rows(Db, 'symbols', 'member2.pas') = M2Syms, 'before=' + M2Syms + ' after=' + Rows(Db, 'symbols', 'member2.pas'));
    FRec.Add('1d. the run REPORTED the would-be removal (dry look)', SaysWouldRemove(R.Both, 'Member2.pas'),
      'a 4.1 GB sweep is only safe to approve if it can be previewed');
    FRec.Add('1e. Member1 is untouched', Rows(Db, 'files', 'member1.pas') = '1', 'files rows=' + Rows(Db, 'files', 'member1.pas'));

    // ---- 2. WITHOUT the flag the same run deletes it ----
    R:= TDLProcess.Run(Exe, ['index', '--all', '--config', Cfg, '--only', CSection, '--jobs', '1', '--recompile'], Work, CTimeoutMs);
    FRec.Add('2a. index --all --recompile exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('2b. without --no-prune the out-of-scope file IS evicted', Rows(Db, 'files', 'member2.pas') = '0',
      'files rows=' + Rows(Db, 'files', 'member2.pas'));
    FRec.Add('2b. its symbols went with it', Rows(Db, 'symbols', 'member2.pas') = '0', 'symbols=' + Rows(Db, 'symbols', 'member2.pas'));
    FRec.Add('2b. no orphaned symbols', Rows(Db, 'orphans') = '0', 'orphans=' + Rows(Db, 'orphans'));

    // ---- 3. the flag survives the process boundary of the parallel path ----
    WriteProjA(ProjA, True);
    TDLProcess.Run(Exe, ['index', '--all', '--config', Cfg, '--only', CSection, '--jobs', '1', '--recompile'], Work, CTimeoutMs);
    FRec.Add('3a. Member2 is back in the section', Rows(Db, 'files', 'member2.pas') = '1', 'files rows=' + Rows(Db, 'files', 'member2.pas'));
    WriteProjA(ProjA, False);
    R:= TDLProcess.Run(Exe, ['index', '--all', '--config', Cfg, '--only', CSection, '--jobs', '2', '--recompile', '--no-prune'], Work, CTimeoutMs);
    FRec.Add('3b. parallel index --all --no-prune exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('3c. the child honoured --no-prune', Rows(Db, 'files', 'member2.pas') = '1',
      'files rows=' + Rows(Db, 'files', 'member2.pas') + ' -- the flag must be on the child command line');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170gIndexAllNoPruneTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170gIndexAllNoPruneTest.T1NoPruneCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NoPruneCheck', ['1a. initial index --all exits 0', '1a. both members indexed', '1a. Member2 has symbols',
    '1b. index --all --no-prune exits 0', '1c. --no-prune KEPT the out-of-scope file', '1c. and its symbols',
    '1d. the run REPORTED the would-be removal (dry look)', '1e. Member1 is untouched', '2a. index --all --recompile exits 0',
    '2b. without --no-prune the out-of-scope file IS evicted', '2b. its symbols went with it', '2b. no orphaned symbols',
    '3a. Member2 is back in the section', '3b. parallel index --all --no-prune exits 0', '3c. the child honoured --no-prune']);
  TDUnitX.RegisterTestFixture(TDLT170gIndexAllNoPruneTest);

end.
