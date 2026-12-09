unit DLT.T4fs12.CyclesPlanLibraryPlatform;

/// <summary>Twin of run_cycles_plan_library_platform.ps1 (lane 148 CY, fabcyc D4 / D5): `cycles --plan` and `cycles --causes --format json` without --library-db open the platform library of the platform the --fix build uses (--platform, else the --project's active platform, else Win32). The engine runs from a private copy with its OWN drag-lint.json naming two stand-in libraries; the stderr note "reads class ancestry from &lt;path&gt;" names the one that was opened.</summary>
/// <remarks>Twin of run_cycles_plan_library_platform.ps1. 5 checks as the runner (w1, w2, pc1, pc2, pc3), same order and conditions. No real DB: the stand-in libraries are copies of the leafmerge fixture's own index in a TC4Fx scratch folder. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_plan_library_platform.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12CyclesPlanLibraryPlatformTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclesPlanLibraryPlatformCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs12.Common;

const
  IdW1 = 'w1 Win32 project, --plan: library-Win32';
  IdW2 = 'w2 Win32 project, --causes --format json: library-Win32';
  IdPc1 = 'pc1 Win64 project, --plan: library-Win64';
  IdPc2 = 'pc2 --platform win64 on a Win32 project: library-Win64';
  IdPc3 = 'pc3 a named --library-db wins';
  FixtureDir = 'tests\fixtures\cyclefix\leafmerge';
  Win32Lib = 'library-Win32.sqlite';
  Win64Lib = 'library-Win64.sqlite';

function NewProject(const pWork, pTag, pPlatform: string): string;
begin
  var D: string:= TPath.Combine(pWork, pTag);
  TDirectory.CreateDirectory(D);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FixtureDir)) do
    TFile.Copy(F, TPath.Combine(D, ExtractFileName(F)), True);
  Result:= TPath.Combine(D, 'LeafMerge.dproj');
  var X: string:= TFile.ReadAllText(Result, TEncoding.UTF8);
  var M: TMatch:= TRegEx.Match(X, '(<Platform Condition="''\$\(Platform\)''==''''">)Win\d\d(</Platform>)');
  if M.Success then
    X:= X.Substring(0, M.Index) + M.Groups[1].Value + pPlatform + M.Groups[2].Value + X.Substring(M.Index + M.Length);
  TFile.WriteAllText(Result, X, TEncoding.ASCII);
end;

function LibOf(const pErr: string): string;
begin
  var M: TMatch:= TRegEx.Match(pErr, 'reads class ancestry from (\S+)');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function EndsLike(const pText, pTail: string): Boolean;
begin
  Result:= pText.ToLower.EndsWith(pTail.ToLower);
end;

procedure TDLT4fs12CyclesPlanLibraryPlatformTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-libplat');
  try
    var Work: string:= Fx.Work;
    var Eng: string:= Fx.P('engine');
    var Exe: string:= TT4s12.EngineCopy(Eng);
    var Libs: string:= Fx.P('libs');
    TDirectory.CreateDirectory(Libs);
    TT4s12.WriteManifest(Eng, '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "outDir": "' + Libs.Replace('\', '/') +
      '", "sections": [ { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win32", "Win64"] } ] } }');
    var P32: string:= NewProject(Work, 'w32', 'Win32');
    var P64: string:= NewProject(Work, 'w64', 'Win64');
    var Db32: string:= TT4fDb.Guard(Fx.P('w32.sqlite'));
    var Db64: string:= TT4fDb.Guard(Fx.P('w64.sqlite'));
    TT4s12.Go(Exe, Work, ['index', '--project', P32, '--db', Db32]);
    TT4s12.Go(Exe, Work, ['index', '--project', P64, '--db', Db64]);
    if (not TFile.Exists(Db32)) or (not TFile.Exists(Db64)) then
      raise EInvalidOpException.Create('FATAL: fixture index failed');
    TFile.Copy(Db32, TPath.Combine(Libs, Win32Lib));
    TFile.Copy(Db32, TPath.Combine(Libs, Win64Lib));
    var Named: string:= Fx.P('named-lib.sqlite');
    TFile.Copy(Db32, Named);

    var R: TDLProcResult:= TT4s12.Go(Exe, Work, ['cycles', '--db', Db32, '--project', P32, '--plan']);
    var L: string:= LibOf(R.StdErr);
    FRec.Add(IdW1, EndsLike(L, Win32Lib), 'opened [' + L + '] exit=' + R.ExitCode.ToString + ' err=[' + R.StdErr.Trim + ']');
    R:= TT4s12.Go(Exe, Work, ['cycles', '--db', Db32, '--project', P32, '--causes', '--format', 'json']);
    L:= LibOf(R.StdErr);
    FRec.Add(IdW2, EndsLike(L, Win32Lib), 'opened [' + L + '] exit=' + R.ExitCode.ToString + ' err=[' + R.StdErr.Trim + ']');

    R:= TT4s12.Go(Exe, Work, ['cycles', '--db', Db64, '--project', P64, '--plan']);
    L:= LibOf(R.StdErr);
    FRec.Add(IdPc1, EndsLike(L, Win64Lib), 'opened [' + L + '] exit=' + R.ExitCode.ToString);
    R:= TT4s12.Go(Exe, Work, ['cycles', '--db', Db32, '--project', P32, '--plan', '--platform', 'win64']);
    L:= LibOf(R.StdErr);
    FRec.Add(IdPc2, EndsLike(L, Win64Lib), 'opened [' + L + '] exit=' + R.ExitCode.ToString);
    R:= TT4s12.Go(Exe, Work, ['cycles', '--db', Db32, '--project', P32, '--plan', '--library-db', Named]);
    L:= LibOf(R.StdErr);
    FRec.Add(IdPc3, EndsLike(L, 'named-lib.sqlite'), 'opened [' + L + '] exit=' + R.ExitCode.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12CyclesPlanLibraryPlatformTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12CyclesPlanLibraryPlatformTest.T1CyclesPlanLibraryPlatformCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclesPlanLibraryPlatformCheck', [IdW1, IdW2, IdPc1, IdPc2, IdPc3]);
  TDUnitX.RegisterTestFixture(TDLT4fs12CyclesPlanLibraryPlatformTest);

end.
