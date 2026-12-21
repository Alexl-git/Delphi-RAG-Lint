unit DLT.T210psf14.LspCodeaction;

/// <summary>Twin of run_lsp_codeaction.ps1: the LSP textDocument/codeAction handler is wired in (source-shape guard: dispatch, codeActionProvider, ChangesMap, ReviewMarker import and InsertInto call).</summary>
/// <remarks>A SOURCE-SHAPE guard exactly as the runner (regexes over src\lsp\DRagLint.LSP.Server.pas and DRagLint.LSP.Completion.pas; the behavioural half is the LspCodeactionEndtoend twin). No engine call. One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_codeaction.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14LspCodeactionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspCodeactionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common,
  DLT.T5bs2.Common,
  DLT.Paths,
  DLT.T210psf14.Common;

procedure TDLT210psf14LspCodeactionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14lca');
  try
    FRec.Add('LSP server executable exists', FileExists(TT3.Exe));
    var Server: string:= TFile.ReadAllText(TDLPaths.Repo('src\lsp\DRagLint.LSP.Server.pas'));
    var Completion: string:= TFile.ReadAllText(TDLPaths.Repo('src\lsp\DRagLint.LSP.Completion.pas'));
    FRec.Add('HandleCodeAction is wired in Run dispatch', TRegEx.IsMatch(Server, 'textDocument/codeAction.*HandleCodeAction', [roIgnoreCase]));
    FRec.Add('codeActionProvider is enabled in Initialize', TRegEx.IsMatch(Server, 'codeActionProvider.*(TJSONBool.Create\(True\)|CaProvider)', [roIgnoreCase]));
    FRec.Add('BuildCodeActions creates ChangesMap (URI->TextEdit[] structure)', TRegEx.IsMatch(Completion, 'ChangesMap', [roIgnoreCase]));
    FRec.Add('ReviewMarker import present in Completion', TRegEx.IsMatch(Completion, 'DRagLint\.Lint.*\.ReviewMarker', [roIgnoreCase]));
    FRec.Add('TReviewMarkers.InsertInto is called', TRegEx.IsMatch(Completion, 'TReviewMarkers\.InsertInto', [roIgnoreCase]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14LspCodeactionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14LspCodeactionTest.T1LspCodeactionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspCodeactionCheck', ['LSP server executable exists', 'HandleCodeAction is wired in Run dispatch', 'codeActionProvider is enabled in Initialize', 'BuildCodeActions creates ChangesMap (URI->TextEdit[] structure)', 'ReviewMarker import present in Completion', 'TReviewMarkers.InsertInto is called']);
  TDUnitX.RegisterTestFixture(TDLT210psf14LspCodeactionTest);

end.