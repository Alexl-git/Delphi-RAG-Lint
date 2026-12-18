unit DLT.T2c3.InheritedInst;

/// <summary>`convert-apply` and `inherited` / `inline` instances (C8 N1, N3, N5): the unit is not
/// refused, its own instances convert, each inherited instance of a From type is skipped and
/// reported (inherited[], warnings, items[]) with its declaring ancestor and ancestor state
/// (unconverted, converted, outside, mismatched); --only, access sites, case variants, nearest
/// declarer, re-parenting, missing / binary ancestor .dfm and the #unuse R26 guard are pinned.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_inherited.ps1 (V, A1-A12 + A3b, B1-B5, C1-C3, D1,
/// E0, E1, H1-H4, G1-G3, I1, J1, K1, L1, L2, M1, F1, LOAD1 = 53 checks -> 53 tests, same expectations, the
/// scenarios run in the old runner's order on one staged folder; fixtures areas\t2c3\fixtures\inherited).
/// LOAD1 builds lib\DfmLoadCheck.dpr once with dcc64 (TC4Fx.CheckerExe) and runs it over the two written .dfm files. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_inherited.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@6f2f, high-response@6f2f -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3InheritedTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FInfo: string;
    FLnA: Integer;
    FLnN: Integer;
    FLnF: Integer;
    FPas: string;
    FDfmAfter: string;
    FAcc: string;
    FTouch0: string;
    FTouch1: string;
    FHashBefore: string;
    FHashAfter: string;
    FHashOut0: string;
    FHashOut1: string;
    procedure Go(const pKey, pUnit, pRules: string; const pExtra: array of string);
    function P(const pName: string): string;
    function LineOf(const pFile, pNeedle: string): Integer;
    function Inh(const pKey, pName: string): Integer;
    function Entry(const pKey, pName: string): TObject;
    function Touch(const pFile: string): string;
    function Field(const pKey, pName, pMember: string): string;
    function First(const pKey, pMember: string): string;
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>A1: ChildForm is not refused: exit 0, ok, refused false.</summary>
    [Test] procedure A1_NotRefused;
    /// <summary>A2: inherited[] holds exactly btnA, btnN, fbtn.</summary>
    [Test] procedure A2_ThreeInherited;
    /// <summary>A3: each inherited[] object has exactly the seven keys.</summary>
    [Test] procedure A3_Keys;
    /// <summary>A3b: every unconverted entry has action skipped.</summary>
    [Test] procedure A3b_AllSkipped;
    /// <summary>A4: btnA declared TWO levels up in BaseForm, unconverted.</summary>
    [Test] procedure A4_BtnA;
    /// <summary>A5: nested inherited btnN resolves to BaseForm.</summary>
    [Test] procedure A5_BtnN;
    /// <summary>A6: inline frame child fbtn resolves through the frame class.</summary>
    [Test] procedure A6_Fbtn;
    /// <summary>A7: the unit's OWN instance btnOwn is converted, and only it.</summary>
    [Test] procedure A7_OwnConverted;
    /// <summary>A8: component_part is applied.</summary>
    [Test] procedure A8_ComponentPart;
    /// <summary>A9: warnings[] carries one line-N warning per inherited instance.</summary>
    [Test] procedure A9_Warnings;
    /// <summary>A10: items[] mirrors them as inherited-instance-skipped.</summary>
    [Test] procedure A10_Items;
    /// <summary>A11: items.length equals the sum of the six arrays.</summary>
    [Test] procedure A11_ItemsSum;
    /// <summary>A12: text mode: exit 0, no REFUSED line, a line-N warning naming btnA.</summary>
    [Test] procedure A12_TextMode;
    /// <summary>B1: --apply exits 0.</summary>
    [Test] procedure B1_ApplyExit0;
    /// <summary>B2: btnOwn retyped to TDstB, LibB added.</summary>
    [Test] procedure B2_PasRetyped;
    /// <summary>B3: the .dfm now opens object btnOwn: TDstB.</summary>
    [Test] procedure B3_DfmRetyped;
    /// <summary>B4: the three inherited headers are untouched.</summary>
    [Test] procedure B4_HeadersUntouched;
    /// <summary>B5: the inherited blocks' property lines are unchanged.</summary>
    [Test] procedure B5_PropsUnchanged;
    /// <summary>C1: ConvChild: exit 0, ok, cbtn converted.</summary>
    [Test] procedure C1_ConvChild;
    /// <summary>C2: component_part is applied.</summary>
    [Test] procedure C2_ComponentPart;
    /// <summary>C3: cbtn: ancestor ConvBase, converted, retyped.</summary>
    [Test] procedure C3_Cbtn;
    /// <summary>D1: OutChild: xbtn outside, empty ancestor_unit, skipped.</summary>
    [Test] procedure D1_Outside;
    /// <summary>E0: #unuse LibA with an inherited TSrcA left: LibA KEPT, not refused.</summary>
    [Test] procedure E0_UnuseKept;
    /// <summary>E1: --no-reconcile-uses: refused with the R26 text, file untouched.</summary>
    [Test] procedure E1_UnuseRefused;
    /// <summary>H4: --only accOwn excludes the inherited instance.</summary>
    [Test] procedure H4_OnlyOwn;
    /// <summary>G1: --apply on AccForm exits 0.</summary>
    [Test] procedure G1_AccApplyExit0;
    /// <summary>G2: the converted own instance's access site IS rewritten.</summary>
    [Test] procedure G2_OwnSiteRewritten;
    /// <summary>G3: the Touch body is byte-identical apart from the own instance's line.</summary>
    [Test] procedure G3_TouchUnchanged;
    /// <summary>H1: --only btnA: exit 0, ok, nothing converted, no edits.</summary>
    [Test] procedure H1_OnlyInherited;
    /// <summary>H2: --only btnA: inherited[] reports btnA alone.</summary>
    [Test] procedure H2_OnlyInheritedReport;
    /// <summary>H3: the dry run wrote nothing.</summary>
    [Test] procedure H3_DryRunWroteNothing;
    /// <summary>I1: case variants resolve to BaseForm, unconverted.</summary>
    [Test] procedure I1_CaseVariants;
    /// <summary>J1: the NEAREST declarer wins.</summary>
    [Test] procedure J1_NearestWins;
    /// <summary>K1: re-parented child still resolves through the root class.</summary>
    [Test] procedure K1_Reparented;
    /// <summary>L1: an ancestor with no .dfm stops the walk.</summary>
    [Test] procedure L1_NoDfm;
    /// <summary>L2: a binary ancestor .dfm stops the walk.</summary>
    [Test] procedure L2_BinaryDfm;
    /// <summary>M1: a declaring object of a third type is mismatched.</summary>
    [Test] procedure M1_Mismatched;
    /// <summary>F1: info --json: capabilities.inherited_instances is the JSON literal true.</summary>
    [Test] procedure F1_Capability;
    /// <summary>LOAD1: every .dfm --apply wrote loads through Delphis own reader.</summary>
    [Test] procedure LOAD1_DfmsLoad;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common;

const
  SET_NAME = 'inherited';
  CRLF = #13#10;
  KEYS_WANTED = 'name,type,line,ancestor_unit,ancestor_state,reason,action';
  R26_REASON = '#unuse LibA would leave 1 unconverted instance(s) of TSrcA -- unit not changed';

function TDLT2c3InheritedTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLT2c3InheritedTest.Go(const pKey, pUnit, pRules: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', P(pUnit), '--rules', P(pRules), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

function TDLT2c3InheritedTest.LineOf(const pFile, pNeedle: string): Integer;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(P(pFile));
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Trim = pNeedle then
      Exit(I + 1);
  Result:= -1;
end;

function TDLT2c3InheritedTest.Inh(const pKey, pName: string): Integer;
begin
  Result:= 0;
  var A: TJSONValue:= TCA.Node(FR.J(pKey), 'inherited');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if (pName = '') or (TCA.Str(E, 'name') = pName) then
        Inc(Result);
end;

function TDLT2c3InheritedTest.Entry(const pKey, pName: string): TObject;
begin
  Result:= TCA.Find(FR.J(pKey), 'inherited', 'name', pName);
end;

function TDLT2c3InheritedTest.Field(const pKey, pName, pMember: string): string;
begin
  Result:= TCA.Str(TCA.Find(FR.J(pKey), 'inherited', 'name', pName), pMember);
end;

function TDLT2c3InheritedTest.First(const pKey, pMember: string): string;
begin
  Result:= TCA.Str(FR.J(pKey), 'inherited[0].' + pMember);
end;

function TDLT2c3InheritedTest.Touch(const pFile: string): string;
begin
  Result:= '<no Touch>';
  var Ls: TArray<string>:= TFile.ReadAllLines(P(pFile));
  var A: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I] = 'procedure TAccForm.Touch;' then
    begin
      A:= I;
      Break;
    end;
  if A < 0 then
    Exit;
  var B: Integer:= A;
  while (B < Length(Ls)) and (Ls[B] <> 'end;') do
    Inc(B);
  Result:= '';
  for var I: Integer:= A to Min(B, High(Ls)) do
    Result:= Result + (if TCA.Rx(Ls[I], '\baccOwn\.') then '<own>' else Ls[I]) + CRLF;
end;

procedure TDLT2c3InheritedTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-inherited');
  FR:= TCARuns.Create;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas\t2c3\fixtures\' + SET_NAME), '*.txt') do
    TDLWorkDir.WriteAsciiCrlf(P(TPath.GetFileNameWithoutExtension(F)), TFile.ReadAllText(F, TEncoding.ASCII));
  TFile.WriteAllBytes(P('BinMid.dfm'), [$54, $50, $46, $30, $07, $54, $42, $69, $6E, $4D, $69, $64, $00, $00]);  // dl:ok magic-literal@6627 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  FDb:= P('fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  FLnA:= LineOf('ChildForm.dfm', 'inherited btnA: TSrcA');
  FLnN:= LineOf('ChildForm.dfm', 'inherited btnN: TSrcA');
  FLnF:= LineOf('ChildForm.dfm', 'inherited fbtn: TSrcA');
  Go('A', 'ChildForm.pas', 'plain.rules', ['--format', 'json']);
  Go('A12', 'ChildForm.pas', 'plain.rules', []);
  Go('B', 'ChildForm.pas', 'plain.rules', ['--apply', '--no-backup']);
  FPas:= TCA.Text(P('ChildForm.pas'));
  FDfmAfter:= TCA.Text(P('ChildForm.dfm'));
  Go('C', 'ConvChild.pas', 'plain.rules', ['--format', 'json']);
  Go('D', 'OutChild.pas', 'plain.rules', ['--format', 'json']);
  FHashOut0:= TCA.Hash(P('OutChild.pas'));
  Go('E0', 'OutChild.pas', 'unuse.rules', ['--format', 'json']);
  Go('E1', 'OutChild.pas', 'unuse.rules', ['--apply', '--no-backup', '--no-reconcile-uses', '--format', 'json']);
  FHashOut1:= TCA.Hash(P('OutChild.pas'));
  Go('H4', 'AccForm.pas', 'rename.rules', ['--only', 'accOwn', '--format', 'json']);
  FTouch0:= Touch('AccForm.pas');
  Go('G', 'AccForm.pas', 'rename.rules', ['--apply', '--no-backup']);
  FAcc:= TCA.Text(P('AccForm.pas'));
  FTouch1:= Touch('AccForm.pas');
  FHashBefore:= TCA.Hash(P('ChildForm.pas'));
  Go('H1', 'ChildForm.pas', 'plain.rules', ['--only', 'btnA', '--format', 'json']);
  FHashAfter:= TCA.Hash(P('ChildForm.pas'));
  Go('I1', 'CaseForm.pas', 'plain.rules', ['--format', 'json']);
  Go('J1', 'Dup2Child.pas', 'plain.rules', ['--format', 'json']);
  Go('K1', 'EForm.pas', 'plain.rules', ['--format', 'json']);
  Go('L1', 'NoDfmChild.pas', 'plain.rules', ['--format', 'json']);
  Go('L2', 'BinChild.pas', 'plain.rules', ['--format', 'json']);
  Go('M1', 'MisChild.pas', 'plain.rules', ['--format', 'json']);
  FInfo:= TCA.Run(['info', '--json'], FWork).StdOut;
end;

procedure TDLT2c3InheritedTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3InheritedTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3InheritedTest.A1_NotRefused;
begin
  Assert.AreEqual(0, FR.Code('A'), FR.Out('A'));
  Assert.IsNotNull(FR.J('A'), FR.Out('A'));
  Assert.AreEqual('true', TCA.Str(FR.J('A'), 'ok'), FR.Out('A'));
  Assert.AreEqual('false', TCA.Str(FR.J('A'), 'refused'), FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A2_ThreeInherited;
begin
  Assert.IsTrue((Inh('A', '') = 3) and (Inh('A', 'btnA') = 1) and (Inh('A', 'btnN') = 1) and (Inh('A', 'fbtn') = 1), FR.Out('A'));  // dl:ok magic-literal@a925 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3InheritedTest.A3_Keys;
begin
  var Keys: string:= '';
  var O: TJSONValue:= TCA.Node(FR.J('A'), 'inherited[0]');
  if O is TJSONObject then
    for var Pair: TJSONPair in TJSONObject(O) do
      Keys:= Keys + (if Keys = '' then '' else ',') + Pair.JsonString.Value;
  Assert.AreEqual(KEYS_WANTED, Keys, 'inherited[0] keys');
end;

procedure TDLT2c3InheritedTest.A3b_AllSkipped;
begin
  Assert.IsNotNull(FR.J('A'), FR.Out('A'));
  var Bad: Integer:= 0;
  for var A: string in TCA.Pluck(FR.J('A'), 'inherited', 'action') do
    if A <> 'skipped' then
      Inc(Bad);
  Assert.AreEqual(0, Bad, FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A4_BtnA;
begin
  Assert.IsTrue((Inh('A', 'btnA') = 1) and (Field('A', 'btnA', 'type') = 'TSrcA') and (Field('A', 'btnA', 'line') = FLnA.ToString) and  // dl:ok boolean-expression-complexity@6a24 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    (Field('A', 'btnA', 'ancestor_unit') = 'BaseForm') and (Field('A', 'btnA', 'ancestor_state') = 'unconverted') and
    TCA.Rx(Field('A', 'btnA', 'reason'), 'BaseForm'), FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A5_BtnN;
begin
  Assert.IsTrue((Inh('A', 'btnN') = 1) and (Field('A', 'btnN', 'line') = FLnN.ToString) and (Field('A', 'btnN', 'ancestor_unit') = 'BaseForm') and
    (Field('A', 'btnN', 'ancestor_state') = 'unconverted'), FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A6_Fbtn;
begin
  Assert.IsTrue((Inh('A', 'fbtn') = 1) and (Field('A', 'fbtn', 'line') = FLnF.ToString) and (Field('A', 'fbtn', 'ancestor_unit') = 'MyFrame') and
    (Field('A', 'fbtn', 'ancestor_state') = 'unconverted'), FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A7_OwnConverted;
begin
  Assert.AreEqual(1, TCA.Count(FR.J('A'), 'converted'), FR.Out('A'));
  Assert.IsTrue(TCA.Rx(TCA.Join(TCA.Pluck(FR.J('A'), 'converted', ''), ' '), 'btnOwn'), FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A8_ComponentPart;
begin
  Assert.AreEqual('applied', TCA.Str(FR.J('A'), 'component_part'), FR.Out('A'));
end;

procedure TDLT2c3InheritedTest.A9_Warnings;
begin
  var N: Integer:= 0;
  var OnA: Integer:= 0;
  for var W: string in TCA.Pluck(FR.J('A'), 'warnings', '') do
    if TCA.Rx(W, '^line \d+: warning: ') and TCA.Rx(W, 'inherited') then
    begin
      Inc(N);
      if TCA.Rx(W, '^line ' + FLnA.ToString + ': warning: .*btnA') then
        Inc(OnA);
    end;
  Assert.IsTrue((N = 3) and (OnA = 1), TCA.Join(TCA.Pluck(FR.J('A'), 'warnings', ''), ' | '));  // dl:ok magic-literal@eb38 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3InheritedTest.A10_Items;
begin
  var N: Integer:= 0;
  var BadField: Integer:= 0;
  var Fb: Integer:= 0;
  var A: TJSONValue:= TCA.Node(FR.J('A'), 'items');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if TCA.Str(E, 'kind') = 'inherited-instance-skipped' then
      begin
        Inc(N);
        if TCA.Str(E, 'field') <> 'warnings' then
          Inc(BadField);
        if TCA.Str(E, 'instance') = 'fbtn' then
          Inc(Fb);
      end;
  Assert.IsTrue((N = 3) and (BadField = 0) and (Fb = 1), FR.Out('A'));  // dl:ok magic-literal@b846 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3InheritedTest.A11_ItemsSum;
begin
  var J: TJSONValue:= FR.J('A');
  Assert.IsNotNull(J, FR.Out('A'));
  var Sum: Integer:= TCA.Count(J, 'converted') + TCA.Count(J, 'access_sites') + TCA.Count(J, 'creator_sites') + TCA.Count(J, 'todos') +
    TCA.Count(J, 'reemit_notes') + TCA.Count(J, 'warnings');
  Assert.AreEqual(Sum, TCA.Count(J, 'items'), 'items vs sum of the six arrays');
end;

procedure TDLT2c3InheritedTest.A12_TextMode;
begin
  Assert.IsTrue((FR.Code('A12') = 0) and not TCA.Rx(FR.Out('A12'), '(?m)^REFUSED') and
    TCA.Rx(FR.Out('A12'), '(?m)^\s*line ' + FLnA.ToString + ': warning: .*btnA'), FR.Out('A12'));
end;

procedure TDLT2c3InheritedTest.B1_ApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('B'), FR.Out('B'));
end;

procedure TDLT2c3InheritedTest.B2_PasRetyped;
begin
  Assert.IsTrue(TCA.Rx(FPas, 'btnOwn: TDstB;') and TCA.Rx(FPas, 'LibB'), FPas);
end;

procedure TDLT2c3InheritedTest.B3_DfmRetyped;
begin
  Assert.IsTrue(TCA.Rx(FDfmAfter, 'object btnOwn: TDstB'), FDfmAfter);
end;

procedure TDLT2c3InheritedTest.B4_HeadersUntouched;
begin
  Assert.IsTrue(TCA.Rx(FDfmAfter, 'inherited btnA: TSrcA') and TCA.Rx(FDfmAfter, 'inherited btnN: TSrcA') and TCA.Rx(FDfmAfter, 'inherited fbtn: TSrcA'), FDfmAfter);
end;

procedure TDLT2c3InheritedTest.B5_PropsUnchanged;
begin
  Assert.IsTrue(TCA.Rx(FDfmAfter, 'Caption = ''child''') and TCA.Rx(FDfmAfter, 'Caption = ''n2''') and TCA.Rx(FDfmAfter, 'Caption = ''f2'''), FDfmAfter);
end;

procedure TDLT2c3InheritedTest.C1_ConvChild;
begin
  Assert.AreEqual(0, FR.Code('C'), FR.Out('C'));
  Assert.IsNotNull(FR.J('C'), FR.Out('C'));
  Assert.AreEqual('true', TCA.Str(FR.J('C'), 'ok'), FR.Out('C'));
  Assert.AreEqual(1, TCA.Count(FR.J('C'), 'converted'), FR.Out('C'));
  Assert.IsTrue(StrToIntDef(TCA.Str(FR.J('C'), 'edits_count'), 0) > 0, FR.Out('C'));
end;

procedure TDLT2c3InheritedTest.C2_ComponentPart;
begin
  Assert.AreEqual('applied', TCA.Str(FR.J('C'), 'component_part'), FR.Out('C'));
end;

procedure TDLT2c3InheritedTest.C3_Cbtn;
begin
  Assert.IsTrue((Inh('C', 'cbtn') = 1) and (Field('C', 'cbtn', 'ancestor_unit') = 'ConvBase') and (Field('C', 'cbtn', 'ancestor_state') = 'converted') and
    (Field('C', 'cbtn', 'action') = 'retyped') and TCA.Rx(Field('C', 'cbtn', 'reason'), 'retyped to TDstB'), FR.Out('C'));
end;

procedure TDLT2c3InheritedTest.D1_Outside;
begin
  Assert.IsTrue((FR.Code('D') = 0) and (Inh('D', 'xbtn') = 1) and (Field('D', 'xbtn', 'ancestor_state') = 'outside') and
    (Field('D', 'xbtn', 'ancestor_unit') = '') and (Field('D', 'xbtn', 'action') = 'skipped'), FR.Out('D'));
end;

procedure TDLT2c3InheritedTest.E0_UnuseKept;
begin
  var Kept: Integer:= 0;
  var A: TJSONValue:= TCA.Node(FR.J('E0'), 'uses');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if (TCA.Str(E, 'action') = 'kept') and (TCA.Str(E, 'unit') = 'LibA') then
        Inc(Kept);
  Assert.IsTrue((FR.Code('E0') = 0) and (FR.J('E0') <> nil) and (TCA.Str(FR.J('E0'), 'refused') <> 'true') and (Kept = 1), FR.Out('E0'));
end;

procedure TDLT2c3InheritedTest.E1_UnuseRefused;
begin
  Assert.IsTrue((FR.Code('E1') = 1) and (FR.J('E1') <> nil) and (TCA.Str(FR.J('E1'), 'refused') = 'true') and  // dl:ok boolean-expression-complexity@3a00 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    (TCA.Str(FR.J('E1'), 'reason') = R26_REASON) and (FHashOut0 = FHashOut1) and (Inh('E1', '') = 1), FR.Out('E1'));
end;

procedure TDLT2c3InheritedTest.H4_OnlyOwn;
begin
  Assert.IsTrue((FR.Code('H4') = 0) and (FR.J('H4') <> nil) and (TCA.Str(FR.J('H4'), 'ok') = 'true') and (TCA.Count(FR.J('H4'), 'converted') = 1) and  // dl:ok boolean-expression-complexity@9903 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    TCA.Rx(TCA.Join(TCA.Pluck(FR.J('H4'), 'converted', ''), ' '), 'accOwn') and (Inh('H4', '') = 0), FR.Out('H4'));
  var N: Integer:= 0;
  for var K: string in TCA.Pluck(FR.J('H4'), 'items', 'kind') do
    if K = 'inherited-instance-skipped' then
      Inc(N);
  Assert.AreEqual(0, N, 'inherited-instance-skipped items');
end;

procedure TDLT2c3InheritedTest.G1_AccApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('G'), FR.Out('G'));
end;

procedure TDLT2c3InheritedTest.G2_OwnSiteRewritten;
begin
  Assert.IsTrue(TCA.Rx(FAcc, 'accOwn\.Title := ''y'';') and not TCA.Rx(FAcc, 'accOwn\.Caption'), FAcc);
end;

procedure TDLT2c3InheritedTest.G3_TouchUnchanged;
begin
  Assert.IsTrue((FTouch0 <> '<no Touch>') and (FTouch1 = FTouch0), FAcc);
end;

procedure TDLT2c3InheritedTest.H1_OnlyInherited;
begin
  Assert.IsTrue((FR.Code('H1') = 0) and (FR.J('H1') <> nil) and (TCA.Str(FR.J('H1'), 'ok') = 'true') and (TCA.Count(FR.J('H1'), 'converted') = 0) and
    (TCA.Str(FR.J('H1'), 'edits_count') = '0'), FR.Out('H1'));
end;

procedure TDLT2c3InheritedTest.H2_OnlyInheritedReport;
begin
  Assert.IsTrue((Inh('H1', '') = 1) and (First('H1', 'name') = 'btnA'), FR.Out('H1'));
end;

procedure TDLT2c3InheritedTest.H3_DryRunWroteNothing;
begin
  Assert.AreEqual(FHashBefore, FHashAfter, 'ChildForm.pas hash');
end;

procedure TDLT2c3InheritedTest.I1_CaseVariants;
begin
  Assert.IsTrue((FR.Code('I1') = 0) and (Inh('I1', '') = 1) and (First('I1', 'name') = 'BTNA') and (First('I1', 'type') = 'tsrca') and  // dl:ok boolean-expression-complexity@eed4 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    (First('I1', 'ancestor_unit') = 'BaseForm') and (First('I1', 'ancestor_state') = 'unconverted'), FR.Out('I1'));
end;

procedure TDLT2c3InheritedTest.J1_NearestWins;
begin
  Assert.IsTrue((Inh('J1', '') = 1) and (First('J1', 'ancestor_unit') = 'Dup2Mid') and (First('J1', 'ancestor_state') = 'unconverted'), FR.Out('J1'));
end;

procedure TDLT2c3InheritedTest.K1_Reparented;
begin
  Assert.IsTrue((FR.Code('K1') = 0) and (Inh('K1', '') = 1) and (First('K1', 'ancestor_unit') = 'BaseForm') and (First('K1', 'ancestor_state') = 'unconverted'), FR.Out('K1'));
end;

procedure TDLT2c3InheritedTest.L1_NoDfm;
begin
  Assert.IsTrue((Inh('L1', '') = 1) and (First('L1', 'ancestor_state') = 'outside') and (First('L1', 'ancestor_unit') = '') and
    TCA.Rx(First('L1', 'reason'), 'NoDfmMid\.dfm') and TCA.Rx(First('L1', 'reason'), 'missing'), FR.Out('L1'));
end;

procedure TDLT2c3InheritedTest.L2_BinaryDfm;
begin
  Assert.IsTrue((Inh('L2', '') = 1) and (First('L2', 'ancestor_state') = 'outside') and (First('L2', 'ancestor_unit') = '') and
    TCA.Rx(First('L2', 'reason'), 'BinMid\.dfm') and TCA.Rx(First('L2', 'reason'), 'binary'), FR.Out('L2'));
end;

procedure TDLT2c3InheritedTest.M1_Mismatched;
begin
  Assert.IsTrue((FR.Code('M1') = 0) and (Inh('M1', '') = 1) and (First('M1', 'ancestor_state') = 'mismatched') and (First('M1', 'ancestor_unit') = 'MisBase') and  // dl:ok boolean-expression-complexity@8ad0 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    (First('M1', 'action') = 'skipped') and TCA.Rx(First('M1', 'reason'), 'TBox'), FR.Out('M1'));
end;

procedure TDLT2c3InheritedTest.F1_Capability;
begin
  var J: TJSONValue:= TCA.Json(FInfo);
  try
    Assert.IsNotNull(J, FInfo);
    Assert.IsTrue(TCA.Node(J, 'capabilities.inherited_instances') is TJSONTrue, FInfo);
  finally
    J.Free;
  end;
end;

procedure TDLT2c3InheritedTest.LOAD1_DfmsLoad;
begin
  var Fails: TArray<string>:= TC4Fx.CheckerRun(TC4Fx.CheckerExe('DfmLoadCheck', 'System'), [P('ChildForm.dfm'), P('AccForm.dfm')]);
  var Bad: string:= '';
  for var L: string in Fails do
    if L.StartsWith('FAIL ') then
      Bad:= Bad + L + ' | ';
  Assert.AreEqual('', Bad, 'a written .dfm does not load');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3InheritedTest);

end.
