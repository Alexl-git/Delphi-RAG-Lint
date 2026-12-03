unit DLT.Fix.Ancestry;

/// <summary>`query ancestors --name X [--of Y]`: transitive, cross-unit ancestry of classes and interfaces, the
/// resolved edge kind, and the descendant / implements answers.</summary>
/// <remarks>Twin of tests\heritage\run_ancestry_test.ps1 (9 checks -> 9 tests, same expectations; the three --of
/// negative answers must be an explicit JSON false, the old runner also passed on a missing field). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_ancestry_test.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixAncestryTest = class
  strict private
    FWork: string;
    FDb: string;
    function Query(const pName: string): TArray<string>;
  public
    /// <summary>Indexes the ancestry fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TChild ancestors include TBase.</summary>
    [Test] procedure ChildHasBase;
    /// <summary>TChild ancestors include TGrand (transitive, cross-unit).</summary>
    [Test] procedure ChildHasGrand;
    /// <summary>TChild ancestors include IBase (implemented iface).</summary>
    [Test] procedure ChildHasIBase;
    /// <summary>IChild ancestors include IBase (cross-unit iface parent).</summary>
    [Test] procedure IChildHasIBase;
    /// <summary>TBase edge resolved to a class symbol.</summary>
    [Test] procedure BaseEdgeResolvedClass;
    /// <summary>TGrand has no ancestors.</summary>
    [Test] procedure GrandHasNone;
    /// <summary>TChild descends TGrand (class chain).</summary>
    [Test] procedure ChildDescendsGrand;
    /// <summary>TChild implements IBase (interface).</summary>
    [Test] procedure ChildImplementsIBase;
    /// <summary>TChild not descended from TUnrelated.</summary>
    [Test] procedure ChildNotUnrelated;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

function TDLFixAncestryTest.Query(const pName: string): TArray<string>;
begin
  Result:= nil;
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'ancestors', '--name', pName, '--db', FDb, '--json'], FWork).StdOut, '{');
  try
    if Root is TJSONObject then
    begin
      var A: TJSONArray:= TJSONObject(Root).GetValue('ancestors') as TJSONArray;
      if A <> nil then
        for var N: TJSONValue in A do
          Result:= Result + [TJSONObject(N).GetValue('name').Value];
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLFixAncestryTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('ancestry');
  FDb:= TPath.Combine(FWork, 'ancestry.sqlite');
  TFX.Index(TFX.Fixture('tests\heritage\ancestry'), FDb, FWork);
end;

procedure TDLFixAncestryTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixAncestryTest.ChildHasBase;
begin
  Assert.IsTrue(TFX.Show(Query('TChild')).Contains('''TBase'''), 'ancestors');
end;

procedure TDLFixAncestryTest.ChildHasGrand;
begin
  Assert.IsTrue(TFX.Show(Query('TChild')).Contains('''TGrand'''), 'ancestors');
end;

procedure TDLFixAncestryTest.ChildHasIBase;
begin
  Assert.IsTrue(TFX.Show(Query('TChild')).Contains('''IBase'''), 'ancestors');
end;

procedure TDLFixAncestryTest.IChildHasIBase;
begin
  Assert.IsTrue(TFX.Show(Query('IChild')).Contains('''IBase'''), 'ancestors');
end;

procedure TDLFixAncestryTest.BaseEdgeResolvedClass;
begin
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'ancestors', '--name', 'TChild', '--db', FDb, '--json'],
    FWork).StdOut, '{');
  try
    var Found: Boolean:= False;
    if Root is TJSONObject then
    begin
      var A: TJSONArray:= TJSONObject(Root).GetValue('ancestors') as TJSONArray;
      if A <> nil then
        for var N: TJSONValue in A do
          if (TJSONObject(N).GetValue('name').Value = 'TBase') and (TJSONObject(N).GetValue('kind').Value = 'class') and
             (TJSONObject(N).GetValue('resolved') is TJSONTrue) then
            Found:= True;
    end;
    Assert.IsTrue(Found, 'TBase edge: kind class, resolved true');
  finally
    Root.Free;
  end;
end;

procedure TDLFixAncestryTest.GrandHasNone;
begin
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'ancestors', '--name', 'TGrand', '--db', FDb, '--json'],
    FWork).StdOut, '{');
  try
    Assert.IsTrue(Root is TJSONObject, 'positive control: the answer is a JSON object');
    Assert.AreEqual<Integer>(0, Length(Query('TGrand')), 'ancestors of TGrand');
  finally
    Root.Free;
  end;
end;

procedure TDLFixAncestryTest.ChildDescendsGrand;
begin
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'ancestors', '--name', 'TChild', '--of', 'TGrand', '--db',
    FDb, '--json'], FWork).StdOut, '{');
  try
    var O: TJSONObject:= Root as TJSONObject;
    Assert.IsTrue(O <> nil, 'the answer is a JSON object');
    Assert.IsTrue(O.GetValue('is_descendant') is TJSONTrue, 'is_descendant');
    Assert.IsFalse(O.GetValue('implements') is TJSONTrue, 'implements must not be true for a class chain');
  finally
    Root.Free;
  end;
end;

procedure TDLFixAncestryTest.ChildImplementsIBase;
begin
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'ancestors', '--name', 'TChild', '--of', 'IBase', '--db',
    FDb, '--json'], FWork).StdOut, '{');
  try
    var O: TJSONObject:= Root as TJSONObject;
    Assert.IsTrue(O <> nil, 'the answer is a JSON object');
    Assert.IsTrue((O.GetValue('is_descendant') is TJSONTrue) and (O.GetValue('implements') is TJSONTrue),
      'is_descendant and implements');
  finally
    Root.Free;
  end;
end;

procedure TDLFixAncestryTest.ChildNotUnrelated;  // dl:ok duplicate-code@9391 -- REVIEWED 2026-12-03 DTEST1b: scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', 'ancestors', '--name', 'TChild', '--of', 'TUnrelated',
    '--db', FDb, '--json'], FWork).StdOut, '{');
  try
    var O: TJSONObject:= Root as TJSONObject;
    Assert.IsTrue(O <> nil, 'the answer is a JSON object');
    Assert.IsTrue(O.GetValue('is_descendant') is TJSONFalse, 'is_descendant must be an explicit false');
    Assert.IsTrue(O.GetValue('implements') is TJSONFalse, 'implements must be an explicit false');
  finally
    Root.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixAncestryTest);

end.
