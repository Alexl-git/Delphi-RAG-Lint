unit DRagLint.Report.KnowledgeText;

{ drag-lint 2.9 -- lane KNOWMAP29: the knowledge map as text and as JSON. Pure: the report in, one text out. No list per person and no total
  per person in either. }

interface

uses
  DRagLint.Report.Knowledge; // dl:unit DRagLint.Report.Knowledge accepted -- the report and its own texts (limits, formulas) belong together

const
  /// <summary>The schema of KnowledgeJson.</summary>
  KNOWLEDGE_SCHEMA = 'drag-lint/knowledge-map/1';

/// <summary>The map as text.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pCap">The units per list; below 1 = all.</param>
/// <returns>Lines with CRLF ends: what it is and is not, the history, the formulas, then the lists. A unit is followed by @File.pas:line.</returns>
function KnowledgeText(const pReport: TKnowledgeReport; pCap: Integer): string;

/// <summary>The whole map as one JSON object.</summary>
/// <param name="pReport">The report.</param>
/// <returns>Schema KNOWLEDGE_SCHEMA; every unit, whatever the cap of the text; paths below the project root only.</returns>
function KnowledgeJson(const pReport: TKnowledgeReport): string;

/// <summary>One line about the history that was read.</summary>
/// <param name="pReport">The report.</param>
/// <returns>Tool, commits, days, what was left out and how many renames were followed.</returns>
function KnowledgeHistoryLine(const pReport: TKnowledgeReport): string;

/// <summary>One line about the units.</summary>
/// <param name="pReport">The report.</param>
/// <returns>How many are on the map and how many were left out, by reason.</returns>
function KnowledgeUnitsLine(const pReport: TKnowledgeReport): string;

implementation

uses
  System.SysUtils, System.JSON, DRagLint.Report.ChangeHistory;

const
  PEOPLE_SHOWN = 3;

function KnowledgeHistoryLine(const pReport: TKnowledgeReport): string;
begin
  Result:= Format('%d commit(s) from %s, %s to %s; %d left out (over 40 files); %d rename(s) followed', [pReport.Commits, pReport.Tools, UnixDay(pReport.Oldest),
    UnixDay(pReport.Newest), pReport.LeftOutCommits, pReport.Renames]);
  if pReport.Options.Since <> '' then
    Result:= Result + '; read since ' + pReport.Options.Since;
end;

function KnowledgeUnitsLine(const pReport: TKnowledgeReport): string;
begin
  Result:= Format('%d unit(s) of the project; not on the map: %d from libraries, %d written by a generator; %d without a counted commit',
    [Length(pReport.Units), pReport.OutsideUnits, pReport.GeneratedUnits, Length(pReport.WithoutHistory)]);
end;

function PersonText(const pReport: TKnowledgeReport; const pUnit: TKnowledgeUnit; const pPerson: TKnowledgePerson): string;
begin
  Result:= Format('%s %d %% (%d of %d, last 12 months %d of %d, last %s)', [pReport.Names[pPerson.Person], pUnit.Share(pPerson), pPerson.Commits, pUnit.Commits,
    pPerson.Recent, pUnit.Recent, UnixDay(pPerson.Last)]);
end;

function UnitText(const pReport: TKnowledgeReport; const pUnit: TKnowledgeUnit): string;
begin
  Result:= Format('%s @%s:%d -- used by %d; ', [pUnit.Name, ExtractFileName(pUnit.RelPath.Replace('/', '\')), pUnit.Line, pUnit.UsedBy]);
  if pUnit.Commits = 0 then
    Exit(Result + 'no counted commit');
  Result:= Result + Format('%d %s: ', [Length(pUnit.People), if Length(pUnit.People) = 1 then 'person' else 'people']);
  var Parts: TArray<string>:= nil;
  for var P in pUnit.People do
    if Length(Parts) < PEOPLE_SHOWN then
      Parts:= Parts + [PersonText(pReport, pUnit, P)];
  Result:= Result + string.Join('; ', Parts);
  if Length(pUnit.People) > PEOPLE_SHOWN then
    Result:= Result + Format('; and %d more', [Length(pUnit.People) - PEOPLE_SHOWN]);
end;

function KnowledgeText(const pReport: TKnowledgeReport; pCap: Integer): string;
begin
  var Text:= TStringBuilder.Create;
  try
    var AddList: TProc<string, TArray<Integer>>:=
      procedure(pTitle: string; pPlaces: TArray<Integer>)
      begin
        Text.AppendLine.AppendLine(pTitle);
        if Length(pPlaces) = 0 then
          Text.AppendLine('  none');
        for var I:= 0 to High(pPlaces) do
          if (pCap < 1) or (I < pCap) then
            Text.AppendLine(Format('  %d. %s', [I + 1, UnitText(pReport, pReport.Units[pPlaces[I]])]));
        if (pCap >= 1) and (Length(pPlaces) > pCap) then
          Text.AppendLine(Format('  ... %d more (raise --cap, or use --json or --html for all)', [Length(pPlaces) - pCap]));
      end;
    Text.AppendLine('KNOWLEDGE MAP of ' + pReport.Project);
    for var Line in pReport.Limits do
      Text.AppendLine('READ IT SO: ' + Line);
    Text.AppendLine('HISTORY ' + KnowledgeHistoryLine(pReport));
    Text.AppendLine('UNITS ' + KnowledgeUnitsLine(pReport));
    for var Line in pReport.Formulas do
      Text.AppendLine('FORMULA ' + Line);
    for var Line in pReport.Notes do
      Text.AppendLine('NOTE ' + Line);
    var Single:= pReport.SingleOwners;
    AddList(Format('UNITS WITH A SINGLE OWNER: %d of %d', [Length(Single), Length(pReport.Units)]), Single);
    if pReport.Options.IfLeaves <> '' then
    begin
      var Alone:= pReport.LeftAlone;
      AddList(Format('IF %s LEAVES: %d unit(s) would have no other author', [pReport.Names[pReport.Leaver], Length(Alone)]), Alone);
    end;
    var All: TArray<Integer>:= nil;
    for var I:= 0 to High(pReport.Units) do
      All:= All + [I];
    AddList(Format('ALL UNITS: %d', [Length(All)]), All);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function Number(pValue: Int64): TJSONNumber;
begin
  Result:= TJSONNumber.Create(pValue);
end;

function Lines(const pLines: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Line in pLines do
    Result.Add(Line);
end;

function Paths(const pReport: TKnowledgeReport; const pPlaces: TArray<Integer>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var I in pPlaces do
    Result.Add(pReport.Units[I].RelPath);
end;

function UnitJson(const pReport: TKnowledgeReport; const pUnit: TKnowledgeUnit): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('unit', pUnit.Name);
  Result.AddPair('file', pUnit.RelPath);
  Result.AddPair('used_by', Number(pUnit.UsedBy));
  Result.AddPair('commits', Number(pUnit.Commits));
  Result.AddPair('commits_last_12_months', Number(pUnit.Recent));
  if pUnit.Commits > 0 then
    Result.AddPair('last_change', UnixDay(pUnit.Last));
  Result.AddPair('single_owner', TJSONBool.Create(pUnit.SingleOwner));
  var People:= TJSONArray.Create;
  Result.AddPair('people', People);
  for var P in pUnit.People do
  begin
    var Row:= TJSONObject.Create;
    People.AddElement(Row);
    Row.AddPair('name', pReport.Names[P.Person]);
    Row.AddPair('commits', Number(P.Commits));
    Row.AddPair('share_percent', Number(pUnit.Share(P)));
    Row.AddPair('commits_last_12_months', Number(P.Recent));
    Row.AddPair('last_change', UnixDay(P.Last));
  end;
end;

function KnowledgeJson(const pReport: TKnowledgeReport): string;
begin
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', KNOWLEDGE_SCHEMA);
    Doc.AddPair('project', pReport.Project);
    Doc.AddPair('read_it_so', Lines(pReport.Limits));
    Doc.AddPair('formulas', Lines(pReport.Formulas));
    Doc.AddPair('notes', Lines(pReport.Notes));
    Doc.AddPair('names_replaced', TJSONBool.Create(pReport.Options.NoNames));
    Doc.AddPair('history', pReport.Tools);
    Doc.AddPair('since', pReport.Options.Since);
    Doc.AddPair('first_day', UnixDay(pReport.Oldest));
    Doc.AddPair('last_day', UnixDay(pReport.Newest));
    Doc.AddPair('commits', Number(pReport.Commits));
    Doc.AddPair('commits_left_out', Number(pReport.LeftOutCommits));
    Doc.AddPair('renames_followed', Number(pReport.Renames));
    Doc.AddPair('units_of_libraries', Number(pReport.OutsideUnits));
    Doc.AddPair('units_generated', Number(pReport.GeneratedUnits));
    Doc.AddPair('units_without_history', Paths(pReport, pReport.WithoutHistory));
    Doc.AddPair('single_owner', Paths(pReport, pReport.SingleOwners));
    if pReport.Options.IfLeaves <> '' then
    begin
      var Leaves:= TJSONObject.Create;
      Doc.AddPair('if_leaves', Leaves);
      Leaves.AddPair('name', pReport.Names[pReport.Leaver]);
      Leaves.AddPair('units_without_other_author', Paths(pReport, pReport.LeftAlone));
    end;
    var Units:= TJSONArray.Create;
    Doc.AddPair('units', Units);
    for var U in pReport.Units do
      Units.AddElement(UnitJson(pReport, U));
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

end.
