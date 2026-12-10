unit DLT.T4fs3.LspLibraryFallbackGuard;

/// <summary>Twin of run_lsp_library_fallback_guard.ps1 (LSP 1.39 lsp-libfb): with explicit --db only a listed library-&lt;platform&gt; store counts as the library, so when none is listed the LSP falls back to the central defaults' library for the ACTIVE platform only and says so in the draglint/context notice ("library from context defaults"); a listed library-Win64 wins without the notice; a Win32-only defaults library leaks nothing into a Win64 session and the "no library index" notice stays.</summary>
/// <remarks>Same 8 checks as the runner (1:1). The runner was listed as realdb-blocked by a keyword match: it is hermetic (a private defaults file via DRAGLINT_CONTEXT_DEFAULTS plus private library DBs indexed from a fixture; no real library DB is read), so the twin builds the same four scratch DBs with spawned `index` calls and runs three scripted LSP sessions (didOpen, hover, shutdown; stdin from a file) on the hermetic engine copy. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_library_fallback_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspLibraryFallbackGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the three cases once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspLibraryFallbackCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  LibSrc = 'unit FarAwayLib;'#10'interface'#10'procedure LibraryOnlyRoutine(AValue: Integer);'#10'implementation'#10'procedure LibraryOnlyRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  ProjSrc = 'unit ProjUnit;'#10'interface'#10'procedure DriveProject;'#10'implementation'#10'procedure DriveProject;'#10'begin'#10'end;'#10'end.'#10;
  LooseSrc =
    'unit LooseUnit;'#10'interface'#10'procedure DriveLoose;'#10'implementation'#10'uses'#10'  FarAwayLib;'#10'procedure DriveLoose;'#10'begin'#10'  LibraryOnlyRoutine(2);'#10'end;'#10'end.'#10;

type
  /// <summary>What one case saw.</summary>
  TCase = record
    Hover: string;
    Notice: string;
  end;

/// <summary>The runners' Run-Case: a private defaults file, `lsp --db ...`, didOpen of the loose unit, hover on the library call.</summary>
function RunCase(pFx: TC4Fx; const pTag: string; const pDbs: array of string; const pDefaults: string): TCase;
begin
  pFx.Put(pTag + '-defaults.json', pDefaults);
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(pFx.P(pTag + '-defaults.json')));
  try
    var Loose: string:= pFx.P('loose\LooseUnit.pas');
    var Uri: string:= TT4fRpc.FileUri(Loose);
    var Ln: Integer:= TT4s1.Line0(LooseSrc, 'LibraryOnlyRoutine(2);');
    var Col: Integer:= TT4s1.LineAt(LooseSrc, Ln).IndexOf('LibraryOnlyRoutine') + 4;  // dl:ok magic-literal@c65e -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
        TT4fRpc.JStr(TFile.ReadAllText(Loose, TEncoding.ASCII)) + '}}')) + TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/hover', TT4fRpc.PosParams(Uri, Ln, Col))) +
      TT4fRpc.Frame(TT4fRpc.Msg(3, 'shutdown', '{}'));
    var Args: TArray<string>:= ['lsp'];
    for var D: string in pDbs do
      Args:= Args + ['--db', TT4fDb.Guard(D)];
    var R: TT4fRpcResult:= TT4fRpc.Script(TT3.HermeticExe, Args, Stdin, pFx.Work, True);
    try
      Result.Hover:= TT4s1.Str(R.ResultOf(2), 'contents.value');
      Result.Notice:= '';
      for var N: TJSONObject in R.Notifications('draglint/context') do
        Result.Notice:= Result.Notice + TT4s1.Str(N, 'params.notice') + ' ';
    finally
      R.Free;
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
  end;
end;

/// <summary>A defaults JSON naming one library: {"libraries":{pPlat:{"libraryDb":pDb}}}.</summary>
function Defaults(const pPlat, pDb: string): string;
begin
  Result:= '{"libraries":{"' + pPlat + '":{"libraryDb":' + TT4fRpc.JStr(pDb) + '}}}';
end;

procedure TDLT4fs3LspLibraryFallbackGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-libfb');
  try
    Fx.Put('libsrc\FarAwayLib.pas', LibSrc);
    Fx.Put('projsrc\ProjUnit.pas', ProjSrc);
    Fx.Put('loose\LooseUnit.pas', LooseSrc);
    // the DEFAULTS library is deliberately NOT named library-<platform> (dctx-*.sqlite): only the fallback can bring it in
    var DefLib: string:= Fx.P('dctx-win64.sqlite');
    var Lib32: string:= Fx.P('dctx-win32.sqlite');
    var Listed: string:= Fx.P('listed\library-Win64.sqlite');
    var ProjDb: string:= Fx.P('proj.sqlite');
    TDirectory.CreateDirectory(Fx.P('listed'));
    TT4s1.Idx(Fx, Fx.P('libsrc'), DefLib);
    TT4s1.Idx(Fx, Fx.P('libsrc'), Lib32);
    TT4s1.Idx(Fx, Fx.P('libsrc'), Listed);
    TT4s1.Idx(Fx, Fx.P('projsrc'), ProjDb);
    FRec.Add('built fixture indexes', TFile.Exists(DefLib) and TFile.Exists(Lib32) and TFile.Exists(Listed) and TFile.Exists(ProjDb));
    var Ra: TCase:= RunCase(Fx, 'a', [ProjDb], Defaults('Win64', DefLib));
    FRec.Add('a: hover resolves from the defaults library', TRegEx.IsMatch(Ra.Hover, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + Ra.Hover + ']');
    FRec.Add('a: draglint/context notice says "library from context defaults"', Ra.Notice.Contains('library from context defaults'), 'got: [' + Ra.Notice + ']');
    var Rb: TCase:= RunCase(Fx, 'b', [ProjDb, Listed], Defaults('Win64', DefLib));
    FRec.Add('b: hover resolves from the listed library', TRegEx.IsMatch(Rb.Hover, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + Rb.Hover + ']');
    FRec.Add('b: no fallback notice (listed library wins)', not Rb.Notice.Contains('library from context defaults'), 'got: [' + Rb.Notice + ']');
    var Rc: TCase:= RunCase(Fx, 'c', [ProjDb], Defaults('Win32', Lib32));
    FRec.Add('c: no library answer (no wrong-platform leak)', not TRegEx.IsMatch(Rc.Hover, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + Rc.Hover + ']');
    FRec.Add('c: no fallback notice', not Rc.Notice.Contains('library from context defaults'), 'got: [' + Rc.Notice + ']');
    FRec.Add('c: the existing no-library notice is still given', Rc.Notice.Contains('no library index'), 'got: [' + Rc.Notice + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspLibraryFallbackGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspLibraryFallbackGuardTest.T1LspLibraryFallbackCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspLibraryFallbackCheck', ['built fixture indexes', 'a: hover resolves from the defaults library',
    'a: draglint/context notice says "library from context defaults"', 'b: hover resolves from the listed library', 'b: no fallback notice (listed library wins)',
    'c: no library answer (no wrong-platform leak)', 'c: no fallback notice', 'c: the existing no-library notice is still given']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspLibraryFallbackGuardTest);

end.
