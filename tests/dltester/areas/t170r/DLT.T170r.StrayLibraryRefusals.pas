unit DLT.T170r.StrayLibraryRefusals;

/// <summary>Twin of run_v151_STRAY_library_refusals.ps1 (v151 STRAY, OQ14): a project may not live under a library root and a library database is never a
/// project index's write target. Fixture: a scratch tree with one library folder lib (a unit and a project lib\sub\Bad.dproj under it), one project
/// ok\Good.dproj, and a private manifest (DRAGLINT_MANIFEST) naming ONE library section (include lib). Cases: A) `index --project` of a project under the
/// library root exits 2, names the project, the library root and the fix, creates no database; B) `index --project` with --db library-Win64.sqlite exits 2,
/// says library database and names the resolve-dbs fix, leaves the file untouched; C) controls: a normal project index exits 0 and writes its DB, a FOLDER
/// index into library-Win64.sqlite still works.</summary>
/// <remarks>All 8 checks of the runner, one test case each (the ids are the runner's messages). DRAGLINT_MANIFEST is set for the spawned engine only and
/// removed afterwards; no real library or project database is touched. Category t170r.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v151_STRAY_library_refusals.ps1 twin.</summary>
  [TestFixture]
  [Category('t170r')]
  TDLT170rStrayLibraryRefusalsTest = class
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
    procedure T1StrayCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170r.Common;

const
  CTimeoutMs = 600000;
  CManifest =
    '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"OUT","exclude":[],"sections":[{"name":"Library","db":"library-{platform}.sqlite",' +
    '"source":"registry-libraries","platforms":["Win64"],"include":["lib"]}]}}';
  CDproj =
    '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup><MainSource>NAME.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config><Base>true</Base></PropertyGroup>'#10 +
    '  <ItemGroup>'#10 +
    '    <DelphiCompile Include="NAME.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '    <DCCReference Include="NAMEU.pas"/>'#10 +
    '  </ItemGroup>'#10 +
    '</Project>'#10;

function UnitBody(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'procedure ' + pName + 'Proc;'#10'implementation'#10'procedure ' + pName + 'Proc;'#10'begin'#10'end;'#10'end.'#10;
end;

/// <summary>Writes one project (unit, dpr, dproj) below a folder of the work tree.</summary>
procedure MakeProject(const pWork, pFolder, pName: string);
begin
  var D: string:= TPath.Combine(pWork, pFolder);
  TJ170.PutAscii(TPath.Combine(D, pName + 'U.pas'), UnitBody(pName + 'U'));
  TJ170.PutAscii(TPath.Combine(D, pName + '.dpr'), 'program ' + pName + ';'#10'uses'#10'  ' + pName + 'U in ''' + pName + 'U.pas'';'#10'begin'#10'end.'#10);
  TJ170.PutAscii(TPath.Combine(D, pName + '.dproj'), CDproj.Replace('NAME', pName));
end;
/// <summary>Runs the engine in the work folder with DRAGLINT_MANIFEST set (stdout and stderr merged, as the runner's 2>&1).</summary>
function RunEngine(const pExe, pWork, pManifest: string; const pArgs: array of string): TDLProcResult;
begin
  SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(pManifest));
  try
    Result:= TDLProcess.Run(pExe, pArgs, pWork, CTimeoutMs);
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  end;
end;

procedure TDLT170rStrayLibraryRefusalsTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1StrayCheck');
  var Work: string:= TDLWorkDir.New('stray');
  try
    var Exe: string:= TT3.Exe;
    TDirectory.CreateDirectory(TPath.Combine(Work, 'OUT'));
    TJ170.PutAscii(TPath.Combine(Work, 'lib\LibU.pas'), UnitBody('LibU'));
    MakeProject(Work, 'lib\sub', 'Bad');
    MakeProject(Work, 'ok', 'Good');
    var Mf: string:= TPath.Combine(Work, 'drag-lint.json');
    TFile.WriteAllText(Mf, CManifest, TEncoding.ASCII);

    var A: TDLProcResult:= RunEngine(Exe, Work, Mf, ['index', '--project', TPath.Combine(Work, 'lib\sub\Bad.dproj'), '--db', TPath.Combine(Work, 'OUT\bad.sqlite')]);
    FRec.Add('A1 exit 2', A.ExitCode = 2, 'code=' + IntToStr(A.ExitCode));
    FRec.Add('A2 names the project, the library root and the fix', TRegEx.IsMatch(A.Both, 'Bad\.dproj', [roIgnoreCase]) and
      TRegEx.IsMatch(A.Both, 'library root', [roIgnoreCase]) and TRegEx.IsMatch(A.Both, 'Move the project', [roIgnoreCase]), 'got: [' + A.Both + ']');
    FRec.Add('A3 no database created', not TFile.Exists(TPath.Combine(Work, 'OUT\bad.sqlite')));

    var LibDb: string:= TPath.Combine(Work, 'OUT\library-Win64.sqlite');
    var Junk: TBytes:= nil;
    for var I: Integer:= 1 to 64 do  // dl:ok magic-literal@1d03 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
      Junk:= Junk + [Byte(I)];
    TFile.WriteAllBytes(LibDb, Junk);
    var SizeBefore: Int64:= TFile.GetSize(LibDb);
    var TimeBefore: TDateTime:= TFile.GetLastWriteTimeUtc(LibDb);
    var B: TDLProcResult:= RunEngine(Exe, Work, Mf, ['index', '--project', TPath.Combine(Work, 'ok\Good.dproj'), '--db', LibDb]);
    FRec.Add('B1 exit 2', B.ExitCode = 2, 'code=' + IntToStr(B.ExitCode));
    FRec.Add('B2 says library database, names the path and the resolve-dbs fix', TRegEx.IsMatch(B.Both, 'library database', [roIgnoreCase]) and
      TRegEx.IsMatch(B.Both, 'library-Win64\.sqlite', [roIgnoreCase]) and TRegEx.IsMatch(B.Both, 'resolve-dbs --project', [roIgnoreCase]), 'got: [' + B.Both + ']');
    FRec.Add('B3 library file untouched', (TFile.GetSize(LibDb) = SizeBefore) and (TFile.GetLastWriteTimeUtc(LibDb) = TimeBefore));  // dl:ok float-equality-comparison@6cd2 -- REVIEWED 2026-12-18 TESTCONVR: exact TDateTime equality is the check, the untouched library file keeps its write time bit for bit

    var C1: TDLProcResult:= RunEngine(Exe, Work, Mf, ['index', '--project', TPath.Combine(Work, 'ok\Good.dproj'), '--db', TPath.Combine(Work, 'OUT\good.sqlite')]);
    FRec.Add('C1 a normal project index exits 0 and writes its DB', (C1.ExitCode = 0) and TFile.Exists(TPath.Combine(Work, 'OUT\good.sqlite')),
      'code=' + IntToStr(C1.ExitCode) + ' out=[' + C1.Both + ']');
    TFile.Delete(LibDb);
    var C2: TDLProcResult:= RunEngine(Exe, Work, Mf, ['index', TPath.Combine(Work, 'lib'), '--db', LibDb]);
    FRec.Add('C2 a FOLDER index into library-Win64.sqlite still works', (C2.ExitCode = 0) and TFile.Exists(LibDb),
      'code=' + IntToStr(C2.ExitCode) + ' out=[' + C2.Both + ']');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170rStrayLibraryRefusalsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170rStrayLibraryRefusalsTest.T1StrayCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StrayCheck', ['A1 exit 2', 'A2 names the project, the library root and the fix', 'A3 no database created', 'B1 exit 2',
    'B2 says library database, names the path and the resolve-dbs fix', 'B3 library file untouched', 'C1 a normal project index exits 0 and writes its DB',
    'C2 a FOLDER index into library-Win64.sqlite still works']);
  TDUnitX.RegisterTestFixture(TDLT170rStrayLibraryRefusalsTest);

end.
