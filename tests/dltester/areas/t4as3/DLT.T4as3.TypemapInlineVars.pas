unit DLT.T4as3.TypemapInlineVars;

/// <summary>Twin of run_typemap_inline_vars.ps1: inline `var` declarations (for-in loop var, `var X := expr`, `var X: T := expr`) get a type from the type map so redundant-cast stays silent on a legitimate down-cast of them, while a cast of a plain TJSONObject parameter to TJSONObject is still reported.</summary>
/// <remarks>Same 4 checks as the runner; one spawned `lint &lt;file&gt; --rule redundant-cast` (stdout only, as the runner's 2&gt;$null). The cast lines (26, 32, 38, 43) are asserted, so the fixture layout is fixed. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_typemap_inline_vars.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3TypemapInlineVarsTest = class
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
    procedure T1TypemapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common;

function HitsAt(const pHits: TArray<string>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var H: string in pHits do
    if H.Contains(':' + IntToStr(pLine) + ':') then
      Inc(Result);
end;

procedure TDLT4as3TypemapInlineVarsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3typemap');
  try
    Fx.Put('Fix5c.pas', TT4.Ln(['unit Fix5c;', '', 'interface', '', 'uses', '  System.JSON;', '', 'procedure A(AObj: TJSONObject);', 'procedure B(AArr: TJSONValue);',
      'procedure C(AObj: TJSONObject);', 'procedure E(AObj: TJSONObject);', 'function D(O: TJSONObject): Integer;', '', 'implementation', '', 'procedure A(AObj: TJSONObject);', 'var',
      '  JP: TJSONObject;', 'begin', '  JP := AObj;', '  Writeln(JP.Count);', 'end;', '', 'procedure B(AArr: TJSONValue);', 'begin',
      '  for var JP in TJSONArray(AArr) do Writeln(TJSONObject(JP).Count);', 'end;', '', 'procedure C(AObj: TJSONObject);', 'begin', '  var JP := AObj.GetValue(''x'');',
      '  Writeln(TJSONObject(JP).Count);', 'end;', '', 'procedure E(AObj: TJSONObject);', 'begin', '  var JP: TJSONValue := AObj.GetValue(''x'');', '  Writeln(TJSONObject(JP).Count);',
      'end;', '', 'function D(O: TJSONObject): Integer;', 'begin', '  Result := TJSONObject(O).Count;', 'end;', '', 'end.']));
    var Out: string:= TT4.Go(Fx, ['lint', Fx.P('Fix5c.pas'), '--rule', 'redundant-cast']).StdOut;
    var Hits: TArray<string>:= nil;
    for var L: string in Out.Split([#10]) do
      if L.Contains('redundant-cast') then
        Hits:= Hits + [L.TrimRight([#13])];
    FRec.Add('1. for var JP in (B): no redundant-cast', HitsAt(Hits, 26) = 0, Out);  // dl:ok large-magic-number@3d42, magic-literal@3d42 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('2. var JP := (C): no redundant-cast', HitsAt(Hits, 32) = 0, Out);  // dl:ok magic-literal@64ba -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('3. var JP: TJSONValue := (E): no redundant-cast', HitsAt(Hits, 38) = 0, Out);  // dl:ok large-magic-number@5117, magic-literal@5117 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('4. CONTROL: TJSONObject(O) on a TJSONObject parameter is still reported', HitsAt(Hits, 43) >= 1, Out);  // dl:ok large-magic-number@348f, magic-literal@348f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3TypemapInlineVarsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3TypemapInlineVarsTest.T1TypemapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypemapCheck', ['1. for var JP in (B): no redundant-cast', '2. var JP := (C): no redundant-cast', '3. var JP: TJSONValue := (E): no redundant-cast',
    '4. CONTROL: TJSONObject(O) on a TJSONObject parameter is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4as3TypemapInlineVarsTest);

end.
