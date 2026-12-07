unit DLT.T5cs1.DiagProducerOverlays;

/// <summary>Twin of run_diag_producer_overlays.ps1: the two lint producers (live runner, LSP) keep SEPARATE overlays in the diagnostic cache and GetForFile prefers the live set BY PRESENCE (ContainsKey), not by count. SOURCE guard over DiagnosticCache.pas, Editor.pas and LiveDiagnostics.pas.</summary>
/// <remarks>15 runner checks -> 15 tests, 1:1. Pure source-text reads of src\delphi-plugin (no engine); the GetForFile arm is case-sensitive like the runner [regex]::Match. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_diag_producer_overlays.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1DiagProducerOverlaysTest = class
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
    procedure T1DiagProducerOverlaysCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T5cs1.Common;

const
  ID_01 = 'TDragLintDiagProducer is declared';
  ID_02 = 'Update takes a producer';
  ID_03 = 'the LSP handler publishes as dlpLsp';
  ID_04 = 'the live runner publishes as dlpLive';
  ID_05 = 'the two producers use DIFFERENT tags';
  ID_06 = 'FLspByFile is declared';
  ID_07 = 'FLspByFile is created';
  ID_08 = 'FLspByFile is freed';
  ID_09 = 'FLspByFile is cleared by Clear';
  ID_10 = 'Update writes the LSP overlay when asked';
  ID_11 = 'GetForFile located';
  ID_12 = 'it consults the LSP overlay';
  ID_13 = 'it decides on ContainsKey';
  ID_14 = 'it does NOT gate the live set on a count';
  ID_15 = 'the compiler overlay is still unioned in';

procedure TDLT5cs1DiagProducerOverlaysTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Cache: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.DiagnosticCache.pas');
  var Ed: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.Editor.pas');
  var Live: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.LiveDiagnostics.pas');
  FRec.Add(ID_01, C4Rx(Cache, 'TDragLintDiagProducer\s*=\s*\(\s*dlpLive\s*,\s*dlpLsp\s*\)'));
  FRec.Add(ID_02, C4Rx(Cache, 'procedure Update\([^)]*AProducer\s*:\s*TDragLintDiagProducer'));
  FRec.Add(ID_03, C4Rx(Ed, 'Cache\.Update\([^)]*dlpLsp'));
  FRec.Add(ID_04, C4Rx(Live, 'Cache\s*\.?\s*Update\s*\([^)]*dlpLive'));
  FRec.Add(ID_05, C4Rx(Ed, 'dlpLsp') and C4Rx(Live, 'dlpLive') and not C4Rx(Ed, 'Cache\.Update\([^)]*dlpLive'));
  FRec.Add(ID_06, C4Rx(Cache, 'FLspByFile\s*:\s*TDictionary<string,\s*TArray<TDragLintDiagnostic>>'));
  FRec.Add(ID_07, C4Rx(Cache, 'FLspByFile\s*:=\s*TDictionary<string,\s*TArray<TDragLintDiagnostic>>\.Create'));
  FRec.Add(ID_08, C4Rx(Cache, 'FLspByFile\.Free'));
  FRec.Add(ID_09, C4Rx(Cache, 'FLspByFile\.Clear'));
  FRec.Add(ID_10, C4Rx(Cache, 'if\s+AProducer\s*=\s*dlpLsp\s+then\s+Target\s*:=\s*FLspByFile'));
  var GetFor: string:= TT5.CsS(Cache, 'function TDragLintDiagnosticCache\.GetForFile.*?end; // function').Value;
  var Found: Boolean:= GetFor <> '';
  FRec.Add(ID_11, Found, IntToStr(Length(GetFor)) + ' chars');
  FRec.Add(ID_12, Found and C4Rx(GetFor, 'FLspByFile'));
  FRec.Add(ID_13, Found and C4Rx(GetFor, 'FByFile\.ContainsKey'));
  FRec.Add(ID_14, Found and not C4Rx(GetFor, 'Length\(\s*LintArr\s*\)\s*>\s*0'), 'a Length test would resurrect cleared findings');
  FRec.Add(ID_15, Found and C4Rx(GetFor, 'LintArr \+ CompArr'));
end;

procedure TDLT5cs1DiagProducerOverlaysTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1DiagProducerOverlaysTest.T1DiagProducerOverlaysCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DiagProducerOverlaysCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11, ID_12, ID_13, ID_14, ID_15]);
  TDUnitX.RegisterTestFixture(TDLT5cs1DiagProducerOverlaysTest);

end.
