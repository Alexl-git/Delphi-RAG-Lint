unit DRagLint.Report.ChangePreview.Text;

{ drag-lint 2.15 -- lane PREVIEW315: the preview of a change as text and as JSON. }

interface

uses
  DRagLint.Report.ChangePreview;

const
  /// <summary>The `schema` value of the JSON.</summary>
  PREVIEW_SCHEMA = 'repo-preview-change/1';

/// <summary>The preview as text: the verdict, a table with a count per kind, then the places, then what is not seen.</summary>
/// <param name="pPreview">The judged preview.</param>
/// <param name="pMaxPlaces">Places listed per group; 0 = all of them. A cut list says so.</param>
/// <returns>Lines ended with CRLF.</returns>
/// <remarks>Places the change cannot be seen in are only counted.</remarks>
function PreviewText(const pPreview: TChangePreview; pMaxPlaces: Integer): string;

/// <summary>The preview as one JSON object.</summary>
/// <param name="pPreview">The judged preview.</param>
/// <returns>schema, field, change, verdict, why, repository, index, database, counts, places, not_looked_at, limits. All places.</returns>
function PreviewJson(const pPreview: TChangePreview): string;

/// <summary>`file(line)`, or '' for a place without a file.</summary>
/// <param name="pPlace">The place.</param>
/// <returns>The full path.</returns>
function PlaceText(const pPlace: TPreviewPlace): string;

/// <summary>What to do for the groups nobody looked at.</summary>
/// <param name="pPreview">The preview.</param>
/// <returns>One sentence per missing source; nil when all was read.</returns>
function MissingParts(const pPreview: TChangePreview): TArray<string>;

implementation

uses
  System.SysUtils, System.JSON;

const
  NAME_WIDTH = 20;
  COUNT_WIDTH = 12;

function PlaceText(const pPlace: TPreviewPlace): string;
begin
  Result:= if pPlace.FileName = '' then '' else Format('%s(%d)', [pPlace.FileName, pPlace.Line]);
end;

function MissingParts(const pPreview: TChangePreview): TArray<string>;
begin
  Result:= nil;
  if pPreview.IndexFile = '' then
    Result:= Result + ['Forms, code, SQL and ORM units were not looked at: give --project <file> or --db <index>.'];
  if (pPreview.Database = '') and not pPreview.Change.IsLook then
    Result:= Result + [(if pgRows in pPreview.NotLookedAt then 'Views, triggers, procedures and the rows' else 'Views, triggers and procedures') +
      ' of the database were not looked at: give --connection "Database=..;User=..;Password=..".'];
end;

function CountsLine(const pName: string; const pCounts: TPreviewCounts): string;
begin
  Result:= '  ' + pName.PadRight(NAME_WIDTH);
  for var Verdict: TPreviewVerdict:= Low(TPreviewVerdict) to High(TPreviewVerdict) do
    Result:= Result + (if pCounts[Verdict] = 0 then '-' else pCounts[Verdict].ToString).PadLeft(COUNT_WIDTH);  // dl:ok concat-in-loop@0000 -- REVIEWED 2026-12-30 PREVIEW315: five cells
end;

function CountOf(const pCounts: TPreviewCounts): Integer;
begin
  Result:= 0;
  for var Number: Integer in pCounts do Inc(Result, Number);
end;

procedure AddTable(pText: TStringBuilder; const pPreview: TChangePreview);
begin
  pText.Append('  ').Append(''.PadRight(NAME_WIDTH));
  for var Verdict: TPreviewVerdict:= Low(TPreviewVerdict) to High(TPreviewVerdict) do pText.Append(VERDICT_TEXTS[Verdict].PadLeft(COUNT_WIDTH));
  pText.AppendLine;
  for var Group: TPreviewGroup:= Low(TPreviewGroup) to High(TPreviewGroup) do
  begin
    var Counts: TPreviewCounts:= pPreview.CountsOf(Group);
    if CountOf(Counts) > 0 then pText.AppendLine(CountsLine(GROUP_TITLES[Group], Counts))
    else if Group in pPreview.NotLookedAt then pText.Append('  ').Append(GROUP_TITLES[Group].PadRight(NAME_WIDTH)).AppendLine('  not looked at');
  end;
  pText.AppendLine(CountsLine('all', pPreview.Totals));
end;

procedure AddPlaces(pText: TStringBuilder; const pPreview: TChangePreview; pMaxPlaces: Integer);
begin
  for var Group: TPreviewGroup:= Low(TPreviewGroup) to High(TPreviewGroup) do
  begin
    var Shown: Integer:= 0;
    var Total: Integer:= 0;
    for var Place: TPreviewPlace in pPreview.Places do
    begin
      if (Place.Group <> Group) or (Place.Verdict = pvUntouched) then Continue;
      Inc(Total);
      if Total = 1 then pText.AppendLine.AppendLine(GROUP_TITLES[Group]);
      if (pMaxPlaces > 0) and (Shown >= pMaxPlaces) then Continue;
      Inc(Shown);
      pText.AppendFormat('  [%s] %s  %s', [VERDICT_TEXTS[Place.Verdict], Place.Name, PlaceText(Place)]).AppendLine;
      pText.Append('      ').Append(Place.Detail).AppendLine;
      if Place.Why <> '' then pText.Append('      -> ').Append(Place.Why).AppendLine;
    end;
    if Total > Shown then pText.AppendFormat('  ... %d more; --max-places 0 lists all', [Total - Shown]).AppendLine;
  end;
end;

function PreviewText(const pPreview: TChangePreview; pMaxPlaces: Integer): string;
var
  Why: string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    var Verdict: TPreviewVerdict:= pPreview.Overall(Why);
    Text.AppendFormat('preview of a change: %s.%s  %s', [pPreview.Change.Table, pPreview.Change.Field, pPreview.Change.Shown]).AppendLine;
    Text.AppendFormat('%s: %s', [VERDICT_TEXTS[Verdict].ToUpper, Why]).AppendLine.AppendLine;
    AddTable(Text, pPreview);
    AddPlaces(Text, pPreview, pMaxPlaces);
    Text.AppendLine.AppendLine('not seen');
    for var Item: string in MissingParts(pPreview) + pPreview.Limits do Text.Append('  - ').AppendLine(Item);
    Text.AppendLine.Append('repository: ').AppendLine(pPreview.RepoFile);
    if pPreview.IndexFile <> '' then Text.Append('index:      ').AppendLine(pPreview.IndexFile);
    if pPreview.Database <> '' then Text.Append('database:   ').AppendLine(pPreview.Database);
    Text.AppendLine('Nothing was changed.');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function CountsJson(const pCounts: TPreviewCounts): TJSONObject;
begin
  Result:= TJSONObject.Create;
  for var Verdict: TPreviewVerdict:= Low(TPreviewVerdict) to High(TPreviewVerdict) do Result.AddPair(VERDICT_NAMES[Verdict], TJSONNumber.Create(pCounts[Verdict]));
end;

function PlaceJson(const pPlace: TPreviewPlace): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('group', GROUP_NAMES[pPlace.Group]);
  Result.AddPair('verdict', VERDICT_NAMES[pPlace.Verdict]);
  Result.AddPair('name', pPlace.Name);
  Result.AddPair('detail', pPlace.Detail);
  Result.AddPair('why', pPlace.Why);
  Result.AddPair('sure', TJSONBool.Create(pPlace.Sure));
  if pPlace.FileName = '' then Exit;
  Result.AddPair('file', pPlace.FileName);
  Result.AddPair('line', TJSONNumber.Create(pPlace.Line));
end;

function PreviewJson(const pPreview: TChangePreview): string;
var
  Why: string;
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    var Verdict: TPreviewVerdict:= pPreview.Overall(Why);
    Root.AddPair('schema', PREVIEW_SCHEMA);
    Root.AddPair('field', pPreview.Change.Table + '.' + pPreview.Change.Field);
    var Change: TJSONObject:= TJSONObject.Create;
    Root.AddPair('change', Change);
    Change.AddPair('kind', CHANGE_WORDS[pPreview.Change.Kind]);
    Change.AddPair('old', pPreview.Change.OldValue);
    Change.AddPair('new', pPreview.Change.NewValue);
    Change.AddPair('text', pPreview.Change.Shown);
    Root.AddPair('verdict', VERDICT_NAMES[Verdict]);
    Root.AddPair('why', Why);
    Root.AddPair('repository', pPreview.RepoFile);
    Root.AddPair('index', pPreview.IndexFile);
    Root.AddPair('database', pPreview.Database);
    var Counts: TJSONObject:= TJSONObject.Create;
    Root.AddPair('counts', Counts);
    Counts.AddPair('all', CountsJson(pPreview.Totals));
    var Missing: TJSONArray:= TJSONArray.Create;
    for var Group: TPreviewGroup:= Low(TPreviewGroup) to High(TPreviewGroup) do
    begin
      if Group in pPreview.NotLookedAt then Missing.Add(GROUP_NAMES[Group]);
      Counts.AddPair(GROUP_NAMES[Group], CountsJson(pPreview.CountsOf(Group)));
    end;
    var Places: TJSONArray:= TJSONArray.Create;
    Root.AddPair('places', Places);
    for var Place: TPreviewPlace in pPreview.Places do Places.AddElement(PlaceJson(Place));
    Root.AddPair('not_looked_at', Missing);
    var Limits: TJSONArray:= TJSONArray.Create;
    Root.AddPair('limits', Limits);
    for var Item: string in MissingParts(pPreview) + pPreview.Limits do Limits.Add(Item);
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

end.
