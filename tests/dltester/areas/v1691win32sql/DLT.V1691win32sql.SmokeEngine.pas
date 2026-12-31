unit DLT.V1691win32sql.SmokeEngine;

/// <summary>WIN32-SQLITE (1.69.1): every Win32 archive up to 1.68.3 held an x86 sqlite3.dll without FTS5, so `index`
/// ended with exit 3. The repository now holds its own x86 DLL, and build\smoke-engine.ps1 runs each engine before it
/// is packed or staged.</summary>
/// <remarks>The battery has no Win32 engine, so the red case is the Win64 engine beside the x86 DLL: an engine that
/// starts and cannot index, the same class of fault. Category v1691win32sql.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The x86 sqlite3.dll and the smoke run of the pack scripts.</summary>
  [TestFixture]
  [Category('v1691win32sql')]
  TDLTV1691Win32SqlSmokeTest = class
  public
    /// <summary>third_party\dll-win32\sqlite3.dll is an x86 image with FTS5 whose SHA256 build\README.md records.</summary>
    [Test] procedure Win32DllIsTheRecordedOne;
    /// <summary>The pack takes the x86 DLL from the repository, never from Studio's bin folder.</summary>
    [Test] procedure PackTakesTheRepositoryDll;
    /// <summary>The pack and the installer staging both call smoke-engine.ps1.</summary>
    [Test] procedure PackAndStageRunTheSmoke;
    /// <summary>Control: a working engine passes, exit 0, also when it is compared with itself.</summary>
    [Test] procedure WorkingEnginePasses;
    /// <summary>An engine whose sqlite3.dll cannot be used is refused: exit 1 and a SMOKE FAIL line for index.</summary>
    [Test] procedure BrokenSqliteIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Hash,
  DLT.Companions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  DLL32_REL       = 'third_party\dll-win32\sqlite3.dll';
  PACK_REL        = 'build\pack-lint-release.ps1';
  STAGE_REL       = 'build\stage-installer-engine.ps1';
  SMOKE_REL       = 'build\smoke-engine.ps1';
  PE_OFFSET_AT    = $3C;
  PE_MACHINE_AT   = 4; { after the PE signature }
  MACHINE_X86     = $014C;
  SMOKE_LIMIT_MS  = 600000;

procedure CopyEngine(const pTo: string);
begin
  var Exe: string:= TDLPaths.EngineExe;
  Assert.AreNotEqual('', Exe, 'no engine to test with');
  var From: string:= TPath.GetDirectoryName(Exe);
  TDirectory.CreateDirectory(pTo);
  TFile.Copy(Exe, TPath.Combine(pTo, 'drag-lint.exe'));
  for var Dll: string in TDirectory.GetFiles(From, '*.dll') do TFile.Copy(Dll, TPath.Combine(pTo, TPath.GetFileName(Dll)));
  TDirectory.Copy(TDLPaths.Repo('rules'), TPath.Combine(pTo, 'rules'));
end;

function Smoke(const pDirs: string): TDLProcResult;
begin
  Result:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command',
    '& ''' + TDLPaths.Repo(SMOKE_REL) + ''' -EngineDir ' + pDirs + '; exit $LASTEXITCODE'], '', SMOKE_LIMIT_MS);
end;

procedure TDLTV1691Win32SqlSmokeTest.Win32DllIsTheRecordedOne;
begin
  var Dll: string:= TDLPaths.Repo(DLL32_REL);
  var Bytes: TBytes:= TFile.ReadAllBytes(Dll);
  var Pe: Integer:= PInteger(@Bytes[PE_OFFSET_AT])^;
  Assert.AreEqual(MACHINE_X86, Integer(PWord(@Bytes[Pe + PE_MACHINE_AT])^), 'PE machine');
  Assert.IsTrue(ContainsStr(TEncoding.ANSI.GetString(Bytes), 'ENABLE_FTS5'), 'no FTS5 compile option in the DLL');
  Assert.IsTrue(ContainsText(TFile.ReadAllText(TDLPaths.Repo('build\README.md')), THashSHA2.GetHashStringFromFile(Dll)),
    'build\README.md does not record the SHA256 of ' + DLL32_REL);
end;

procedure TDLTV1691Win32SqlSmokeTest.PackTakesTheRepositoryDll;
begin
  var Pack: string:= TFile.ReadAllText(TDLPaths.Repo(PACK_REL));
  Assert.IsTrue(ContainsStr(Pack, DLL32_REL), 'the pack does not name ' + DLL32_REL);
  Assert.IsFalse(ContainsText(Pack, '37.0\bin\sqlite3.dll'), 'the pack still names Studio''s x86 sqlite3.dll');
end;

procedure TDLTV1691Win32SqlSmokeTest.PackAndStageRunTheSmoke;
begin
  Assert.IsTrue(ContainsStr(TFile.ReadAllText(TDLPaths.Repo(PACK_REL)), '"smoke-engine.ps1") -EngineDir $engines'), PACK_REL);
  Assert.IsTrue(ContainsStr(TFile.ReadAllText(TDLPaths.Repo(STAGE_REL)), '''build\smoke-engine.ps1'') -EngineDir $smokeDir'), STAGE_REL);
end;

procedure TDLTV1691Win32SqlSmokeTest.WorkingEnginePasses;
begin
  var Dir: string:= TDLWorkDir.New('v1691smokeok');
  try
    var Eng: string:= TPath.Combine(Dir, 'ok');
    CopyEngine(Eng);
    var R: TDLProcResult:= Smoke('''' + Eng + ''',''' + Eng + '''');
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(ContainsStr(R.Both, 'SMOKE OK: 2 engine(s)'), R.Both);
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLTV1691Win32SqlSmokeTest.BrokenSqliteIsRefused;
begin
  var Dir: string:= TDLWorkDir.New('v1691smokebad');
  try
    var Eng: string:= TPath.Combine(Dir, 'bad');
    CopyEngine(Eng);
    { the DLL of the other bitness: for a 32-bit engine the 64-bit one of the tester }
    var Other: string:= if TDLCompanions.EngineIs32Bit then TPath.Combine(TDLPaths.ExeDir, 'sqlite3.dll') else TDLPaths.Repo(DLL32_REL);
    TFile.Copy(Other, TPath.Combine(Eng, 'sqlite3.dll'), True);
    var R: TDLProcResult:= Smoke('''' + Eng + '''');
    Assert.AreEqual(1, R.ExitCode, R.Both);
    Assert.IsTrue(ContainsStr(R.Both, 'SMOKE FAIL ' + Eng + ' index:'), R.Both);
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV1691Win32SqlSmokeTest);

end.