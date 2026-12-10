unit DLT.T5cs1.DiagAskedResetWiring;

/// <summary>Twin of run_diag_asked_reset_wiring.ps1: the "already asked for diagnostics" set must be forgotten whenever a new LSP server process is created. SOURCE guard: DragLintForgetDiagnosticsAsked is declared in the notifier unit, its body clears GDiagAskedFor, and Editor.pas calls it inside the `if GLspClient = nil` block BEFORE the client is constructed; the positive control strips the call from the block and the same test must then report it absent.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. Pure source-text reads of src\delphi-plugin (no engine). Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_diag_asked_reset_wiring.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1DiagAskedResetWiringTest = class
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
    procedure T1DiagAskedResetWiringCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T5cs1.Common;

const
  ID_01 = 'the reset procedure is declared in the notifier unit';
  ID_02 = 'the reset has an implementation';
  ID_03 = 'the reset actually clears GDiagAskedFor';
  ID_04 = 'the client-construction block was located in Editor.pas';
  ID_05 = 'the reset is called BEFORE a new LSP client is constructed';
  ID_06 = 'POSITIVE CONTROL: removing the call makes this guard fail';

procedure TDLT5cs1DiagAskedResetWiringTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var N: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.EditViewNotifier.pas');
  var E: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.Editor.pas');
  FRec.Add(ID_01, C4Rx(N, '(?m)^\s*procedure\s+DragLintForgetDiagnosticsAsked\s*;'));
  var Impl: TMatch:= TT5.CsS(N, 'procedure\s+DragLintForgetDiagnosticsAsked\s*;\s*begin(?<body>.*?)end\s*;');
  FRec.Add(ID_02, Impl.Success);
  FRec.Add(ID_03, Impl.Success and C4Rx(TT5.Grp(Impl, 'body'), 'GDiagAskedFor\s*\.\s*Clear'));
  var Spawn: TMatch:= TT5.CsS(E, 'if\s+GLspClient\s*=\s*nil\s+then\s*begin(?<body>.*?)GLspClient\s*:=\s*TDragLintLspClient\.Create');
  FRec.Add(ID_04, Spawn.Success);
  var Body: string:= TT5.Grp(Spawn, 'body');
  FRec.Add(ID_05, Spawn.Success and C4Rx(Body, 'DragLintForgetDiagnosticsAsked'));
  var Mutated: string:= TT5.Repl(Body, 'DragLint(\.Plugin\.EditViewNotifier)?\.?DragLintForgetDiagnosticsAsked[^;]*;', '');
  FRec.Add(ID_06, Spawn.Success and not C4Rx(Mutated, 'DragLintForgetDiagnosticsAsked'));
end;

procedure TDLT5cs1DiagAskedResetWiringTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1DiagAskedResetWiringTest.T1DiagAskedResetWiringCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DiagAskedResetWiringCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06]);
  TDUnitX.RegisterTestFixture(TDLT5cs1DiagAskedResetWiringTest);

end.
