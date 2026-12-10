unit DLT.T4fs19.H3Common;

/// <summary>Shared helper of the T4fs19 twins of helper h3: a JSON-Schema (draft-07) validator, the Delphi side of PowerShell's `Test-Json -SchemaFile` that run_v161_SBOMVEX.ps1 uses to validate every sbom document against the vendored CycloneDX 1.6 schema.</summary>
/// <remarks>Pure code, no process and no file access; the caller loads the schema and the document. Supported keywords: $ref (local #/pointer), type, enum, const, properties, required, additionalProperties, items (schema or list), additionalItems, minItems, maxItems, uniqueItems, minLength, maxLength, pattern, minimum, maximum, exclusiveMinimum, exclusiveMaximum, multipleOf, minProperties, maxProperties, dependencies, allOf, anyOf, oneOf, not, if / then / else. `format` is an annotation only (as in Test-Json, which does not assert formats by default); any other keyword is ignored. Not thread-safe. Category T4fs19.</remarks>

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>Validates JSON documents against one draft-07 schema.</summary>
  TS19Schema = class  // dl:ok high-response@6d3a -- REVIEWED 2026-12-09 DTEST4F: one validator class implements the whole JSON-schema subset the SBOMVEX runner needs; splitting it would scatter one algorithm
  public
    /// <summary>Creates a validator over a parsed schema.</summary>
    /// <param name="pRoot">The schema document; the caller keeps ownership and keeps it alive.</param>
    constructor Create(pRoot: TJSONValue);
    /// <summary>Validates a document.</summary>
    /// <param name="pDoc">The parsed document.</param>
    /// <returns>True when the document satisfies the schema; otherwise Error names the first violation.</returns>
    function Valid(pDoc: TJSONValue): Boolean;
  strict private
    FRoot: TJSONValue;
    FError: string;
    function Fail(const pPath, pWhat: string): Boolean;
    function Quiet(pSchema, pData: TJSONValue): Boolean;
    function Resolve(const pRef: string): TJSONValue;
    function Walk(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkRef(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkType(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkValue(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkString(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkNumber(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkArray(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkProperties(pSchema: TJSONObject; pData: TJSONObject; const pPath: string): Boolean;
    function WalkObject(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkCombinators(pSchema, pData: TJSONValue; const pPath: string): Boolean;
    function WalkConditional(pSchema, pData: TJSONValue; const pPath: string): Boolean;
  public
    /// <summary>Text of the first violation of the last Valid call ('' when valid).</summary>
    /// <returns>The violation.</returns>
    property Error: string read FError;
  end;
  /// <summary>Deep JSON equality (the enum / const / uniqueItems comparison).</summary>
  TS19Json = class
  public
    /// <summary>Whether two JSON values are equal (numbers by value, objects regardless of member order).</summary>
    /// <param name="pA">First value.</param>
    /// <param name="pB">Second value.</param>
    /// <returns>True when equal.</returns>
    class function Equal(pA, pB: TJSONValue): Boolean;
  end;

implementation

uses
  System.Classes,
  System.RegularExpressions,
  System.NetEncoding;

class function TS19Json.Equal(pA, pB: TJSONValue): Boolean;  // dl:ok too-many-exit-points@6905 -- REVIEWED 2026-12-09 DTEST4F: JSON deep-equal compares one value kind per exit; merging them would hide which kind differs
begin
  Result:= False;
  if (pA is TJSONNumber) and (pB is TJSONNumber) then
    Exit(TJSONNumber(pA).AsDouble = TJSONNumber(pB).AsDouble);
  if (pA is TJSONString) and (pB is TJSONString) then
    Exit(TJSONString(pA).Value = TJSONString(pB).Value);
  if (pA is TJSONBool) and (pB is TJSONBool) then
    Exit(TJSONBool(pA).AsBoolean = TJSONBool(pB).AsBoolean);
  if (pA is TJSONNull) and (pB is TJSONNull) then
    Exit(True);
  if (pA is TJSONArray) and (pB is TJSONArray) then
  begin
    if TJSONArray(pA).Count <> TJSONArray(pB).Count then
      Exit;
    for var I: Integer:= 0 to TJSONArray(pA).Count - 1 do
      if not Equal(TJSONArray(pA).Items[I], TJSONArray(pB).Items[I]) then
        Exit;
    Exit(True);
  end;
  if (pA is TJSONObject) and (pB is TJSONObject) then
  begin
    if TJSONObject(pA).Count <> TJSONObject(pB).Count then
      Exit;
    for var P: TJSONPair in TJSONObject(pA) do
    begin
      var Other: TJSONValue:= TJSONObject(pB).GetValue(P.JsonString.Value);
      if (Other = nil) or not Equal(P.JsonValue, Other) then
        Exit;
    end;
    Result:= True;
  end;
end;

constructor TS19Schema.Create(pRoot: TJSONValue);
begin
  inherited Create;
  FRoot:= pRoot;
end;

function TS19Schema.Valid(pDoc: TJSONValue): Boolean;
begin
  FError:= '';
  Result:= Walk(FRoot, pDoc, '#');
end;

function TS19Schema.Fail(const pPath, pWhat: string): Boolean;
begin
  if FError = '' then
    FError:= pPath + ': ' + pWhat;
  Result:= False;
end;

function TS19Schema.Quiet(pSchema, pData: TJSONValue): Boolean;
begin
  var Keep: string:= FError;
  Result:= Walk(pSchema, pData, '#');
  FError:= Keep;
end;

function TS19Schema.Resolve(const pRef: string): TJSONValue;
begin
  Result:= nil;
  if not pRef.StartsWith('#') then
    Exit;
  Result:= FRoot;
  var Ptr: string:= pRef.Substring(1);
  if Ptr = '' then
    Exit;
  for var Tok: string in Ptr.TrimLeft(['/']).Split(['/']) do
  begin
    var Key: string:= TNetEncoding.URL.Decode(Tok).Replace('~1', '/').Replace('~0', '~');
    if Result is TJSONObject then
      Result:= TJSONObject(Result).GetValue(Key)
    else if (Result is TJSONArray) and (StrToIntDef(Key, -1) >= 0) and (StrToIntDef(Key, -1) < TJSONArray(Result).Count) then
      Result:= TJSONArray(Result).Items[StrToInt(Key)]
    else
      Exit(nil);
    if Result = nil then
      Exit;
  end;
end;

function TS19Schema.Walk(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  if pSchema is TJSONBool then
    Exit(TJSONBool(pSchema).AsBoolean or Fail(pPath, 'the schema is false'));
  if pSchema is not TJSONObject then
    Exit(True);
  if TJSONObject(pSchema).GetValue('$ref') <> nil then
    Exit(WalkRef(pSchema, pData, pPath));
  Result:= WalkType(pSchema, pData, pPath) and WalkValue(pSchema, pData, pPath) and WalkCombinators(pSchema, pData, pPath) and WalkConditional(pSchema, pData, pPath);
  if Result then
  begin
    if pData is TJSONString then
      Result:= WalkString(pSchema, pData, pPath)
    else if pData is TJSONNumber then
      Result:= WalkNumber(pSchema, pData, pPath)
    else if pData is TJSONArray then
      Result:= WalkArray(pSchema, pData, pPath)
    else if pData is TJSONObject then
      Result:= WalkObject(pSchema, pData, pPath);
  end;
end;

function TS19Schema.WalkRef(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  var Ref: string:= TJSONObject(pSchema).GetValue('$ref').Value;
  var Target: TJSONValue:= Resolve(Ref);
  if Target = nil then
    Exit(Fail(pPath, 'unresolved $ref ' + Ref));
  Result:= Walk(Target, pData, pPath);
end;

function TS19Schema.WalkType(pSchema, pData: TJSONValue; const pPath: string): Boolean;  // dl:ok too-many-exit-points@73a5 -- REVIEWED 2026-12-09 DTEST4F: guard-clause validator mirroring the schema keyword cascade 1:1; one exit per keyword keeps each rejection reason separate
begin
  Result:= True;
  var T: TJSONValue:= TJSONObject(pSchema).GetValue('type');
  if T = nil then
    Exit;
  var Names: TArray<string>:= nil;
  if T is TJSONArray then
    for var E: TJSONValue in TJSONArray(T) do
      Names:= Names + [E.Value]
  else
    Names:= [T.Value];
  for var N: string in Names do
  begin
    if (N = 'string') and (pData is TJSONString) then
      Exit;
    if (N = 'number') and (pData is TJSONNumber) then
      Exit;
    if (N = 'integer') and (pData is TJSONNumber) and (Frac(TJSONNumber(pData).AsDouble) = 0) then
      Exit;
    if (N = 'boolean') and (pData is TJSONBool) then
      Exit;
    if (N = 'array') and (pData is TJSONArray) then
      Exit;
    if (N = 'object') and (pData is TJSONObject) then
      Exit;
    if (N = 'null') and (pData is TJSONNull) then
      Exit;
  end;
  Result:= Fail(pPath, 'type is not ' + string.Join('|', Names));
end;

function TS19Schema.WalkValue(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var En: TJSONValue:= TJSONObject(pSchema).GetValue('enum');
  if En is TJSONArray then
  begin
    var Hit: Boolean:= False;
    for var E: TJSONValue in TJSONArray(En) do
      if TS19Json.Equal(E, pData) then
        Hit:= True;
    if not Hit then
      Exit(Fail(pPath, 'value is not one of the enum'));
  end;
  var C: TJSONValue:= TJSONObject(pSchema).GetValue('const');
  if (C <> nil) and not TS19Json.Equal(C, pData) then
    Result:= Fail(pPath, 'value is not the const');
end;

function TS19Schema.WalkString(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var S: string:= TJSONString(pData).Value;
  var V: TJSONValue:= TJSONObject(pSchema).GetValue('minLength');
  if (V is TJSONNumber) and (Length(S) < TJSONNumber(V).AsInt) then
    Exit(Fail(pPath, 'string shorter than minLength'));
  V:= TJSONObject(pSchema).GetValue('maxLength');
  if (V is TJSONNumber) and (Length(S) > TJSONNumber(V).AsInt) then
    Exit(Fail(pPath, 'string longer than maxLength'));
  V:= TJSONObject(pSchema).GetValue('pattern');
  if (V is TJSONString) and not TRegEx.IsMatch(S, TJSONString(V).Value) then
    Result:= Fail(pPath, 'string does not match pattern ' + TJSONString(V).Value);
end;

function TS19Schema.WalkNumber(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var N: Double:= TJSONNumber(pData).AsDouble;
  var V: TJSONValue:= TJSONObject(pSchema).GetValue('minimum');
  if (V is TJSONNumber) and (N < TJSONNumber(V).AsDouble) then
    Exit(Fail(pPath, 'number below minimum'));
  V:= TJSONObject(pSchema).GetValue('maximum');
  if (V is TJSONNumber) and (N > TJSONNumber(V).AsDouble) then
    Exit(Fail(pPath, 'number above maximum'));
  V:= TJSONObject(pSchema).GetValue('exclusiveMinimum');
  if (V is TJSONNumber) and (N <= TJSONNumber(V).AsDouble) then
    Exit(Fail(pPath, 'number not above exclusiveMinimum'));
  V:= TJSONObject(pSchema).GetValue('exclusiveMaximum');
  if (V is TJSONNumber) and (N >= TJSONNumber(V).AsDouble) then
    Exit(Fail(pPath, 'number not below exclusiveMaximum'));
  V:= TJSONObject(pSchema).GetValue('multipleOf');
  if (V is TJSONNumber) and (TJSONNumber(V).AsDouble > 0) and (Frac(N / TJSONNumber(V).AsDouble) <> 0) then
    Result:= Fail(pPath, 'number is not a multipleOf');
end;

function TS19Schema.WalkArray(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var Arr: TJSONArray:= TJSONArray(pData);
  var V: TJSONValue:= TJSONObject(pSchema).GetValue('minItems');
  if (V is TJSONNumber) and (Arr.Count < TJSONNumber(V).AsInt) then
    Exit(Fail(pPath, 'fewer items than minItems'));
  V:= TJSONObject(pSchema).GetValue('maxItems');
  if (V is TJSONNumber) and (Arr.Count > TJSONNumber(V).AsInt) then
    Exit(Fail(pPath, 'more items than maxItems'));
  V:= TJSONObject(pSchema).GetValue('uniqueItems');
  if (V is TJSONBool) and TJSONBool(V).AsBoolean then
    for var I: Integer:= 0 to Arr.Count - 1 do
      for var J: Integer:= I + 1 to Arr.Count - 1 do
        if TS19Json.Equal(Arr.Items[I], Arr.Items[J]) then
          Exit(Fail(pPath, 'items ' + IntToStr(I) + ' and ' + IntToStr(J) + ' are equal (uniqueItems)'));
  var It: TJSONValue:= TJSONObject(pSchema).GetValue('items');
  var Extra: TJSONValue:= TJSONObject(pSchema).GetValue('additionalItems');
  for var I: Integer:= 0 to Arr.Count - 1 do
  begin
    var Sub: TJSONValue:= It;
    if It is TJSONArray then
      Sub:= (if I < TJSONArray(It).Count then TJSONArray(It).Items[I] else Extra);
    if (Sub <> nil) and not Walk(Sub, Arr.Items[I], pPath + '/' + IntToStr(I)) then
      Exit(False);
  end;
end;

function TS19Schema.WalkProperties(pSchema: TJSONObject; pData: TJSONObject; const pPath: string): Boolean;
begin
  Result:= True;
  var Props: TJSONValue:= pSchema.GetValue('properties');
  var Extra: TJSONValue:= pSchema.GetValue('additionalProperties');
  for var P: TJSONPair in pData do
  begin
    var Name: string:= P.JsonString.Value;
    var Sub: TJSONValue:= nil;
    if Props is TJSONObject then
      Sub:= TJSONObject(Props).GetValue(Name);
    if Sub = nil then
      Sub:= Extra;
    if (Sub <> nil) and not Walk(Sub, P.JsonValue, pPath + '/' + Name) then
      Exit(False);
  end;
end;

function TS19Schema.WalkObject(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  var Obj: TJSONObject:= TJSONObject(pData);
  var Req: TJSONValue:= TJSONObject(pSchema).GetValue('required');
  if Req is TJSONArray then
    for var R: TJSONValue in TJSONArray(Req) do
      if Obj.GetValue(R.Value) = nil then
        Exit(Fail(pPath, 'required member ' + R.Value + ' is missing'));
  var V: TJSONValue:= TJSONObject(pSchema).GetValue('minProperties');
  if (V is TJSONNumber) and (Obj.Count < TJSONNumber(V).AsInt) then
    Exit(Fail(pPath, 'fewer members than minProperties'));
  V:= TJSONObject(pSchema).GetValue('maxProperties');
  if (V is TJSONNumber) and (Obj.Count > TJSONNumber(V).AsInt) then
    Exit(Fail(pPath, 'more members than maxProperties'));
  var Dep: TJSONValue:= TJSONObject(pSchema).GetValue('dependencies');
  if Dep is TJSONObject then
    for var D: TJSONPair in TJSONObject(Dep) do
    begin
      if Obj.GetValue(D.JsonString.Value) = nil then
        Continue;
      if D.JsonValue is TJSONArray then
      begin
        for var Need: TJSONValue in TJSONArray(D.JsonValue) do
          if Obj.GetValue(Need.Value) = nil then
            Exit(Fail(pPath, 'member ' + D.JsonString.Value + ' needs ' + Need.Value));
      end
      else if not Walk(D.JsonValue, pData, pPath) then
        Exit(False);
    end;
  Result:= WalkProperties(TJSONObject(pSchema), Obj, pPath);
end;

function TS19Schema.WalkCombinators(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var All: TJSONValue:= TJSONObject(pSchema).GetValue('allOf');
  if All is TJSONArray then
    for var S: TJSONValue in TJSONArray(All) do
      if not Walk(S, pData, pPath) then
        Exit(False);
  var Any: TJSONValue:= TJSONObject(pSchema).GetValue('anyOf');
  if Any is TJSONArray then
  begin
    var Hit: Boolean:= False;
    for var S: TJSONValue in TJSONArray(Any) do
      if Quiet(S, pData) then
        Hit:= True;
    if not Hit then
      Exit(Fail(pPath, 'no anyOf branch matches'));
  end;
  var One: TJSONValue:= TJSONObject(pSchema).GetValue('oneOf');
  if One is TJSONArray then
  begin
    var N: Integer:= 0;
    for var S: TJSONValue in TJSONArray(One) do
      if Quiet(S, pData) then
        Inc(N);
    if N <> 1 then
      Exit(Fail(pPath, IntToStr(N) + ' oneOf branches match (exactly 1 required)'));
  end;
  var Neg: TJSONValue:= TJSONObject(pSchema).GetValue('not');
  if (Neg <> nil) and Quiet(Neg, pData) then
    Result:= Fail(pPath, 'the not schema matches');
end;

function TS19Schema.WalkConditional(pSchema, pData: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var Cond: TJSONValue:= TJSONObject(pSchema).GetValue('if');
  if Cond = nil then
    Exit;
  var Branch: TJSONValue:= (if Quiet(Cond, pData) then TJSONObject(pSchema).GetValue('then') else TJSONObject(pSchema).GetValue('else'));
  if Branch <> nil then
    Result:= Walk(Branch, pData, pPath);
end;

end.
