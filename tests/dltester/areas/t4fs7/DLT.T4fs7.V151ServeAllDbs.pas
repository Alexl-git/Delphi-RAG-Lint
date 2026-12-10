unit DLT.T4fs7.V151ServeAllDbs;

/// <summary>Twin of run_v151_SERVE_all_dbs.ps1: the MCP server `serve` answers from EVERY relevant database (the project DB plus every library section of the platform), not only the first: a manifest-driven serve finds routines of the first and the second library section with each row's file taken from its own DB, get_symbol_doc answers from the second library, a Win32-only library and another project's section are not served, the project symbol is listed before a library symbol of the same name, and an explicit `--db proj --db lib2` answers from both and does not call the second one ignored.</summary>
/// <remarks>Same 16 checks as the runner (1:1). Hermetic and free of any real DB: a HermeticExe engine copy (no drag-lint.json), five tiny trees indexed into scratch DBs, a private manifest published through DRAGLINT_MANIFEST (set for the two serve sessions only and restored after), `serve` spawned with its stdin read from a file. Stands in for the runner's "library DB" arms with fixture library sections; no library DB copy is needed. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_SERVE_all_dbs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7V151ServeAllDbsTest = class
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
    procedure T1V151ServeAllDbsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Lib1 = 'unit LibOneUnit;'#10'interface'#10'procedure LibOneRoutine(AValue: Integer);'#10'procedure SharedName;'#10'implementation'#10'procedure LibOneRoutine(AValue: Integer);'#10'begin'#10'end;'#10 +
    'procedure SharedName;'#10'begin'#10'end;'#10'end.'#10;
  Lib2 = 'unit LibTwoUnit;'#10'interface'#10'/// <summary>Only the second library section declares this routine.</summary>'#10'procedure LibTwoOnlyRoutine(AValue: Integer);'#10 +
    'implementation'#10'procedure LibTwoOnlyRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  Lib3 = 'unit LibWin32Unit;'#10'interface'#10'procedure LibWin32OnlyRoutine(AValue: Integer);'#10'implementation'#10'procedure LibWin32OnlyRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  ProjU = 'unit ProjUnit;'#10'interface'#10'procedure DriveProject;'#10'procedure SharedName;'#10'implementation'#10'uses'#10'  LibOneUnit, LibTwoUnit;'#10'procedure DriveProject;'#10'begin'#10 +
    '  LibOneRoutine(1);'#10'  LibTwoOnlyRoutine(2);'#10'end;'#10'procedure SharedName;'#10'begin'#10'end;'#10'end.'#10;
  OtherU = 'unit OtherUnit;'#10'interface'#10'procedure OtherProjectRoutine;'#10'implementation'#10'procedure OtherProjectRoutine;'#10'begin'#10'end;'#10'end.'#10;
  Manifest = '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"OUT","exclude":[],"sections":['#10 +
    '{"name":"Proj","include":["projsrc"]},'#10'{"name":"Other","include":["othersrc"]},'#10 +
    '{"name":"Library","db":"library-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"],"include":[]},'#10 +
    '{"name":"LibExtra","db":"libextra-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"],"include":[]},'#10 +
    '{"name":"LibW32","db":"libw32-{platform}.sqlite","source":"registry-libraries","platforms":["Win32"],"include":[]}]}}';
  Init0 = '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}';

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= TT4s7.CallLine(pId, pTool, pArgs);
end;

/// <summary>One serve session with DRAGLINT_MANIFEST set only for its duration.</summary>
function Serve(pFx: TC4Fx; const pManifest: string; const pArgs: array of string; const pLines: array of string): TT4fRpcResult;
begin
  SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(pManifest));
  try
    var Text: string:= Init0 + #10;
    for var L: string in pLines do
      Text:= Text + L + #10;
    var P: TDLProcResult:= TT4fRpc.RunText(TT3.HermeticExe, pArgs, Text, pFx.Work);
    Result:= TT4fRpcResult.Create;
    Result.Proc:= P;
    TT4fRpc.ParseLines(P.StdOut, Result);
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  end;
end;

procedure TDLT4fs7V151ServeAllDbsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-sall');
  try
    Fx.Put('projsrc\ProjUnit.pas', ProjU);
    Fx.Put('othersrc\OtherUnit.pas', OtherU);
    Fx.Put('lib1src\LibOneUnit.pas', Lib1);
    Fx.Put('lib2src\LibTwoUnit.pas', Lib2);
    Fx.Put('lib3src\LibWin32Unit.pas', Lib3);
    var ProjDb: string:= TT4fDb.Guard(Fx.P('OUT\Proj.sqlite'));
    var Lib2Db: string:= TT4fDb.Guard(Fx.P('OUT\libextra-Win64.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('projsrc'), '--db', ProjDb], True);
    TT3.Go(Fx, ['index', Fx.P('othersrc'), '--db', TT4fDb.Guard(Fx.P('OUT\Other.sqlite'))], True);
    TT3.Go(Fx, ['index', Fx.P('lib1src'), '--db', TT4fDb.Guard(Fx.P('OUT\library-Win64.sqlite'))], True);
    TT3.Go(Fx, ['index', Fx.P('lib2src'), '--db', Lib2Db], True);
    TT3.Go(Fx, ['index', Fx.P('lib3src'), '--db', TT4fDb.Guard(Fx.P('OUT\libw32-Win32.sqlite'))], True);
    FRec.Add('built fixture indexes', TFile.Exists(ProjDb) and TFile.Exists(Lib2Db) and TFile.Exists(Fx.P('OUT\library-Win64.sqlite')) and TFile.Exists(Fx.P('OUT\libw32-Win32.sqlite')));
    Fx.Put('all.drag-lint.json', Manifest);
    var Mf: string:= Fx.P('all.drag-lint.json');
    var R: TT4fRpcResult:= Serve(Fx, Mf, ['serve', '--platform', 'Win64'], [
      Call(1, 'find_symbol', '{"name":"DriveProject"}'), Call(2, 'find_symbol', '{"name":"LibOneRoutine"}'),
      Call(3, 'find_symbol', '{"name":"LibTwoOnlyRoutine"}'), Call(4, 'get_symbol_doc', '{"qname":"LibTwoUnit.LibTwoOnlyRoutine"}'),
      Call(5, 'find_callers', '{"name":"LibTwoOnlyRoutine"}'), Call(6, 'find_symbol', '{"name":"LibWin32OnlyRoutine"}'),
      Call(7, 'find_symbol', '{"name":"SharedName"}'), Call(8, 'find_symbol', '{"name":"OtherProjectRoutine"}')]);
    try
      var T1: string:= TT4s7.ToolText(R, 1);
      var T2: string:= TT4s7.ToolText(R, 2);
      var T3: string:= TT4s7.ToolText(R, 3);  // dl:ok magic-literal@5fa2 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Err: string:= R.Proc.StdErr;
      FRec.Add('S0 find_symbol finds the project routine (control)', T1.Contains('ProjUnit.DriveProject'), 'got: [' + T1 + '] err: [' + Err + ']');
      FRec.Add('S1 find_symbol finds the FIRST library section''s routine', T2.Contains('LibOneUnit.LibOneRoutine'), 'got: [' + T2 + ']');
      FRec.Add('S2 find_symbol finds the SECOND library section''s routine', T3.Contains('LibTwoUnit.LibTwoOnlyRoutine'), 'got: [' + T3 + ']');
      FRec.Add('S1/S2 ... each row names the file from ITS OWN database', TRegEx.IsMatch(T2, 'lib1src[\\/]LibOneUnit\.pas:\d+') and TRegEx.IsMatch(T3, 'lib2src[\\/]LibTwoUnit\.pas:\d+'),
        'got: [' + T2 + '] [' + T3 + ']');
      FRec.Add('S3 get_symbol_doc answers from the second library', TT4s7.ToolText(R, 4).Contains('Only the second library section'), 'got: [' + TT4s7.ToolText(R, 4) + ']');  // dl:ok magic-literal@19c2 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('S4 find_callers on a library routine lists the project call site (control)', TRegEx.IsMatch(TT4s7.ToolText(R, 5), 'ProjUnit\.pas:\d+'), 'got: [' + TT4s7.ToolText(R, 5) + ']');  // dl:ok magic-literal@be66 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('S5 no "uses only the FIRST" note', not TRegEx.IsMatch(Err, 'only the first', [roIgnoreCase]), 'err: [' + Err + ']');
      FRec.Add('S5 ... and stderr names every served database', Err.Contains('Proj.sqlite') and Err.Contains('library-Win64.sqlite') and Err.Contains('libextra-Win64.sqlite'), 'err: [' + Err + ']');
      FRec.Add('C1 a Win32-only library section does not leak into Win64', not TT4s7.ToolText(R, 6).Contains('LibWin32Unit.LibWin32OnlyRoutine') and not Err.Contains('libw32'), 'got: [' + TT4s7.ToolText(R, 6) + ']');  // dl:ok magic-literal@8b35 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var T8: string:= TT4s7.ToolText(R, 8);  // dl:ok magic-literal@ca1d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('C3 another project''s index in the manifest is not served', not T8.Contains('OtherUnit.OtherProjectRoutine') and not Err.Contains('Other.sqlite'), 'got: [' + T8 + ']');
      FRec.Add('C3 ... and stderr says one other database is not served', Err.Contains('1 other database'), 'err: [' + Err + ']');
      var T7: string:= TT4s7.ToolText(R, 7);  // dl:ok magic-literal@0c6c -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var IP: Integer:= T7.IndexOf('ProjUnit.SharedName');
      var IL: Integer:= T7.IndexOf('LibOneUnit.SharedName');
      FRec.Add('C2 a name in project and library lists the project symbol first', (IP >= 0) and (IL > IP), 'got: [' + T7 + ']');
    finally
      R.Free;
    end;
    var R2: TT4fRpcResult:= Serve(Fx, Mf, ['serve', '--db', ProjDb, '--db', Lib2Db], [Call(1, 'find_symbol', '{"name":"LibTwoOnlyRoutine"}'), Call(2, 'find_symbol', '{"name":"DriveProject"}')]);
    try
      var U1: string:= TT4s7.ToolText(R2, 1);
      FRec.Add('M1 find_symbol answers from the second --db', U1.Contains('LibTwoUnit.LibTwoOnlyRoutine'), 'got: [' + U1 + '] err: [' + R2.Proc.StdErr + ']');
      FRec.Add('M1 ... and still from the first (control)', TT4s7.ToolText(R2, 2).Contains('ProjUnit.DriveProject'), 'got: [' + TT4s7.ToolText(R2, 2) + ']');
      FRec.Add('M2 the second --db is not reported as ignored', not TRegEx.IsMatch(R2.Proc.StdErr, 'ignored', [roIgnoreCase]), 'err: [' + R2.Proc.StdErr + ']');
    finally
      R2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7V151ServeAllDbsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7V151ServeAllDbsTest.T1V151ServeAllDbsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V151ServeAllDbsCheck', ['built fixture indexes',
    'S0 find_symbol finds the project routine (control)',
    'S1 find_symbol finds the FIRST library section''s routine',
    'S2 find_symbol finds the SECOND library section''s routine',
    'S1/S2 ... each row names the file from ITS OWN database',
    'S3 get_symbol_doc answers from the second library',
    'S4 find_callers on a library routine lists the project call site (control)',
    'S5 no "uses only the FIRST" note',
    'S5 ... and stderr names every served database',
    'C1 a Win32-only library section does not leak into Win64',
    'C3 another project''s index in the manifest is not served',
    'C3 ... and stderr says one other database is not served',
    'C2 a name in project and library lists the project symbol first',
    'M1 find_symbol answers from the second --db',
    'M1 ... and still from the first (control)',
    'M2 the second --db is not reported as ignored']);
  TDUnitX.RegisterTestFixture(TDLT4fs7V151ServeAllDbsTest);

end.