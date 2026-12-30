unit DRagLint.CLI.Graph;

// ---------------------------------------------------------------------------
// The graph, arch-diagram, diff and todos verbs.
// Moved verbatim out of DRagLint.CLI (lane v1511 SPLIT, T07).
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.CLI.Common;

/// <summary>drag-lint graph: the unit-level dependency graph in Graphviz DOT, Mermaid, JSON or HTML, one edge per referring -> defining file, weighted by reference count; or, with --format graphify, the resolved units, symbols and links as one node-link graph.json, or with --format cypher as Cypher statements, or with --format obsidian as a Markdown vault.</summary>
/// <param name="AArgs">--db and --format dot|mermaid|json|html|graphml|graphify|cypher|obsidian (obsidian = a Markdown vault folder, --output &lt;dir&gt;, --force into a non-empty one; cypher = the graphify graph as Cypher statements, no --with-report); --level, --root, --members and --with-report belong to graphify; --with-docs &lt;dir|file|glob&gt; (json, html, graphify and cypher) adds the documents outside the index (.md .markdown .txt .sql .ini .json .pdf) and the units and symbols they name.</param>
/// <returns>0 on success; nonzero on a usage error or a missing index.</returns>
/// <remarks>
/// The edges of dot, mermaid, json and html match names. json and dot say which of them a resolved uses, ancestor or
/// certain call backs (EXTRACTED) and which rest on the name alone (INFERRED).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: ChangeFileExt, CharInSet, DRagLint.CLI.Common.WithLineEnd, DRagLint.CLI.Common.WriteStdoutDocument/1, DRagLint.CLI.Graph.BackedPairs, DRagLint.CLI.Graph.CommunityMapFor, DRagLint.CLI.Graph.CommunityNodesJson, DRagLint.CLI.Graph.DoGraph.SanitizeId, DRagLint.CLI.Graph.DoGraph.UnitName, DRagLint.CLI.Graph.DotNodeLimit (+60 more)</para>
/// <para>Returns: 2; 0; RenderGraphBundle(Dot.Render, AArgs.RenderDir, 'Unit Graph' + (if RootSubstr &lt;&gt; '' then ' ' + RootSubstr else ''))</para>
/// <para>Complexity: 62 (cyclomatic, outer body), 246 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.WithLineEnd"/>
/// <seealso cref="DRagLint.CLI.Common.WriteStdoutDocument"/>
/// <seealso cref="DRagLint.CLI.Graph.BackedPairs"/>
/// <seealso cref="DRagLint.CLI.Graph.CommunityMapFor"/>
/// <seealso cref="DRagLint.CLI.Graph.CommunityNodesJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoGraph(const AArgs: TArgs): Integer;

/// <summary>drag-lint arch-diagram --db D [--output F] [--json]: one self-contained HTML layer diagram of
/// the project's units by folder, or its model as JSON. Spec 2026-11-06-archify-layer-diagrams.</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>0 when written; 2 on a missing or stale DB, or an index with no units.</returns>
/// <remarks>
/// Read-only. Same DB, same bytes: nothing in the output depends on the clock.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Charts.ArchDiagram.ArchDiagramHtml, DRagLint.Charts.ArchDiagram.ArchModelJson, DRagLint.Charts.ArchDiagram.BuildArchModel, DRagLint.CLI.Common.ExplicitDbsExist, DRagLint.CLI.Common.NoDbResolved, DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.CLI.Common.StaleDbRefusesRun, DRagLint.Core.OutputEncoding.WriteOutputFile/2, Writeln</para>
/// <para>Returns: 2; 0</para>
/// <para>Catches: EArchDiagram (swallowed)</para>
/// <seealso cref="DRagLint.Charts.ArchDiagram.ArchDiagramHtml"/>
/// <seealso cref="DRagLint.Charts.ArchDiagram.ArchModelJson"/>
/// <seealso cref="DRagLint.Charts.ArchDiagram.BuildArchModel"/>
/// <seealso cref="DRagLint.CLI.Common.ExplicitDbsExist"/>
/// <seealso cref="DRagLint.CLI.Common.NoDbResolved"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoArchDiagram(const AArgs: TArgs): Integer;

/// <summary>drag-lint diff --db old --db new: symbols added, removed and signature-changed between two indexes, by qualified name.</summary>
/// <param name="AArgs">Two --db paths, old first.</param>
/// <returns>0; 2 without two --db or when one is missing.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Core.JsonFile.JsonDocText, DRagLint.Storage.FileMembership.ConnectReadOnly, System.Classes.TStrings.GetTextStr, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent (+7 more)</para>
/// <para>Returns: 2; 0</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 141 lines (full implementation)</para>
/// <para>SQL: reads SYMBOLS</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.JsonFile.JsonDocText"/>
/// <seealso cref="DRagLint.Storage.FileMembership.ConnectReadOnly"/>
/// <seealso cref="System.Classes.TStrings.GetTextStr"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoDiff(const AArgs: TArgs): Integer;

/// <summary>`drag-lint todos`: the task-marker comments of the .pas / .dpr / .dpk files (the six tags are listed beside the implementation), with file:line:col and an optional author tag; no index needed.</summary>
/// <param name="AArgs">The path to scan and --json.</param>
/// <returns>0 on success; nonzero on a usage error.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1, DRagLint.Core.JsonFile.JsonDocText, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.JSON.TJSONArray.AddElement (+10 more)</para>
/// <para>Returns: 2; 0</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 110 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
/// <seealso cref="DRagLint.Core.JsonFile.JsonDocText"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoTodos(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.JsonFile, { JsonDocText }
  Data.DB, DRagLint.Core.Model, Winapi.Windows, DRagLint.Core.OutputEncoding, System.SysUtils, System.Classes,
  System.IOUtils, System.JSON, System.StrUtils, System.DateUtils,
  System.RegularExpressions, System.Generics.Collections, System.SyncObjs, FireDAC.Comp.Client,
  FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.DApt, TreeSitter, DRagLint.Storage.FileMembership,
  DRagLint.Query.TextNodes, DRagLint.Charts.ArchDiagram, DRagLint.Report.DotGraph, DRagLint.CLI.GraphRender, DRagLint.CLI.MeaningDiff,
  DRagLint.Report.GraphPage, DRagLint.Report.Graphify, DRagLint.Report.HealthStore, DRagLint.Graph.DocLinks, DRagLint.Graph.GraphML, DRagLint.Graph.Cypher, DRagLint.Graph.Obsidian, DRagLint.CLI.Communities, DRagLint.CLI.GraphInteractive, DRagLint.Graph.Rationale, DRagLint.Index.Manifest;

// --- graph ------------------------------------------------------------------

{ The graph documents are TTextSources (row by row): the unit graph of a platform-library index has millions of edges,
  past the 2^30 characters one string concatenation can make. ARows must outlive the source. }

{ The drag-lint.graph/1 object; ARows = one JSON object per edge, ATextNodes = the members of GraphTextNodesJson, AUnitNodes = the
  "nodes" member of graph --communities ('' = none). }
function GraphJsonSource(ARows: TStringList; const ATextNodes: string; const AUnitNodes: string = ''): TTextSource;
var
  TextNodes: string;
begin
  TextNodes:= AUnitNodes + ATextNodes;
  Result:= procedure(const pEmit: TTextEmit)
    begin
      pEmit('{"schema":"drag-lint.graph/1","edges":[');
      for var i: Integer:= 0 to ARows.Count - 1 do
      begin
        if i > 0 then pEmit(',');
        pEmit(ARows[i]);
      end;
      pEmit('],');
      pEmit(TextNodes);
      pEmit('}');
    end;
end;

{ The HTML page: the tables of units and links (APage), the text layer, and the JSON document (AJson) in a data script. }
function GraphHtmlSource(APage: TGraphPage; const ATextLayer: string; const AJson: TTextSource): TTextSource;
var
  TextLayer: string;
  Json: TTextSource;
begin
  TextLayer:= ATextLayer;
  Json:= AJson;
  Result:= procedure(const pEmit: TTextEmit)
    begin
      pEmit('<!DOCTYPE html>' + sLineBreak + '<html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="form-action ''none''; base-uri ''none''"><title>drag-lint graph</title></head><body>' + sLineBreak
        );
      APage.WriteBody(pEmit);
      pEmit(TextLayer);
      pEmit('<script type="application/json" id="graph">');
      Json(procedure(const pPiece: string)
        begin
          pEmit(pPiece.Replace('<', '\u003c'));
        end);
      pEmit('</script>' + sLineBreak + '</body></html>');
    end;
end;

{ The Mermaid text; ARows = one line per edge. }
function GraphMermaidSource(ARows: TStringList): TTextSource;
begin
  Result:= procedure(const pEmit: TTextEmit)
    begin
      pEmit('%% Generated by drag-lint graph' + sLineBreak + 'graph LR' + sLineBreak);
      for var Row: string in ARows do pEmit(Row + sLineBreak);
    end;
end;

{ The edge query of DoGraph: from_path, to_path, weight = the references in from_path whose name a drawable symbol of
  to_path declares. Refs resolve by name_text -> symbols.name, not by symbol_id, without regard to case.
  Both sides are grouped by lower-case name BEFORE the join. Joining the tables themselves on LOWER() = LOWER() has no
  index to use: SQLite compared every symbol with every reference (29 billion pairs on a 760-file index, hours). Each
  reference has one name and sn holds a (name, file) pair once, so SUM(refs) is the count of distinct references.
  The ORDER BY ends in the file paths: equal weights keep one order that no row id decides. }
function UnitEdgeSql(AByRoot: Boolean): string;
const
  DRAWN_KINDS = '''class'', ''interface'', ''record'', ''method'', ''procedure'', ''function'', ''constructor'', ''destructor'', ''enum'', ''unit''';
begin
  Result:= 'WITH rn AS MATERIALIZED (SELECT file_id, LOWER(name_text) AS lname, COUNT(*) AS refs FROM refs GROUP BY file_id, LOWER(name_text)), ' +
    'sn AS MATERIALIZED (SELECT DISTINCT LOWER(name) AS lname, file_id FROM symbols WHERE kind IN (' + DRAWN_KINDS + ')) ' +
    'SELECT f1.path AS from_path, f2.path AS to_path, SUM(rn.refs) AS weight, f1.id AS from_id, f2.id AS to_id ' +
    'FROM rn JOIN files f1 ON f1.id = rn.file_id JOIN sn ON sn.lname = rn.lname JOIN files f2 ON f2.id = sn.file_id ' +
    'WHERE f1.id <> f2.id' + (if AByRoot then ' AND (f1.path LIKE :root OR f2.path LIKE :root)' else '') +
    ' GROUP BY f1.id, f2.id ORDER BY weight DESC, f1.path COLLATE NOCASE, f2.path COLLATE NOCASE';
end;

function LastPart(const pUnitName: string): string;
begin
  Result:= pUnitName.Substring(pUnitName.LastIndexOf('.') + 1);
end;

{ The file pairs the index can vouch for: a resolved uses clause, a resolved ancestor, a certain call or a bound handler.
  Key = from>to. }
function BackedPairs(pConn: TFDConnection): TDictionary<string, Boolean>;
const
  BACKED_SQL = 'SELECT file_id, target_file_id FROM unit_uses WHERE target_file_id IS NOT NULL ' +
    'UNION SELECT r.file_id, s.file_id FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN symbols s ON s.id = e.target_symbol_id ' +
    'WHERE e.confidence = ''certain'' ' +
    'UNION SELECT s.file_id, t.file_id FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id JOIN symbols t ON t.id = a.ancestor_symbol_id ' +
    'UNION SELECT i.bind_file_id, s.file_id FROM indirect_edges i JOIN symbols s ON s.id = i.target_symbol_id';
begin
  Result:= TDictionary<string, Boolean>.Create;
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= pConn;
    Query.Open(BACKED_SQL);
    while not Query.Eof do
    begin
      Result.Add(Query.Fields[0].AsString + '>' + Query.Fields[1].AsString, True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The uses entries without a file, as from file id>last part of the unit name in lower case: only these can stand for a file the index
  does not link. }
function OpenUses(pConn: TFDConnection): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= pConn;
    Query.Open('SELECT file_id, LOWER(unit_name) FROM unit_uses WHERE target_file_id IS NULL');
    while not Query.Eof do
    begin
      Result.AddOrSetValue(Query.Fields[0].AsString + '>' + LastPart(Query.Fields[1].AsString), True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ File id -> id of the unit it speaks for: a unit for itself, a form file for the .pas beside it. Other files, and a form without its unit,
  are not in it. }
function UnitIds(pConn: TFDConnection): TDictionary<string, string>;
const
  PASCAL_UNITS: array of string = ['.pas', '.dpr', '.dpk', '.pp', '.lpr'];
  FORM_FILES: array of string = ['.dfm', '.fmx', '.xfm', '.lfm'];
begin
  Result:= TDictionary<string, string>.Create;
  var UnitOfStem: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= pConn;
    Query.Open('SELECT id, path FROM files');
    while not Query.Eof do
    begin
      var FilePath: string:= Query.Fields[1].AsString;
      if MatchText(ExtractFileExt(FilePath), PASCAL_UNITS) then
      begin
        Result.Add(Query.Fields[0].AsString, Query.Fields[0].AsString);
        if SameText(ExtractFileExt(FilePath), '.pas') then UnitOfStem.AddOrSetValue(LowerCase(ChangeFileExt(FilePath, '')), Query.Fields[0].AsString);
      end;
      Query.Next;
    end;
    Query.First;
    while not Query.Eof do
    begin
      var FormPath: string:= Query.Fields[1].AsString;
      var UnitId: string;
      if MatchText(ExtractFileExt(FormPath), FORM_FILES) and UnitOfStem.TryGetValue(LowerCase(ChangeFileExt(FormPath, '')), UnitId) then
        Result.Add(Query.Fields[0].AsString, UnitId);
      Query.Next;
    end;
  finally
    Query.Free;
    UnitOfStem.Free;
  end;
end;

{ 2.13: whether a pair of UnitEdgeSql is a link of the graph. A name alone is a sign between two units only when one can name the other: a unit
  that does not use another cannot mean its symbols, so an equal name there is a coincidence. A form file and its unit are one node, and a form
  file reaches what its unit uses: two forms with a handler FormCloseQuery each have nothing to do with each other. }
function IsUnitLink(const pFromId, pFromPath, pToId, pToPath: string; pBacked, pOpenUses: TDictionary<string, Boolean>;
  pUnitIds: TDictionary<string, string>): Boolean;
begin
  var ToName: string:= LowerCase(ChangeFileExt(ExtractFileName(pToPath), ''));
  if SameText(ChangeFileExt(ExtractFileName(pFromPath), ''), ToName) then Exit(False);
  if pBacked.ContainsKey(pFromId + '>' + pToId) or (ToName = 'system') then Exit(True);
  var FromUnit: string;
  var ToUnit: string;
  if not (pUnitIds.TryGetValue(pFromId, FromUnit) and pUnitIds.TryGetValue(pToId, ToUnit)) then Exit(True);
  Result:= pBacked.ContainsKey(FromUnit + '>' + ToUnit) or pOpenUses.ContainsKey(FromUnit + '>' + LastPart(ToName));
end;

{ graph --with-docs: the documents read and matched against the index, their summary on stderr; nil after an error line
  (the caller exits 2 and writes no file). }
function LoadDocLinks(const AArgs: TArgs): TDocLinks;
begin
  Result:= TDocLinks.Create;
  try
    Result.Scan(AArgs.GraphDocs);
    Result.Resolve(AArgs.DbPath);
  except
    on E: EDocLinks do
    begin
      Writeln(ErrOutput, 'ERROR: graph ', E.Message);
      FreeAndNil(Result);
    end;
    else
    begin
      Result.Free;
      raise;
    end;
  end;
  if Result <> nil then Writeln(ErrOutput, Result.Summary);
end;

{ graph --communities: the map unit -> community, nil without the flag. AFailed = True (and the reason on stderr) when the index gives none;
  the caller owns the map. }
function CommunityMapFor(const AArgs: TArgs; out AFailed: Boolean): TDictionary<string, Integer>;
begin
  Result:= nil;
  AFailed:= False;
  if not AArgs.GraphCommunities then Exit;
  var Error: string;
  Result:= UnitCommunityMap(AArgs.DbPath, Error);
  if Result = nil then
  begin
    Writeln(ErrOutput, 'ERROR: graph --communities: ', Error);
    AFailed:= True;
  end;
end;

{ The "nodes" member of the json document: every unit of the edges with its community (-1 = none), in name order; ends with a comma. }
function CommunityNodesJson(AUnits: TStringList; AMap: TDictionary<string, Integer>): string;
begin
  Result:= '"nodes":[';
  for var i: Integer:= 0 to AUnits.Count - 1 do
  begin
    var Community: Integer;
    if not AMap.TryGetValue(AUnits[i].ToLowerInvariant, Community) then Community:= -1;
    Result:= Result + (if i = 0 then '' else ',') + '{"id":"' + JsonEscape(AUnits[i]) + '","community":' + IntToStr(Community) + '}';
  end;
  Result:= Result + '],';
end;

{ The whole document of one export: graphify JSON, or its Cypher form. }
function RenderedDocument(const AGraph: TGraphifyExport; const AFormat: string): string;
begin
  var Builder: TStringBuilder:= TStringBuilder.Create;
  try
    AGraph.RenderTo(procedure(const pPiece: string) begin Builder.Append(pPiece); end);
    Result:= if AFormat = 'cypher' then GraphifyToCypher(Builder.ToString) else Builder.ToString;
  finally
    Builder.Free;
  end;
end;

{ graph --rationale-max: the cap as a number (0 = none); an empty flag is the default cap. }
function RationaleMaxOf(const AArgs: TArgs; out AFault: string): Integer;
begin
  AFault:= '';
  Result:= RATIONALE_MAX_DEFAULT;
  if AArgs.GraphRationaleMax = '' then Exit;
  Result:= StrToIntDef(AArgs.GraphRationaleMax, -1);
  if Result < 0 then
  begin
    AFault:= '--rationale-max takes a number of notes, 0 or more (got "' + AArgs.GraphRationaleMax + '")';
    Result:= RATIONALE_MAX_DEFAULT;
  end;
end;

{ The text of the refusal of --rationale-max, '' when it is fine. }
function RationaleMaxFault(const AArgs: TArgs): string;
begin
  RationaleMaxOf(AArgs, Result);
end;

{ Notes are masked unless --no-rationale-mask or the setting settings.rationaleMask = false (manifest or .drag-lint.json). }
function RationaleMaskOn(const AArgs: TArgs): Boolean;
begin
  Result:= not AArgs.GraphNoMask;
  if not Result then Exit;
  try
    Result:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir).Settings.RationaleMask;
  except
    on Exception do Result:= True; { an unreadable manifest keeps the safe default }
  end;
end;

{ graph --format graphify. The report file is written beside the graph, so the two travel together.
  AFormat = cypher writes the same graph as Cypher statements instead of graphify JSON. }
function WriteGraphify(const AArgs: TArgs; const AFormat: string = 'graphify'): Integer;  // dl:ok too-many-exit-points@b15e -- REVIEWED 2026-12-21 v210 INTLINT: guard-clause style dispatch; each Exit is a distinct early refusal or finished branch, merging them would nest the routine deeper
const
  REPORT_FILE = 'GRAPH_REPORT.md';
  { graphify refuses a larger file unless GRAPHIFY_MAX_GRAPH_BYTES allows it. }
  READER_LIMIT = Int64(512) * 1024 * 1024;
begin
  var Fault: string:= if (AArgs.GraphRationale <> '') and not MatchText(AArgs.GraphRationale, ['on', 'none']) then
      '--rationale takes on or none (got "' + AArgs.GraphRationale + '")'
    else if RationaleMaxFault(AArgs) <> '' then RationaleMaxFault(AArgs)
    else if (AArgs.GraphLevel <> '') and not MatchText(AArgs.GraphLevel, ['unit', 'symbol']) then
      '--level takes unit or symbol (got "' + AArgs.GraphLevel + '")'
    else if (AFormat = 'cypher') and AArgs.GraphReport then '--with-report needs --format graphify'
    else if AArgs.GraphReport and (AArgs.Output = '') then '--with-report writes ' + REPORT_FILE + ' beside the graph; it needs --output <file>'
    else '';
  if Fault <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: graph ', Fault);
    Exit(2);
  end;
  var IsCurrent: Boolean;
  OpenReadOnlyStore(AArgs.DbPath, IsCurrent);
  if not IsCurrent then
  begin
    StaleDbRefusesRun(AArgs, 'graph', AArgs.DbPath);
    Exit(2);
  end;
  var Docs: TDocLinks:= nil;
  if AArgs.GraphDocs <> '' then
  begin
    Docs:= LoadDocLinks(AArgs);
    if Docs = nil then Exit(2);
  end;
  var Unused: string;
  var Options: TGraphifyOptions;
  Options.Level:= if SameText(AArgs.GraphLevel, 'unit') then glUnit else glSymbol;
  Options.Root:= AArgs.RootForm;
  Options.NameFilter:= AArgs.Name;
  Options.WithMembers:= AArgs.GraphMembers;
  Options.Docs:= Docs;
  var Failed: Boolean;
  Options.Communities:= CommunityMapFor(AArgs, Failed);
  if Failed then Exit(2);
  Options.Rationale:= not SameText(AArgs.GraphRationale, 'none');
  Options.RationaleMask:= RationaleMaskOn(AArgs);
  Options.RationaleMax:= RationaleMaxOf(AArgs, Unused);
  var Graph: TGraphifyExport;
  try
    Graph:= TGraphifyExport.Create(AArgs.DbPath, Options);
  finally
    Docs.Free;
  end;
  try
    Writeln(ErrOutput, Graph.Summary);
    var Document: string:= RenderedDocument(Graph, AFormat);
    if AArgs.Output = '' then
    begin
      WriteStdoutDocument(Document);
      Exit(0);
    end;
    WriteOutputFile(AArgs.Output, Document);
    Writeln('Wrote ', AArgs.Output);
    if TFile.GetSize(AArgs.Output) > READER_LIMIT then
      Writeln(ErrOutput, 'WARNING: the file is above 512 MiB, the default limit of graphify; use --name or --level unit');
  finally
    Graph.Free;
    Options.Communities.Free;
  end;
  Result:= 0;
  if not AArgs.GraphReport then Exit;
  var Report, Error: string;
  Result:= RunHealthReport(AArgs.DbPath, 0, 'text', Report, Error);
  if Result <> 0 then
  begin
    Writeln(ErrOutput, Error);
    Exit;
  end;
  var ReportFile: string:= TPath.Combine(ExtractFilePath(ExpandFileName(AArgs.Output)), REPORT_FILE);
  WriteOutputFile(ReportFile, '# Graph report' + sLineBreak + sLineBreak + 'Read this first; the whole graph is in `' +
    ExtractFileName(AArgs.Output) + '`. Library code is left out of this page.' + sLineBreak + sLineBreak + '```text' + sLineBreak +
    Report.TrimRight + sLineBreak + '```' + sLineBreak);
  Writeln('Wrote ', ReportFile);
end;

{ graph --format obsidian --output <dir>: one Markdown note per unit with [[links]], the community as a tag (map as `drag-lint communities`; a failed map only drops the tags). }
function WriteObsidianVault(const AArgs: TArgs): Integer;
begin
  var Fault: string:= if AArgs.Output = '' then '--format obsidian writes a folder; it needs --output <dir>'
    else if (AArgs.GraphLevel <> '') or (AArgs.RootForm <> '') or AArgs.GraphMembers or AArgs.GraphReport or (AArgs.GraphDocs <> '') then
      '--level, --root, --members, --with-report and --with-docs do not apply to --format obsidian'
    else TObsidianVault.OutputFault(AArgs.Output, AArgs.ForceKill);
  if Fault <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: graph ', Fault);
    Exit(2);
  end;
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Q: TFDQuery:= TFDQuery.Create(nil);
  var Vault: TObsidianVault:= TObsidianVault.Create;
  var Error: string;
  var Map: TDictionary<string, Integer>:= UnitCommunityMap(AArgs.DbPath, Error);
  var Backed: TDictionary<string, Boolean>:= nil;
  var Open: TDictionary<string, Boolean>:= nil;
  var Owners: TDictionary<string, string>:= nil;
  try
    Vault.Communities:= Map;
    ConnectReadOnly(Conn, AArgs.DbPath);
    Backed:= BackedPairs(Conn);
    Open:= OpenUses(Conn);
    Owners:= UnitIds(Conn);
    Q.Connection:= Conn;
    Q.Sql.Text:= UnitEdgeSql(AArgs.Name <> '');
    if AArgs.Name <> '' then BindText(Q.ParamByName('root'), '%' + AArgs.Name + '%');
    Q.Open;
    var FromPathField: TField:= Q.FieldByName('from_path');
    var ToPathField: TField:= Q.FieldByName('to_path');
    var FromIdField: TField:= Q.FieldByName('from_id');
    var ToIdField: TField:= Q.FieldByName('to_id');
    while not Q.Eof do
    begin
      if IsUnitLink(FromIdField.AsString, FromPathField.AsString, ToIdField.AsString, ToPathField.AsString, Backed, Open, Owners) then
        Vault.AddEdge(ChangeFileExt(ExtractFileName(FromPathField.AsString), ''), FromPathField.AsString, FromIdField.AsInteger,
          ChangeFileExt(ExtractFileName(ToPathField.AsString), ''), ToPathField.AsString, ToIdField.AsInteger);
      Q.Next;
    end;
    Q.Close;
    Writeln('Wrote ', Vault.WriteTo(AArgs.Output, Conn), ' notes to ', AArgs.Output);
    Result:= 0;
  finally
    Owners.Free;
    Open.Free;
    Backed.Free;
    Map.Free;
    Vault.Free;
    Q.Free;
    Conn.Free;
  end;
end;

{ graph --format dot / --render: the most units one drawing shows. False after an error line on a bad --node-limit. }
function DotNodeLimit(const AArgs: TArgs; out ALimit: Integer): Boolean;
const
  DEFAULT_NODE_LIMIT = 60;
begin
  ALimit:= if AArgs.GraphNodeLimit = '' then DEFAULT_NODE_LIMIT else StrToIntDef(AArgs.GraphNodeLimit, -1);
  Result:= ALimit >= 0;
  if not Result then Writeln(ErrOutput, 'ERROR: graph --node-limit takes a number of units, 0 = all (got "', AArgs.GraphNodeLimit, '")');
end;

// v0.10: emit a unit-level dependency graph in Graphviz DOT or Mermaid
// syntax. One node per indexed source file; one edge per (referring-file
// -> defining-file) pair, weighted by reference count. Edge labels and
// node shape adapt to format.
function DoGraph(const AArgs: TArgs): Integer;
var
  Conn       : TFDConnection ;
  Q          : TFDQuery      ;
  Format     : string        ;
  RootSubstr : string        ;
  FromPath   : string        ;
  ToPath     : string        ;
  FromUnit   : string        ;
  ToUnit     : string        ;
  Weight     : Integer       ;
  Source     : TTextSource   ;
  Rows       : TStringList   ; { the edges of json / html / mermaid, one per row }
  Dot        : TDotGraph     ;
  Page       : TGraphPage    ; { html: the tables }
  GraphMl    : TGraphMlWriter; { graphml: units and links, written at the end }
  Communities: TDictionary<string, Integer>; { --communities: unit -> community; nil without the flag }
  UnitNames  : TStringList   ; { --communities, json / html: the units of the edges, for the nodes member }
  Backed     : TDictionary<string, Boolean>; { BackedPairs }
  NotLinked  : TDictionary<string, Boolean>; { OpenUses }
  Owners     : TDictionary<string, string>; { UnitIds }
  Units      : TDictionary<string, Boolean>; { the unit names the graph draws (2.2 G15: where a note can hang) }
  Notes      : TRationaleNotes;
  TextNodes  : TArray<TGraphTextNode>;
  TextEdges  : TArray<TGraphTextEdge>;

  function UnitName(const APath: string): string;
  begin
    Result:= ChangeFileExt(ExtractFileName(APath), '');
  end;

  function SanitizeId(const AName: string): string;
  var
    Ch: Char;
  begin
    Result:= '';
    for Ch in AName do
      Result:= if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Result + Ch else Result + '_';
    if (Result = '') or CharInSet(Result[1], ['0'..'9']) then Result:= '_' + Result;
  end;

begin
  Rows:= nil;
  Dot:= nil;
  Page:= nil;
  GraphMl:= nil;
  Communities:= nil;
  UnitNames:= nil;
  Backed:= nil;
  NotLinked:= nil;
  Owners:= nil;
  Units:= nil;
  Notes:= nil;
  if AArgs.DbPath = '' then
  begin
    Writeln('ERROR: graph requires --db');
    Exit (2 );
  end;
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  Format:= if (AArgs.Format <> '') and (AArgs.RenderDir = '') then LowerCase(AArgs.Format) else 'dot'; { --render draws the dot }
  var RationaleFault: string:= if (AArgs.GraphRationale <> '') and not MatchText(AArgs.GraphRationale, ['on', 'none']) then
      '--rationale takes on or none (got "' + AArgs.GraphRationale + '")'
    else RationaleMaxFault(AArgs);
  if RationaleFault <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: graph ', RationaleFault);
    Exit(2);
  end;
  if (AArgs.GraphDocs <> '') and not MatchText(Format, ['json', 'html', 'graphify', 'cypher']) then
  begin
    Writeln(ErrOutput, 'ERROR: graph --with-docs needs --format json, html, graphify or cypher');
    Exit(2);
  end;
  if AArgs.GraphInteractive or ((AArgs.GraphNodeLimit <> '') and (Format <> 'dot')) or (AArgs.GraphCommunityScope <> '') or (AArgs.GraphSymbolBudget <> '') then Exit(WriteInteractiveGraph(AArgs, Format)); { v210 G10, v220 G12 }
  if Format = 'graphify' then Exit(WriteGraphify(AArgs));
  if Format = 'cypher' then Exit(WriteGraphify(AArgs, Format));
  if Format = 'obsidian' then Exit(WriteObsidianVault(AArgs));
  if not MatchText(Format, ['dot', 'mermaid', 'json', 'html', 'graphml']) then
  begin
    Writeln('ERROR: graph supports --format dot|mermaid|json|html|graphml|graphify|cypher|obsidian (got "', Format, '")');
    Exit(2);
  end;
  if (AArgs.GraphLevel <> '') or (AArgs.RootForm <> '') or AArgs.GraphMembers or AArgs.GraphReport then
  begin
    Writeln(ErrOutput, 'ERROR: graph --level, --root, --members and --with-report need --format graphify or cypher');
    Exit(2);
  end;
  if AArgs.GraphCommunities and (Format = 'mermaid') then
  begin
    Writeln(ErrOutput, 'ERROR: graph --communities needs --format dot, json, html, graphml, graphify or cypher');
    Exit(2);
  end;
  var NodeLimit: Integer;
  if not DotNodeLimit(AArgs, NodeLimit) then Exit(2);
  var Failed: Boolean;
  Communities:= CommunityMapFor(AArgs, Failed);
  if Failed then Exit(2);
  RootSubstr:= AArgs.Name;

  Conn:= TFDConnection.Create(nil);
  Q   := TFDQuery     .Create(nil);
  try
    ConnectReadOnly(Conn, AArgs.DbPath); { a reader: never FireDAC's Exclusive/Delete defaults }
    Q   .Connection := Conn;

    Backed:= BackedPairs(Conn);
    NotLinked:= OpenUses(Conn);
    Owners:= UnitIds(Conn);
    Units:= TDictionary<string, Boolean>.Create;
    Q.Sql.Text:= UnitEdgeSql(RootSubstr <> '');
    if RootSubstr <> '' then BindText(Q.ParamByName('root'), '%' + RootSubstr + '%');
    Q.Open;

    if Format = 'graphml' then GraphMl:= TGraphMlWriter.Create
    else if Format <> 'dot' then Rows:= TStringList.Create
    else Dot:= TDotGraph.Create('DragLintDeps'); { 1.69 SHOW-GRAPH: shared writer, one node per unit, "xN" = reference count }
    if Format = 'html' then Page:= TGraphPage.Create;
    if Dot <> nil then
    begin
      Dot.NodeLimit:= NodeLimit;
      Dot.LimitHint:= '--node-limit N draws more, 0 = all; --name <part> draws one part';
    end;
    if GraphMl <> nil then GraphMl.Communities:= Communities;
    if Dot <> nil then Dot.LegendTitle:= if Communities <> nil then 'Communities' else 'Units';
    if (Communities <> nil) and (Rows <> nil) then
    begin
      UnitNames:= TStringList.Create;
      UnitNames.Sorted:= True;
      UnitNames.Duplicates:= dupIgnore;
      UnitNames.CaseSensitive:= True;
    end;

    while not Q.Eof do
    begin
      FromPath:= Q.FieldByName('from_path').AsString;  // dl:ok field-by-name-in-loop@0f1b -- REVIEWED 2026-11-22 SLZ-S02: field-by-name-in-loop per-row FieldByName over a small CLI report result set; caching the TFields is a refactor with no measurable gain here
      ToPath  := Q.FieldByName('to_path'  ).AsString;
      if not IsUnitLink(Q.FieldByName('from_id').AsString, FromPath, Q.FieldByName('to_id').AsString, ToPath, Backed, NotLinked, Owners) then
      begin
        Q.Next;
        Continue;
      end;
      Weight  := Q.FieldByName('weight'   ).AsInteger;
      FromUnit:= UnitName(FromPath);
      ToUnit  := UnitName(ToPath  );
      Units.AddOrSetValue(FromUnit, True);
      Units.AddOrSetValue(ToUnit, True);

      var Word: string:= if Backed.ContainsKey(Q.FieldByName('from_id').AsString + '>' + Q.FieldByName('to_id').AsString) then 'certain' else 'name-only';
      if UnitNames <> nil then
      begin
        UnitNames.Add(FromUnit);
        UnitNames.Add(ToUnit);
      end;
      if Dot <> nil then
        for var Unit_ in [FromUnit, ToUnit] do
          if Communities <> nil then
          begin
            var Community: Integer;
            if Communities.TryGetValue(Unit_.ToLowerInvariant, Community) then Dot.AddNode(Unit_, 'community ' + IntToStr(Community), Unit_)
            else Dot.AddNode(Unit_);
          end;
      if Format = 'dot' then Dot.AddWeightedEdge(FromUnit, ToUnit, Weight, Word)
      else if Format = 'graphml' then
      begin
        var Inferred: Boolean;
        var Score: Double:= DotEdgeConfidence(Word, Inferred);
        GraphMl.AddLink(FromUnit, FromPath, ToUnit, ToPath, Weight, DotProvenanceName(Inferred), FormatFloat('0.00', Score, TFormatSettings.Invariant));
      end
      else if Format = 'mermaid' then Rows.Add(System.SysUtils.Format('  %s --|%d|--> %s', [SanitizeId(FromUnit), Weight, SanitizeId(ToUnit)]))
      else
      begin
        var Inferred: Boolean;
        var Score: Double:= DotEdgeConfidence(Word, Inferred);
        var Backing: string:= System.SysUtils.Format('"provenance":"%s","confidence":%s',
          [DotProvenanceName(Inferred), FormatFloat('0.00', Score, TFormatSettings.Invariant)]);
        Rows.Add(System.SysUtils.Format('{"from":"%s","to":"%s","weight":%d,%s}', [JsonEscape(FromUnit), JsonEscape(ToUnit), Weight, Backing]));
        if Page <> nil then Page.AddLink(FromUnit, ToUnit, Weight, not Inferred);
      end;

      Q.Next;
    end;

    { 2.2 (G15): rationale notes ride along in every format, on unless --rationale none }
    if not SameText(AArgs.GraphRationale, 'none') then
    begin
      var CapNote: string;
      var MaxFault: string;
      var CapMax: Integer:= RationaleMaxOf(AArgs, MaxFault);
      var Drawn: TList<TRationaleNote>:= TList<TRationaleNote>.Create;
      try
        for var Note: TRationaleNote in LoadRationaleNotes(Conn, RationaleMaskOn(AArgs)) do
          if Units.ContainsKey(Note.UnitName) then Drawn.Add(Note);
        Notes:= CapRationaleNotes(Drawn.ToArray, CapMax, CapNote);
      finally
        Drawn.Free;
      end;
      if CapNote <> '' then Writeln(ErrOutput, CapNote);
    end;
    if Format = 'dot' then
    begin
      for var Note: TRationaleNote in Notes do
        if Units.ContainsKey(Note.UnitName) then Dot.AddNote(Note.UnitName + ':' + IntToStr(Note.Line), Note.Marker + ': ' + Note.Text, Note.UnitName);
      Source:= Dot.RenderTo;
    end
    else if Format = 'mermaid' then
    begin
      for var Line: string in RationaleMermaid(Notes, Units) do Rows.Add(Line);
      Source:= GraphMermaidSource(Rows);
    end
    else if Format = 'graphml' then Source:= GraphMl.Source()
    else
    begin
      { E-PARITY-GRAPHIFY: the Markdown text nodes and their by-name links ride along. }
      LoadGraphTextNodes(Conn, RootSubstr, TextNodes, TextEdges);
      var DocJson: string:= '';
      var DocHtml: string:= '';
      if AArgs.GraphDocs <> '' then
      begin
        var Docs: TDocLinks:= LoadDocLinks(AArgs);
        if Docs = nil then Exit(2);
        try
          DocJson:= ',' + Docs.GraphJson;
          DocHtml:= Docs.HtmlLayer;
        finally
          Docs.Free;
        end;
      end;
      var NoteJson: string:= RationaleJson(Notes, Units);
      Source:= GraphJsonSource(Rows, GraphTextNodesJson(TextNodes, TextEdges) + DocJson + (if NoteJson = '' then '' else ',' + NoteJson),
        if UnitNames <> nil then CommunityNodesJson(UnitNames, Communities) else '');
      if Format = 'html' then Source:= GraphHtmlSource(Page, GraphTextNodesHtml(TextNodes, TextEdges) + DocHtml + RationaleHtml(Notes, Units), Source);
    end;

    Result:= 0;
    if AArgs.RenderDir <> '' then Result:= RenderGraphBundle(Dot.Render, AArgs.RenderDir, 'Unit Graph' + (if RootSubstr <> '' then ' ' + RootSubstr else ''))
    else if AArgs.Output <> '' then
    begin
      WriteOutputFile(AArgs.Output, Source);
      Writeln('Wrote ', AArgs.Output);
    end
    else WriteStdoutDocument(WithLineEnd(Source));
  finally
    Units.Free;
    Owners.Free;
    NotLinked.Free;
    Backed.Free;
    Page.Free;
    Dot.Free;
    GraphMl.Free;
    UnitNames.Free;
    Communities.Free;
    Rows.Free;
    Q.Free;
    Conn.Free;
  end; // try
end; // begin

function DoArchDiagram(const AArgs: TArgs): Integer;
begin
  if not ExplicitDbsExist(AArgs, 'arch-diagram') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'arch-diagram') then Exit(2);
  var RoOk: Boolean;
  OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then
  begin
    StaleDbRefusesRun(AArgs, 'arch-diagram', AArgs.DbPath);
    Exit(2);
  end;
  var Model: TArchModel;
  try
    Model:= BuildArchModel(AArgs.DbPath);
  except
    on E: EArchDiagram do
    begin
      Writeln(ErrOutput, 'ERROR: ', E.Message);
      Exit(2);
    end;
  end;
  var Text:= if AArgs.AsJson then ArchModelJson(Model) else ArchDiagramHtml(Model);
  if AArgs.Output <> '' then
  begin
    WriteOutputFile(AArgs.Output, Text);
    Writeln('Wrote ', AArgs.Output);
  end
  else Writeln(Text);
  Result:= 0;
end;

// --- diff -------------------------------------------------------------------

// v0.13: diff two indexes by qualified_name. Pass two --db args:
//   drag-lint diff --db old.sqlite --db new.sqlite
// Reports added, removed, and signature-changed symbols. Useful for
// reviewing the API impact of a refactor commit.
function DoDiff(const AArgs: TArgs): Integer;
var
  DbA    : string                     ;
  DbB    : string                     ;
  ConnA  : TFDConnection              ;
  ConnB  : TFDConnection              ;
  QA     : TFDQuery                   ;
  QB     : TFDQuery                   ;
  SetA   : TDictionary<string, string>; // qname -> "kind|signature"
  SetB   : TDictionary<string, string>;
  Pair   : TPair<string, string>      ;
  Added  : Integer                    ;
  Removed: Integer                    ;
  Changed: Integer                    ;
  JArr   : TJSONArray                 ;
  JObj   : TJSONObject                ;
  Tag    : string                     ;
begin
  if Length(AArgs.DbPaths) < 2 then
  begin
    Writeln('ERROR: diff requires two --db arguments ' + '(--db <old.sqlite> --db <new.sqlite>)');
    Exit(2);
  end;
  DbA:= AArgs.DbPaths[0];
  DbB:= AArgs.DbPaths[1];
  if not TFile.Exists(DbA) then
  begin
    Writeln('ERROR: --db ', DbA, ' not found');
    Exit(2);
  end;
  if not TFile.Exists(DbB) then
  begin
    Writeln('ERROR: --db ', DbB, ' not found');
    Exit(2);
  end;

  if AArgs.Meaning then Exit(DoMeaningDiff(AArgs));

  ConnA:= TFDConnection.Create(nil);
  ConnB:= TFDConnection.Create(nil);
  QA   := TFDQuery     .Create(nil);
  QB   := TFDQuery     .Create(nil);
  SetA:= TDictionary<string, string>.Create;
  SetB:= TDictionary<string, string>.Create;
  try
    ConnectReadOnly(ConnA, DbA); { readers: never FireDAC's Exclusive/Delete defaults }
    ConnectReadOnly(ConnB, DbB);
    QA   .Connection := ConnA;
    QB   .Connection := ConnB;
    QA.Sql.Text:= 'SELECT qualified_name, kind, COALESCE(signature, '''') AS sig ' + 'FROM symbols WHERE qualified_name <> '''' ' +
      'ORDER BY qualified_name, kind, sig'; { 1.71 IDORDER: the last row of a name (an overload) is the one compared }
    QB.Sql.Text:= QA.Sql.Text;
    QA.Open;
    while not QA.Eof do
    begin
      SetA.AddOrSetValue( QA.FieldByName('qualified_name').AsString, QA.FieldByName('kind').AsString + '|' + QA.FieldByName('sig').AsString);  // dl:ok field-by-name-in-loop@ecea -- REVIEWED 2026-11-22 SLZ-S02: field-by-name-in-loop per-row FieldByName over a small CLI report result set; caching the TFields is a refactor with no measurable gain here
      QA.Next;
    end;
    QB.Open;
    while not QB.Eof do
    begin
      SetB.AddOrSetValue( QB.FieldByName('qualified_name').AsString, QB.FieldByName('kind').AsString + '|' + QB.FieldByName('sig').AsString);  // dl:ok field-by-name-in-loop@6ea6 -- REVIEWED 2026-11-22 SLZ-S02: field-by-name-in-loop per-row FieldByName over a small CLI report result set; caching the TFields is a refactor with no measurable gain here
      QB.Next;
    end;

    Added  := 0;
    Removed:= 0;
    Changed:= 0;

    if AArgs.AsJson then
    begin
      JArr:= TJSONArray.Create;
      try
        for Pair in SetB do
          if not SetA.ContainsKey(Pair.Key) then
          begin
            JObj:= TJSONObject.Create;
            JObj.AddPair('change', 'added');
            JObj.AddPair('qualified_name', Pair.Key);
            JObj.AddPair('kind', Pair.Value.Split(['|'])[0]);
            JArr.AddElement(JObj);
            Inc(Added);
          end
        else if SetA[Pair.Key] <> Pair.Value then
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('change', 'changed');
          JObj.AddPair('qualified_name', Pair.Key);
          JObj.AddPair('from', SetA[Pair.Key]);
          JObj.AddPair('to', Pair.Value);
          JArr.AddElement(JObj);
          Inc(Changed);
        end;
        for Pair in SetA do
          if not SetB.ContainsKey(Pair.Key) then
          begin
            JObj:= TJSONObject.Create;
            JObj.AddPair('change', 'removed');
            JObj.AddPair('qualified_name', Pair.Key);
            JObj.AddPair('kind', Pair.Value.Split(['|'])[0]);
            JArr.AddElement(JObj);
            Inc(Removed);
          end;
        Writeln(JsonDocText(JArr));
      finally
        JArr.Free;
      end; // try
    end // if
    else
    begin
      for Pair in SetB do
        if not SetA.ContainsKey(Pair.Key) then
        begin
          Tag:= Pair.Value.Split(['|'])[0];
          Writeln('+ ', Pair.Key, '  [', Tag, ']');
          Inc(Added);
        end
      else if SetA[Pair.Key] <> Pair.Value then
      begin
        Writeln('~ ', Pair.Key);
        Writeln('    from: ', SetA[Pair.Key]);
        Writeln('    to:   ', Pair.Value);
        Inc(Changed);
      end;
      for Pair in SetA do
        if not SetB.ContainsKey(Pair.Key) then
        begin
          Tag:= Pair.Value.Split(['|'])[0];
          Writeln('- ', Pair.Key, '  [', Tag, ']');
          Inc(Removed);
        end;
      Writeln(Format('Summary: %d added, %d removed, %d changed', [Added, Removed, Changed]));
    end; // else

    Result:= 0;
  finally
    SetA.Free;
    SetB.Free;
    QA.Free;
    QB.Free;
    ConnA.Free;
    ConnB.Free;
  end; // try
end; // function

// --- todos ------------------------------------------------------------------

// v0.12: scan .pas/.dpr/.dpk files for TODO/FIXME/HACK/XXX/REVIEW/NOTE
// comments and report them with file:line:col + optional author tag.
// Standalone - no index needed. Intended workflow: run before commits,
// or pipe into `--json` for CI dashboards.
function DoTodos(const AArgs: TArgs): Integer;
type
  TTodo = record
    FilePath: string ;
    LineNo  : Integer;
    ColNo   : Integer;
    Keyword : string ;
    Author  : string ;
    Body    : string ;
  end;
var
  Path    : string        ;
  Files   : TArray<string>;
  Patterns: TArray<string>;
  Pattern : string        ;
  FileName: string        ;
  Lines   : TArray<string>;
  Line    : string        ;
  Tail    : string        ;
  RE      : TRegEx        ;
  M       : TMatch        ;
  Todos   : TList<TTodo>  ;
  T       : TTodo         ;
  i       : Integer       ;
  JArr    : TJSONArray    ;
  JObj    : TJSONObject   ;
begin
  Path:= if AArgs.Path = '' then GetCurrentDir else AArgs.Path;
  if not (TDirectory.Exists(Path) or TFile.Exists(Path)) then
  begin
    Writeln('ERROR: path does not exist: ', Path);
    Exit(2);
  end;
  // Keyword set is intentionally narrow and word-boundaried so noise like
  // "fixmessage" doesn't false-trip. Author tag accepts @alex or "Alex:"
  // forms, matching common Delphi codebase conventions.
  // Author tag accepts @alex or "Alex:" forms (starts with a letter, to
  // avoid swallowing Delphi's built-in priority digits like `TODO 1`).
  RE:= TRegEx.Create( '//\s*(TODO|FIXME|HACK|XXX|REVIEW|NOTE)\b' + '(?:[@\s]([A-Za-z]\w*))?[\s:]*(.*)$', [roIgnoreCase]);

  Todos:= TList<TTodo>.Create;
  try
    if TFile.Exists(Path) then Files:= [Path]
    else
    begin
      Patterns:= ['*.pas', '*.dpr', '*.dpk', '*.inc'];
      Files:= nil;
      for Pattern in Patterns do Files:= Files + TDirectory.GetFiles(Path, Pattern, TSearchOption.soAllDirectories);
    end;
    for FileName in Files do
    begin
      try
        Lines:= TSourceFile.ReadAllLines(FileName);
      except  // dl:ok try-except-swallowed@69ff, bare-except@69ff -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
        Continue;
      end;
      for i:= 0 to High(Lines) do
      begin
        Line:= Lines[i];
        M:= RE.Match(Line);
        if not M.Success then Continue;
        // Skip when `//` lives inside a quoted string by checking the
        // count of `'` chars before the `//` position - odd count means
        // we're inside a string literal.
        Tail:= Copy(Line, 1, M.Index - 1);
        if (Length(Tail) - Length(StringReplace( Tail, '''', '', [rfReplaceAll]))) mod 2 = 1 then Continue;
        T:= Default(TTodo);
        T.FilePath:= FileName;
        T.LineNo:= i + 1;
        T.ColNo:= M.Index;
        T.Keyword:= UpperCase(M.Groups[1].Value);
        T.Author:= if M.Groups[2].Success then M.Groups[2].Value else '';
        T.Body:= Trim(M.Groups[3].Value);
        Todos.Add(T);
      end; // for
    end; // for

    if AArgs.AsJson then
    begin
      JArr:= TJSONArray.Create;
      try
        for T in Todos do
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('file_path', T.FilePath);
          JObj.AddPair('line', TJSONNumber.Create(T.LineNo));
          JObj.AddPair('col' , TJSONNumber.Create(T.ColNo ));
          JObj.AddPair('keyword', T.Keyword);
          JObj.AddPair('author' , T.Author );
          JObj.AddPair('body'   , T.Body   );
          JArr.AddElement(JObj);
        end;
        Writeln(JsonDocText(JArr));
      finally
        JArr.Free;
      end; // try
    end // if
    else
    begin
      for T in Todos do
      begin
        if T.Author <> '' then Writeln(Format('%s:%d:%d  [%s @%s] %s', [T.FilePath, T.LineNo, T.ColNo, T.Keyword, T.Author, T.Body]))
        else Writeln(Format('%s:%d:%d  [%s] %s', [T.FilePath, T.LineNo, T.ColNo, T.Keyword, T.Body]));
      end;
      Writeln(Format('%d todo(s)', [Todos.Count]));
    end;
  finally
    Todos.Free;
  end; // try
  Result:= 0;
end; // begin

end.
