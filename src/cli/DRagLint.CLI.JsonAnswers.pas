unit DRagLint.CLI.JsonAnswers;

{ 2.8 JSON28: the --json documents of verbs that accepted the flag and ignored it (cycles, find-deadcode, pp-profile,
  resolve-dbs --project without an index, and the verbs that knew only --format json). uses-report writes its own in
  DRagLint.CLI.UsesReport. }

interface

uses
  System.JSON,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.CLI.Common;

/// <summary>For the verbs that knew only --format json: --json asks for the same document.</summary>
/// <param name="pArgs">The parsed command line.</param>
/// <returns>pArgs; for those verbs, with --json and no --format: Format = 'json'.</returns>
function JsonAliasArgs(const pArgs: TArgs): TArgs;

/// <summary>`cycles --json` asks for the documents --format json already writes, under a schema name.</summary>
/// <param name="pArgs">The parsed command line.</param>
/// <returns>pArgs; with --json and no other --format than text: Format = 'json' (not for a --plan run, whose answer is
/// written by WriteCyclePlan) and JsonWrap = True.</returns>
function CyclesArgs(const pArgs: TArgs): TArgs;

/// <summary>Writes the list of cycles.</summary>
/// <param name="pArgs">As CyclesArgs returned them.</param>
/// <param name="pRows">The rows; the caller keeps ownership.</param>
/// <remarks>Under --format json the bare array of before; under --json the object drag-lint/cycles/1 with the same rows
/// in "cycles" and "mode" list or f2047.</remarks>
procedure WriteCycles(const pArgs: TArgs; pRows: TJSONArray);

/// <summary>Writes the lines of a cycles plan: as text, or under --json as drag-lint/cycles-plan/1.</summary>
/// <param name="pArgs">As CyclesArgs returned them.</param>
/// <param name="pLines">The plan, one line each.</param>
procedure WriteCyclePlan(const pArgs: TArgs; const pLines: TArray<string>);

/// <summary>Writes the drag-lint/find-deadcode/1 document.</summary>
/// <param name="pSymbols">The candidates, in the order of the text answer.</param>
/// <param name="pStore">The index, for the file paths.</param>
procedure WriteDeadCodeJson(const pSymbols: TArray<TSymbol>; const pStore: ISymbolStore);

/// <summary>Writes the drag-lint/pp-profile/1 document.</summary>
/// <param name="pHeader">The 'name=value' lines of an --in run (dproj, platform, config, source, digest); empty without
/// --in.</param>
/// <param name="pDefines">The define names, sorted.</param>
/// <param name="pValues">The 'name=value' and '$x+' lines of the profile.</param>
procedure WritePpProfileJson(const pHeader, pDefines, pValues: TArray<string>);

/// <summary>Where the layout puts the index of a project: _D-RAG\NAME.sqlite beside the project file.</summary>
/// <param name="pProjectPath">The .dproj, .dpr or .dpk; it need not exist.</param>
/// <returns>The full path; the file need not exist.</returns>
function ConventionDbOf(const pProjectPath: string): string;

/// <summary>Writes the drag-lint/resolve-dbs/1 document of a resolve-dbs --project run that names no index.</summary>
/// <param name="pArgs">The parsed command line; nothing is written without --json.</param>
/// <param name="pError">project-not-in-manifest or ambiguous-project.</param>
/// <param name="pSections">The manifest sections that claim the project; empty when none does.</param>
/// <param name="pRepo">The field repository line, 'none' when there is none.</param>
procedure WriteResolveRefusal(const pArgs: TArgs; const pError: string; const pSections: TArray<string>; const pRepo: string);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils;

function JsonAliasArgs(const pArgs: TArgs): TArgs;
const
  { each tests Format = 'json' only, so --json printed text }
  FORMAT_ONLY: array[0..11] of string = ('impact', 'context', 'slice', 'surface', 'hover', 'typeat', 'wiring', 'graph',
    'deps-report', 'export', 'uses-fix', 'compile-check');
begin
  Result:= pArgs;
  if pArgs.AsJson and (pArgs.Format = '') and MatchText(pArgs.Command, FORMAT_ONLY) then Result.Format:= 'json';
end;

function CyclesArgs(const pArgs: TArgs): TArgs;
begin
  Result:= pArgs;
  if not pArgs.AsJson or SameText(pArgs.Format, 'json') or SameText(pArgs.Format, 'dot') or (pArgs.RenderDir <> '') then Exit;
  Result.JsonWrap:= True;
  if not pArgs.Plan then Result.Format:= 'json';
end;

function StringArray(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Item: string in pItems do Result.Add(Item);
end;

{ Writes a document and frees it: every caller hands over the one it built. }
procedure WriteOwned(pDoc: TJSONObject);
begin
  try
    Writeln(pDoc.ToJSON);
  finally
    pDoc.Free;  // dl:ok free-of-parameter@e503 -- ownership is handed over, see above
  end;
end;

procedure WriteCycles(const pArgs: TArgs; pRows: TJSONArray);
begin
  if not pArgs.JsonWrap then
  begin
    Writeln(pRows.ToJSON);
    Exit;
  end;
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('schema', 'drag-lint/cycles/1');
  Doc.AddPair('mode', if pArgs.F2047 then 'f2047' else 'list');
  Doc.AddPair('count', TJSONNumber.Create(pRows.Count));
  Doc.AddPair('cycles', pRows.Clone as TJSONArray);
  WriteOwned(Doc);
end;

procedure WriteCyclePlan(const pArgs: TArgs; const pLines: TArray<string>);
begin
  if not pArgs.JsonWrap then
  begin
    for var Line: string in pLines do Writeln(Line);
    Exit;
  end;
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('schema', 'drag-lint/cycles-plan/1');
  Doc.AddPair('lines', StringArray(pLines));
  WriteOwned(Doc);
end;

procedure WriteDeadCodeJson(const pSymbols: TArray<TSymbol>; const pStore: ISymbolStore);
begin
  var Rows: TJSONArray:= TJSONArray.Create;
  for var Symbol: TSymbol in pSymbols do
  begin
    var Row: TJSONObject:= TJSONObject.Create;
    Rows.AddElement(Row);
    Row.AddPair('kind', Symbol.Kind.ToText);
    Row.AddPair('name', Symbol.QualifiedName);
    Row.AddPair('file', pStore.GetFilePath(Symbol.FileId));
    Row.AddPair('line', TJSONNumber.Create(Symbol.StartLine));
  end;
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('schema', 'drag-lint/find-deadcode/1');
  Doc.AddPair('count', TJSONNumber.Create(Rows.Count));
  Doc.AddPair('candidates', Rows);
  WriteOwned(Doc);
end;

procedure WritePpProfileJson(const pHeader, pDefines, pValues: TArray<string>);
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('schema', 'drag-lint/pp-profile/1');
  for var Line: string in pHeader do
  begin
    var Cut: Integer:= Line.IndexOf('=');
    if Cut > 0 then Doc.AddPair(Line.Substring(0, Cut), Line.Substring(Cut + 1));
  end;
  Doc.AddPair('defines', StringArray(pDefines));
  Doc.AddPair('values', StringArray(pValues));
  WriteOwned(Doc);
end;

function ConventionDbOf(const pProjectPath: string): string;
begin
  Result:= TPath.Combine(ExtractFilePath(TPath.GetFullPath(pProjectPath)),
    '_D-RAG\' + TPath.GetFileNameWithoutExtension(pProjectPath) + '.sqlite');
end;

procedure WriteResolveRefusal(const pArgs: TArgs; const pError: string; const pSections: TArray<string>; const pRepo: string);
begin
  if not pArgs.AsJson then Exit;
  var Db: string:= ConventionDbOf(pArgs.ProjectPath);
  var Doc: TJSONObject:= TJSONObject.Create;
  Doc.AddPair('schema', 'drag-lint/resolve-dbs/1');
  Doc.AddPair('project', pArgs.ProjectPath);
  Doc.AddPair('error', pError);
  Doc.AddPair('sections', StringArray(pSections));
  Doc.AddPair('convention_db', Db);
  Doc.AddPair('convention_db_exists', TJSONBool.Create(FileExists(Db)));
  Doc.AddPair('repo', pRepo);
  WriteOwned(Doc);
end;

end.
