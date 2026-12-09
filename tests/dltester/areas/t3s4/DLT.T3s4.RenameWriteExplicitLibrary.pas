unit DLT.T3s4.RenameWriteExplicitLibrary;

/// <summary>Twin of run_rename_write_explicit_library.ps1 (all 7 checks: the CLI arms 1-3 and the MCP arms 5 and 6, merged here from the former t4fs7 twin). Q17 (owner 2026-11-19): a rename WRITE reads a library only when the library is passed EXPLICITLY (CLI --library-db); not the manifest's platform library. A plan keeps the default. Fixture tests\fixtures\refactor\rename (RnTypes.TKid.AfterConstruction overrides a LIBRARY method; with the library the proof refuses [override-of-library], without it it cannot see the library ancestor).</summary>
/// <remarks>Check for check with the runner (7). The MCP arms 5 and 6 drive `serve --db app --db lib` through a request file on stdin (TT4fRpc.McpSession) and call rename_symbol with dry_run=false, without and with library_db. A scratch manifest (DRAGLINT_MANIFEST) names the miniature library as the Win64 registry library, so "2 apply without --library-db reads no library" keeps its positive control (the library IS available implicitly, and the write still refuses [no-library] for 2 occurrences). Spawned hermetic engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_write_explicit_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameWriteExplicitLibraryTest = class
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
    procedure T1RenameWriteExplicitLibraryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common,
  DLT.T3s4.Common;

const
  MCP_Q = 'RnTypes.TKid.AfterConstruction';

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

procedure TDLT3s4RenameWriteExplicitLibraryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4writeexplib');
  try
    var Lib: string:= TT3s4.MakeLib(Fx);
    var Lab: TRnLab:= TT3s4.NewLab(Fx, 'tests\fixtures\refactor\rename', 'app', 'PrecRen.dproj');
    // the miniature library as the manifest's Win64 registry library: available implicitly, and a write must still not read it
    TT3s4.PutAscii(Fx.P('manifest.json'), TT3s4.Lines(['{ "indexes": { "sections": [',
      '  { "name": "LIB", "source": "registry-libraries", "platforms": ["Win64"], "db": "' + Lib.Replace('\', '\\') + '" }', ']}}']));
    SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(Fx.P('manifest.json')));
    try
      FRec.Add('fixture DBs exist', TFile.Exists(Lib) and TFile.Exists(Lab.Db));
      var Q: string:= 'RnTypes.TKid.AfterConstruction';
      var R1: TDLProcResult:= TT3s4.Eng(Fx, ['rename', '--kind', 'symbol', '--name', Q, '--to', 'Born', '--db', Lab.Db, '--library-db', Lib, '--plan', '--json']);
      FRec.Add('1 plan with --library-db reads the library (override-of-library)', R1.Both.Contains('override-of-library'), R1.StdOut);
      var R2: TDLProcResult:= TT3s4.Eng(Fx, ['rename', '--kind', 'symbol', '--name', Q, '--to', 'Born', '--db', Lab.Db, '--project', Lab.Dproj, '--apply', '--no-backup']);
      FRec.Add('2 apply without --library-db reads no library (2 not proved incl. no-library)', C4Rx(R2.Both, '2 occurrence\(s\) not proved'), R2.Both);
      FRec.Add('2 apply without --library-db names the explicit rule on stderr', C4Rx(R2.StdErr, 'explicit --library-db'), R2.StdErr);
      var R3: TDLProcResult:= TT3s4.Eng(Fx, ['rename', '--kind', 'symbol', '--name', Q, '--to', 'Born', '--db', Lab.Db, '--library-db', Lib, '--project', Lab.Dproj, '--apply', '--no-backup']);
      FRec.Add('3 apply with --library-db reads the library (override-of-library)', R3.Both.Contains('override-of-library'), R3.Both);
      var Base: string:= '{"qname":"' + MCP_Q + '","to":"Born","project":' + TT4fRpc.JStr(Lab.Dproj) + ',"dry_run":false';
      var M5: string:= McpRename(Fx, Lab.Db, Lib, Base + '}');
      FRec.Add('5 write without library_db: no served-library proof (2 not proved incl. no-library)', TRegEx.IsMatch(M5, '\(2 not proved\)'), M5);
      var M6: string:= McpRename(Fx, Lab.Db, Lib, Base + ',"library_db":' + TT4fRpc.JStr(Lib) + '}');
      FRec.Add('6 write with library_db reads the library (1 not proved)', M6.Contains('override-of-library') and TRegEx.IsMatch(M6, '\(1 not proved\)'), M6);
    finally
      SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameWriteExplicitLibraryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameWriteExplicitLibraryTest.T1RenameWriteExplicitLibraryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameWriteExplicitLibraryCheck', ['fixture DBs exist', '1 plan with --library-db reads the library (override-of-library)',
    '2 apply without --library-db reads no library (2 not proved incl. no-library)', '2 apply without --library-db names the explicit rule on stderr',
    '3 apply with --library-db reads the library (override-of-library)',
    '5 write without library_db: no served-library proof (2 not proved incl. no-library)', '6 write with library_db reads the library (1 not proved)']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameWriteExplicitLibraryTest);

end.
