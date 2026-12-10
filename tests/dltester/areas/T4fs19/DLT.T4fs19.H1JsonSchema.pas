unit DLT.T4fs19.H1JsonSchema;

/// <summary>A small JSON Schema (draft-07) validator, the Delphi stand-in for PowerShell 7's Test-Json -SchemaFile as run_v156_SBOM1.ps1 uses it against the vendored CycloneDX 1.6 schema.</summary>
/// <remarks>Supports the keywords the CycloneDX 1.6 schema uses: $ref (local #/... pointers), type, enum, const, pattern, minLength, maxLength, minimum, maximum, items (schema or tuple), additionalItems, minItems, maxItems, uniqueItems, contains, required, properties, additionalProperties, anyOf, oneOf, allOf, not, if/then/else. "format" is an annotation (not asserted), as in draft-07 validators run with default options. Unknown keywords are ignored. Not thread-safe; one instance per schema document.</remarks>

interface

uses
  System.JSON;

type
  /// <summary>Validates JSON instances against one schema document.</summary>
  TH1JsonSchema = class
  public
    /// <summary>Creates a validator over a parsed schema document.</summary>
    /// <param name="pRoot">The schema document; not owned, must outlive the validator.</param>
    constructor Create(pRoot: TJSONValue);
    /// <summary>Validates a JSON text.</summary>
    /// <param name="pJsonText">The instance as JSON text.</param>
    /// <returns>True when the text parses and satisfies the schema; False when it does not parse or violates it (see Why).</returns>
    function Valid(const pJsonText: string): Boolean;
    /// <summary>The first violation found by the last Valid call (path and message); empty when it was valid.</summary>
    /// <returns>The violation text.</returns>
    function Why: string;
  strict private
    FRoot: TJSONValue;
    FWhy: string;
    function Fail(const pPath, pMsg: string): Boolean;
    function Resolve(const pRef: string): TJSONValue;
    function CheckScalar(pSchema: TJSONObject; pInst: TJSONValue; const pPath: string): Boolean;
    function CheckObject(pSchema: TJSONObject; pInst: TJSONObject; const pPath: string): Boolean;
    function CheckArray(pSchema: TJSONObject; pInst: TJSONArray; const pPath: string): Boolean;
    function CheckCombinators(pSchema: TJSONObject; pInst: TJSONValue; const pPath: string): Boolean;
    function Check(pSchema, pInst: TJSONValue; const pPath: string): Boolean;
  end;
implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions;

/// <summary>Whether an instance has a JSON Schema primitive type.</summary>
/// <param name="pInst">The instance value.</param>
/// <param name="pType">Schema type name.</param>
/// <returns>True when the instance is of that type (an unknown type name accepts everything).</returns>
function TypeOk(pInst: TJSONValue; const pType: string): Boolean;
begin
  case IndexStr(pType, ['object', 'array', 'string', 'boolean', 'null', 'number', 'integer']) of
    0: Result:= pInst is TJSONObject;  // dl:ok case-magic-numbers@1886 -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
    1: Result:= pInst is TJSONArray;  // dl:ok case-magic-numbers@5647 -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
    2: Result:= pInst is TJSONString;  // dl:ok case-magic-numbers@e894 -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
    3: Result:= pInst is TJSONBool;  // dl:ok case-magic-numbers@4688 -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
    4: Result:= pInst is TJSONNull;  // dl:ok case-magic-numbers@9019 -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
    5: Result:= pInst is TJSONNumber;  // dl:ok case-magic-numbers@fad3 -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
    6: Result:= (pInst is TJSONNumber) and (Frac(TJSONNumber(pInst).AsDouble) = 0);  // dl:ok case-magic-numbers@95ab -- REVIEWED 2026-12-09 DTEST4F: case index of IndexStr over the fixed JSON type-name list on the line above
  else
    Result:= True;
  end;
end;
constructor TH1JsonSchema.Create(pRoot: TJSONValue);
begin
  inherited Create;
  FRoot:= pRoot;
end;

function TH1JsonSchema.Valid(const pJsonText: string): Boolean;
begin
  FWhy:= '';
  var J: TJSONValue:= nil;
  try
    J:= TJSONObject.ParseJSONValue(pJsonText);
  except
    on Exception do
      J:= nil;
  end;
  if J = nil then
    Exit(Fail('$', 'is not valid JSON'));
  try
    Result:= Check(FRoot, J, '$');
  finally
    J.Free;
  end;
end;


function TH1JsonSchema.Why: string;
begin
  Result:= FWhy;
end;

function TH1JsonSchema.Fail(const pPath, pMsg: string): Boolean;
begin
  if FWhy = '' then
    FWhy:= pPath + ': ' + pMsg;
  Result:= False;
end;

function TH1JsonSchema.Resolve(const pRef: string): TJSONValue;
begin
  Result:= nil;
  if not pRef.StartsWith('#') then
    Exit;
  Result:= FRoot;
  for var Part: string in pRef.Substring(1).Split(['/']) do
  begin
    if Part = '' then
      Continue;
    var Key: string:= Part.Replace('~1', '/').Replace('~0', '~');
    Result:= (if Result is TJSONObject then TJSONObject(Result).GetValue(Key) else nil);
    if Result = nil then
      Exit;
  end;
end;

function TH1JsonSchema.CheckScalar(pSchema: TJSONObject; pInst: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var V: TJSONValue:= pSchema.GetValue('pattern');
  if (V <> nil) and (pInst is TJSONString) and not TRegEx.IsMatch(pInst.Value, V.Value) then
    Result:= Fail(pPath, 'does not match pattern ' + V.Value);
  V:= pSchema.GetValue('minLength');
  if Result and (V <> nil) and (pInst is TJSONString) and (Length(pInst.Value) < StrToInt(V.Value)) then
    Result:= Fail(pPath, 'shorter than minLength');
  V:= pSchema.GetValue('maxLength');
  if Result and (V <> nil) and (pInst is TJSONString) and (Length(pInst.Value) > StrToInt(V.Value)) then
    Result:= Fail(pPath, 'longer than maxLength');
  if pInst is TJSONNumber then
  begin
    var N: Double:= TJSONNumber(pInst).AsDouble;
    V:= pSchema.GetValue('minimum');
    if Result and (V <> nil) and (N < TJSONNumber(V).AsDouble) then
      Result:= Fail(pPath, 'below minimum');
    V:= pSchema.GetValue('maximum');
    if Result and (V <> nil) and (N > TJSONNumber(V).AsDouble) then
      Result:= Fail(pPath, 'above maximum');
  end;
end;

function TH1JsonSchema.CheckObject(pSchema: TJSONObject; pInst: TJSONObject; const pPath: string): Boolean;  // dl:ok too-many-exit-points@65eb -- REVIEWED 2026-12-09 DTEST4F: guard-clause validator, each Exit is one distinct schema violation
begin
  Result:= True;
  var Req: TJSONValue:= pSchema.GetValue('required');
  if Req is TJSONArray then
    for var R: TJSONValue in TJSONArray(Req) do
      if pInst.GetValue(R.Value) = nil then
        Exit(Fail(pPath, 'required member ' + R.Value + ' is missing'));
  var Props: TJSONValue:= pSchema.GetValue('properties');
  var Extra: TJSONValue:= pSchema.GetValue('additionalProperties');
  for var P: TJSONPair in pInst do
  begin
    var Sub: TJSONValue:= nil;
    if Props is TJSONObject then
      Sub:= TJSONObject(Props).GetValue(P.JsonString.Value);
    if Sub <> nil then
    begin
      if not Check(Sub, P.JsonValue, pPath + '/' + P.JsonString.Value) then
        Exit(False);
    end
    else if Extra is TJSONBool then
    begin
      if not TJSONBool(Extra).AsBoolean then
        Exit(Fail(pPath, 'additional member ' + P.JsonString.Value + ' is not allowed'));
    end
    else if (Extra is TJSONObject) and not Check(Extra, P.JsonValue, pPath + '/' + P.JsonString.Value) then
      Exit(False);
  end;
  var Deps: TJSONValue:= pSchema.GetValue('dependencies');
  if Deps is TJSONObject then
    for var D: TJSONPair in TJSONObject(Deps) do
      if pInst.GetValue(D.JsonString.Value) <> nil then
      begin
        if D.JsonValue is TJSONArray then
        begin
          for var N: TJSONValue in TJSONArray(D.JsonValue) do
            if pInst.GetValue(N.Value) = nil then
              Exit(Fail(pPath, 'dependency ' + N.Value + ' of ' + D.JsonString.Value + ' is missing'));
        end
        else if not Check(D.JsonValue, pInst, pPath) then
          Exit(False);
      end;
end;

function TH1JsonSchema.CheckArray(pSchema: TJSONObject; pInst: TJSONArray; const pPath: string): Boolean;
begin
  Result:= True;
  var V: TJSONValue:= pSchema.GetValue('minItems');
  if (V <> nil) and (pInst.Count < StrToInt(V.Value)) then
    Exit(Fail(pPath, 'fewer than minItems'));
  V:= pSchema.GetValue('maxItems');
  if (V <> nil) and (pInst.Count > StrToInt(V.Value)) then
    Exit(Fail(pPath, 'more than maxItems'));
  V:= pSchema.GetValue('uniqueItems');
  if (V is TJSONBool) and TJSONBool(V).AsBoolean then
  begin
    var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var E: TJSONValue in pInst do
        if Seen.ContainsKey(E.ToJSON) then
          Exit(Fail(pPath, 'items are not unique'))
        else
          Seen.Add(E.ToJSON, True);
    finally
      Seen.Free;
    end;
  end;
  var Items: TJSONValue:= pSchema.GetValue('items');
  var Add: TJSONValue:= pSchema.GetValue('additionalItems');
  for var I: Integer:= 0 to pInst.Count - 1 do
  begin
    var Sub: TJSONValue:= nil;
    if Items is TJSONArray then
    begin
      if I < TJSONArray(Items).Count then
        Sub:= TJSONArray(Items).Items[I]
      else if Add <> nil then
        Sub:= Add;
    end
    else
      Sub:= Items;
    if (Sub <> nil) and not Check(Sub, pInst.Items[I], pPath + '/' + IntToStr(I)) then
      Exit(False);
  end;
  var Cont: TJSONValue:= pSchema.GetValue('contains');
  if Cont <> nil then
  begin
    var Hit: Boolean:= False;
    var Saved: string:= FWhy;
    for var E: TJSONValue in pInst do
      if Check(Cont, E, pPath) then
        Hit:= True;
    FWhy:= Saved;
    if not Hit then
      Exit(Fail(pPath, 'no item satisfies contains'));
  end;
end;

function TH1JsonSchema.CheckCombinators(pSchema: TJSONObject; pInst: TJSONValue; const pPath: string): Boolean;
begin
  Result:= True;
  var Saved: string:= FWhy;
  var V: TJSONValue:= pSchema.GetValue('allOf');
  if V is TJSONArray then
    for var S: TJSONValue in TJSONArray(V) do
      if not Check(S, pInst, pPath) then
        Exit(False);
  V:= pSchema.GetValue('anyOf');
  if V is TJSONArray then
  begin
    var Hit: Boolean:= False;
    for var S: TJSONValue in TJSONArray(V) do
      if not Hit then
        Hit:= Check(S, pInst, pPath);
    FWhy:= Saved;
    if not Hit then
      Exit(Fail(pPath, 'matches none of anyOf'));
  end;
  V:= pSchema.GetValue('oneOf');
  if V is TJSONArray then
  begin
    var Count: Integer:= 0;
    for var S: TJSONValue in TJSONArray(V) do
      if Check(S, pInst, pPath) then
        Inc(Count);
    FWhy:= Saved;
    if Count <> 1 then
      Exit(Fail(pPath, 'matches ' + IntToStr(Count) + ' of oneOf (want exactly 1)'));
  end;
  V:= pSchema.GetValue('not');
  if V <> nil then
  begin
    var Hit: Boolean:= Check(V, pInst, pPath);
    FWhy:= Saved;
    if Hit then
      Exit(Fail(pPath, 'matches the not schema'));
  end;
  V:= pSchema.GetValue('if');
  if V <> nil then
  begin
    var Cond: Boolean:= Check(V, pInst, pPath);
    FWhy:= Saved;
    var Branch: TJSONValue:= pSchema.GetValue(if Cond then 'then' else 'else');
    if (Branch <> nil) and not Check(Branch, pInst, pPath) then
      Exit(False);
  end;
end;

function TH1JsonSchema.Check(pSchema, pInst: TJSONValue; const pPath: string): Boolean;  // dl:ok too-many-exit-points@6f82 -- REVIEWED 2026-12-09 DTEST4F: guard-clause validator, each Exit is one distinct schema violation
begin
  if pSchema is TJSONBool then
    Exit(TJSONBool(pSchema).AsBoolean or Fail(pPath, 'schema false'));
  if pSchema is not TJSONObject then
    Exit(True);
  var Sch: TJSONObject:= TJSONObject(pSchema);
  var Ref: TJSONValue:= Sch.GetValue('$ref');
  if Ref <> nil then
  begin
    var Target: TJSONValue:= Resolve(Ref.Value);
    if Target = nil then
      Exit(Fail(pPath, 'unresolved $ref ' + Ref.Value));
    Exit(Check(Target, pInst, pPath));
  end;
  var Ty: TJSONValue:= Sch.GetValue('type');
  if Ty is TJSONString then
  begin
    if not TypeOk(pInst, Ty.Value) then
      Exit(Fail(pPath, 'is not of type ' + Ty.Value));
  end
  else if Ty is TJSONArray then
  begin
    var Hit: Boolean:= False;
    for var T: TJSONValue in TJSONArray(Ty) do
      Hit:= Hit or TypeOk(pInst, T.Value);
    if not Hit then
      Exit(Fail(pPath, 'is none of the allowed types'));
  end;
  var En: TJSONValue:= Sch.GetValue('enum');
  if En is TJSONArray then
  begin
    var Hit: Boolean:= False;
    for var E: TJSONValue in TJSONArray(En) do
      Hit:= Hit or (E.ToJSON = pInst.ToJSON);
    if not Hit then
      Exit(Fail(pPath, 'is not one of the enum values (' + pInst.ToJSON + ')'));
  end;
  var Cn: TJSONValue:= Sch.GetValue('const');
  if (Cn <> nil) and (Cn.ToJSON <> pInst.ToJSON) then
    Exit(Fail(pPath, 'is not the const value'));
  if not CheckScalar(Sch, pInst, pPath) then
    Exit(False);
  if (pInst is TJSONObject) and not CheckObject(Sch, TJSONObject(pInst), pPath) then
    Exit(False);
  if (pInst is TJSONArray) and not CheckArray(Sch, TJSONArray(pInst), pPath) then
    Exit(False);
  Result:= CheckCombinators(Sch, pInst, pPath);
end;

end.
