unit DLT.V210autofixb.Fixes;

/// <summary>Tests of the four autofix defects F2, F6, F7 and F8 (LOOPZERO-DL report, 1.67), each with a positive
/// control in the same fixture.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210autofixb')]
  TDLV210AutofixbTest = class
  public
    /// <summary>F2: `not (X is AClass)` with AClass a TClass parameter is left alone (X is not AClass is E2015); the
    /// same shape over a class type still becomes `X is not TFoo`.</summary>
    [Test] procedure IsNotLeavesClassReferenceParameter;
    /// <summary>F6: two loops over the same dataset field in one routine get two cache locals with two names.</summary>
    [Test] procedure FieldByNameCacheNamesDifferPerLoop;
    /// <summary>F7: a method that reads a [Weak]-attributed field is not made static; a method that uses nothing of
    /// its class still is.</summary>
    [Test] procedure StaticSeesAttributedField;
    /// <summary>F8: merging two ifs keeps the outer line's trailing comment byte for byte; a merge with two comments
    /// to carry is not made; a merge without comments is unchanged.</summary>
    [Test] procedure CollapsibleIfKeepsTrailingComment;
  end;

implementation

uses
  DLT.V210autofixb.Common;

// positive-control: is-not-operator
procedure TDLV210AutofixbTest.IsNotLeavesClassReferenceParameter;
begin
  TAutofixFixture.CheckFix('is-not-operator', [
    'unit uFx;',
    'interface',
    'type',
    '  TFoo = class',
    '  end;',
    'function Find(const AClass: TClass; O: TObject): TObject;',
    'implementation',
    'function Find(const AClass: TClass; O: TObject): TObject;',
    'var',
    '  K: TClass;',
    'begin',
    '  Result:= O;',
    '  K:= AClass;',
    '  if (Result <> nil) and not (Result is AClass) then',
    '    Result:= nil;',
    '  if not (O is K) then',
    '    Result:= nil;',
    '  if not (O is TFoo) then',
    '    Result:= nil;',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'type',
    '  TFoo = class',
    '  end;',
    'function Find(const AClass: TClass; O: TObject): TObject;',
    'implementation',
    'function Find(const AClass: TClass; O: TObject): TObject;',
    'var',
    '  K: TClass;',
    'begin',
    '  Result:= O;',
    '  K:= AClass;',
    '  if (Result <> nil) and not (Result is AClass) then',
    '    Result:= nil;',
    '  if not (O is K) then',
    '    Result:= nil;',
    '  if (O is not TFoo) then',
    '    Result:= nil;',
    'end;',
    'end.']);
end;

// positive-control: field-by-name-in-loop
procedure TDLV210AutofixbTest.FieldByNameCacheNamesDifferPerLoop;
begin
  TAutofixFixture.CheckFix('field-by-name-in-loop', [
    'unit uFx;',
    'interface',
    'uses Data.DB;',
    'function P(Q: TDataSet): string;',
    'implementation',
    'function P(Q: TDataSet): string;',
    'begin',
    '  Result:= '''';',
    '  Q.First;',
    '  while not Q.Eof do',
    '  begin',
    '    Result:= Result + Q.FieldByName(''Id'').AsString;',
    '    Q.Next;',
    '  end;',
    '  Q.First;',
    '  while not Q.Eof do',
    '  begin',
    '    Result:= Result + Q.FieldByName(''Id'').AsString + Q.FieldByName(''Kind'').AsString;',
    '    Q.Next;',
    '  end;',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'uses Data.DB;',
    'function P(Q: TDataSet): string;',
    'implementation',
    'function P(Q: TDataSet): string;',
    'begin',
    '  Result:= '''';',
    '  Q.First;',
    '  var LIdField := Q.FieldByName(''Id'');',
    '  while not Q.Eof do',
    '  begin',
    '    Result:= Result + LIdField.AsString;',
    '    Q.Next;',
    '  end;',
    '  Q.First;',
    '  var LIdField2 := Q.FieldByName(''Id'');',
    '  var LKindField := Q.FieldByName(''Kind'');',
    '  while not Q.Eof do',
    '  begin',
    '    Result:= Result + LIdField2.AsString + LKindField.AsString;',
    '    Q.Next;',
    '  end;',
    'end;',
    'end.']);
end;

// positive-control: method-could-be-static
procedure TDLV210AutofixbTest.StaticSeesAttributedField;
begin
  TAutofixFixture.CheckFix('method-could-be-static', [
    'unit uFx;',
    'interface',
    'type',
    '  TStore = class',
    '  private',
    '    [Weak] FStore: IInterface;',
    '    [Unsafe] FRaw, FRaw2: IInterface;',
    '  public',
    '    function StorePtr: Pointer;',
    '    function RawPtr: Pointer;',
    '    function Nothing: Integer;',
    '  end;',
    'implementation',
    'function TStore.StorePtr: Pointer;',
    'begin',
    '  Result:= Pointer(FStore);',
    'end;',
    'function TStore.RawPtr: Pointer;',
    'begin',
    '  Result:= Pointer(FRaw2);',
    'end;',
    'function TStore.Nothing: Integer;',
    'begin',
    '  Result:= SizeOf(Pointer);',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'type',
    '  TStore = class',
    '  private',
    '    [Weak] FStore: IInterface;',
    '    [Unsafe] FRaw, FRaw2: IInterface;',
    '  public',
    '    function StorePtr: Pointer;',
    '    function RawPtr: Pointer;',
    '    class function Nothing: Integer; static;',
    '  end;',
    'implementation',
    'function TStore.StorePtr: Pointer;',
    'begin',
    '  Result:= Pointer(FStore);',
    'end;',
    'function TStore.RawPtr: Pointer;',
    'begin',
    '  Result:= Pointer(FRaw2);',
    'end;',
    'class function TStore.Nothing: Integer;',
    'begin',
    '  Result:= SizeOf(Pointer);',
    'end;',
    'end.']);
end;

// positive-control: collapsible-if
procedure TDLV210AutofixbTest.CollapsibleIfKeepsTrailingComment;
begin
  TAutofixFixture.CheckFix('collapsible-if', [
    'unit uFx;',
    'interface',
    'function F(A, B: Double): Integer;',
    'implementation',
    'function F(A, B: Double): Integer;',
    'begin',
    '  Result:= 0;',
    '  if A > 0 then // dl:ok float-equality-comparison@1234 -- REVIEWED keep',
    '    if A = B then',
    '      Exit;',
    '  if A > 1 then { one }',
    '    if B > 1 then // two',
    '      Exit;',
    '  if B > 2 then',
    '    if A > 2 then',
    '      Exit;',
    '  Result:= 1;',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'function F(A, B: Double): Integer;',
    'implementation',
    'function F(A, B: Double): Integer;',
    'begin',
    '  Result:= 0;',
    '  if (A > 0) and (A = B) then Exit; // dl:ok float-equality-comparison@1234 -- REVIEWED keep',
    '  if A > 1 then { one }',
    '    if B > 1 then // two',
    '      Exit;',
    '  if (B > 2) and (A > 2) then Exit;',
    '  Result:= 1;',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210AutofixbTest);

end.
