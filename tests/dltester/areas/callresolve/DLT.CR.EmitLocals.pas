unit DLT.CR.EmitLocals;

/// <summary>The parser emits typed local vars: kind local_var, the declared type as Signature,
/// parented by qualified name to the routine, grouped declarations share a type, and two
/// overloads each keep their own same-named local.</summary>
/// <remarks>Twin of tests\callresolve\run_emit_locals.ps1 (8 checks -> 8 tests, same
/// expectations; fixture fixtures\locals.pas). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_emit_locals.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrEmitLocalsTest = class
  strict private
    FWork: string;
    FDb: string;
    function Signatures(const pName, pQName: string): TArray<string>;
    function First(const pValues: TArray<string>): string;
  public
    /// <summary>Indexes the locals fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Go.L is local_var, type = TWorker.</summary>
    [Test] procedure PlainClassLocal;
    /// <summary>Go.N is local_var, type = Integer.</summary>
    [Test] procedure ScalarLocal;
    /// <summary>Go.X is local_var, type contains TWorker.</summary>
    [Test] procedure GroupedX;
    /// <summary>Go.Y is local_var, type contains TWorker.</summary>
    [Test] procedure GroupedY;
    /// <summary>Grouped X,Y share the same type text.</summary>
    [Test] procedure GroupedShareType;
    /// <summary>Both Combine overloads emit their own Tmp (2 rows, same qname).</summary>
    [Test] procedure OverloadsEmitTwoTmp;
    /// <summary>Combine(A: Integer) overload: its Tmp has type Integer.</summary>
    [Test] procedure IntegerOverloadTmp;
    /// <summary>Combine(A: TWorker) overload: its Tmp has type TWorker.</summary>
    [Test] procedure WorkerOverloadTmp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

function TDLCrEmitLocalsTest.Signatures(const pName, pQName: string): TArray<string>;
begin
  Result:= nil;
  var Raw: string:= TDLEngine.Run(['query', '--name', pName, '--db', FDb, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B));
  try
    if Arr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Arr) do
        if (V is TJSONObject) and (V.GetValue<string>('kind', '') = 'local_var')
           and (V.GetValue<string>('qualified_name', '') = pQName) then
          Result:= Result + [V.GetValue<string>('signature', '')];
  finally
    Arr.Free;
  end;
end;

function TDLCrEmitLocalsTest.First(const pValues: TArray<string>): string;
begin
  Result:= if Length(pValues) > 0 then pValues[0] else '';
end;

procedure TDLCrEmitLocalsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('emitlocals', ['locals.pas'], Src);
  FDb:= TPath.Combine(FWork, 'locals.sqlite');
  TCR.Index(Src, FDb, FWork);
end;

procedure TDLCrEmitLocalsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrEmitLocalsTest.PlainClassLocal;
begin
  var S: TArray<string>:= Signatures('L', 'locals.TWorker.Go.L');
  Assert.IsTrue((Length(S) > 0) and (Trim(S[0]) = 'TWorker'), 'signatures: ' + TCR.Show(S));
end;

procedure TDLCrEmitLocalsTest.ScalarLocal;
begin
  var S: TArray<string>:= Signatures('N', 'locals.TWorker.Go.N');
  Assert.IsTrue((Length(S) > 0) and (Trim(S[0]) = 'Integer'), 'signatures: ' + TCR.Show(S));
end;

procedure TDLCrEmitLocalsTest.GroupedX;
begin
  var S: TArray<string>:= Signatures('X', 'locals.TWorker.Go.X');
  Assert.IsTrue(First(S).Contains('TWorker'), 'signatures: ' + TCR.Show(S));
end;

procedure TDLCrEmitLocalsTest.GroupedY;
begin
  var S: TArray<string>:= Signatures('Y', 'locals.TWorker.Go.Y');
  Assert.IsTrue(First(S).Contains('TWorker'), 'signatures: ' + TCR.Show(S));
end;

procedure TDLCrEmitLocalsTest.GroupedShareType;
begin
  var X: TArray<string>:= Signatures('X', 'locals.TWorker.Go.X');
  var Y: TArray<string>:= Signatures('Y', 'locals.TWorker.Go.Y');
  Assert.IsTrue((Length(X) > 0) and (Length(Y) > 0) and (X[0] = Y[0]), 'X: ' + TCR.Show(X) + ' Y: ' + TCR.Show(Y));
end;

procedure TDLCrEmitLocalsTest.OverloadsEmitTwoTmp;
begin
  var S: TArray<string>:= Signatures('Tmp', 'locals.TWorker.Combine.Tmp');
  Assert.IsTrue(Length(S) = 2, 'Tmp rows: ' + TCR.Show(S));
end;

procedure TDLCrEmitLocalsTest.IntegerOverloadTmp;
begin
  var N: Integer:= 0;
  for var S: string in Signatures('Tmp', 'locals.TWorker.Combine.Tmp') do
    if Trim(S) = 'Integer' then
      Inc(N);
  Assert.AreEqual(1, N, 'Integer-typed Tmp rows');
end;

procedure TDLCrEmitLocalsTest.WorkerOverloadTmp;
begin
  var N: Integer:= 0;
  for var S: string in Signatures('Tmp', 'locals.TWorker.Combine.Tmp') do
    if Trim(S) = 'TWorker' then
      Inc(N);
  Assert.AreEqual(1, N, 'TWorker-typed Tmp rows');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrEmitLocalsTest);

end.
