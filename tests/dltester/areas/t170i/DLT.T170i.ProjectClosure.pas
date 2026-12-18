unit DLT.T170i.ProjectClosure;

/// <summary>Twin of run_index_project_closure.ps1: `index --project` indexes the COMPILE CLOSURE (DCCReference members, units reached through uses, the
/// .dfm sibling of a form unit and the .dpr root), not the search-path folders, so a loose unit beside the .dproj stays out. Five groups: the closure
/// is the index scope; a .dproj that resolves to nothing exits 2, names the project in an ERROR line and writes no files rows; a manifest smClosure
/// section resolves the SAME scope as --project; a dead or missing section fails the run without starving the healthy section; a single-file program
/// whose uses name only library units is a legitimate one-file index (as .dpr, as .dproj, as a manifest section).</summary>
/// <remarks>All 28 checks of the runner, one test case each (the ids are the runner's messages). The fixture files are read from
/// tests\dltester\areas\t170i\fixtures (closure_*.txt); only a scratch folder is written and the engine runs from a neutral working folder. Category t170i.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_index_project_closure.ps1 twin.</summary>
  [TestFixture]
  [Category('t170i')]
  TDLT170iProjectClosureTest = class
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
    procedure T1ClosureCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170i.Common;

const
  CExitGuard = 2;
  CTailLong = 3;

function Tail(const pText: string; pLines: Integer): string;
begin
  var L: TArray<string>:= TI17.Lines(pText.TrimRight);
  Result:= '';
  for var I: Integer:= Length(L) - pLines to High(L) do
    if I >= 0 then
      Result:= Result + (if Result = '' then '' else ' | ') + L[I];
end;

function Sorted(const pFiles: TArray<string>): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in pFiles do
      L.Add(LowerCase(F));
    L.Sort;
    Result:= string.Join(';', L.ToArray);
  finally
    L.Free;
  end;
end;

function Count(const pFiles: TArray<string>; const pLeaf: string): Integer;
begin
  Result:= 0;
  for var F: string in pFiles do
    if F.EndsWith('\' + pLeaf, True) then
      Inc(Result);
end;

function LinesWith(const pLines: TArray<string>; const pParts: array of string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
  begin
    var All: Boolean:= True;
    for var P: string in pParts do
      if not ContainsText(L, P) then
        All:= False;
    if All then
      Inc(Result);
  end;
end;

procedure TDLT170iProjectClosureTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ClosureCheck');
  var Scratch: string:= TDLWorkDir.New('projclosure');
  try
    var Exe: string:= TT3.Exe;
    var Proj: string:= TPath.Combine(Scratch, 'proj');
    var Empty: string:= TPath.Combine(Scratch, 'empty');
    var Solo: string:= TPath.Combine(Scratch, 'solo');
    var Cwd: string:= TPath.Combine(Scratch, 'cwd');
    TDirectory.CreateDirectory(Cwd);
    for var N: string in ['App.dpr', 'FormUnit.pas', 'FormUnit.dfm', 'Member1.pas', 'Member2.pas', 'Loose.pas', 'App.dproj'] do
      TI17.PutFix(TPath.Combine(Proj, N), 'closure_' + N + '.txt');
    TI17.PutFix(TPath.Combine(Empty, 'Stray.pas'), 'closure_Stray.pas.txt');
    TI17.PutFix(TPath.Combine(Empty, 'Empty.dproj'), 'closure_Empty.dproj.txt');
    TI17.PutFix(TPath.Combine(Solo, 'Solo.dpr'), 'closure_Solo.dpr.txt');
    TI17.PutFix(TPath.Combine(Solo, 'Solo.dproj'), 'closure_Solo.dproj.txt');

    // 1. the closure is the index scope
    var Dproj: string:= TPath.Combine(Proj, 'App.dproj');
    var Db: string:= TPath.Combine(Scratch, 'closure.sqlite');
    var R: TDLProcResult:= TI17.Eng(Exe, ['index', '--project', Dproj, '--db', Db, '--platform', 'Win64', '--quiet'], Cwd);
    FRec.Add('index --project exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R.Both, 2));
    var Indexed: TArray<string>:= TI17.DbFiles(Db);
    FRec.Add('Member1.pas is indexed', TI17.HasLeaf(Indexed, 'Member1.pas'), 'DCCReference member');
    FRec.Add('Member2.pas is indexed', TI17.HasLeaf(Indexed, 'Member2.pas'), 'reached transitively via uses');
    FRec.Add('FormUnit.pas is indexed', TI17.HasLeaf(Indexed, 'FormUnit.pas'), 'the form unit');
    FRec.Add('FormUnit.dfm is indexed', TI17.HasLeaf(Indexed, 'FormUnit.dfm'), 'sibling of a closure unit -- arrives via {$R *.dfm}, never via uses');
    FRec.Add('App.dpr is indexed', TI17.HasLeaf(Indexed, 'App.dpr'), 'the closure root itself');
    FRec.Add('Loose.pas is NOT indexed', not TI17.HasLeaf(Indexed, 'Loose.pas'), 'referenced by nothing -- a folder walk drags it in, the closure must not');
    var Stray: Integer:= 0;
    for var F: string in Indexed do
      if not StartsText(Proj, F) then
        Inc(Stray);
    FRec.Add('no indexed file lies outside the project tree', Stray = 0, 'count=' + IntToStr(Stray));

    // 2. an unresolvable project fails LOUDLY
    var EDb: string:= TPath.Combine(Scratch, 'guard.sqlite');
    R:= TI17.Eng(Exe, ['index', '--project', TPath.Combine(Empty, 'Empty.dproj'), '--db', EDb, '--platform', 'Win64', '--quiet'], Cwd);
    FRec.Add('a .dproj with an empty closure exits 2', R.ExitCode = CExitGuard, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R.Both, 2));
    FRec.Add('an ERROR line names the project file', LinesWith(TI17.Lines(R.Both), ['ERROR', 'Empty.dproj']) >= 1, 'output: ' + Tail(R.Both, CTailLong));
    FRec.Add('the guarded run wrote ZERO files rows', Length(TI17.DbFiles(EDb)) = 0, 'count=' + IntToStr(Length(TI17.DbFiles(EDb))));

    // 3. THE OTHER ARM: a manifest smClosure section over the SAME fixture
    TI17.Put(TPath.Combine(Scratch, 'manifest.drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 0 },'#10 +
      '  "indexes": {'#10'    "outDir": "out",'#10'    "sections": ['#10 +
      '      { "name": "ProjClosure", "db": "section.sqlite", "include": ["proj\\App.dproj"] }'#10'    ]'#10'  }'#10'}'#10);
    R:= TI17.Eng(Exe, ['index', '--all', '--config', TPath.Combine(Scratch, 'manifest.drag-lint.json'), '--only', 'ProjClosure'], Cwd);
    FRec.Add('index --all (smClosure section) exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R.Both, 2));
    var MFiles: TArray<string>:= TI17.DbFiles(TPath.Combine(Scratch, 'out\section.sqlite'));
    FRec.Add('section: FormUnit.dfm is indexed', TI17.HasLeaf(MFiles, 'FormUnit.dfm'), 'the manifest arm had dfm 0 before this change');
    FRec.Add('section: App.dpr is indexed', TI17.HasLeaf(MFiles, 'App.dpr'), 'the manifest arm had dpr 0 before this change');
    FRec.Add('section: Loose.pas is NOT indexed', not TI17.HasLeaf(MFiles, 'Loose.pas'));
    FRec.Add('both arms resolve the SAME scope', Sorted(MFiles) = Sorted(Indexed), 'section=' + IntToStr(Length(MFiles)) + ' vs --project=' + IntToStr(Length(Indexed)));

    // 4. THE FAILURE RULE: a dead section fails the RUN without starving the others
    TI17.Put(TPath.Combine(Scratch, 'manifest2.drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": {'#10'    "outDir": "out2",'#10'    "sections": ['#10 +
      '      { "name": "MissingSection", "db": "missing.sqlite", "include": ["proj\\NoSuchProject.dproj"] },'#10 +
      '      { "name": "DeadSection",    "db": "dead.sqlite",    "include": ["empty\\Empty.dproj"] },'#10 +
      '      { "name": "HealthySection", "db": "healthy.sqlite", "include": ["proj\\App.dproj"] }'#10'    ]'#10'  }'#10'}'#10);
    R:= TI17.Eng(Exe, ['index', '--all', '--config', TPath.Combine(Scratch, 'manifest2.drag-lint.json'), '--jobs', '1'], Cwd);
    var L2: TArray<string>:= TI17.Lines(R.Both);
    FRec.Add('a dead section makes the RUN exit non-zero', R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('the failing section and its project file are named in the output', LinesWith(L2, ['ERROR', 'DeadSection', 'Empty.dproj']) >= 1,
      'matched=' + IntToStr(LinesWith(L2, ['ERROR', 'DeadSection', 'Empty.dproj'])));
    FRec.Add('the dead section reports FAILED, not a small file count', LinesWith(L2, ['DeadSection', 'FAILED']) >= 1);
    FRec.Add('a MISSING project file fails its section and says NOT FOUND', LinesWith(L2, ['ERROR', 'MissingSection', 'NOT FOUND']) >= 1);
    var HFiles: TArray<string>:= TI17.DbFiles(TPath.Combine(Scratch, 'out2\healthy.sqlite'));
    FRec.Add('the HEALTHY section still indexed its files', Length(HFiles) = Length(MFiles),
      'healthy=' + IntToStr(Length(HFiles)) + ' vs expected=' + IntToStr(Length(MFiles)) + ' -- one bad section must not starve the others');
    FRec.Add('the dead section wrote no source rows', Length(TI17.DbFiles(TPath.Combine(Scratch, 'out2\dead.sqlite'))) = 0);

    // 5. THE GUARD MUST NOT EAT A LEGITIMATE PROJECT
    var SDb: string:= TPath.Combine(Scratch, 'solo.sqlite');
    R:= TI17.Eng(Exe, ['index', '--project', TPath.Combine(Solo, 'Solo.dpr'), '--db', SDb, '--platform', 'Win64', '--quiet'], Cwd);
    FRec.Add('a single-file program (library uses only) exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R.Both, 2));
    FRec.Add('Solo.dpr IS in the index', Count(TI17.DbFiles(SDb), 'Solo.dpr') >= 1, 'count=' + IntToStr(Length(TI17.DbFiles(SDb))));
    var SDb2: string:= TPath.Combine(Scratch, 'solo_dproj.sqlite');
    R:= TI17.Eng(Exe, ['index', '--project', TPath.Combine(Solo, 'Solo.dproj'), '--db', SDb2, '--platform', 'Win64', '--quiet'], Cwd);
    FRec.Add('the .dproj shape of a single-file program exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R.Both, 2));
    FRec.Add('Solo.dpr IS in the index when reached via Solo.dproj', Count(TI17.DbFiles(SDb2), 'Solo.dpr') >= 1, 'count=' + IntToStr(Length(TI17.DbFiles(SDb2))));
    TI17.Put(TPath.Combine(Scratch, 'manifest3.drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": {'#10'    "outDir": "out3",'#10'    "sections": ['#10 +
      '      { "name": "SoloSection", "db": "solo.sqlite", "include": ["solo\\Solo.dpr"] }'#10'    ]'#10'  }'#10'}'#10);
    R:= TI17.Eng(Exe, ['index', '--all', '--config', TPath.Combine(Scratch, 'manifest3.drag-lint.json'), '--only', 'SoloSection'], Cwd);
    FRec.Add('a manifest section over a single-file program exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R.Both, 2));
    FRec.Add('section: Solo.dpr IS in the index', Count(TI17.DbFiles(TPath.Combine(Scratch, 'out3\solo.sqlite')), 'Solo.dpr') >= 1);
  finally
    TDLWorkDir.Drop(Scratch);
  end;
end;

procedure TDLT170iProjectClosureTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170iProjectClosureTest.T1ClosureCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ClosureCheck', ['index --project exits 0', 'Member1.pas is indexed', 'Member2.pas is indexed', 'FormUnit.pas is indexed',
    'FormUnit.dfm is indexed', 'App.dpr is indexed', 'Loose.pas is NOT indexed', 'no indexed file lies outside the project tree',
    'a .dproj with an empty closure exits 2', 'an ERROR line names the project file', 'the guarded run wrote ZERO files rows',
    'index --all (smClosure section) exits 0', 'section: FormUnit.dfm is indexed', 'section: App.dpr is indexed', 'section: Loose.pas is NOT indexed',
    'both arms resolve the SAME scope', 'a dead section makes the RUN exit non-zero', 'the failing section and its project file are named in the output',
    'the dead section reports FAILED, not a small file count', 'a MISSING project file fails its section and says NOT FOUND',
    'the HEALTHY section still indexed its files', 'the dead section wrote no source rows', 'a single-file program (library uses only) exits 0',
    'Solo.dpr IS in the index', 'the .dproj shape of a single-file program exits 0', 'Solo.dpr IS in the index when reached via Solo.dproj',
    'a manifest section over a single-file program exits 0', 'section: Solo.dpr IS in the index']);
  TDUnitX.RegisterTestFixture(TDLT170iProjectClosureTest);

end.
