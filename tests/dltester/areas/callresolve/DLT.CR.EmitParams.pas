unit DLT.CR.EmitParams;

/// <summary>The parser emits every formal parameter of tests\callresolve\fixtures\params.pas as an
/// skParam symbol carrying its declared type (Signature) and parented to its routine: const / var / out
/// modifiers stripped, grouped parameters sharing one type, an untyped var parameter with an empty
/// Signature.</summary>
/// <remarks>Twin of tests\callresolve\run_emit_params.ps1 (9 checks -> 9 tests, same expectations).
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_emit_params.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrEmitParamsTest = class
  strict private
    FWork: string;
    FDb: string;
    function ParamSig(const pName, pQName: string; out pSig: string): Boolean;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Handle.AItem is param, const stripped, type contains TThing.</summary>
    [Test] procedure HandleAItemTyped;
    /// <summary>Handle.ACount is param, type = Integer.</summary>
    [Test] procedure HandleACountInteger;
    /// <summary>Combine.A is param, type contains TThing.</summary>
    [Test] procedure CombineATyped;
    /// <summary>Combine.B is param, type contains TThing.</summary>
    [Test] procedure CombineBTyped;
    /// <summary>grouped A,B share the same type text.</summary>
    [Test] procedure GroupedShareType;
    /// <summary>Fill.AList is param, var stripped, type = TThing.</summary>
    [Test] procedure FillAListVarStripped;
    /// <summary>Fill.ACount is param, out stripped, type = Integer.</summary>
    [Test] procedure FillACountOutStripped;
    /// <summary>Raw.E is param (an untyped var parameter is still emitted).</summary>
    [Test] procedure RawEEmitted;
    /// <summary>Raw.E has an EMPTY Signature (untyped).</summary>
    [Test] procedure RawEEmptySignature;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

function TDLCrEmitParamsTest.ParamSig(const pName, pQName: string; out pSig: string): Boolean;
begin
  Result:= False;
  pSig:= '';
  var Raw: string:= TDLEngine.Run(['query', '--name', pName, '--db', FDb, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B));
  try
    if not (Arr is TJSONArray) then
      Exit;
    for var Item: TJSONValue in TJSONArray(Arr) do
      if (Item.GetValue<string>('kind', '') = 'param') and (Item.GetValue<string>('qualified_name', '') = pQName) then
      begin
        pSig:= Item.GetValue<string>('signature', '');
        Exit(True);
      end;
  finally
    Arr.Free;
  end;
end;

procedure TDLCrEmitParamsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('emitparams', ['params.pas'], Src);
  FDb:= TPath.Combine(FWork, 'params.sqlite');
  TCR.Index(Src, FDb, FWork);
end;

procedure TDLCrEmitParamsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrEmitParamsTest.HandleAItemTyped;
begin
  var S: string;
  Assert.IsTrue(ParamSig('AItem', 'params.TThing.Handle.AItem', S) and S.Contains('TThing'), 'sig=' + S);
end;

procedure TDLCrEmitParamsTest.HandleACountInteger;
begin
  var S: string;
  Assert.IsTrue(ParamSig('ACount', 'params.TThing.Handle.ACount', S) and (S.Trim = 'Integer'), 'sig=' + S);
end;

procedure TDLCrEmitParamsTest.CombineATyped;
begin
  var S: string;
  Assert.IsTrue(ParamSig('A', 'params.TThing.Combine.A', S) and S.Contains('TThing'), 'sig=' + S);
end;

procedure TDLCrEmitParamsTest.CombineBTyped;
begin
  var S: string;
  Assert.IsTrue(ParamSig('B', 'params.TThing.Combine.B', S) and S.Contains('TThing'), 'sig=' + S);
end;

procedure TDLCrEmitParamsTest.GroupedShareType;
begin
  var SA: string;
  var SB: string;
  Assert.IsTrue(ParamSig('A', 'params.TThing.Combine.A', SA) and ParamSig('B', 'params.TThing.Combine.B', SB) and (SA = SB),
    'A=' + SA + ' B=' + SB);
end;

procedure TDLCrEmitParamsTest.FillAListVarStripped;
begin
  var S: string;
  Assert.IsTrue(ParamSig('AList', 'params.TThing.Fill.AList', S) and (S.Trim = 'TThing'), 'sig=' + S);
end;

procedure TDLCrEmitParamsTest.FillACountOutStripped;
begin
  var S: string;
  Assert.IsTrue(ParamSig('ACount', 'params.TThing.Fill.ACount', S) and (S.Trim = 'Integer'), 'sig=' + S);
end;

procedure TDLCrEmitParamsTest.RawEEmitted;
begin
  var S: string;
  Assert.IsTrue(ParamSig('E', 'params.TThing.Raw.E', S), 'Raw.E not emitted');
end;

procedure TDLCrEmitParamsTest.RawEEmptySignature;
begin
  var S: string;
  Assert.IsTrue(ParamSig('E', 'params.TThing.Raw.E', S) and (S = ''), 'sig=' + S);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrEmitParamsTest);

end.
