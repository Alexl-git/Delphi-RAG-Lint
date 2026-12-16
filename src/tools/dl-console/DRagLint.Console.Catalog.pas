unit DRagLint.Console.Catalog;

/// <summary>Where the DL Console gets its commands from, and how they are grouped into the verb tree.</summary>
/// <remarks>Pure functions over text and files: no VCL. Source order: console-commands.json beside the engine (written
/// by featuregen, slice S2-A), else the engine's own --help. Both fill the same TDLCommandForm.
/// Format of console-commands.json: {"verbs":[{"verb":"query find-callers","group":"Query","usage":"query ...",
/// "summary":"...","params":[{"name":"--name","arg":"&lt;Bar&gt;","kind":"value|switch|enum|int|path-file|path-dir|db",
/// "values":["a","b"],"required":true,"repeatable":false,"alternative":false}]}]}. A positional argument has name ""
/// and its text in "arg". Unknown kinds become plain text fields; unknown keys are ignored.</remarks>

interface

uses
  DRagLint.Console.Model;

type
  /// <summary>One node of the verb tree: a group and the commands below it.</summary>
  TDLGroup = record
    /// <summary>The group's name.</summary>
    Name: string;
    /// <summary>Indexes into the array of forms the tree was built from, in that array's order.</summary>
    Items: TArray<Integer>;
  end;

/// <summary>The file the console looks for beside the engine.</summary>
/// <param name="pEngine">Full path of drag-lint.exe.</param>
/// <returns>console-commands.json in the engine's folder.</returns>
function CommandsFileFor(const pEngine: string): string;

/// <summary>Reads the commands of a console-commands.json text.</summary>
/// <param name="pJson">The file's text.</param>
/// <returns>One form per entry of "verbs"; nil when the text is not that JSON or names no verb.</returns>
function ParseCommandsJson(const pJson: string): TArray<TDLCommandForm>;

/// <summary>The commands of this engine.</summary>
/// <param name="pEngine">Full path of drag-lint.exe; '' skips the file.</param>
/// <param name="pHelp">The output of <c>drag-lint --help</c>, or '' when it was not asked.</param>
/// <returns>The valid console-commands.json beside the engine; else the forms of pHelp; else nil.</returns>
function LoadForms(const pEngine, pHelp: string): TArray<TDLCommandForm>;

/// <summary>Builds the verb tree.</summary>
/// <param name="pForms">All commands.</param>
/// <param name="pFilter">Shows only commands whose usage or help contains it (case ignored); '' = all.</param>
/// <returns>Groups in order of first appearance, 'Other' last; a group without a match is left out. A form's own
/// Group wins; else its first word names the group when two or more forms share it; else it goes to 'Other'.</returns>
function BuildGroups(const pForms: TArray<TDLCommandForm>; const pFilter: string): TArray<TDLGroup>;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils;

const
  COMMANDS_FILE = 'console-commands.json';
  OTHER_GROUP = 'Other';
  KEY_VERBS = 'verbs';

function CommandsFileFor(const pEngine: string): string;
begin
  Result := TPath.Combine(TPath.GetDirectoryName(pEngine), COMMANDS_FILE);
end;

function KindOf(const pKind: string): TDLParamKind;
begin
  case IndexText(pKind, ['switch', 'enum', 'int', 'path-file', 'path-dir', 'db']) of
    0: Result := pkSwitch;
    1: Result := pkEnum;
    2: Result := pkInt;
    3: Result := pkFile;
    4: Result := pkFolder;
    5: Result := pkDb;
  else
    Result := pkText;
  end;
end;

function StrOf(pObj: TJSONObject; const pKey: string): string;
begin
  Result := '';
  if not pObj.TryGetValue<string>(pKey, Result) then
    Result := '';
end;

function BoolOf(pObj: TJSONObject; const pKey: string): Boolean;
begin
  Result := False;
  if not pObj.TryGetValue<Boolean>(pKey, Result) then
    Result := False;
end;

function ParamOf(pObj: TJSONObject): TDLParam;
var
  Values: TJSONArray;
  I: Integer;
begin
  Result := Default(TDLParam);
  Result.Flag := StrOf(pObj, 'name');
  Result.Arg := StrOf(pObj, 'arg');
  Result.Kind := KindOf(StrOf(pObj, 'kind'));
  Result.Optional := not BoolOf(pObj, 'required');
  Result.Alternative := BoolOf(pObj, 'alternative');
  Result.Repeatable := BoolOf(pObj, 'repeatable');
  if pObj.TryGetValue<TJSONArray>('values', Values) then
    for I := 0 to Values.Count - 1 do
      Result.Choices := Result.Choices + [Values.Items[I].Value];
end;

function FormOf(pObj: TJSONObject): TDLCommandForm;
var
  Params: TJSONArray;
  I: Integer;
begin
  Result := Default(TDLCommandForm);
  Result.Words := StrOf(pObj, 'verb');
  Result.Group := StrOf(pObj, 'group');
  Result.Usage := StrOf(pObj, 'usage');
  Result.Help := StrOf(pObj, 'summary');
  if Result.Usage = '' then
    Result.Usage := Result.Words;
  if pObj.TryGetValue<TJSONArray>('params', Params) then
    for I := 0 to Params.Count - 1 do
      if Params.Items[I] is TJSONObject then
        Result.Params := Result.Params + [ParamOf(TJSONObject(Params.Items[I]))];
end;

function ParseCommandsJson(const pJson: string): TArray<TDLCommandForm>;
var
  Root: TJSONValue;
  Verbs: TJSONArray;
  I: Integer;
begin
  Result := nil;
  if Trim(pJson) = '' then
    Exit;
  try
    Root := TJSONObject.ParseJSONValue(pJson);
  except
    Exit(nil);  // a parser that raises is a bad file, not a crash of the window
  end;
  if Root = nil then
    Exit;
  try
    if (Root is not TJSONObject) or not TJSONObject(Root).TryGetValue<TJSONArray>(KEY_VERBS, Verbs) then
      Exit;
    for I := 0 to Verbs.Count - 1 do
      if (Verbs.Items[I] is TJSONObject) and (StrOf(TJSONObject(Verbs.Items[I]), 'verb') <> '') then
        Result := Result + [FormOf(TJSONObject(Verbs.Items[I]))];
  finally
    Root.Free;
  end;
end;

function LoadForms(const pEngine, pHelp: string): TArray<TDLCommandForm>;
var
  Path: string;
begin
  Result := nil;
  if pEngine <> '' then
  begin
    Path := CommandsFileFor(pEngine);
    if TFile.Exists(Path) then
      try
        Result := ParseCommandsJson(TFile.ReadAllText(Path, TEncoding.UTF8));
      except
        on EInOutError do
          Result := nil;  // locked or unreadable: the help answers instead
      end;
  end;
  if (Result = nil) and (pHelp <> '') then
    Result := ParseEngineHelp(pHelp);
end;

function FirstWord(const pWords: string): string;
begin
  Result := pWords.Split([' '])[0];
end;

function BuildGroups(const pForms: TArray<TDLCommandForm>; const pFilter: string): TArray<TDLGroup>;
var
  Counts: TDictionary<string, Integer>;
  Names: TList<string>;
  Items: TObjectDictionary<string, TList<Integer>>;
  I, N: Integer;
  Name, Filter: string;
  Group: TDLGroup;
begin
  Result := nil;
  Filter := Trim(pFilter);
  Counts := TDictionary<string, Integer>.Create;
  Names := TList<string>.Create;
  Items := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  try
    for I := 0 to High(pForms) do
      if pForms[I].Group = '' then
      begin
        Counts.TryGetValue(FirstWord(pForms[I].Words), N);
        Counts.AddOrSetValue(FirstWord(pForms[I].Words), N + 1);
      end;
    for I := 0 to High(pForms) do
    begin
      if (Filter <> '') and not ContainsText(pForms[I].Title, Filter) and not ContainsText(pForms[I].Help, Filter) then
        Continue;
      Name := pForms[I].Group;
      if Name = '' then
        Name := if Counts[FirstWord(pForms[I].Words)] >= 2 then FirstWord(pForms[I].Words) else OTHER_GROUP;
      if not Items.ContainsKey(Name) then
      begin
        Items.Add(Name, TList<Integer>.Create);
        if Name <> OTHER_GROUP then
          Names.Add(Name);
      end;
      Items[Name].Add(I);
    end;
    if Items.ContainsKey(OTHER_GROUP) then
      Names.Add(OTHER_GROUP);
    for Name in Names do
    begin
      Group.Name := Name;
      Group.Items := Items[Name].ToArray;
      Result := Result + [Group];
    end;
  finally
    Items.Free;
    Names.Free;
    Counts.Free;
  end;
end;

end.