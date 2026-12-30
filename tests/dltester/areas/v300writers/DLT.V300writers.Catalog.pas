unit DLT.V300writers.Catalog;

/// <summary>2.10 R5: what the program itself says it can write (its help text, its rule list) against the table of proofs,
/// tests\dltester\parity\writer-proofs.tsv. A writer without a row makes the test red.</summary>

interface

uses
  System.Generics.Collections;

type
  /// <summary>What stands in the table for a writer.</summary>
  TProofState = (
    /// <summary>A case of this area or of v290encproof writes and is judged.</summary>
    psCase,
    /// <summary>It writes no source text: a database, a settings file, a report, or a file that is its own from the first byte.</summary>
    psNoSource,
    /// <summary>It writes source text and is not proved here; the reason says what is missing.</summary>
    psOpen);

  /// <summary>One row.</summary>
  TProofRow = record
    /// <summary>`verb:<name>`, `fix:<rule>` or `mcp:<tool>`.</summary>
    Writer: string;
    /// <summary>The state.</summary>
    State: TProofState;
    /// <summary>Names of cases separated by `;`, or the reason.</summary>
    Detail: string;
  end;

/// <summary>The writing commands of a help text: each usage of a verb with --apply, --no-backup or --dry-run. repo, datamodule, manifest
/// and data are named with their second word, verbs with several writing forms with the first switch.</summary>
/// <param name="pHelp">Output of --help.</param>
/// <returns>`verb:<name>`, sorted, each once.</returns>
function WritersOfHelp(const pHelp: string): TArray<string>;

/// <summary>The rules with a fix.</summary>
/// <param name="pJson">Output of rules --json.</param>
/// <returns>`fix:<rule>`, sorted.</returns>
function WritersOfRules(const pJson: string): TArray<string>;

/// <summary>The tools of the MCP server that can write: those with a dry_run or apply argument.</summary>
/// <param name="pAnswers">Output of a `serve` session that asked for tools/list, one JSON text a line.</param>
/// <returns>`mcp:<tool>`, sorted.</returns>
function WritersOfMcp(const pAnswers: string): TArray<string>;

/// <summary>Reads the table.</summary>
/// <param name="pPath">The file.</param>
/// <returns>The rows by writer; the caller frees it.</returns>
/// <exception cref="EArgumentException">A row has another form or stands twice.</exception>
function ReadProofs(const pPath: string): TDictionary<string, TProofRow>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.IOUtils,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  STATE_NAMES: array[TProofState] of string = ('case', 'no-source', 'open');
  WITH_SECOND_WORD: array[0..3] of string = ('repo', 'datamodule', 'manifest', 'data');
  WITH_SWITCH: array[0..3] of string = ('document', 'rename', 'doc-forget', 'cycles');
  COLUMNS = 3;

function Sorted(const pNames: TList<string>): TArray<string>;
begin
  pNames.Sort(TStringComparer.Ordinal);
  Result:= nil;
  for var N: string in pNames do
    if (Result = nil) or (Result[High(Result)] <> N) then Result:= Result + [N];
end;

function NameOf(const pVerb, pRest: string): string;
begin
  Result:= 'verb:' + pVerb;
  var More: TMatch:= Default(TMatch);
  if MatchStr(pVerb, WITH_SECOND_WORD) then More:= TRegEx.Match(pRest, '^\s+([a-z][\w-]*)')
  else if MatchStr(pVerb, WITH_SWITCH) then More:= TRegEx.Match(pRest, '(--[a-z][\w-]*(?: (?:symbol|param|unit)\b)?)');
  if More.Success then Result:= Result + ' ' + More.Groups[1].Value;
end;

function WritersOfHelp(const pHelp: string): TArray<string>;
begin
  var Found: TList<string>:= TList<string>.Create;
  try
    var Current: string:= '';
    for var Line: string in pHelp.Replace(#13, '').Split([#10]) do
    begin
      var Usage: TMatch:= TRegEx.Match(Line, '^\s*drag-lint ([a-z][\w-]*)(\s.*)?$');  // dl:ok regex-created-in-loop@bebd -- one help text
      if Usage.Success then Current:= NameOf(Usage.Groups[1].Value, if Usage.Groups.Count > 2 then Usage.Groups[2].Value else '')
      else if TRegEx.IsMatch(Line, '^\S') then Current:= '';  // dl:ok regex-created-in-loop@274b -- one help text
      { an example or a note names another command: it says nothing about the usage above it }
      if not Usage.Success and Line.Contains('drag-lint ') then Continue;
      if (Current <> '') and TRegEx.IsMatch(Line, '--(apply|no-backup|dry-run)\b') then Found.Add(Current);  // dl:ok regex-created-in-loop@f794 -- one help text
    end;
    Result:= Sorted(Found);
  finally
    Found.Free;
  end;
end;

function WritersOfRules(const pJson: string): TArray<string>;
begin
  var Found: TList<string>:= TList<string>.Create;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pJson, Pos('{', pJson), Length(pJson)));
  try
    if Root <> nil then
      for var R: TJSONValue in Root.GetValue<TJSONArray>('rules') do
        if R.GetValue<Boolean>('fixable', False) then Found.Add('fix:' + R.GetValue<string>('id'));
    Result:= Sorted(Found);
  finally
    Root.Free;
    Found.Free;
  end;
end;

function WritersOfMcp(const pAnswers: string): TArray<string>;
begin
  var Found: TList<string>:= TList<string>.Create;
  try
    for var Line: string in pAnswers.Split([#10]) do
    begin
      var Root: TJSONValue:= TJSONObject.ParseJSONValue(Line.Trim);
      try
        var Tools: TJSONArray;
        if (Root = nil) or not Root.TryGetValue<TJSONArray>('result.tools', Tools) then Continue;
        for var T: TJSONValue in Tools do
        begin
          var Args: TJSONObject;
          if T.TryGetValue<TJSONObject>('inputSchema.properties', Args) and ((Args.Values['dry_run'] <> nil) or (Args.Values['apply'] <> nil)) then Found.Add('mcp:' + T.GetValue<string>('name'));
        end;
      finally
        Root.Free;
      end;
    end;
    Result:= Sorted(Found);
  finally
    Found.Free;
  end;
end;

function ReadProofs(const pPath: string): TDictionary<string, TProofRow>;
begin
  Result:= TDictionary<string, TProofRow>.Create;
  try
    for var Line: string in TFile.ReadAllLines(pPath) do
    begin
      if (Line.Trim = '') or Line.StartsWith('#') then Continue;
      var Cells: TArray<string>:= Line.Split([#9]);
      var State: Integer:= if Length(Cells) = COLUMNS then IndexStr(Cells[1], STATE_NAMES) else -1;
      if (State < 0) or (Cells[COLUMNS - 1].Trim = '') then raise EArgumentException.Create('writer-proofs.tsv: ' + Line);
      var Row: TProofRow;
      Row.Writer:= Cells[0];
      Row.State := TProofState(State);
      Row.Detail:= Cells[COLUMNS - 1];
      if not Result.TryAdd(Row.Writer, Row) then raise EArgumentException.Create('writer-proofs.tsv, twice: ' + Row.Writer);
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
