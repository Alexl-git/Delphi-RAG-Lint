unit DLT.T4fs7.RenameWriteExplicitLibraryMcp;

/// <summary>Twin of run_rename_write_explicit_library.ps1 (the MCP arms): a rename WRITE through the MCP rename_symbol tool reads a library only when library_db is passed EXPLICITLY: dry_run=false without library_db has no served-library proof (2 not proved), with library_db the proof refuses override-of-library (1 not proved).</summary>
/// <remarks>The missing arms of the existing t3s4 twin (its TWINNED note: checks 5 and 6 drive `serve` over stdin): 3 checks (the fixture DBs plus runner checks 5 and 6). `serve --db app --db lib` is one spawned session per call with stdin read from a file. The refactor\rename fixture is copied into the scratch folder; the write is refused, so nothing is changed. PARTIAL twin of the runner (the CLI arms live in t3s4). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_write_explicit_library.ps1 (the MCP arms) twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7RenameWriteExplicitLibraryMcpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RenameWriteExplicitLibraryMcpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Q = 'RnTypes.TKid.AfterConstruction';

/// <summary>One serve session (app DB, then the library DB as a second --db) with one rename_symbol call; returns its payload text.</summary>
function McpRename(pFx: TC4Fx; const pDb, pLib, pArgs: string): string;
begin
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, pFx.Work, pDb, [TT4s7.InitLine, '{"jsonrpc":"2.0","method":"notifications/initialized"}',
    TT4s7.CallLine(2, 'rename_symbol', pArgs)], ['--db', TT4fDb.Guard(pLib)]);
  try
    Result:= TT4s7.ToolText(R, 2);
  finally
    R.Free;
  end;
end;

procedure TDLT4fs7RenameWriteExplicitLibraryMcpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-rwel');
  try
    var Src: string:= TDLPaths.Repo('tests\fixtures\refactor\rename');
    TDirectory.CreateDirectory(Fx.P('app'));
    TDirectory.CreateDirectory(Fx.P('lib'));
    for var F: string in ['PrecRen.dpr', 'PrecRen.dproj', 'RnTypes.pas', 'RnUse.pas'] do
      TFile.Copy(TPath.Combine(Src, F), Fx.P('app\' + F));
    TFile.Copy(TPath.Combine(Src, 'libstub\LibStub.pas'), Fx.P('lib\LibStub.pas'));
    var Lib: string:= TT4fDb.Guard(Fx.P('lib.sqlite'));
    var Db: string:= TT4fDb.Guard(Fx.P('app.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']);
    TT3.Go(Fx, ['index', '--project', Fx.P('app\PrecRen.dproj'), '--db', Db, '--library-db', 'none']);
    FRec.Add('fixture DBs exist', TFile.Exists(Lib) and TFile.Exists(Db));
    var Base: string:= '{"qname":"' + Q + '","to":"Born","project":' + TT4fRpc.JStr(Fx.P('app\PrecRen.dproj')) + ',"dry_run":false';
    var M5: string:= McpRename(Fx, Db, Lib, Base + '}');
    FRec.Add('5 write without library_db: no served-library proof (2 not proved incl. no-library)', TRegEx.IsMatch(M5, '\(2 not proved\)'), M5);
    var M6: string:= McpRename(Fx, Db, Lib, Base + ',"library_db":' + TT4fRpc.JStr(Lib) + '}');
    FRec.Add('6 write with library_db reads the library (1 not proved)', M6.Contains('override-of-library') and TRegEx.IsMatch(M6, '\(1 not proved\)'), M6);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7RenameWriteExplicitLibraryMcpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7RenameWriteExplicitLibraryMcpTest.T1RenameWriteExplicitLibraryMcpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameWriteExplicitLibraryMcpCheck', ['fixture DBs exist',
    '5 write without library_db: no served-library proof (2 not proved incl. no-library)',
    '6 write with library_db reads the library (1 not proved)']);
  TDUnitX.RegisterTestFixture(TDLT4fs7RenameWriteExplicitLibraryMcpTest);

end.