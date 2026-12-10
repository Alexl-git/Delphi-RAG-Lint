unit DLT.T4fs13.ResolveDbsMissingPath;

/// <summary>Twin of run_resolve_dbs_missing_path.ps1: `resolve-dbs` marks EACH missing database (1.44 C8). Fixture: two sections cover A.pas (App, an unbuilt project index; Library, a built platform library placeholder). The missing path is marked "(missing) -- not built yet; build it with: drag-lint index --all --only App" on STDERR with exit 0 and the bare path list unchanged on stdout, the built path is NOT marked, resolve-dbs stays read-only (no database file created), `--project` marks the unbuilt project index with the exact `index --project` command, and once the index exists nothing is marked missing.</summary>
/// <remarks>Twin of run_resolve_dbs_missing_path.ps1. 8 checks as the runner (1:1, in the runner's order V, A x3, B, D x2, C). Every call is a spawned engine on a scratch manifest; no real DB is opened. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_dbs_missing_path.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13ResolveDbsMissingPathTest = class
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
    procedure T1ResolveMissingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs13.Common;

const
  TimeoutMs = 180000;
  CmdPat = 'build it with: drag-lint index --all --only App';

type
  TRd = record
    Exit: Integer;
    Out: TArray<string>;
    Err: string;
  end;

function InvokeRd(const pWork: string; const pArgs: array of string): TRd;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork, TimeoutMs);
  Result.Exit:= R.ExitCode;
  Result.Out:= nil;
  for var L: string in TRegEx.Split(R.StdOut, '\r?\n') do
    if L <> '' then Result.Out:= Result.Out + [L];
  Result.Err:= R.StdErr.Trim;
end;

function HasLine(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if SameText(L, pLine) then Exit(True);
end;

procedure TDLT4fs13ResolveDbsMissingPathTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-resolvemissing');
  try
    var Work: string:= Fx.P('rd');
    TDirectory.CreateDirectory(TPath.Combine(Work, 'cov'));
    TT4s13.WriteAscii(TPath.Combine(Work, 'cov\App.dproj'), '<Project/>');
    TT4s13.WriteAscii(TPath.Combine(Work, 'cov\A.pas'), 'unit A;');
    var Esc: string:= Work.Replace('\', '\\');
    var Cfg: string:= TPath.Combine(Work, 'm.json');
    TT4s13.WriteAscii(Cfg, '{"indexes":{"outDir":"' + Esc + '\\out","sections":[{"name":"App","include":["' + Esc + '\\cov\\App.dproj"]},' +  // dl:ok hardcoded-absolute-path@25ca -- REVIEWED 2026-12-09 DTEST4F: path text is fixture or scanner control data, never opened as a path by the twin
      '{"name":"Library","db":"library-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"]}]}}');
    var Db: string:= TPath.Combine(Work, 'cov\_D-RAG\App.sqlite');
    var InFile: string:= TPath.Combine(Work, 'cov\A.pas');
    var LibPlaceholder: string:= TPath.Combine(Work, 'out\library-Win64.sqlite');
    TT4s13.WriteAscii(LibPlaceholder, 'x');
    FRec.Add('V: the project index is not built yet, the library placeholder exists', (not TFile.Exists(Db)) and TFile.Exists(LibPlaceholder));

    var A: TRd:= InvokeRd(Work, ['resolve-dbs', '--in', InFile, '--config', Cfg]);
    FRec.Add('A: --in, project index unbuilt -- the path is marked (missing) with its section build command',
      TT4s13.RxI(A.Err, TRegEx.Escape(Db) + ' \(missing\) -- not built yet; ' + CmdPat), 'stderr=''' + A.Err + '''');
    FRec.Add('A: exit 0 and stdout still the bare path', (A.Exit = 0) and HasLine(A.Out, Db), 'exit=' + IntToStr(A.Exit) + ' stdout=' + string.Join(' | ', A.Out));
    FRec.Add('A: read-only -- the database was not created', not TFile.Exists(Db));

    var B: TRd:= InvokeRd(Work, ['resolve-dbs', '--platform', 'Win64', '--config', Cfg]);
    FRec.Add('B: bare list -- the library (built) is printed and NOT marked missing',
      HasLine(B.Out, TPath.Combine(Work, 'out\library-Win64.sqlite')) and not TT4s13.RxI(B.Err, 'library-Win64\.sqlite \(missing\)'), 'stderr=''' + B.Err + '''');

    var D: TRd:= InvokeRd(Work, ['resolve-dbs', '--project', TPath.Combine(Work, 'cov\App.dproj'), '--config', Cfg]);
    FRec.Add('D: --project, index unbuilt -- marked with the exact index --project command',
      TT4s13.RxI(D.Err, TRegEx.Escape(Db) + ' \(missing\) -- not built yet; build it with: drag-lint index --project'), 'stderr=''' + D.Err + '''');
    FRec.Add('D: --project is read-only', not TFile.Exists(Db));

    TDirectory.CreateDirectory(ExtractFileDir(Db));
    TT4s13.WriteAscii(TT4fDb.Guard(Db), 'x');
    var C: TRd:= InvokeRd(Work, ['resolve-dbs', '--in', InFile, '--config', Cfg]);
    FRec.Add('C: positive control -- once the project index exists, nothing is marked missing', not TT4s13.RxI(C.Err, '\(missing\)'), 'stderr=''' + C.Err + '''');
    TFile.Delete(Db);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13ResolveDbsMissingPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13ResolveDbsMissingPathTest.T1ResolveMissingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolveMissingCheck', ['V: the project index is not built yet, the library placeholder exists',
    'A: --in, project index unbuilt -- the path is marked (missing) with its section build command', 'A: exit 0 and stdout still the bare path',
    'A: read-only -- the database was not created', 'B: bare list -- the library (built) is printed and NOT marked missing',
    'D: --project, index unbuilt -- marked with the exact index --project command', 'D: --project is read-only',
    'C: positive control -- once the project index exists, nothing is marked missing']);
  TDUnitX.RegisterTestFixture(TDLT4fs13ResolveDbsMissingPathTest);

end.
