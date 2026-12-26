unit DRagLint.Lint.LayersFile;

/// <summary>The file with the layers of a project, which the rule layering-violation needs.</summary>

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>The rule layering-violation cannot run: its layers file is missing or not usable.</summary>
  ELayersFile = class(Exception);

/// <summary>The layers file of a run.</summary>
/// <param name="pNamed">The value of --layers, or ''.</param>
/// <returns>pNamed when it is given, whether the file exists or not; else drag-lint-layers.json when the current folder has one; else ''.</returns>
function LayersFileOf(const pNamed: string): string;

/// <summary>Reads a layers file.</summary>
/// <param name="pPath">The file.</param>
/// <returns>The JSON object; the caller frees it. It has at least one layer with a name and a pattern.</returns>
/// <exception cref="ELayersFile">The file is not there, is no JSON object, or describes no layer.</exception>
/// <exception cref="ESettingsUnreadable">Another program holds the file.</exception>
/// <remarks>Shape: { "layers":[{"name":"UI","match":["*.UI.*"]},...], "allow":[{"from":"UI","to":["Business"]},...] }.</remarks>
function ReadLayersFile(const pPath: string): TJSONObject;

implementation

uses
  System.IOUtils,
  DRagLint.Core.Encoding;

const
  DEFAULT_NAME = 'drag-lint-layers.json';

function LayersFileOf(const pNamed: string): string;
begin
  Result:= pNamed;
  if (Result = '') and TFile.Exists(DEFAULT_NAME) then Result:= DEFAULT_NAME;
end;

{ One usable layer is enough: units that match none are left out by the rule. }
function DescribesALayer(const pRoot: TJSONObject): Boolean;
begin
  Result:= False;
  var Layers: TJSONArray;
  if not pRoot.TryGetValue<TJSONArray>('layers', Layers) then Exit;
  for var Layer: TJSONValue in Layers do
  begin
    var Patterns: TJSONArray;
    if (Layer is TJSONObject) and (Layer.GetValue<string>('name', '') <> '') and Layer.TryGetValue<TJSONArray>('match', Patterns)
      and (Patterns.Count > 0) then Exit(True);
  end;
end;

function ReadLayersFile(const pPath: string): TJSONObject;
begin
  if not TFile.Exists(pPath) then raise ELayersFile.CreateFmt('the layers file %s does not exist', [pPath]);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(pPath));
  try
    if Root is not TJSONObject then raise ELayersFile.CreateFmt('the layers file %s is no JSON object', [pPath]);
    if not DescribesALayer(TJSONObject(Root)) then
      raise ELayersFile.CreateFmt('the layers file %s describes no layer: "layers" needs an entry with "name" and "match"', [pPath]);
  except
    Root.Free;
    raise;
  end;
  Result:= TJSONObject(Root);
end;

end.