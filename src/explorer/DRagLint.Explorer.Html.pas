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
function TourHash(pStep: Integer): string;  // dl:ok unused-public-symbol@04b4 -- REVIEWED 2026-12-20 v200 SELFLINT: public so the DLTester test DLT.Explframe.Verb can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>The model as one JSON object of schema EXPLORER_SCHEMA.</summary>
/// <param name="pModel">The finished model.</param>
/// <returns>7-bit text with project, root, fingerprint, leftOut, areas, units, links, maps and tour. Units, areas, maps and
/// boxes are named by their position in their array. No '&lt;' occurs, so the text can stand in a script element.</returns>
/// <remarks>An empty root or path is written as ''. The facts of TExplorerFacts are not written: the tour shows them.</remarks>
function ExplorerJson(const pModel: TExplorerModel): string;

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

function UnitJson(const pUnit: TExplorerUnit): TJSONObject;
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
      Units.AddElement(UnitJson(U));
    var Links:= TJSONArray.Create;
    Doc.AddPair('links', Links);
    for var L in pModel.Links do
      Links.AddElement(LinkJson(L));
    var Maps:= TJSONArray.Create;
    Doc.AddPair('maps', Maps);
    for var M in pModel.Maps do
      Maps.AddElement(MapJson(M));
    var Tour:= TJSONArray.Create;
    Doc.AddPair('tour', Tour);
    for var S in pModel.Tour do
      Tour.AddElement(StepJson(S));
    Result:= Doc.ToJSON([TJSONAncestor.TJSONOutputOption.EncodeBelow32, TJSONAncestor.TJSONOutputOption.EncodeAbove127]);
  finally
    Doc.Free;
  end;
  Result:= Result.Replace('<', '\u003c');
end;

end.
