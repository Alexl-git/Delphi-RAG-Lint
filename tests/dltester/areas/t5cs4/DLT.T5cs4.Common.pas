unit DLT.T5cs4.Common;

/// <summary>Shared helpers of area t5cs4's menu twins (HBIDE, PLUGFRAME, TTIDE): the headless programs' AddItem menu factory and
/// the registry-entry surface reader the runners do with ConvertFrom-Json.</summary>
/// <remarks>The command table (DragLint.Plugin.Cmd152) is process-global: DLTester1.dpr links the same headless command units the
/// PLUGFRAME program links (Cmd152, Cmd.CheckInit, Cmd.IdxRange, Cmd.FieldRepo with Cmd.GridCopy), so Cmd152Table holds the same
/// rows. Not thread-safe; fixture thread only.</remarks>

interface

uses
  Vcl.Menus,
  DragLint.Plugin.Cmd152;

/// <summary>The programs' AddItem: a menu item with the caption, appended to pParent (the click is not wired).</summary>
/// <param name="pParent">Parent item; owns the new item.</param>
/// <param name="pCaption">Caption.</param>
/// <param name="pClick">Ignored, as in the programs.</param>
/// <returns>The new item.</returns>
function S4AddItem(pParent: TMenuItem; const pCaption: string; pClick: TCmd152Click): TMenuItem;

/// <summary>The values of one field of the surfaces of a features\entries registry entry, filtered by surface type (and host).</summary>
/// <param name="pEntry">Repo-relative entry file, e.g. features\entries\check-init.json.</param>
/// <param name="pType">Surface type, e.g. ide-menu.</param>
/// <param name="pField">Field to read, e.g. path or caption.</param>
/// <param name="pHost">When not empty, only surfaces whose host equals it.</param>
/// <returns>The values in entry order.</returns>
function S4EntrySurfaces(const pEntry, pType, pField: string; const pHost: string): TArray<string>;

/// <summary>PowerShell's -contains: True when pList holds pValue (case-insensitive, as -contains).</summary>
/// <param name="pList">Values.</param>
/// <param name="pValue">Value looked for.</param>
/// <returns>True when found.</returns>
function S4Has(const pList: array of string; const pValue: string): Boolean;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

function S4AddItem(pParent: TMenuItem; const pCaption: string; pClick: TCmd152Click): TMenuItem;  // dl:ok unused-parameter@9b69 -- REVIEWED 2026-12-07 DTEST5C: signature fixed by TCmd152AddItem; the programs ignore the click too
begin
  Result:= TMenuItem.Create(pParent);
  Result.Caption:= pCaption;
  pParent.Add(Result);
end;

function S4EntrySurfaces(const pEntry, pType, pField: string; const pHost: string): TArray<string>;
begin
  Result:= [];
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo(pEntry), TEncoding.UTF8));
  try
    var Surfaces: TJSONArray;
    if not ((Doc is TJSONObject) and TJSONObject(Doc).TryGetValue<TJSONArray>('surfaces', Surfaces)) then
      Exit;
    for var S: TJSONValue in Surfaces do
    begin
      var V: string;
      if (S.GetValue<string>('type', '') = pType) and ((pHost = '') or (S.GetValue<string>('host', '') = pHost)) and
        S.TryGetValue<string>(pField, V) then
        Result:= Result + [V];
    end;
  finally
    Doc.Free;
  end;
end;

function S4Has(const pList: array of string; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pValue) then
      Exit(True);
end;

end.
