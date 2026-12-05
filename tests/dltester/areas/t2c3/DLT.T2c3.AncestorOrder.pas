unit DLT.T2c3.AncestorOrder;

/// <summary>`convert-apply` batch order: a batch RUNS ancestor-first (form ancestry and inline
/// frames alike), the apply-batch/1 report keeps --unit order, and a reordered batch prints one
/// 'units run ancestor-first' note (none when the list was already ordered).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_ancestor_order.ps1 (12 checks -> 12 tests, same
/// expectations; fixtures areas\t2c3\fixtures\ancestor_order). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_convert_apply_ancestor_order.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3AncestorOrderTest = class
  strict private
    FWork: string;
    FR: string;
    FDry: TJSONValue;
    FApp: TJSONValue;
    FTxtOk: string;
    FTxtRev: string;
    function Inh(const pUnit: string): string;
  public
    /// <summary>Builds both trees, indexes them and runs every call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed reports and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The dry-run json parses.</summary>
    [Test] procedure ReportDryJson;
    /// <summary>The dry report lists units in command-line order.</summary>
    [Test] procedure ReportUnitsInCmdOrder;
    /// <summary>The apply json parses.</summary>
    [Test] procedure ApplyJson;
    /// <summary>The apply report lists units in command-line order.</summary>
    [Test] procedure ReportApplyUnitsInCmdOrder;
    /// <summary>The child's inherited objects were retyped against a converted ancestor.</summary>
    [Test] procedure OrderChildInheritedRetyped;
    /// <summary>The inline frame's inherited object was retyped.</summary>
    [Test] procedure OrderInlineFrameChildRetyped;
    /// <summary>CvChild.dfm inherited Q is TNewQuery.</summary>
    [Test] procedure OrderChildDfmQ;
    /// <summary>CvChild.dfm inherited F is TNewField and keeps its [1] index.</summary>
    [Test] procedure OrderChildDfmFKeepsIndex;
    /// <summary>CvForm.dfm inline frame inherited Q is TNewQuery.</summary>
    [Test] procedure OrderFormDfmInlineQ;
    /// <summary>Both ancestors were converted.</summary>
    [Test] procedure OrderAncestorsConverted;
    /// <summary>An already ordered list prints no reorder note and a 4-unit batch line.</summary>
    [Test] procedure TextOrderedListNoNote;
    /// <summary>A reordered list prints the ancestor-first note.</summary>
    [Test] procedure TextReorderedNote;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c3.Common,
  DLT.WorkDir;

const
  SET_NAME = 'ancestor_order';
  FILES: array[0..9] of string = ('CvLib.pas', 'CvBase.pas', 'CvBase.dfm', 'CvChild.pas', 'CvChild.dfm', 'CvFrame.pas',
    'CvFrame.dfm', 'CvForm.pas', 'CvForm.dfm', 'book.rules');
  CMD_ORDER = 'CvChild.pas,CvForm.pas,CvBase.pas,CvFrame.pas';

function TDLT2c3AncestorOrderTest.Inh(const pUnit: string): string;
begin
  var U: TJSONValue:= nil;
  var Arr: TJSONArray:= TCA.Node(FApp, 'units') as TJSONArray;
  if Arr <> nil then
    for var E: TJSONValue in Arr do
      if TCA.Str(E, 'unit').EndsWith(pUnit) then
        U:= E;
  var Parts: TArray<string>:= nil;
  var I: TJSONArray:= TCA.Node(U, 'inherited') as TJSONArray;
  if I <> nil then
    for var E: TJSONValue in I do
      Parts:= Parts + [TCA.Str(E, 'name') + ':' + TCA.Str(E, 'action') + ':' + TCA.Str(E, 'ancestor_state')];
  Result:= TCA.Join(Parts, ' ');
end;

procedure TDLT2c3AncestorOrderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-ancorder');
  for var T: string in ['run', 'ok'] do
  begin
    var D: string:= TPath.Combine(FWork, T);
    TDirectory.CreateDirectory(D);
    TCA.Put(D, SET_NAME, FILES);
    TCA.Index(D, TPath.Combine(FWork, T + '.sqlite'), FWork);
  end;
  FR:= TPath.Combine(FWork, 'run');
  var O: string:= TPath.Combine(FWork, 'ok');
  var RunDb: string:= TPath.Combine(FWork, 'run.sqlite');
  var Base: array of string:= ['--rules', TPath.Combine(FR, 'book.rules'), '--db', RunDb];
  var Cmd: array of string:= ['CvChild.pas', 'CvForm.pas', 'CvBase.pas', 'CvFrame.pas'];
  FDry:= TCA.Json(TCA.Run(TCA.Conv(FR, Cmd, Base + ['--format', 'json']), FWork).StdOut);
  FApp:= TCA.Json(TCA.Run(TCA.Conv(FR, Cmd, Base + ['--apply', '--no-backup', '--format', 'json']), FWork).StdOut);
  var OkBase: array of string:= ['--rules', TPath.Combine(O, 'book.rules'), '--db', TPath.Combine(FWork, 'ok.sqlite')];
  FTxtOk:= TCA.Run(TCA.Conv(O, ['CvBase.pas', 'CvFrame.pas', 'CvChild.pas', 'CvForm.pas'], OkBase), FWork).StdOut;
  FTxtRev:= TCA.Run(TCA.Conv(O, ['CvChild.pas', 'CvBase.pas'], OkBase), FWork).StdOut;
end;

procedure TDLT2c3AncestorOrderTest.TearDownFixture;
begin
  FDry.Free;
  FApp.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3AncestorOrderTest.ReportDryJson;
begin
  Assert.IsNotNull(FDry, 'dry-run report did not parse');
end;

procedure TDLT2c3AncestorOrderTest.ReportUnitsInCmdOrder;
begin
  var Leaves: TArray<string>:= TCA.Pluck(FDry, 'units', 'unit');
  for var I: Integer:= 0 to High(Leaves) do
    Leaves[I]:= TCA.Leaf(Leaves[I]);
  Assert.AreEqual(CMD_ORDER, TCA.Join(Leaves, ','), 'dry report unit order');
end;

procedure TDLT2c3AncestorOrderTest.ApplyJson;
begin
  Assert.IsNotNull(FApp, 'apply report did not parse');
end;

procedure TDLT2c3AncestorOrderTest.ReportApplyUnitsInCmdOrder;
begin
  var Leaves: TArray<string>:= TCA.Pluck(FApp, 'units', 'unit');
  for var I: Integer:= 0 to High(Leaves) do
    Leaves[I]:= TCA.Leaf(Leaves[I]);
  Assert.AreEqual(CMD_ORDER, TCA.Join(Leaves, ','), 'apply report unit order');
end;

procedure TDLT2c3AncestorOrderTest.OrderChildInheritedRetyped;
begin
  Assert.AreEqual('Q:retyped:converted F:retyped:converted', Inh('CvChild.pas'), 'child inherited');
end;

procedure TDLT2c3AncestorOrderTest.OrderInlineFrameChildRetyped;
begin
  Assert.AreEqual('Q:retyped:converted', Inh('CvForm.pas'), 'form inline-frame inherited');
end;

procedure TDLT2c3AncestorOrderTest.OrderChildDfmQ;
begin
  Assert.Contains(TCA.Text(TPath.Combine(FR, 'CvChild.dfm')), 'inherited Q: TNewQuery', 'CvChild.dfm');
end;

procedure TDLT2c3AncestorOrderTest.OrderChildDfmFKeepsIndex;
begin
  Assert.Contains(TCA.Text(TPath.Combine(FR, 'CvChild.dfm')), 'inherited F: TNewField [1]', 'CvChild.dfm');
end;

procedure TDLT2c3AncestorOrderTest.OrderFormDfmInlineQ;
begin
  Assert.Contains(TCA.Text(TPath.Combine(FR, 'CvForm.dfm')), 'inherited Q: TNewQuery', 'CvForm.dfm');
end;

procedure TDLT2c3AncestorOrderTest.OrderAncestorsConverted;
begin
  Assert.Contains(TCA.Text(TPath.Combine(FR, 'CvBase.dfm')), 'object Q: TNewQuery', 'CvBase.dfm');
  Assert.Contains(TCA.Text(TPath.Combine(FR, 'CvFrame.dfm')), 'object Q: TNewQuery', 'CvFrame.dfm');
end;

procedure TDLT2c3AncestorOrderTest.TextOrderedListNoNote;
begin
  Assert.DoesNotContain(FTxtOk, 'units run ancestor-first', 'no reorder note for an ordered list');
  Assert.Contains(FTxtOk, 'batch: 4 unit', 'batch line');
end;

procedure TDLT2c3AncestorOrderTest.TextReorderedNote;
begin
  Assert.Contains(FTxtRev, 'convert-apply: units run ancestor-first: CvBase.pas, CvChild.pas', 'reorder note');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3AncestorOrderTest);

end.
