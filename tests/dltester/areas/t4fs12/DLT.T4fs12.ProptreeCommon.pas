unit DLT.T4fs12.ProptreeCommon;

/// <summary>Shared helpers of the t4fs12 proptree twins (DTEST4F slice 12, helper h3): the proptree JSON of a spawned engine on a scratch DB, its node list, and the runners' text renderings of one node.</summary>
/// <remarks>Every call is a spawned engine process (TDLProcess) on a scratch index DB (TT4fDb.Guard on every --db); stdout only is parsed, as the runners discard stderr. The JSON helpers never raise: an empty or unparsable document gives nil, the runners' `return $null`. Booleans print as True / False and a missing or null key as '' (PowerShell's string conversion), so a node line is byte for byte the runners' NodeLine.</remarks>

interface

uses
  System.SysUtils,
  System.JSON;

/// <summary>Parses a JSON document; nil for empty / whitespace / invalid text.</summary>
/// <param name="pText">The document text.</param>
/// <returns>The parsed value (the caller frees it), or nil.</returns>
function PtParse(const pText: string): TJSONValue;

/// <summary>The runners' Json helper: the text between the first '{' and the last '}', parsed; nil when there is none.</summary>
/// <param name="pText">Engine output.</param>
/// <returns>The parsed object (the caller frees it), or nil.</returns>
function PtSlice(const pText: string): TJSONObject;

/// <summary>PowerShell's string rendering of one key of a JSON object: '' for a missing or null key, True / False for a boolean, else the text.</summary>
/// <param name="pObj">The object (may be nil).</param>
/// <param name="pKey">The key.</param>
/// <returns>The rendering.</returns>
function PtVal(pObj: TJSONValue; const pKey: string): string;

/// <summary>True when the key exists and is the JSON boolean pWant (a missing key is never equal, as `$null -eq $false` is False).</summary>
/// <param name="pObj">The object (may be nil).</param>
/// <param name="pKey">The key.</param>
/// <param name="pWant">The expected value.</param>
/// <returns>True when equal.</returns>
function PtBoolIs(pObj: TJSONValue; const pKey: string; pWant: Boolean): Boolean;

/// <summary>The nodes of a proptree document's properties[] array (not owned); empty for nil.</summary>
/// <param name="pTree">The proptree document.</param>
/// <returns>The nodes in document order.</returns>
function PtNodes(pTree: TJSONValue): TArray<TJSONObject>;

/// <summary>The first node whose path equals pPath, or nil.</summary>
/// <param name="pTree">The proptree document.</param>
/// <param name="pPath">The node path.</param>
/// <returns>The node (not owned) or nil.</returns>
function PtNode(pTree: TJSONValue; const pPath: string): TJSONObject;

/// <summary>The paths of all nodes, in order.</summary>
/// <param name="pTree">The proptree document.</param>
/// <returns>The paths.</returns>
function PtPaths(pTree: TJSONValue): TArray<string>;

/// <summary>True when pList holds pItem (case-insensitive, PowerShell -contains).</summary>
/// <param name="pList">The list.</param>
/// <param name="pItem">The item.</param>
/// <returns>True when found.</returns>
function PtHas(const pList: TArray<string>; const pItem: string): Boolean;

/// <summary>The paths of pList starting with pPrefix (the runners' `-like 'Prefix*'`), comma separated.</summary>
/// <param name="pList">The paths.</param>
/// <param name="pPrefix">The prefix.</param>
/// <returns>The joined paths.</returns>
function PtLike(const pList: TArray<string>; const pPrefix: string): string;

/// <summary>Runs `proptree` of the private engine and returns stdout.</summary>
/// <param name="pWork">The child's working directory.</param>
/// <param name="pArgs">The proptree arguments after the verb (--db included, guarded by the caller).</param>
/// <returns>stdout and the exit code through pCode.</returns>
function PtRun(const pWork: string; const pArgs: array of string; out pCode: Integer): string;

implementation

uses
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process;

function PtParse(const pText: string): TJSONValue;
begin
  if pText.Trim = '' then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Trim);
end;

function PtSlice(const pText: string): TJSONObject;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A < 0) or (B <= A) then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
  if V is TJSONObject then
    Exit(TJSONObject(V));
  V.Free;
end;

function PtVal(pObj: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pObj is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  if V is TJSONBool then
    Exit(if TJSONBool(V).AsBoolean then 'True' else 'False');
  Result:= V.Value;
end;

function PtBoolIs(pObj: TJSONValue; const pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  if pObj is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

function PtNodes(pTree: TJSONValue): TArray<TJSONObject>;
begin
  Result:= nil;
  if pTree is not TJSONObject then
    Exit;
  var Arr: TJSONValue:= TJSONObject(pTree).GetValue('properties');
  if Arr is not TJSONArray then
    Exit;
  for var V: TJSONValue in TJSONArray(Arr) do
    if V is TJSONObject then
      Result:= Result + [TJSONObject(V)];
end;

function PtNode(pTree: TJSONValue; const pPath: string): TJSONObject;
begin
  Result:= nil;
  for var N: TJSONObject in PtNodes(pTree) do
    if PtVal(N, 'path') = pPath then
      Exit(N);
end;

function PtPaths(pTree: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var N: TJSONObject in PtNodes(pTree) do
    Result:= Result + [PtVal(N, 'path')];
end;

function PtHas(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

function PtLike(const pList: TArray<string>; const pPrefix: string): string;
begin
  Result:= '';
  for var S: string in pList do
    if S.StartsWith(pPrefix, True) then
      Result:= Result + (if Result = '' then '' else ', ') + S;
end;

function PtRun(const pWork: string; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork);
  pCode:= R.ExitCode;
  Result:= R.StdOut;
end;

end.
