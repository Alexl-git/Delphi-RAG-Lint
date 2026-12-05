unit DLT.T2c3.InheritedCollection;

/// <summary>`convert-apply` on a form that inherits from a CONVERTED ancestor and carries a
/// collection property (ParamData): the inherited entries are retyped, the collection item is
/// carried with its member renamed, and a file-scope #migrate renames the child code. With the
/// ancestor NOT converted both entries are skipped and the child .dfm stays byte-identical.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_inherited_collection.ps1 (V, Q1-Q10, C1, C2 = 13
/// checks -> 13 tests, same expectations; fixtures are the repo's
/// tests\autotest\fixtures\inherited_collection, copied flat). Category t2c3.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_inherited_collection.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3InheritedCollectionTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FDfm: string;
    FPas: string;
    FOrigChildDfm: TBytes;
    procedure Go(const pKey: string; const pExtra: array of string);
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>Q1: dry run exits 0 with ok.</summary>
    [Test] procedure Q1_DryRunOk;
    /// <summary>Q2: Q and F retyped (ancestor CvBase, converted).</summary>
    [Test] procedure Q2_QAndFRetyped;
    /// <summary>Q3: one reemit note: collection ParamData carried, 1 item.</summary>
    [Test] procedure Q3_CarriedNote;
    /// <summary>Q4: --apply exits 0.</summary>
    [Test] procedure Q4_ApplyExit0;
    /// <summary>Q5: root header kept.</summary>
    [Test] procedure Q5_RootHeaderKept;
    /// <summary>Q6: inherited Q retyped, keyword kept.</summary>
    [Test] procedure Q6_QRetyped;
    /// <summary>Q7: order-only entry retyped, [5] kept.</summary>
    [Test] procedure Q7_OrderEntryRetyped;
    /// <summary>Q8: ParamData item carried: Name kept, DataType to ParamType.</summary>
    [Test] procedure Q8_ParamDataItem;
    /// <summary>Q9: the child F keeps its own Size = 8.</summary>
    [Test] procedure Q9_FKeepsSize;
    /// <summary>Q10: file-scope #migrate renamed the child code.</summary>
    [Test] procedure Q10_MigrateRenamedCode;
    /// <summary>C1: control, unconverted ancestor: Q and F skipped.</summary>
    [Test] procedure C1_ControlSkipped;
    /// <summary>C2: control: --apply leaves the child .dfm byte-unchanged.</summary>
    [Test] procedure C2_ControlDfmUnchanged;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir;

const
  CRLF = #13#10;

function CountWhere(pRoot: TJSONValue; const pAncestorState, pAction, pUnit: string): Integer;
begin
  Result:= 0;
  var A: TJSONValue:= TCA.Node(pRoot, 'inherited');
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if ((pAncestorState = '') or (TCA.Str(E, 'ancestor_state') = pAncestorState)) and  // dl:ok boolean-expression-complexity@80ba -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
         ((pAction = '') or (TCA.Str(E, 'action') = pAction)) and
         ((pUnit = '') or (TCA.Str(E, 'ancestor_unit') = pUnit)) then
        Inc(Result);
end;

procedure TDLT2c3InheritedCollectionTest.Go(const pKey: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FWork, 'CvChild.pas'), '--rules',
    TPath.Combine(FWork, 'child.rules'), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

procedure TDLT2c3InheritedCollectionTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-inhcoll');
  FR:= TCARuns.Create;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\inherited_collection')) do
    TDLWorkDir.CopyInto(F, FWork);
  FOrigChildDfm:= TFile.ReadAllBytes(TPath.Combine(FWork, 'CvChild.dfm'));
  var Orig: array of TBytes;
  SetLength(Orig, 4);  // dl:ok magic-literal@506e -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  var Names: array of string:= ['CvBase.pas', 'CvBase.dfm', 'CvChild.pas', 'CvChild.dfm'];
  for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
    Orig[I]:= TFile.ReadAllBytes(TPath.Combine(FWork, Names[I]));
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  Go('Q1', ['--format', 'json']);
  Go('Q4', ['--apply', '--no-backup']);
  FDfm:= TCA.Text(TPath.Combine(FWork, 'CvChild.dfm'));
  FPas:= TCA.Text(TPath.Combine(FWork, 'CvChild.pas'));
  // positive control: restore, then make the ancestor NOT converted
  for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
    TFile.WriteAllBytes(TPath.Combine(FWork, Names[I]), Orig[I]);
  TFile.WriteAllText(TPath.Combine(FWork, 'CvBase.pas'),
    TCA.Text(TPath.Combine(FWork, 'CvBase.pas')).Replace('TNewQuery', 'TOldQuery').Replace('TNewField', 'TOldField'), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'CvBase.dfm'),
    TCA.Text(TPath.Combine(FWork, 'CvBase.dfm')).Replace('TNewQuery', 'TOldQuery').Replace('TNewField', 'TOldField'), TEncoding.ASCII);
  FR.Run('index2', ['index', FWork, '--db', FDb], FWork);
  Go('C1', ['--format', 'json']);
  Go('C2', ['--apply', '--no-backup']);
end;

procedure TDLT2c3InheritedCollectionTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3InheritedCollectionTest.V_IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3InheritedCollectionTest.Q1_DryRunOk;
begin
  Assert.AreEqual(0, FR.Code('Q1'), FR.Out('Q1'));
  Assert.IsNotNull(FR.J('Q1'), 'json parses');
  Assert.AreEqual('true', TCA.Str(FR.J('Q1'), 'ok').ToLower, FR.Out('Q1'));
end;

procedure TDLT2c3InheritedCollectionTest.Q2_QAndFRetyped;
begin
  var Conv: string:= TCA.Join(TCA.Pluck(FR.J('Q1'), 'converted', ''), '|');
  Assert.AreEqual(2, CountWhere(FR.J('Q1'), 'converted', 'retyped', 'CvBase'), FR.Out('Q1'));
  Assert.IsTrue(TCA.Rx(Conv, 'Q: inherited TOldQuery -> TNewQuery'), Conv);
  Assert.IsTrue(TCA.Rx(Conv, 'F: inherited TOldField -> TNewField'), Conv);
end;

procedure TDLT2c3InheritedCollectionTest.Q3_CarriedNote;
begin
  var N: Integer:= 0;
  for var S: string in TCA.Pluck(FR.J('Q1'), 'reemit_notes', '') do
    if TCA.Rx(S, '^Q: collection ParamData carried \(1 item') then
      Inc(N);
  Assert.AreEqual(1, N, TCA.Join(TCA.Pluck(FR.J('Q1'), 'reemit_notes', ''), ' | '));
end;

procedure TDLT2c3InheritedCollectionTest.Q4_ApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('Q4'), FR.Out('Q4'));
end;

procedure TDLT2c3InheritedCollectionTest.Q5_RootHeaderKept;
begin
  Assert.IsTrue(FDfm.StartsWith('inherited CvChild: TCvChild' + CRLF), FDfm);
end;

procedure TDLT2c3InheritedCollectionTest.Q6_QRetyped;
begin
  Assert.IsTrue(FDfm.Contains('  inherited Q: TNewQuery' + CRLF), FDfm);
end;

procedure TDLT2c3InheritedCollectionTest.Q7_OrderEntryRetyped;
begin
  Assert.IsTrue(FDfm.Contains('  inherited F: TNewField [5]' + CRLF), FDfm);
end;

procedure TDLT2c3InheritedCollectionTest.Q8_ParamDataItem;
begin
  Assert.IsTrue(TCA.Rx(FDfm, 'ParamData = <\s+item\s+Name = ''A''\s+ParamType = 3\s+end>') and not FDfm.Contains('DataType'), FDfm);
end;

procedure TDLT2c3InheritedCollectionTest.Q9_FKeepsSize;
begin
  Assert.IsTrue(TCA.Rx(FDfm, 'inherited F: TNewField \[5\]\s+Size = 8\s+end'), FDfm);
end;

procedure TDLT2c3InheritedCollectionTest.Q10_MigrateRenamedCode;
begin
  Assert.IsTrue(FPas.Contains('  C: TScreenCursorNew;') and FPas.Contains('  C:= scnWait;') and
    not TCA.Rx(FPas, '\bTScreenCursorOld\b|\bscoWait\b'), FPas);
end;

procedure TDLT2c3InheritedCollectionTest.C1_ControlSkipped;
begin
  Assert.AreEqual(2, CountWhere(FR.J('C1'), 'unconverted', 'skipped', ''), FR.Out('C1'));
  Assert.AreEqual(0, CountWhere(FR.J('C1'), '', 'retyped', ''), FR.Out('C1'));
end;

procedure TDLT2c3InheritedCollectionTest.C2_ControlDfmUnchanged;
begin
  var Cur: TBytes:= TFile.ReadAllBytes(TPath.Combine(FWork, 'CvChild.dfm'));
  Assert.AreEqual(Length(FOrigChildDfm), Length(Cur), 'child .dfm length');
  Assert.IsTrue(CompareMem(@Cur[0], @FOrigChildDfm[0], Length(Cur)), TCA.Text(TPath.Combine(FWork, 'CvChild.dfm')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3InheritedCollectionTest);

end.
