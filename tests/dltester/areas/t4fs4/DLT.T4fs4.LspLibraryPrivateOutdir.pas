unit DLT.T4fs4.LspLibraryPrivateOutdir;

/// <summary>Twin of run_lsp_library_private_outdir.ps1 (E-PLATLIB-PRIVATE-OUTDIR): a private engine copy whose own drag-lint.json declares an
/// outDir ignores a defaults library (DRAGLINT_CONTEXT_DEFAULTS libraries.Win64.libraryDb) outside that outDir. a: outDir elsewhere -> no
/// library hover answer, no "library from context defaults" notice, one stderr line naming the ignored library; b: control, outDir holds the
/// defaults library -> hover resolves and the notice shows; c: control, no manifest beside the engine -> the 1.39 fallback is unchanged.</summary>
/// <remarks>7 tests, 1:1 with the runner's Check lines. Three scripted `lsp --db proj` sessions (initialize, didOpen, hover id 2, shutdown id 3,
/// no exit, as the runner) against three engine COPIES in the scratch folder; the defaults file and the fixture DBs are scratch (TT4fDb.Guard).
/// Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_library_private_outdir.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspLibraryPrivateOutdirTest = class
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
    procedure T1LspLibraryPrivateOutdirCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  ID_BUILT = 'built fixture indexes';
  ID_A1 = 'a: no library answer';
  ID_A2 = 'a: no fallback notice';
  ID_A3 = 'a: stderr names the ignored library';
  ID_B1 = 'b: hover resolves from the defaults library';
  ID_B2 = 'b: fallback notice';
  ID_C1 = 'c: hover resolves from the defaults library';
  ID_HOVER = 2;
  ID_SHUT = 3;
  LIB_SRC = '''
    unit FarAwayLib;

    interface

    procedure LibraryOnlyRoutine(AValue: Integer);

    implementation

    procedure LibraryOnlyRoutine(AValue: Integer);
    begin
    end;

    end.
    ''';
  PROJ_SRC = '''
    unit ProjUnit;

    interface

    procedure DriveProject;

    implementation

    procedure DriveProject;
    begin
    end;

    end.
    ''';
  LOOSE_SRC = '''
    unit LooseUnit;

    interface

    procedure DriveLoose;

    implementation

    uses
      FarAwayLib;

    procedure DriveLoose;
    begin
      LibraryOnlyRoutine(2);
    end;

    end.
    ''';

type
  TCase = record
    Hover: string;
    Notice: string;
    Err: string;
  end;

/// <summary>Run-Case: one hover session through the engine copy pEngine; the hover text, the draglint/context notices and stderr.</summary>
function RunCase(pFx: TC4Fx; const pEngine, pProjDb, pLooseFile, pText: string; pLine, pCol: Integer): TCase;
begin
  var Uri: string:= TS4.Uri(pLooseFile);
  var Stdin: string:= TS4.Hdr + TS4.Open(Uri, pText) + TT4fRpc.Frame(TT4fRpc.Msg(ID_HOVER, 'textDocument/hover', TT4fRpc.PosParams(Uri, pLine, pCol))) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUT, 'shutdown', '{}'));
  var R: TT4fRpcResult:= TT4fRpc.Script(pEngine, ['lsp', '--db', TT4fDb.Guard(pProjDb)], Stdin, pFx.Work, True);
  try
    Result.Hover:= '';
    Result.Notice:= '';
    Result.Err:= R.Proc.StdErr;
    var V: TJSONValue:= R.ResultOf(ID_HOVER);
    if V is TJSONObject then
      Result.Hover:= TJSONObject(V).GetValue<string>('contents.value', '');
    for var N: TJSONObject in R.Notifications('draglint/context') do
      Result.Notice:= Result.Notice + N.GetValue<string>('params.notice', '') + ' ';
  finally
    R.Free;
  end;
end;

procedure TDLT4fs4LspLibraryPrivateOutdirTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4plo');
  try
    Fx.Put('libsrc\FarAwayLib.pas', LIB_SRC);
    Fx.Put('projsrc\ProjUnit.pas', PROJ_SRC);
    Fx.Put('loose\LooseUnit.pas', LOOSE_SRC);
    TDirectory.CreateDirectory(Fx.P('libhome'));
    TDirectory.CreateDirectory(Fx.P('elsewhere'));
    var DefLib: string:= Fx.P('libhome\dctx-win64.sqlite');
    var ProjDb: string:= Fx.P('proj.sqlite');
    TS2.Index(Fx, Fx.P('libsrc'), DefLib);
    TS2.Index(Fx, Fx.P('projsrc'), ProjDb);
    FRec.Add(ID_BUILT, TFile.Exists(DefLib) and TFile.Exists(ProjDb));
    var Text: string:= Fx.Text('loose\LooseUnit.pas');
    var Lines: TArray<string>:= Text.Replace(#13#10, #10).Split([#10]);
    var Ln: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Contains('LibraryOnlyRoutine(2);') then
      begin
        Ln:= I;
        Break;
      end;
    var Col: Integer:= Lines[Ln].IndexOf('LibraryOnlyRoutine') + 4;  // dl:ok magic-literal@1897 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var LooseFile: string:= Fx.P('loose\LooseUnit.pas');
    Fx.Put('defaults.json', '{"libraries":{"Win64":{"libraryDb":"' + TS4.JPath(DefLib) + '"}}}');
    TS4.SetEnv(ENV_DEFAULTS, Fx.P('defaults.json'));
    try
      var Pre: string:= '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"';
      var A: TCase:= RunCase(Fx, TS4.Engine(Fx.P('eng-a'), Pre + Fx.P('elsewhere').Replace('\', '/') + '"}}'), ProjDb, LooseFile, Text, Ln, Col);
      FRec.Add(ID_A1, not TS2.Rx(A.Hover, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + A.Hover + ']');
      FRec.Add(ID_A2, not TS2.Rx(A.Notice, 'library from context defaults'), 'got: [' + A.Notice + ']');
      FRec.Add(ID_A3, TS2.Rx(A.Err, 'private engine: defaults library .*dctx-win64\.sqlite ignored'), 'got: [' + A.Err + ']');
      var B: TCase:= RunCase(Fx, TS4.Engine(Fx.P('eng-b'), Pre + Fx.P('libhome').Replace('\', '/') + '"}}'), ProjDb, LooseFile, Text, Ln, Col);
      FRec.Add(ID_B1, TS2.Rx(B.Hover, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + B.Hover + ']');
      FRec.Add(ID_B2, TS2.Rx(B.Notice, 'library from context defaults'), 'got: [' + B.Notice + ']');
      var C: TCase:= RunCase(Fx, TS4.Engine(Fx.P('eng-c'), ''), ProjDb, LooseFile, Text, Ln, Col);
      FRec.Add(ID_C1, TS2.Rx(C.Hover, 'FarAwayLib\.LibraryOnlyRoutine'), 'got: [' + C.Hover + ']');
    finally
      TS4.SetEnv(ENV_DEFAULTS, '');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspLibraryPrivateOutdirTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspLibraryPrivateOutdirTest.T1LspLibraryPrivateOutdirCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspLibraryPrivateOutdirCheck', [ID_BUILT, ID_A1, ID_A2, ID_A3, ID_B1, ID_B2, ID_C1]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspLibraryPrivateOutdirTest);

end.
