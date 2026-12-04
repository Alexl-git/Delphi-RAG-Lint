unit DLT.T2c3.InterfaceUses;

/// <summary>`convert-apply` puts the To type's unit into the INTERFACE uses when the retyped
/// field is declared in the interface section (C13 a), on both planner paths (no unit rules and
/// unit rules); an implementation-section field keeps it in the implementation uses; an entry
/// already in the implementation clause is MOVED; a conditional-entry move is refused.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_interface_uses.ps1 (V, A1-A4, B1-B3, C1-C4,
/// D1-D3, M1-M8, P1-P3 = 26 checks -> 26 tests, same expectations; fixtures are the repo's
/// tests\autotest\fixtures\intfuses, copied flat). NOT twinned: J1 (dcc64 compile of the converted
/// units, spawns the compiler); see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_interface_uses.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@a492 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3InterfaceUsesTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FText: TArray<string>;
    FHashBefore: string;
    FHashAfter: string;
    procedure Apply(const pKey, pUnit, pRules: string; const pExtra: array of string);
    procedure Snap(const pKey, pUnit: string);
    function T(const pKey: string): string;
    function Contains(const pKey, pNeedle: string): Boolean;
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>A1: interface field, #convert-only book: --apply exits 0.</summary>
    [Test] procedure A1_Exit0;
    /// <summary>A2: LibB lands in the interface uses.</summary>
    [Test] procedure A2_LibBInInterface;
    /// <summary>A3: the implementation uses is untouched.</summary>
    [Test] procedure A3_ImplUntouched;
    /// <summary>A4: the field was retyped.</summary>
    [Test] procedure A4_FieldRetyped;
    /// <summary>B1: implementation field: --apply exits 0.</summary>
    [Test] procedure B1_Exit0;
    /// <summary>B2: LibB stays in the implementation uses (control).</summary>
    [Test] procedure B2_LibBInImpl;
    /// <summary>B3: the interface uses is untouched.</summary>
    [Test] procedure B3_InterfaceUntouched;
    /// <summary>C1: interface field, book with #use: exits 0.</summary>
    [Test] procedure C1_Exit0;
    /// <summary>C2: LibB lands in the interface uses.</summary>
    [Test] procedure C2_LibBInInterface;
    /// <summary>C3: #use ExtraU still lands in the implementation uses.</summary>
    [Test] procedure C3_ExtraUInImpl;
    /// <summary>C4: LibB appears exactly once.</summary>
    [Test] procedure C4_LibBOnce;
    /// <summary>D1: implementation field, book with #use: exits 0.</summary>
    [Test] procedure D1_Exit0;
    /// <summary>D2: LibB and ExtraU both in the implementation uses (control).</summary>
    [Test] procedure D2_BothInImpl;
    /// <summary>D3: the interface uses is untouched.</summary>
    [Test] procedure D3_InterfaceUntouched;
    /// <summary>M1: LibB already in the implementation uses: exit 0.</summary>
    [Test] procedure M1_Exit0;
    /// <summary>M2: LibB MOVED to the interface uses.</summary>
    [Test] procedure M2_Moved;
    /// <summary>M3: removed from the implementation uses, exactly once in the file.</summary>
    [Test] procedure M3_RemovedFromImpl;
    /// <summary>M4: the move is ONE uses[] row.</summary>
    [Test] procedure M4_OneUsesRow;
    /// <summary>M5: book with #use: LibB moved, ExtraU added beside ImplU.</summary>
    [Test] procedure M5_MoveWithUse;
    /// <summary>M6: LibB was the implementation clause's only entry: the clause goes.</summary>
    [Test] procedure M6_SoleEntryClauseGoes;
    /// <summary>M7: a move of an IFDEF-guarded implementation entry is REFUSED.</summary>
    [Test] procedure M7_ConditionalRefused;
    /// <summary>M8: IntfMoveIf.pas is byte-identical.</summary>
    [Test] procedure M8_ConditionalUnchanged;
    /// <summary>P1: 5 edits planned for the unuse + interface field shape.</summary>
    [Test] procedure P1_FiveEdits;
    /// <summary>P2: text plan: no edit of the implementation clause.</summary>
    [Test] procedure P2_NoImplEdit;
    /// <summary>P3: --apply: interface uses is Classes, LibA, LibB; implementation ImplU.</summary>
    [Test] procedure P3_ApplyResult;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir;

const
  CRLF = #13#10;

procedure TDLT2c3InterfaceUsesTest.Apply(const pKey, pUnit, pRules: string; const pExtra: array of string);  // dl:ok duplicate-code@eacc -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FWork, pUnit), '--rules', TPath.Combine(FWork, pRules), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

procedure TDLT2c3InterfaceUsesTest.Snap(const pKey, pUnit: string);
begin
  FText:= FText + [pKey + #1 + TCA.Text(TPath.Combine(FWork, pUnit))];
end;

function TDLT2c3InterfaceUsesTest.T(const pKey: string): string;
begin
  Result:= '';
  for var S: string in FText do
    if S.StartsWith(pKey + #1) then
      Exit(S.Substring(Length(pKey) + 1));
end;

function TDLT2c3InterfaceUsesTest.Contains(const pKey, pNeedle: string): Boolean;
begin
  Result:= T(pKey).Contains(pNeedle);
end;

procedure TDLT2c3InterfaceUsesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-intfuses');
  FR:= TCARuns.Create;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\intfuses')) do
    TDLWorkDir.CopyInto(F, FWork);
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  Apply('A', 'IntfForm.pas', 'convert.rules', ['--apply', '--no-backup']);
  Snap('A', 'IntfForm.pas');
  Apply('B', 'ImplForm.pas', 'convert.rules', ['--apply', '--no-backup']);
  Snap('B', 'ImplForm.pas');
  Apply('C', 'IntfFormR.pas', 'convertuse.rules', ['--apply', '--no-backup']);
  Snap('C', 'IntfFormR.pas');
  Apply('D', 'ImplFormR.pas', 'convertuse.rules', ['--apply', '--no-backup']);
  Snap('D', 'ImplFormR.pas');
  Apply('M', 'IntfMove.pas', 'convert.rules', ['--apply', '--no-backup', '--format', 'json']);
  Snap('M', 'IntfMove.pas');
  Apply('M5', 'IntfMoveR.pas', 'convertuse.rules', ['--apply', '--no-backup']);
  Snap('M5', 'IntfMoveR.pas');
  Apply('M6', 'IntfMoveSolo.pas', 'convert.rules', ['--apply', '--no-backup']);
  Snap('M6', 'IntfMoveSolo.pas');
  FHashBefore:= TCA.Hash(TPath.Combine(FWork, 'IntfMoveIf.pas'));
  Apply('M7', 'IntfMoveIf.pas', 'convert.rules', ['--apply', '--no-backup']);
  FHashAfter:= TCA.Hash(TPath.Combine(FWork, 'IntfMoveIf.pas'));
  Apply('P1', 'IntfFormU.pas', 'convertunuse.rules', ['--format', 'json']);
  Apply('P2', 'IntfFormU.pas', 'convertunuse.rules', []);
  Apply('P3', 'IntfFormU.pas', 'convertunuse.rules', ['--apply', '--no-backup']);
  Snap('P3', 'IntfFormU.pas');
end;

procedure TDLT2c3InterfaceUsesTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3InterfaceUsesTest.V_IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3InterfaceUsesTest.A1_Exit0;
begin
  Assert.AreEqual(0, FR.Code('A'), FR.Out('A'));
end;

procedure TDLT2c3InterfaceUsesTest.A2_LibBInInterface;
begin
  Assert.IsTrue(Contains('A', 'interface' + CRLF + CRLF + 'uses' + CRLF + '  Classes, LibA, LibB;' + CRLF), T('A'));
end;

procedure TDLT2c3InterfaceUsesTest.A3_ImplUntouched;
begin
  Assert.IsTrue(Contains('A', 'implementation' + CRLF + CRLF + 'uses' + CRLF + '  ImplU;' + CRLF), T('A'));
end;

procedure TDLT2c3InterfaceUsesTest.A4_FieldRetyped;
begin
  Assert.IsTrue(TCA.Rx(T('A'), 'btnTop: TDstBtn;'), T('A'));
end;

procedure TDLT2c3InterfaceUsesTest.B1_Exit0;
begin
  Assert.AreEqual(0, FR.Code('B'), FR.Out('B'));
end;

procedure TDLT2c3InterfaceUsesTest.B2_LibBInImpl;
begin
  Assert.IsTrue(Contains('B', 'uses' + CRLF + '  ImplU, LibB;' + CRLF), T('B'));
end;

procedure TDLT2c3InterfaceUsesTest.B3_InterfaceUntouched;
begin
  Assert.IsTrue(Contains('B', 'uses' + CRLF + '  Classes, LibA;' + CRLF), T('B'));
end;

procedure TDLT2c3InterfaceUsesTest.C1_Exit0;
begin
  Assert.AreEqual(0, FR.Code('C'), FR.Out('C'));
end;

procedure TDLT2c3InterfaceUsesTest.C2_LibBInInterface;
begin
  Assert.IsTrue(Contains('C', 'interface' + CRLF + CRLF + 'uses' + CRLF + '  Classes, LibA, LibB;' + CRLF), T('C'));
end;

procedure TDLT2c3InterfaceUsesTest.C3_ExtraUInImpl;
begin
  Assert.IsTrue(Contains('C', 'uses' + CRLF + '  ImplU, ExtraU;' + CRLF), T('C'));
end;

procedure TDLT2c3InterfaceUsesTest.C4_LibBOnce;
begin
  Assert.AreEqual(1, TCA.RxCount(T('C'), '\bLibB\b'), T('C'));
end;

procedure TDLT2c3InterfaceUsesTest.D1_Exit0;
begin
  Assert.AreEqual(0, FR.Code('D'), FR.Out('D'));
end;

procedure TDLT2c3InterfaceUsesTest.D2_BothInImpl;
begin
  Assert.IsTrue(Contains('D', 'uses' + CRLF + '  ImplU, ExtraU, LibB;' + CRLF) or
    Contains('D', 'uses' + CRLF + '  ImplU, LibB, ExtraU;' + CRLF), T('D'));
end;

procedure TDLT2c3InterfaceUsesTest.D3_InterfaceUntouched;
begin
  Assert.IsTrue(Contains('D', 'uses' + CRLF + '  Classes, LibA;' + CRLF), T('D'));
end;

procedure TDLT2c3InterfaceUsesTest.M1_Exit0;
begin
  Assert.AreEqual(0, FR.Code('M'), FR.Out('M'));
end;

procedure TDLT2c3InterfaceUsesTest.M2_Moved;
begin
  Assert.IsTrue(Contains('M', 'interface' + CRLF + CRLF + 'uses' + CRLF + '  Classes, LibA, LibB;' + CRLF), T('M'));
end;

procedure TDLT2c3InterfaceUsesTest.M3_RemovedFromImpl;
begin
  Assert.IsTrue(Contains('M', 'implementation' + CRLF + CRLF + 'uses' + CRLF + '  ImplU;' + CRLF) and
    (TCA.RxCount(T('M'), '\bLibB\b') = 1), T('M'));
end;

procedure TDLT2c3InterfaceUsesTest.M4_OneUsesRow;
begin
  Assert.IsNotNull(FR.J('M'), FR.Out('M'));
  Assert.AreEqual(1, TCA.Count(FR.J('M'), 'uses'), FR.Out('M'));
  Assert.AreEqual('moved', TCA.Str(FR.J('M'), 'uses[0].action'), FR.Out('M'));
  Assert.AreEqual('LibB', TCA.Str(FR.J('M'), 'uses[0].unit'), FR.Out('M'));
  Assert.AreEqual('convert', TCA.Str(FR.J('M'), 'uses[0].source'), FR.Out('M'));
end;

procedure TDLT2c3InterfaceUsesTest.M5_MoveWithUse;
begin
  Assert.IsTrue((FR.Code('M5') = 0) and Contains('M5', 'uses' + CRLF + '  Classes, LibA, LibB;' + CRLF) and
    Contains('M5', 'uses' + CRLF + '  ImplU, ExtraU;' + CRLF) and (TCA.RxCount(T('M5'), '\bLibB\b') = 1), FR.Out('M5') + #10 + T('M5'));
end;

procedure TDLT2c3InterfaceUsesTest.M6_SoleEntryClauseGoes;
begin
  Assert.IsTrue((FR.Code('M6') = 0) and Contains('M6', 'uses' + CRLF + '  Classes, LibA, LibB;' + CRLF) and
    not TCA.Rx(T('M6'), '(?s)implementation.*\buses\b'), FR.Out('M6') + #10 + T('M6'));
end;

procedure TDLT2c3InterfaceUsesTest.M7_ConditionalRefused;
begin
  Assert.AreEqual(1, FR.Code('M7'), FR.Out('M7'));
  Assert.IsTrue(TCA.Rx(FR.Out('M7'), '(?m)^REFUSED: IntfMoveIf\.pas: "LibB" sits inside a conditional \(\{\$IF\.\.\.\}\) region of the ' +
    'implementation uses clause -- unit rules not applied to this unit\r?$'), FR.Out('M7'));
end;

procedure TDLT2c3InterfaceUsesTest.M8_ConditionalUnchanged;
begin
  Assert.AreEqual(FHashBefore, FHashAfter, 'IntfMoveIf.pas hash');
end;

procedure TDLT2c3InterfaceUsesTest.P1_FiveEdits;
begin
  Assert.AreEqual(0, FR.Code('P1'), FR.Out('P1'));
  Assert.IsNotNull(FR.J('P1'), FR.Out('P1'));
  Assert.AreEqual('5', TCA.Str(FR.J('P1'), 'edits_count'), FR.Out('P1'));
end;

procedure TDLT2c3InterfaceUsesTest.P2_NoImplEdit;
begin
  Assert.AreEqual(0, FR.Code('P2'), FR.Out('P2'));
  Assert.IsFalse(TCA.Rx(FR.Out('P2'), 'delete lines 15\.\.16'), FR.Out('P2'));
end;

procedure TDLT2c3InterfaceUsesTest.P3_ApplyResult;
begin
  Assert.IsTrue((FR.Code('P3') = 0) and Contains('P3', 'uses' + CRLF + '  Classes, LibA, LibB;' + CRLF) and
    Contains('P3', 'implementation' + CRLF + CRLF + 'uses' + CRLF + '  ImplU;' + CRLF), FR.Out('P3') + #10 + T('P3'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3InterfaceUsesTest);

end.
