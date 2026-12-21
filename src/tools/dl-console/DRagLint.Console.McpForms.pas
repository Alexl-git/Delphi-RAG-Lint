unit DRagLint.Console.McpForms;  // dl:ok unit-used-by-no-unit@33e6 -- R20 MCP tool-form adapter: tested by v210r20, not yet wired into the console UI (2.2 follow-up)

/// <summary>Turns the tools of the engine's MCP server into the console's own command forms, so the form renderer
/// draws a tool exactly as it draws a verb: no hand-built form per tool, and a new tool needs no console change.</summary>
/// <remarks>Pure functions over JSON: no VCL, no spawn, thread-safe. The mapping of a tool's <c>inputSchema</c>:
/// <c>string</c> becomes a text field (a file, folder or database picker when the name says so), <c>integer</c> and
/// <c>number</c> a number field, <c>boolean</c> a switch, a <c>string</c> with <c>enum</c> a choice, an
/// <c>array</c> a ';' separated list; a name in <c>required</c> is a field the tool needs. A parameter's flag is
/// '--' plus the argument name, so the same field editors and "?" help buttons work. <c>run_compile_check</c> gets
/// no form and <c>rename_symbol</c> no <c>dry_run</c> field: the Rpc unit forces it.</remarks>

interface

uses
  System.JSON,
  DRagLint.Console.Model;

const
  /// <summary>The group of the verb tree every tool form is filed under.</summary>
  MCP_GROUP = 'MCP tools';

/// <summary>Makes the form of one tool.</summary>
/// <param name="pTool">One element of the <c>tools/list</c> answer: name, description, inputSchema.</param>
/// <returns>The form: Words = tool name, Help = description, one parameter per schema property. A tool without a
/// name gives a form with empty Words.</returns>
function McpToolToForm(pTool: TJSONObject): TDLCommandForm;  // dl:ok unused-public-symbol@4f68 -- public for the DLTester twin v210r20 (DLT.V210r20.Mcp); the console UI wiring of the R20 MCP tool forms is a 2.2 follow-up

/// <summary>Makes a form for every tool of a <c>tools/list</c> answer.</summary>
/// <param name="pTools">The tools array; not freed.</param>
/// <returns>One form per tool in list order, except the hidden tool; nil for nil.</returns>
function McpToolsToForms(pTools: TJSONArray): TArray<TDLCommandForm>;  // dl:ok unused-public-symbol@d137 -- public for the DLTester twin v210r20 (DLT.V210r20.Mcp); the console UI wiring of the R20 MCP tool forms is a 2.2 follow-up

/// <summary>Builds the arguments object of a filled-in tool form.</summary>
/// <param name="pForm">A form made by McpToolToForm.</param>
/// <param name="pValues">One value per parameter, same order; '' = not given. A switch is on when not ''.</param>
/// <returns>An object with the given parameters typed as the schema says (numbers as numbers, switches as true,
/// lists as arrays); the caller frees it, or hands it to TDLRpcClient.CallTool.</returns>
function McpArgsFromValues(const pForm: TDLCommandForm; const pValues: TArray<string>): TJSONObject;  // dl:ok unused-public-symbol@9e3d -- public for the DLTester twin v210r20 (DLT.V210r20.Mcp); the console UI wiring of the R20 MCP tool forms is a 2.2 follow-up

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.Console.Rpc;  // dl:ok uses-global-census@2569 -- REVIEWED 2026-12-21 INT21: uses the unit only for its constants; nothing to move

const
  FLAG_PREFIX = '--';
  GROUP_ORDER_MCP = 99;
  ARG_INT = '<number>';
  ARG_TEXT = '<text>';
  ARG_LIST = '<a;b;c>';
  FIRST_SENTENCE_MAX = 160;

function KindOf(const pName, pType: string; pHasEnum: Boolean): TDLParamKind;
begin
  if pHasEnum then
    Result := pkEnum
  else if (pType = 'integer') or (pType = 'number') then
    Result := pkInt
  else if pType = 'boolean' then
    Result := pkSwitch
  else if SameText(pName, 'db') or EndsText('_db', pName) then
    Result := pkDb
  else if MatchText(pName, ['file', 'path', 'project', 'target']) then
    Result := pkFile
  else if MatchText(pName, ['folder', 'dir', 'root']) then
    Result := pkFolder
  else
    Result := pkText;
end;

function IsRequired(pSchema: TJSONObject; const pName: string): Boolean;
var
  Req: TJSONValue;
begin
  Result := False;
  Req := pSchema.GetValue('required');
  if Req is TJSONArray then
    for var Item: TJSONValue in TJSONArray(Req) do
      if Item.Value = pName then
        Exit(True);
end;

function FirstSentence(const pText: string): string;
var
  Cut: Integer;
begin
  Cut := Pos('. ', pText);
  if (Cut = 0) or (Cut > FIRST_SENTENCE_MAX) then
    Cut := Length(pText) + 1;
  Result := Copy(pText, 1, Cut - 1).Trim;
end;

function ParamOf(const pName: string; pProp: TJSONObject; pRequired: Boolean): TDLParam;
var
  TypeText: string;
  Choices: TJSONValue;
begin
  TypeText := pProp.GetValue<string>('type', 'string');
  Choices := pProp.GetValue('enum');
  Result := Default(TDLParam);
  Result.Flag := FLAG_PREFIX + pName;
  Result.Help := pProp.GetValue<string>('description', '');
  Result.Optional := not pRequired;
  Result.Kind := KindOf(pName, TypeText, Choices is TJSONArray);
  case Result.Kind of
    pkSwitch: Result.Arg := '';
    pkInt: Result.Arg := ARG_INT;
    pkEnum:
      begin
        Result.Arg := ARG_TEXT;
        for var Item: TJSONValue in TJSONArray(Choices) do
          Result.Choices := Result.Choices + [Item.Value];
      end;
  else
    Result.Arg := ARG_TEXT;
  end;
  if TypeText = 'array' then
  begin
    Result.Repeatable := True;
    Result.Arg := ARG_LIST;
  end;
end;

function McpToolToForm(pTool: TJSONObject): TDLCommandForm;
var
  Schema: TJSONObject;
  Props: TJSONValue;
  Name: string;
begin
  Result := Default(TDLCommandForm);
  Name := pTool.GetValue<string>('name', '');
  Result.Words := Name;
  Result.Usage := Name;
  Result.Help := pTool.GetValue<string>('description', '');
  Result.About := FirstSentence(Result.Help);
  Result.Group := MCP_GROUP;
  Result.GroupOrder := GROUP_ORDER_MCP;
  if pTool.GetValue('inputSchema') is TJSONObject then
    Schema := TJSONObject(pTool.GetValue('inputSchema'))
  else
    Exit;
  Props := Schema.GetValue('properties');
  if Props is not TJSONObject then
    Exit;
  for var Pair: TJSONPair in TJSONObject(Props) do
  begin
    if SameText(Name, RPC_DRY_RUN_TOOL) and (Pair.JsonString.Value = 'dry_run') then
      Continue;
    if Pair.JsonValue is TJSONObject then
      Result.Params := Result.Params + [ParamOf(Pair.JsonString.Value, TJSONObject(Pair.JsonValue),
        IsRequired(Schema, Pair.JsonString.Value))];
  end;
end;

function McpToolsToForms(pTools: TJSONArray): TArray<TDLCommandForm>;
begin
  Result := nil;
  if pTools = nil then
    Exit;
  for var Tool: TJSONValue in pTools do
    if (Tool is TJSONObject) and not SameText(Tool.GetValue<string>('name', ''), RPC_HIDDEN_TOOL) then
      Result := Result + [McpToolToForm(TJSONObject(Tool))];
end;

function McpArgsFromValues(const pForm: TDLCommandForm; const pValues: TArray<string>): TJSONObject;
var
  Value: string;
  Number: Int64;
  List: TJSONArray;
begin
  Result := TJSONObject.Create;
  try
    for var I: Integer := 0 to High(pForm.Params) do
    begin
      Value := if I <= High(pValues) then pValues[I] else '';
      if Value = '' then
        Continue;
      var Param: TDLParam := pForm.Params[I];
      var Key: string := Param.Flag.Substring(Length(FLAG_PREFIX));
      if Param.Repeatable then
      begin
        List := TJSONArray.Create;
        Result.AddPair(Key, List);
        for var Part: string in Value.Split([';']) do
          List.Add(Part);
      end
      else if Param.Kind = pkSwitch then
        Result.AddPair(Key, TJSONBool.Create(True))
      else if (Param.Kind = pkInt) and TryStrToInt64(Value, Number) then
        Result.AddPair(Key, TJSONNumber.Create(Number))
      else
        Result.AddPair(Key, Value);
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
