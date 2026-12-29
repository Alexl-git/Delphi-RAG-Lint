unit DLT.JsonSchema;

/// <summary>Checks a JSON document against a JSON schema of draft 7, as far as the CycloneDX schema uses it, and builds that schema in one piece.</summary>
/// <remarks>A word of the schema this unit does not know is an exception, never a silent pass. Of the formats only date-time is looked at; the others
/// (iri-reference, idn-email) are notes for the reader in draft 7. Took the place of Test-Json of PowerShell 7.</remarks>

interface

uses
  System.JSON,
  System.SysUtils;

type
  /// <summary>The schema holds a word this unit does not know, or points to a definition that is not there.</summary>
  EDLJsonSchema = class(Exception);

  /// <summary>One schema and the check of documents against it.</summary>
  TDLJsonSchema = class
  strict private
    FRoot: TJSONObject;
    function AllOf(pItems: TJSONArray; pValue: TJSONValue; const pAt: string): string;
    function ArrayFault(pSchema: TJSONObject; pItems: TJSONArray; const pAt: string): string;
    function Fault(pSchema, pValue: TJSONValue; const pAt: string): string;
    function Matching(pItems: TJSONArray; pValue: TJSONValue; const pAt: string): Integer;
    function ObjectFault(pSchema, pObject: TJSONObject; const pAt: string): string;
    function Target(const pRef: string): TJSONValue;
  public
    /// <summary>Reads a schema.</summary>
    /// <param name="pText">Its JSON text.</param>
    /// <exception cref="EDLJsonSchema">It is not a JSON object.</exception>
    constructor Create(const pText: string);
    /// <summary>Frees the schema.</summary>
    destructor Destroy; override;
    /// <summary>Checks a document.</summary>
    /// <param name="pJson">Its text.</param>
    /// <returns>'' when it is valid, else the first fault with its place.</returns>
    /// <exception cref="EDLJsonSchema">The schema uses a word this unit does not know.</exception>
    function Check(const pJson: string): string;
    /// <summary>The CycloneDX 1.6 schema with the two files it points to put in: the list of SPDX licences, and any object for a signature.</summary>
    /// <param name="pDir">Folder with bom-1.6.schema.json and spdx.schema.json.</param>
    /// <returns>The JSON text.</returns>
    class function CycloneDx(const pDir: string): string; static;
    /// <summary>Checks a document against the CycloneDX 1.6 schema of this repository.</summary>
    /// <param name="pJson">Its text.</param>
    /// <returns>'' when it is valid, else the first fault with its place.</returns>
    class function CycloneDxFault(const pJson: string): string; static;
  end;

implementation

uses
  System.DateUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Paths;

const
  WORDS: array[0..34] of string = ('$schema', '$id', '$comment', 'title', 'description', 'default', 'examples', 'definitions', 'meta:enum', 'deprecated', 'readOnly', '$ref',
    'type', 'enum', 'const', 'allOf', 'anyOf', 'oneOf', 'not', 'properties', 'required', 'additionalProperties', 'dependencies', 'items', 'additionalItems', 'minItems', 'maxItems',
    'uniqueItems', 'pattern', 'format', 'minLength', 'maxLength', 'minimum', 'maximum', 'exclusiveMinimum');
  LOCAL_REF = '#/';

function IsBool(pValue: TJSONValue; pWanted: Boolean): Boolean;
begin
  Result:= (pValue is TJSONBool) and (TJSONBool(pValue).AsBoolean = pWanted);
end;

{ Equal as JSON: the order of the members of an object means nothing. }
function Same(pA, pB: TJSONValue): Boolean;  // dl:ok too-many-exit-points@b5d4 -- TESTS312: one exit for each kind of value
begin
  if (pA is TJSONObject) and (pB is TJSONObject) then
  begin
    var A: TJSONObject:= TJSONObject(pA);
    var B: TJSONObject:= TJSONObject(pB);
    if A.Count <> B.Count then Exit(False);
    for var P: TJSONPair in A do
    begin
      var Other: TJSONValue:= B.Values[P.JsonString.Value];
      if (Other = nil) or not Same(P.JsonValue, Other) then Exit(False);
    end;
    Exit(True);
  end;
  if (pA is TJSONArray) and (pB is TJSONArray) then
  begin
    if TJSONArray(pA).Count <> TJSONArray(pB).Count then Exit(False);
    for var I: Integer:= 0 to TJSONArray(pA).Count - 1 do
      if not Same(TJSONArray(pA).Items[I], TJSONArray(pB).Items[I]) then Exit(False);
    Exit(True);
  end;
  if (pA is TJSONNumber) and (pB is TJSONNumber) then Exit(TJSONNumber(pA).AsDouble = TJSONNumber(pB).AsDouble);
  Result:= (pA.ClassType = pB.ClassType) and (pA.Value = pB.Value);
end;

function IsOfType(pValue: TJSONValue; const pType: string): Boolean;
begin
  case IndexStr(pType, ['object', 'array', 'string', 'boolean', 'null', 'number', 'integer']) of
    0: Result:= pValue is TJSONObject;
    1: Result:= pValue is TJSONArray;
    2: Result:= (pValue is TJSONString) and (pValue is not TJSONNumber);
    3: Result:= pValue is TJSONBool;
    4: Result:= pValue is TJSONNull;
    5: Result:= pValue is TJSONNumber;
    6: Result:= (pValue is TJSONNumber) and (Frac(TJSONNumber(pValue).AsDouble) = 0);
  else
    raise EDLJsonSchema.CreateFmt('unknown type "%s"', [pType]);
  end;
end;

function TypeFault(pType, pValue: TJSONValue; const pAt: string): string;
begin
  if pType = nil then Exit('');
  if pType is not TJSONArray then Exit(if IsOfType(pValue, pType.Value) then '' else Format('%s: not of the type %s', [pAt, pType.Value]));
  for var T: TJSONValue in TJSONArray(pType) do
    if IsOfType(pValue, T.Value) then Exit('');
  Result:= Format('%s: of none of the types %s', [pAt, pType.ToJSON]);
end;

function EnumFault(pSchema: TJSONObject; pValue: TJSONValue; const pAt: string): string;
begin
  Result:= '';
  var Only: TJSONValue:= pSchema.Values['const'];
  if (Only <> nil) and not Same(Only, pValue) then Exit(Format('%s: not %s', [pAt, Only.ToJSON]));
  var List: TJSONValue:= pSchema.Values['enum'];
  if List = nil then Exit;
  for var E: TJSONValue in List as TJSONArray do
    if Same(E, pValue) then Exit;
  Result:= Format('%s: %s is not in the list of values', [pAt, pValue.ToJSON]);
end;

function TextFault(pSchema: TJSONObject; const pText, pAt: string): string;
var
  Limit: Integer;
  Pattern: string;
  When: TDateTime;
begin
  if pSchema.TryGetValue<Integer>('minLength', Limit) and (Length(pText) < Limit) then Exit(Format('%s: shorter than %d', [pAt, Limit]));
  if pSchema.TryGetValue<Integer>('maxLength', Limit) and (Length(pText) > Limit) then Exit(Format('%s: longer than %d', [pAt, Limit]));
  if (pSchema.Values['pattern'] <> nil) and not TRegEx.IsMatch(pText, pSchema.Values['pattern'].Value) then
    Exit(Format('%s: "%s" does not match %s', [pAt, pText, pSchema.Values['pattern'].Value]));
  Pattern:= if pSchema.Values['format'] = nil then '' else pSchema.Values['format'].Value;
  if (Pattern = 'date-time') and not (TRegEx.IsMatch(pText, '^\d{4}-\d\d-\d\d[Tt]\d\d:\d\d:\d\d(\.\d+)?([Zz]|[-+]\d\d:\d\d)$') and TryISO8601ToDate(pText.ToUpper, When)) then
    Exit(Format('%s: "%s" is no date-time', [pAt, pText]));
  Result:= '';
end;

function NumberFault(pSchema: TJSONObject; pNumber: Double; const pAt: string): string;
var
  Limit: Double;
begin
  if pSchema.TryGetValue<Double>('minimum', Limit) and (pNumber < Limit) then Exit(Format('%s: below %g', [pAt, Limit]));
  if pSchema.TryGetValue<Double>('maximum', Limit) and (pNumber > Limit) then Exit(Format('%s: above %g', [pAt, Limit]));
  if pSchema.TryGetValue<Double>('exclusiveMinimum', Limit) and (pNumber <= Limit) then Exit(Format('%s: not above %g', [pAt, Limit]));
  Result:= '';
end;

{ The first name of a list that an object does not have; '' = all are there. }
function Missing(pNames: TJSONArray; pObject: TJSONObject): string;
begin
  for var N: TJSONValue in pNames do
    if pObject.Values[N.Value] = nil then Exit(N.Value);
  Result:= '';
end;

constructor TDLJsonSchema.Create(const pText: string);
begin
  inherited Create;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  if Root is not TJSONObject then
  begin
    Root.Free;
    raise EDLJsonSchema.Create('the schema is no JSON object');
  end;
  FRoot:= TJSONObject(Root);
end;

destructor TDLJsonSchema.Destroy;
begin
  FRoot.Free;
  inherited;
end;

function TDLJsonSchema.Target(const pRef: string): TJSONValue;
begin
  if pRef = '#' then Exit(FRoot);
  if not pRef.StartsWith(LOCAL_REF) then raise EDLJsonSchema.CreateFmt('a pointer into another file: %s', [pRef]);
  Result:= FRoot;
  for var Name: string in pRef.Substring(Length(LOCAL_REF)).Split(['/']) do
    if Result is TJSONObject then Result:= TJSONObject(Result).Values[Name] else Result:= nil;
  if Result = nil then raise EDLJsonSchema.CreateFmt('nothing at %s', [pRef]);
end;

function TDLJsonSchema.AllOf(pItems: TJSONArray; pValue: TJSONValue; const pAt: string): string;
begin
  Result:= '';
  for var S: TJSONValue in pItems do
  begin
    Result:= Fault(S, pValue, pAt);
    if Result <> '' then Exit;
  end;
end;

{ How many schemas of a list the value fits. }
function TDLJsonSchema.Matching(pItems: TJSONArray; pValue: TJSONValue; const pAt: string): Integer;
begin
  Result:= 0;
  for var S: TJSONValue in pItems do
    if Fault(S, pValue, pAt) = '' then Inc(Result);
end;

function TDLJsonSchema.ArrayFault(pSchema: TJSONObject; pItems: TJSONArray; const pAt: string): string;
var
  Limit: Integer;
begin
  if pSchema.TryGetValue<Integer>('minItems', Limit) and (pItems.Count < Limit) then Exit(Format('%s: fewer than %d', [pAt, Limit]));
  if pSchema.TryGetValue<Integer>('maxItems', Limit) and (pItems.Count > Limit) then Exit(Format('%s: more than %d', [pAt, Limit]));
  if IsBool(pSchema.Values['uniqueItems'], True) then
    for var I: Integer:= 1 to pItems.Count - 1 do
      for var J: Integer:= 0 to I - 1 do
        if Same(pItems.Items[I], pItems.Items[J]) then Exit(Format('%s: %d and %d are the same', [pAt, J, I]));
  Result:= '';
  var Each: TJSONValue:= pSchema.Values['items'];
  for var I: Integer:= 0 to pItems.Count - 1 do
  begin
    var S: TJSONValue:= Each;
    { a list of schemas: one for each place, additionalItems for the rest }
    if Each is TJSONArray then S:= if I < TJSONArray(Each).Count then TJSONArray(Each).Items[I] else pSchema.Values['additionalItems'];
    if S <> nil then Result:= Fault(S, pItems.Items[I], Format('%s[%d]', [pAt, I]));
    if Result <> '' then Exit;
  end;
end;

function TDLJsonSchema.ObjectFault(pSchema, pObject: TJSONObject; const pAt: string): string;
begin
  Result:= '';
  if pSchema.Values['required'] <> nil then
  begin
    var Name: string:= Missing(pSchema.Values['required'] as TJSONArray, pObject);
    if Name <> '' then Exit(Format('%s: "%s" is missing', [pAt, Name]));
  end;
  if pSchema.Values['dependencies'] <> nil then
    for var D: TJSONPair in pSchema.Values['dependencies'] as TJSONObject do
    begin
      if pObject.Values[D.JsonString.Value] = nil then Continue;
      if D.JsonValue is TJSONArray then
      begin
        var Name: string:= Missing(TJSONArray(D.JsonValue), pObject);
        if Name <> '' then Result:= Format('%s: "%s" needs "%s"', [pAt, D.JsonString.Value, Name]);
      end
      else Result:= Fault(D.JsonValue, pObject, pAt);
      if Result <> '' then Exit;
    end;
  var Known: TJSONObject:= pSchema.Values['properties'] as TJSONObject;
  for var P: TJSONPair in pObject do
  begin
    var S: TJSONValue:= nil;
    if Known <> nil then S:= Known.Values[P.JsonString.Value];
    if S = nil then S:= pSchema.Values['additionalProperties'];
    if IsBool(S, False) then Exit(Format('%s: "%s" is not allowed', [pAt, P.JsonString.Value]));
    if S <> nil then Result:= Fault(S, P.JsonValue, pAt + '.' + P.JsonString.Value);
    if Result <> '' then Exit;
  end;
end;

function TDLJsonSchema.Fault(pSchema, pValue: TJSONValue; const pAt: string): string;
begin
  if pSchema is TJSONBool then Exit(if TJSONBool(pSchema).AsBoolean then '' else pAt + ': nothing is allowed here');
  if pSchema is not TJSONObject then raise EDLJsonSchema.CreateFmt('%s: a schema is an object or a truth value', [pAt]);
  var S: TJSONObject:= TJSONObject(pSchema);
  for var P: TJSONPair in S do
    if not MatchStr(P.JsonString.Value, WORDS) then raise EDLJsonSchema.CreateFmt('unknown word "%s" in the schema', [P.JsonString.Value]);
  { in draft 7 nothing beside a pointer counts }
  if S.Values['$ref'] <> nil then Exit(Fault(Target(S.Values['$ref'].Value), pValue, pAt));
  Result:= TypeFault(S.Values['type'], pValue, pAt);
  if Result = '' then Result:= EnumFault(S, pValue, pAt);
  if (Result = '') and (S.Values['allOf'] <> nil) then Result:= AllOf(S.Values['allOf'] as TJSONArray, pValue, pAt);
  if (Result = '') and (S.Values['anyOf'] <> nil) and (Matching(S.Values['anyOf'] as TJSONArray, pValue, pAt) = 0) then Result:= pAt + ': fits none of anyOf';
  if (Result = '') and (S.Values['oneOf'] <> nil) then
  begin
    var Count: Integer:= Matching(S.Values['oneOf'] as TJSONArray, pValue, pAt);
    if Count <> 1 then Result:= Format('%s: fits %d of oneOf', [pAt, Count]);
  end;
  if (Result = '') and (S.Values['not'] <> nil) and (Fault(S.Values['not'], pValue, pAt) = '') then Result:= pAt + ': fits what it must not be';
  if Result <> '' then Exit;
  if pValue is TJSONObject then Result:= ObjectFault(S, TJSONObject(pValue), pAt)
  else if pValue is TJSONArray then Result:= ArrayFault(S, TJSONArray(pValue), pAt)
  else if pValue is TJSONNumber then Result:= NumberFault(S, TJSONNumber(pValue).AsDouble, pAt)
  else if pValue is TJSONString then Result:= TextFault(S, pValue.Value, pAt);
end;

function TDLJsonSchema.Check(const pJson: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if Doc = nil then Exit('no JSON');
  try
    Result:= Fault(FRoot, Doc, '$');
  finally
    Doc.Free;
  end;
end;

class function TDLJsonSchema.CycloneDx(const pDir: string): string;
const
  LICENCES = '"$ref": "spdx.schema.json"';
  SIGNATURE = '"$ref": "jsf-0.82.schema.json#/definitions/signature"';
begin
  var Spdx: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(pDir, 'spdx.schema.json')));
  try
    Result:= TFile.ReadAllText(TPath.Combine(pDir, 'bom-1.6.schema.json')).Replace(LICENCES, '"type": "string", "enum": ' + Spdx.GetValue<TJSONArray>('enum').ToJSON)
      .Replace(SIGNATURE, '"type": "object"');
  finally
    Spdx.Free;
  end;
end;

class function TDLJsonSchema.CycloneDxFault(const pJson: string): string;
begin
  var Schema: TDLJsonSchema:= TDLJsonSchema.Create(CycloneDx(TDLPaths.Repo('tests\fixtures\sbom\schema')));
  try
    Result:= Schema.Check(pJson);
  finally
    Schema.Free;
  end;
end;

end.
