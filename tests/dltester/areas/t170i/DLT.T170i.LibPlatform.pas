unit DLT.T170i.LibPlatform;

/// <summary>Twin of run_index_library_platform_from_dproj.ps1 (library-first resolve, plan s.2.1 / s.1.3): the platform library a project section binds
/// against is chosen PROJECT-authoritatively (--platform, else the project DB's plat= stamp, else the .dproj's Platform), never from the CWD or the
/// manifest default. A manifest default of Win32 with both library DBs present and a Win64 .dproj: the first run opens library-Win64, the second
/// (stamp plat=win64) still does, `index --all --dry-run` prints the library line, an explicit --platform Win32 wins.</summary>
/// <remarks>All 6 checks of the runner, one test case each (the ids are the runner's messages). The engine is copied into the scratch folder with its
/// own drag-lint.json; nothing else is written. Category t170i.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_index_library_platform_from_dproj.ps1 twin.</summary>
  [TestFixture]
  [Category('t170i')]
  TDLT170iLibPlatformTest = class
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
    procedure T1LibPlatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170i.Common;

procedure TDLT170iLibPlatformTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1LibPlatCheck');
  var Root: string:= TDLWorkDir.New('libplat');
  try
    var FixDir: string:= TDLPaths.Repo('tests\callresolve\fixtures\xtyped');
    var EngDir: string:= TPath.Combine(Root, 'eng');
    var OutDir: string:= TPath.Combine(Root, 'out');
    var Lib: string:= TPath.Combine(Root, 'lib');
    var App: string:= TPath.Combine(Root, 'app');
    var Cwd: string:= TPath.Combine(Root, 'cwd');
    for var D: string in [OutDir, Lib, App, Cwd] do
      TDirectory.CreateDirectory(D);
    TI17.CopyEngine(TT3.Exe, EngDir);
    var Exe: string:= TPath.Combine(EngDir, 'drag-lint.exe');
    TFile.Copy(TPath.Combine(FixDir, 'xt_lib.pas'), TPath.Combine(Lib, 'xt_lib.pas'), True);
    TFile.Copy(TPath.Combine(FixDir, 'xt_app.pas'), TPath.Combine(App, 'xt_app.pas'), True);
    TFile.Copy(TPath.Combine(FixDir, 'xt_app2.pas'), TPath.Combine(App, 'xt_app2.pas'), True);
    TI17.Put(TPath.Combine(App, 'App.dpr'), 'program App;'#10#10'uses'#10'  xt_app in ''xt_app.pas'','#10'  xt_app2 in ''xt_app2.pas'';'#10#10'begin'#10'end.'#10);
    TI17.Put(TPath.Combine(App, 'App.dproj'),
      '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
      '  <PropertyGroup>'#10 +
      '    <MainSource>App.dpr</MainSource>'#10 +
      '    <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#10 +
      '  </PropertyGroup>'#10 +
      '</Project>'#10);
    TI17.Put(TPath.Combine(EngDir, 'drag-lint.json'),
      '{'#10 +
      '  "settings": { "defaultPlatform": "Win32", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "' + OutDir.Replace('\', '/') + '", "sections": ['#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win32", "Win64"] },'#10 +
      '    { "name": "ProjOn", "db": "projon.sqlite", "include": ["' + App.Replace('\', '/') + '/App.dproj"], "libraryResolve": true }'#10 +
      '  ] }'#10 +
      '}'#10);
    var Dproj: string:= TPath.Combine(App, 'App.dproj');
    TI17.Eng(Exe, ['index', Lib, '--db', TPath.Combine(OutDir, 'library-Win64.sqlite'), '--platform', 'win64'], Cwd);
    TI17.Eng(Exe, ['index', Lib, '--db', TPath.Combine(OutDir, 'library-Win32.sqlite'), '--platform', 'win32'], Cwd);
    FRec.Add('both library fixtures indexed', TFile.Exists(TPath.Combine(OutDir, 'library-Win64.sqlite')) and TFile.Exists(TPath.Combine(OutDir, 'library-Win32.sqlite')));

    var Txt: string:= TI17.Eng(Exe, ['index', '--project', Dproj], Cwd).Both;
    FRec.Add('1. dproj says Win64 -> library-Win64 is opened', S8Match(Txt, '\+ library-db .*library-Win64\.sqlite'), Txt);
    FRec.Add('1. the CWD/manifest-default library-Win32 is NOT opened', not S8Match(Txt, '\+ library-db .*library-Win32\.sqlite'), Txt);

    Txt:= TI17.Eng(Exe, ['index', '--project', Dproj, '--resolve-only'], Cwd).Both;
    FRec.Add('2. second run (DB stamp plat=win64) -> library-Win64', S8Match(Txt, '\+ library-db .*library-Win64\.sqlite'), Txt);

    Txt:= TI17.Eng(Exe, ['index', '--all', '--dry-run', '--only', 'ProjOn'], Cwd).Both;
    FRec.Add('2b. --all --dry-run prints the library line with platform and state', S8Match(Txt, 'library: .*library-Win64\.sqlite \(Win64, \w[\w-]*\)'), Txt);

    Txt:= TI17.Eng(Exe, ['index', '--project', Dproj, '--platform', 'Win32', '--resolve-only'], Cwd).Both;
    FRec.Add('3. explicit --platform Win32 wins -> library-Win32', S8Match(Txt, 'library: .*library-Win32\.sqlite \(Win32\)'), Txt);
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT170iLibPlatformTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170iLibPlatformTest.T1LibPlatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibPlatCheck', ['both library fixtures indexed', '1. dproj says Win64 -> library-Win64 is opened',
    '1. the CWD/manifest-default library-Win32 is NOT opened', '2. second run (DB stamp plat=win64) -> library-Win64',
    '2b. --all --dry-run prints the library line with platform and state', '3. explicit --platform Win32 wins -> library-Win32']);
  TDUnitX.RegisterTestFixture(TDLT170iLibPlatformTest);

end.
