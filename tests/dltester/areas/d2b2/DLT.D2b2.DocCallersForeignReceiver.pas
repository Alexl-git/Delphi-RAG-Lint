unit DLT.D2b2.DocCallersForeignReceiver;

/// <summary>The "Called from:" fact does not claim an unresolved call whose receiver has a known unrelated declared type (run_doc_callers_foreign_receiver.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_callers_foreign_receiver.ps1 (20 checks -> 20 tests). Category d2b2.
/// C14: positive controls (resolved / descendant / unknown type kept), foreign receivers skipped with ONE
/// stderr summary line, keep paths on unbound calls, and doc-drift agrees with the writer.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Foreign-receiver filter of the doc-facts Called-from bucket.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocCallersForeignReceiverTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FC1: string;
    FC1Err: string;
    FC2: string;
    FC2Err: string;
    FC3: string;
    FEdgeCount: Integer;
    FBoundOwners: string;
    FDriftCount: Integer;
    FSkipLines: TArray<string>;
  public
    /// <summary>Stages the fixture and runs every engine call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>no list is capped (shape check).</summary>
    [Test] procedure NoListCapped;
    /// <summary>DoClear (FSet: TWorkingSet, resolved) listed.</summary>
    [Test] procedure DoClearListed;
    /// <summary>DoClearSpecial (descendant) listed.</summary>
    [Test] procedure DoClearSpecialListed;
    /// <summary>TBox&lt;T&gt;.Run (FItem: T, type unknown) listed.</summary>
    [Test] procedure BoxRunListed;
    /// <summary>UnitPopup (field: TListView) not listed.</summary>
    [Test] procedure UnitPopupNotListed;
    /// <summary>LocalPopup (local: TListView) not listed.</summary>
    [Test] procedure LocalPopupNotListed;
    /// <summary>ParamPopup (param: TListView) not listed.</summary>
    [Test] procedure ParamPopupNotListed;
    /// <summary>OtherPopup (field: TOtherThing) not listed.</summary>
    [Test] procedure OtherPopupNotListed;
    /// <summary>skipped edge reported on stderr, naming caller and type.</summary>
    [Test] procedure SkippedEdgeOnStderr;
    /// <summary>skipped project-class edge reported on stderr.</summary>
    [Test] procedure SkippedProjectClassOnStderr;
    /// <summary>two skipped edges give exactly one stderr summary line.</summary>
    [Test] procedure OneSummaryLine;
    /// <summary>the summary line counts both edges and names both callers.</summary>
    [Test] procedure SummaryCountsBoth;
    /// <summary>exactly one Recompute call is resolver-bound.</summary>
    [Test] procedure OneRecomputeBound;
    /// <summary>the bound one is DescNested.Inner.</summary>
    [Test] procedure BoundIsDescNestedInner;
    /// <summary>DescNested.Inner (outer local, descendant) listed.</summary>
    [Test] procedure DescNestedListed;
    /// <summary>IntfCall (interface receiver) listed.</summary>
    [Test] procedure IntfCallListed;
    /// <summary>AncestorCall (owner names the ancestor) listed.</summary>
    [Test] procedure AncestorCallListed;
    /// <summary>ViewCall (FView: TListView) not listed (gate live).</summary>
    [Test] procedure ViewCallNotListed;
    /// <summary>doc-drift clean after document --apply.</summary>
    [Test] procedure DocDriftClean;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  WORKING_SET = 'unit WorkingSet;'#10'interface'#10'type'#10'  /// <summary>A working set.</summary>'#10 +
    '  TWorkingSet = class'#10'  public'#10'    /// <summary>Clears the selection.</summary>'#10 +
    '    procedure ClearSelection;'#10'    /// <summary>Resets everything.</summary>'#10'    procedure ResetAll;'#10 +
    '  end;'#10'  /// <summary>Something else, in the project.</summary>'#10'  TOtherThing = class'#10'  end;'#10 +
    'implementation'#10'procedure TWorkingSet.ClearSelection;'#10'begin'#10'end;'#10 +
    'procedure TWorkingSet.ResetAll;'#10'begin'#10'end;'#10'end.'#10;
  MAIN_FORM = 'unit MainForm;'#10'interface'#10'uses'#10'  Vcl.ComCtrls, WorkingSet;'#10'type'#10 +
    '  TSpecialSet = class(TWorkingSet)'#10'  end;'#10'  TBox<T> = class'#10'  private'#10'    FItem: T;'#10 +
    '  public'#10'    procedure Run;'#10'  end;'#10'  TMainForm = class'#10'  private'#10 +
    '    FUnitList: TListView;'#10'    FSet: TWorkingSet;'#10'    FSpecial: TSpecialSet;'#10 +
    '    FOther: TOtherThing;'#10'  public'#10'    procedure UnitPopup;'#10'    procedure LocalPopup;'#10 +
    '    procedure ParamPopup(AList: TListView);'#10'    procedure OtherPopup;'#10'    procedure DoClear;'#10 +
    '    procedure DoClearSpecial;'#10'  end;'#10'implementation'#10'procedure TBox<T>.Run;'#10'begin'#10 +
    '  FItem.ClearSelection;'#10'end;'#10'procedure TMainForm.UnitPopup;'#10'begin'#10 +
    '  FUnitList.ClearSelection;'#10'end;'#10'procedure TMainForm.LocalPopup;'#10'var'#10'  LView: TListView;'#10 +
    'begin'#10'  LView := FUnitList;'#10'  LView.ClearSelection;'#10'end;'#10 +
    'procedure TMainForm.ParamPopup(AList: TListView);'#10'begin'#10'  AList.ResetAll;'#10'end;'#10 +
    'procedure TMainForm.OtherPopup;'#10'begin'#10'  FOther.ResetAll;'#10'end;'#10 +
    'procedure TMainForm.DoClear;'#10'begin'#10'  FSet.ClearSelection;'#10'end;'#10 +
    'procedure TMainForm.DoClearSpecial;'#10'begin'#10'  FSpecial.ResetAll;'#10'end;'#10'end.'#10;
  SETS2 = 'unit Sets2;'#10'interface'#10'uses'#10'  Vcl.ComCtrls;'#10'type'#10 +
    '  /// <summary>A set whose ancestor lives in a library.</summary>'#10'  TAncSet = class(TCustomListView)'#10 +
    '  public'#10'    /// <summary>Recomputes.</summary>'#10'    procedure Recompute;'#10'  end;'#10 +
    '  /// <summary>A descendant.</summary>'#10'  TAncKid = class(TAncSet)'#10'  end;'#10 +
    '  /// <summary>An interface that does not declare Recompute.</summary>'#10'  IOtherIntf = interface'#10 +
    '    [''{6C0F2A51-1A55-4E0B-9C2E-1F6B0D7A3E10}'']'#10'    procedure Other;'#10'  end;'#10 +
    'implementation'#10'procedure TAncSet.Recompute;'#10'begin'#10'end;'#10'end.'#10;
  CALLERS2 = 'unit Callers2;'#10'interface'#10'uses'#10'  Vcl.ComCtrls, Sets2;'#10'type'#10'  TCaller2 = class'#10 +
    '  private'#10'    FBase: TCustomListView;'#10'    FIntf: IOtherIntf;'#10'    FView: TListView;'#10 +
    '  public'#10'    procedure DescNested;'#10'    procedure IntfCall;'#10'    procedure AncestorCall;'#10 +
    '    procedure ViewCall;'#10'  end;'#10'implementation'#10'procedure TCaller2.DescNested;'#10'var'#10 +
    '  N: TAncKid;'#10'  procedure Inner;'#10'  begin'#10'    N.Recompute;'#10'  end;'#10'begin'#10'  N := nil;'#10 +
    '  Inner;'#10'end;'#10'procedure TCaller2.IntfCall;'#10'begin'#10'  FIntf.Recompute;'#10'end;'#10 +
    'procedure TCaller2.AncestorCall;'#10'begin'#10'  FBase.Recompute;'#10'end;'#10 +
    'procedure TCaller2.ViewCall;'#10'begin'#10'  FView.Recompute;'#10'end;'#10'end.'#10;

procedure TDLD2b2DocCallersForeignReceiverTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2foreign', Src);
  var Db: string:= FWork + '\foreign.sqlite';
  TD1.Put(Src + '\WorkingSet.pas', WORKING_SET);
  TD1.Put(Src + '\MainForm.pas', MAIN_FORM);
  TD1.Put(Src + '\Sets2.pas', SETS2);
  TD1.Put(Src + '\Callers2.pas', CALLERS2);
  FIndexExit:= TD1.Spawn(['index', Src, '--db', Db], FWork).ExitCode;
  var R := TD1.Spawn(['document', '--qname', 'WorkingSet.TWorkingSet.ClearSelection', '--db', Db], FWork);
  FC1:= TRegEx.Match(R.StdOut, 'Called from:[^<]*', [roIgnoreCase]).Value;
  FC1Err:= R.StdErr;
  R:= TD1.Spawn(['document', '--qname', 'WorkingSet.TWorkingSet.ResetAll', '--db', Db], FWork);
  FC2:= TRegEx.Match(R.StdOut, 'Called from:[^<]*', [roIgnoreCase]).Value;
  FC2Err:= R.StdErr;
  FSkipLines:= nil;
  for var L: string in TD1.Lines(FC1Err) do
    if TD1.M(L, 'skipped') then
      FSkipLines:= FSkipLines + [L];
  var Edges: string:= TD1.Spawn(['dump-call-edges', '--db', Db], FWork).StdOut;
  var Ids: string:= '';
  FEdgeCount:= 0;
  for var L: string in TD1.Lines(Edges) do
    if TD1.M(L, 'TAncSet\.Recompute') then
    begin
      Inc(FEdgeCount);
      Ids:= Ids + (if Ids = '' then '' else ',') + L.Split(['|'])[0];
    end;
  FBoundOwners:= '';
  if Ids <> '' then
    FBoundOwners:= TD1.Spawn(['sql', '--query', 'SELECT s.qualified_name FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE r.id IN (' + Ids + ')',  // dl:ok sql-injection-concat@e0e3 -- REVIEWED 2026-12-03 DTEST2b: Ids are numeric ref ids read from the engine's own call-edge dump of a scratch DB
      '--db', Db, '--json'], FWork).StdOut;
  R:= TD1.Spawn(['document', '--qname', 'Sets2.TAncSet.Recompute', '--db', Db], FWork);
  FC3:= TRegEx.Match(R.StdOut, 'Called from:[^<]*', [roIgnoreCase]).Value;
  TD1.Spawn(['document', '--qname', 'WorkingSet.TWorkingSet.ClearSelection', '--db', Db, '--apply', '--no-backup'], FWork);
  TD1.Spawn(['index', Src, '--db', Db], FWork);
  FDriftCount:= Length(TD1.Drift(Db, FWork, 'WorkingSet.TWorkingSet.ClearSelection'));
end;

procedure TDLD2b2DocCallersForeignReceiverTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'exit');
end;

procedure TDLD2b2DocCallersForeignReceiverTest.NoListCapped;
begin
  Assert.IsFalse(TD1.M(FC1, '\(\+') or TD1.M(FC2, '\(\+'), FC1 + ' | ' + FC2);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.DoClearListed;
begin
  Assert.IsTrue(TD1.M(FC1, 'TMainForm\.DoClear \('), FC1);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.DoClearSpecialListed;
begin
  Assert.IsTrue(TD1.M(FC2, 'TMainForm\.DoClearSpecial \('), FC2);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.BoxRunListed;
begin
  Assert.IsTrue(TD1.M(FC1, 'TBox(<T>)?\.Run \('), FC1);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.UnitPopupNotListed;
begin
  Assert.IsFalse(TD1.M(FC1, 'UnitPopup'), FC1);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.LocalPopupNotListed;
begin
  Assert.IsFalse(TD1.M(FC1, 'LocalPopup'), FC1);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.ParamPopupNotListed;
begin
  Assert.IsFalse(TD1.M(FC2, 'ParamPopup'), FC2);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.OtherPopupNotListed;
begin
  Assert.IsFalse(TD1.M(FC2, 'OtherPopup'), FC2);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.SkippedEdgeOnStderr;
begin
  Assert.IsTrue(TD1.M(FC1Err, 'UnitPopup') and TD1.M(FC1Err, 'TListView') and TD1.M(FC1Err, 'skipped'), FC1Err);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.SkippedProjectClassOnStderr;
begin
  Assert.IsTrue(TD1.M(FC2Err, 'OtherPopup') and TD1.M(FC2Err, 'TOtherThing'), FC2Err);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.OneSummaryLine;
begin
  Assert.IsTrue(Length(FSkipLines) = 1, FC1Err);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.SummaryCountsBoth;
begin
  Assert.IsTrue((Length(FSkipLines) = 1) and TD1.M(FSkipLines[0], '\b2\b') and TD1.M(FSkipLines[0], 'UnitPopup') and
    TD1.M(FSkipLines[0], 'LocalPopup'), FC1Err);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.OneRecomputeBound;
begin
  Assert.AreEqual(1, FEdgeCount, 'resolver-bound Recompute edges (the rest reach the gate)');
end;

procedure TDLD2b2DocCallersForeignReceiverTest.BoundIsDescNestedInner;
begin
  Assert.IsTrue(TD1.M(FBoundOwners, 'DescNested\.Inner'), FBoundOwners);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.DescNestedListed;
begin
  Assert.IsTrue(TD1.M(FC3, 'DescNested\.Inner \('), FC3);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.IntfCallListed;
begin
  Assert.IsTrue(TD1.M(FC3, 'TCaller2\.IntfCall \('), FC3);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.AncestorCallListed;
begin
  Assert.IsTrue(TD1.M(FC3, 'TCaller2\.AncestorCall \('), FC3);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.ViewCallNotListed;
begin
  Assert.IsFalse(TD1.M(FC3, 'ViewCall'), FC3);
end;

procedure TDLD2b2DocCallersForeignReceiverTest.DocDriftClean;
begin
  Assert.AreEqual(0, FDriftCount, 'doc-drift findings after apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocCallersForeignReceiverTest);

end.
