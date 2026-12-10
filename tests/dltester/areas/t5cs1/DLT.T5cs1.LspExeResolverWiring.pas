unit DLT.T5cs1.LspExeResolverWiring;

/// <summary>Twin of run_lsp_exe_resolver_wiring.ps1: EnsureLspClient must honour the Settings ExePath override: inside the `if GLspClient = nil` block `ExePath:= DragLintExe` (or EngineExeOrEmpty) precedes any FileExists(Win64Dir ...) lookup, the old lookup is only an else-fallback, the shared resolver reads the Settings override before the dll-win64 sibling, and with the resolver line removed the test reports it absent (positive control). SOURCE-anchor guard.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1. Pure source-text reads (no engine); the runner's -EditorSource RED switch has no twin. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_exe_resolver_wiring.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1LspExeResolverWiringTest = class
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
    procedure T1LspExeResolverWiringCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T5cs1.Common;

const
  ID_01 = 'the server-spawn block was located in Editor.pas';
  ID_02 = '1. ExePath:= DragLintExe precedes the private win64 lookup';
  ID_03 = '2. the private lookup is only an else-fallback of the resolver';
  ID_04 = '3. the shared resolver reads the Settings override before the dll-win64 sibling';
  ID_05 = '4. positive control: with the resolver line removed the test reports it absent';

/// <summary>The runner's Has-ResolverFirst: the resolver assignment is present, the private win64 lookup is present, and the first precedes the second.</summary>
function ResolverFirst(const pBody: string): Boolean;
begin
  var R: TMatch:= TT5.Cs(pBody, 'ExePath\s*:=\s*(?:DragLintExe|EngineExeOrEmpty)\s*;');
  var W: TMatch:= TT5.Cs(pBody, 'FileExists\s*\(\s*Win64Dir');
  Result:= R.Success and W.Success and (R.Index < W.Index);
end;

procedure TDLT5cs1LspExeResolverWiringTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var E: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.Editor.pas');
  var R: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.ExeResolver.pas');
  var Spawn: TMatch:= TT5.CsS(E, 'if\s+GLspClient\s*=\s*nil\s+then\s*begin(?<body>.*?)GLspClient\s*\.\s*Start\s*\(');
  FRec.Add(ID_01, Spawn.Success);
  var Body: string:= TT5.Grp(Spawn, 'body');
  FRec.Add(ID_02, ResolverFirst(Body));
  FRec.Add(ID_03, C4Rx(Body, 'else\s+if\s+FileExists\s*\(\s*Win64Dir'));
  var Res: TMatch:= TT5.CsS(R, 'function\s+DragLintExe\s*:\s*string;\s*var.*?begin(?<b>.*?)initialization');
  var Rb: string:= TT5.Grp(Res, 'b');
  var IOv: Integer:= Pos('LoadSettings.ExePath', Rb);
  var IWin: Integer:= Pos('dll-win64', Rb);
  FRec.Add(ID_04, (IOv > 0) and (IWin > IOv));
  var Stripped: string:= TRegEx.Replace(Body, 'ExePath\s*:=\s*(?:DragLintExe|EngineExeOrEmpty)\s*;', '');
  FRec.Add(ID_05, not ResolverFirst(Stripped));
end;

procedure TDLT5cs1LspExeResolverWiringTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1LspExeResolverWiringTest.T1LspExeResolverWiringCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspExeResolverWiringCheck', [ID_01, ID_02, ID_03, ID_04, ID_05]);
  TDUnitX.RegisterTestFixture(TDLT5cs1LspExeResolverWiringTest);

end.
