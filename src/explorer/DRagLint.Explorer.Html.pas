unit DRagLint.Explorer.Html;

{ drag-lint 2.0 -- Project Explorer: what the page, the tour and --json share: the address of an item inside the page and the
  model as JSON. Escape texts with DRagLint.Site.Html.HtmlEscape. }

interface

uses
  DRagLint.Explorer.Types;

const
  /// <summary>The schema name of ExplorerJson.</summary>
  EXPLORER_SCHEMA = 'drag-lint.explorer/1';

/// <summary>The address of a unit inside the page.</summary>
/// <param name="pUnit">The unit.</param>
/// <returns>'#unit=' and the percent-encoded RelPath ('/' stays); safe in an attribute.</returns>
function UnitHash(const pUnit: TExplorerUnit): string;

/// <summary>The address of an area inside the page.</summary>
/// <param name="pArea">The area.</param>
/// <returns>'#area=' and the percent-encoded Id ('/' stays); safe in an attribute.</returns>
function AreaHash(const pArea: TExplorerArea): string;

/// <summary>The address of a map inside the page.</summary>
/// <param name="pModel">The finished model.</param>
/// <param name="pMap">Position in Maps.</param>
/// <returns>'#map=' and the percent-encoded Folder ('/' stays), with '~' and pMap behind it when an earlier map has the same Folder;
/// safe in an attribute.</returns>
function MapHash(const pModel: TExplorerModel; pMap: Integer): string;

/// <summary>The address of a tour step inside the page.</summary>
/// <param name="pStep">The step, counted from 1.</param>
/// <returns>'#tour=' and the number.</returns>
function TourHash(pStep: Integer): string;

/// <summary>The model as one JSON object of schema EXPLORER_SCHEMA.</summary>
/// <param name="pModel">The finished model.</param>
/// <returns>7-bit text with project, root, fingerprint, leftOut, areas, units, links, routines, maps and tour. Units, areas, maps,
/// routines and boxes are named by their position in their array. No '&lt;' occurs, so the text can stand in a script element.</returns>
/// <remarks>
/// An empty root or path is written as ''. The facts of TExplorerFacts are not written: the tour shows them. The measures of a
/// unit hold findings, covered lines and changes only when they were read.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.Execute (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Html.AddNumber, DRagLint.Explorer.Html.AreaJson, DRagLint.Explorer.Html.CodeJson, DRagLint.Explorer.Html.LinkJson, DRagLint.Explorer.Html.MapJson, DRagLint.Explorer.Html.Printed, DRagLint.Explorer.Html.StepJson, DRagLint.Explorer.Html.UnitJson, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <para>Returns: Printed(Doc)</para>
/// <seealso cref="DRagLint.Explorer.Html.AddNumber"/>
/// <seealso cref="DRagLint.Explorer.Html.AreaJson"/>
/// <seealso cref="DRagLint.Explorer.Html.CodeJson"/>
/// <seealso cref="DRagLint.Explorer.Html.LinkJson"/>
/// <seealso cref="DRagLint.Explorer.Html.MapJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExplorerJson(const pModel: TExplorerModel): string;

/// <summary>What the script of the page needs at once, in a short form.</summary>
/// <param name="pModel">The finished model.</param>
/// <returns>7-bit JSON without '&lt;'. Against ExplorerJson: links is one array with five numbers for a link (from, to, uses, calls,
/// line); a class is [name, 1 for an interface, line, members, summary]; m holds the seven numbers of TExplorerMeasures in their order;
/// path is there only when it is not root + id; has names the measures that were read; tour and routines are left out.</returns>
function ExplorerPageData(const pModel: TExplorerModel): string;

/// <summary>The routines of the page and their calls in a short form; the page reads it when a unit is opened first.</summary>
/// <param name="pModel">The finished model.</param>
/// <returns>7-bit JSON without '&lt;': one entry for each unit, 0 for a unit without routines, else six texts with one item for each
/// routine in the order of TExplorerModel.Code: names; class and number of routines in a row with it, '-' outside classes; lines as
/// the difference to the routine before; body lines; decision points, '-' without a body; calls. Items are separated by a blank, the
/// routines of calls by a comma; a called routine is the difference to the one before it, the first one to the caller. All numbers have
/// base 36.</returns>
function ExplorerRoutineData(const pModel: TExplorerModel): string;

implementation

uses
  System.SysUtils, System.JSON;

const
  HEX_DIGITS = 2;
  SUMMARY_KINDS: array[TExplorerSummaryKind] of string = ('', 'doc', 'class', 'header');
  ARROW_KINDS: array[TExplorerArrowKind] of string = ('forward', 'back', 'tangle');
  TARGETS: array[TExplorerTarget] of string = ('unit', 'area');

function HashText(const pText: string): string;
const
  PLAIN = ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '~', '/'];
begin
  var SB:= TStringBuilder.Create;
  try
    for var B in TEncoding.UTF8.GetBytes(pText) do
      if AnsiChar(B) in PLAIN then
        SB.Append(Char(B))
      else
        SB.Append('%').Append(IntToHex(B, HEX_DIGITS));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function UnitHash(const pUnit: TExplorerUnit): string;
begin
  Result:= '#unit=' + HashText(pUnit.RelPath);
end;

function AreaHash(const pArea: TExplorerArea): string;
begin
  Result:= '#area=' + HashText(pArea.Id);
end;

function MapHash(const pModel: TExplorerModel; pMap: Integer): string;
begin
  var Folder:= pModel.Maps[pMap].Folder;
  Result:= '#map=' + HashText(Folder);
  for var M:= 0 to pMap - 1 do
    if pModel.Maps[M].Folder = Folder then
      Exit(Result + '~' + IntToStr(pMap));
end;

function TourHash(pStep: Integer): string;
begin
  Result:= '#tour=' + IntToStr(pStep);
end;

procedure AddNumber(const pObj: TJSONObject; const pName: string; pValue: Integer);
begin
  pObj.AddPair(pName, TJSONNumber.Create(pValue));
end;

function Numbers(const pValues: TArray<Integer>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var V in pValues do
    Result.Add(V);
end;

procedure AddSummary(const pObj: TJSONObject; const pSummary: TExplorerSummary);
begin
  if pSummary.Kind = eskNone then
    Exit;
  pObj.AddPair('summary', pSummary.Text);
  pObj.AddPair('summaryFrom', SUMMARY_KINDS[pSummary.Kind]);
  if pSummary.Source <> '' then
    pObj.AddPair('summarySource', pSummary.Source);
end;

function MeasuresJson(const pModel: TExplorerModel; const pMeasures: TExplorerMeasures): TJSONObject;
begin
  Result:= TJSONObject.Create;
  AddNumber(Result, 'lines', pMeasures.Lines);
  AddNumber(Result, 'routines', pMeasures.Routines);
  AddNumber(Result, 'complexRoutines', pMeasures.Complex);
  if pModel.HasFindings then
    AddNumber(Result, 'findings', pMeasures.Findings);
  if pModel.HasCoverage then
  begin
    AddNumber(Result, 'coveredLines', pMeasures.CoveredLines);
    AddNumber(Result, 'coverLines', pMeasures.CoverLines);
  end;
  if pModel.ChangesSince <> '' then
    AddNumber(Result, 'changes', pMeasures.Changes);
  if pModel.HasOwners then
    AddNumber(Result, 'authors', pMeasures.Authors);
end;

function CodeJson(const pCode: TExplorerCode): TJSONObject;
begin
  Result:= TJSONObject.Create;
  AddNumber(Result, 'unit', pCode.UnitIndex);
  AddNumber(Result, 'class', pCode.ClassIndex);
  Result.AddPair('name', pCode.Name);
  AddNumber(Result, 'line', pCode.Line);
  AddNumber(Result, 'bodyLines', pCode.BodyLines);
  AddNumber(Result, 'decisionPoints', pCode.DecisionPoints);
  Result.AddPair('calls', Numbers(pCode.Calls));
end;

function UnitJson(const pModel: TExplorerModel; const pUnit: TExplorerUnit): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('id', pUnit.RelPath);
  Result.AddPair('name', pUnit.Name);
  Result.AddPair('path', pUnit.Path);
  AddNumber(Result, 'line', pUnit.Line);
  AddNumber(Result, 'area', pUnit.Area);
  AddNumber(Result, 'users', pUnit.Users);
  AddSummary(Result, pUnit.Summary);
  var Classes:= TJSONArray.Create;
  Result.AddPair('classes', Classes);
  for var C in pUnit.Classes do
  begin
    var Obj:= TJSONObject.Create;
    Classes.AddElement(Obj);
    Obj.AddPair('name', C.Name);
    Obj.AddPair('kind', C.Kind);
    AddNumber(Obj, 'line', C.Line);
    AddNumber(Obj, 'members', C.Members);
    AddSummary(Obj, C.Summary);
  end;
  Result.AddPair('measures', MeasuresJson(pModel, pUnit.Measures));
end;

function AreaJson(const pArea: TExplorerArea): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('id', pArea.Id);
  Result.AddPair('name', pArea.Name);
  Result.AddPair('rule', pArea.Rule);
  Result.AddPair('folder', pArea.Folder);
  Result.AddPair('units', Numbers(pArea.Units));
end;

function LinkJson(const pLink: TExplorerLink): TJSONObject;
begin
  Result:= TJSONObject.Create;
  AddNumber(Result, 'from', pLink.FromUnit);
  AddNumber(Result, 'to', pLink.ToUnit);
  AddNumber(Result, 'uses', pLink.UsesCount);
  AddNumber(Result, 'calls', pLink.Calls);
  AddNumber(Result, 'line', pLink.FirstLine);
end;

function MapJson(const pMap: TExplorerMap): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('folder', pMap.Folder);
  var Boxes:= TJSONArray.Create;
  Result.AddPair('boxes', Boxes);
  for var B in pMap.Boxes do
  begin
    var Obj:= TJSONObject.Create;
    Boxes.AddElement(Obj);
    Obj.AddPair('name', B.Name);
    AddNumber(Obj, 'area', B.Area);
    AddNumber(Obj, 'opensMap', B.OpensMap);
    Obj.AddPair('areas', Numbers(B.Areas));
    AddNumber(Obj, 'layer', B.Layer);
    AddNumber(Obj, 'order', B.Order);
  end;
  var Arrows:= TJSONArray.Create;
  Result.AddPair('arrows', Arrows);
  for var A in pMap.Arrows do
  begin
    var Obj:= TJSONObject.Create;
    Arrows.AddElement(Obj);
    AddNumber(Obj, 'from', A.FromBox);
    AddNumber(Obj, 'to', A.ToBox);
    AddNumber(Obj, 'uses', A.UsesCount);
    Obj.AddPair('kind', ARROW_KINDS[A.Kind]);
  end;
end;

function StepJson(const pStep: TExplorerTourStep): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('kind', pStep.Kind);
  Result.AddPair('title', pStep.Title);
  Result.AddPair('why', pStep.Why);
  var Links:= TJSONArray.Create;
  Result.AddPair('links', Links);
  for var L in pStep.Links do
  begin
    var Obj:= TJSONObject.Create;
    Links.AddElement(Obj);
    Obj.AddPair('text', L.Text);
    AddNumber(Obj, TARGETS[L.Target], L.Index);
  end;
  var Facts:= TJSONArray.Create;
  Result.AddPair('facts', Facts);
  for var F in pStep.Facts do
    Facts.Add(F);
end;

{ 7-bit, and safe inside a script element }
function Printed(const pValue: TJSONValue): string;
begin
  Result:= pValue.ToJSON([TJSONAncestor.TJSONOutputOption.EncodeBelow32, TJSONAncestor.TJSONOutputOption.EncodeAbove127]).Replace('<', '\u003c');
end;

function ExplorerJson(const pModel: TExplorerModel): string;
begin
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', EXPLORER_SCHEMA);
    Doc.AddPair('project', pModel.Project);
    Doc.AddPair('root', pModel.Root);
    Doc.AddPair('fingerprint', pModel.Fingerprint);
    AddNumber(Doc, 'leftOut', pModel.LeftOut);
    var Areas:= TJSONArray.Create;
    Doc.AddPair('areas', Areas);
    for var A in pModel.Areas do
      Areas.AddElement(AreaJson(A));
    var Units:= TJSONArray.Create;
    Doc.AddPair('units', Units);
    for var U in pModel.Units do
      Units.AddElement(UnitJson(pModel, U));
    var Links:= TJSONArray.Create;
    Doc.AddPair('links', Links);
    for var L in pModel.Links do
      Links.AddElement(LinkJson(L));
    if pModel.ChangesSince <> '' then
      Doc.AddPair('changesSince', pModel.ChangesSince);
    var Routines:= TJSONArray.Create;
    Doc.AddPair('routines', Routines);
    for var C in pModel.Code do
      Routines.AddElement(CodeJson(C));
    var Maps:= TJSONArray.Create;
    Doc.AddPair('maps', Maps);
    for var M in pModel.Maps do
      Maps.AddElement(MapJson(M));
    var Tour:= TJSONArray.Create;
    Doc.AddPair('tour', Tour);
    for var S in pModel.Tour do
      Tour.AddElement(StepJson(S));
    Result:= Printed(Doc);
  finally
    Doc.Free;
  end;
end;

{ ---------- the short forms for the page ---------- }

function PageUnit(const pModel: TExplorerModel; const pUnit: TExplorerUnit): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('id', pUnit.RelPath);
  Result.AddPair('name', pUnit.Name);
  if (pUnit.Path <> '') and (pUnit.Path <> pModel.Root + pUnit.RelPath.Replace('/', '\')) then
    Result.AddPair('path', pUnit.Path);
  AddNumber(Result, 'line', pUnit.Line);
  AddNumber(Result, 'area', pUnit.Area);
  AddNumber(Result, 'users', pUnit.Users);
  AddSummary(Result, pUnit.Summary);
  var M:= pUnit.Measures;
  var Values:= [M.Lines, M.Routines, M.Complex, M.Findings, M.CoveredLines, M.CoverLines, M.Changes];
  if pModel.HasOwners then
    Values:= Values + [M.Authors];
  Result.AddPair('m', Numbers(Values));
  var Classes:= TJSONArray.Create;
  Result.AddPair('classes', Classes);
  for var C in pUnit.Classes do
  begin
    var Row:= TJSONArray.Create;
    Classes.AddElement(Row);
    Row.Add(C.Name).Add(Ord(C.Kind = 'interface')).Add(C.Line).Add(C.Members);
    if C.Summary.Kind <> eskNone then
      Row.Add(C.Summary.Text);
  end;
end;

function ExplorerPageData(const pModel: TExplorerModel): string;
begin
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('project', pModel.Project);
    Doc.AddPair('root', pModel.Root);
    Doc.AddPair('fingerprint', pModel.Fingerprint);
    var Has:= TJSONObject.Create;
    Doc.AddPair('has', Has);
    if pModel.HasFindings then
      AddNumber(Has, 'findings', 1);
    if pModel.HasCoverage then
      AddNumber(Has, 'coverage', 1);
    if pModel.ChangesSince <> '' then
      Has.AddPair('changes', pModel.ChangesSince);
    if pModel.HasOwners then
      AddNumber(Has, 'owners', 1);
    var Areas:= TJSONArray.Create;
    Doc.AddPair('areas', Areas);
    for var A in pModel.Areas do
      Areas.AddElement(AreaJson(A));
    var Units:= TJSONArray.Create;
    Doc.AddPair('units', Units);
    for var U in pModel.Units do
      Units.AddElement(PageUnit(pModel, U));
    var Links:= TJSONArray.Create;
    Doc.AddPair('links', Links);
    for var L in pModel.Links do
      Links.Add(L.FromUnit).Add(L.ToUnit).Add(L.UsesCount).Add(L.Calls).Add(L.FirstLine);
    var Maps:= TJSONArray.Create;
    Doc.AddPair('maps', Maps);
    for var M in pModel.Maps do
      Maps.AddElement(MapJson(M));
    Result:= Printed(Doc);
  finally
    Doc.Free;
  end;
end;

function Base36(pValue: Integer): string;
const
  DIGITS = '0123456789abcdefghijklmnopqrstuvwxyz';
  BASE = Length(DIGITS);
begin
  Result:= '';
  var Rest:= Abs(pValue);
  repeat
    Result:= DIGITS[Rest mod BASE + 1] + Result;
    Rest:= Rest div BASE;
  until Rest = 0;
  if pValue < 0 then
    Result:= '-' + Result;
end;

function NumberOrNone(pValue: Integer): string;
begin
  Result:= if pValue = EXPLORER_NONE then '-' else Base36(pValue);
end;

{ the routines pFirst..pLast, all of one unit }
function RoutineTexts(const pModel: TExplorerModel; pFirst, pLast: Integer): TJSONArray;
const
  BLANK = ' ';
var
  Names, Owners, Lines, Bodies, Points, Calls: TArray<string>;
begin
  var Line:= 0;
  var Run:= 0;
  for var I:= pFirst to pLast do
  begin
    var Code:= pModel.Code[I];
    Names:= Names + [Code.Name];
    Lines:= Lines + [Base36(Code.Line - Line)];
    Line:= Code.Line;
    Bodies:= Bodies + [Base36(Code.BodyLines)];
    Points:= Points + [NumberOrNone(Code.DecisionPoints)];
    Inc(Run);
    if (I = pLast) or (pModel.Code[I + 1].ClassIndex <> Code.ClassIndex) then
    begin
      Owners:= Owners + [NumberOrNone(Code.ClassIndex), Base36(Run)];
      Run:= 0;
    end;
    var Targets: TArray<string>:= [];
    var Before:= I;
    for var Target in Code.Calls do
    begin
      Targets:= Targets + [Base36(Target - Before)];
      Before:= Target;
    end;
    Calls:= Calls + [string.Join(BLANK, Targets)];
  end;
  Result:= TJSONArray.Create;
  Result.Add(string.Join(BLANK, Names)).Add(string.Join(BLANK, Owners)).Add(string.Join(BLANK, Lines)).Add(string.Join(BLANK, Bodies));
  Result.Add(string.Join(BLANK, Points)).Add(string.Join(',', Calls));
end;

function ExplorerRoutineData(const pModel: TExplorerModel): string;
begin
  var Doc:= TJSONArray.Create;
  try
    var First:= 0;
    for var U:= 0 to High(pModel.Units) do
    begin
      var Next:= First;
      while (Next <= High(pModel.Code)) and (pModel.Code[Next].UnitIndex = U) do
        Inc(Next);
      if Next = First then
        Doc.Add(0)
      else
        Doc.AddElement(RoutineTexts(pModel, First, Next - 1));
      First:= Next;
    end;
    Result:= Printed(Doc);
  finally
    Doc.Free;
  end;
end;

end.
