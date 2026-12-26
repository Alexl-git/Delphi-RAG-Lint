unit DRagLint.CodeMap.Store;

{ drag-lint 2.9 -- the file of a code map: `<index folder>\maps\<name>.dlmap.json`, schema codemap/1. It holds no path and no
  link, so it can be committed and used on another machine. A key this version does not know is refused, not dropped: the next
  save would lose it. }

interface

uses
  DRagLint.CodeMap.Model;

const
  /// <summary>The end of the name of a map file.</summary>
  CODE_MAP_EXT = '.dlmap.json';
  /// <summary>The value of "schema" in a map file.</summary>
  CODE_MAP_SCHEMA = 'codemap/1';

type
  /// <summary>Reads, writes and finds map files.</summary>
  TCodeMapStore = class
  public
    /// <summary>The folder of the maps of an index.</summary>
    /// <param name="pDbPath">Full path of the index.</param>
    /// <returns>The folder `maps` beside the index; it may not exist.</returns>
    class function Folder(const pDbPath: string): string; static;
    /// <summary>The file a typed map means.</summary>
    /// <param name="pDbPath">Full path of the index.</param>
    /// <param name="pTyped">A name (letters, digits, space, `-`, `_`, `.`), or the path of a file that ends in CODE_MAP_EXT.</param>
    /// <returns>A full path; the file may not exist.</returns>
    /// <exception cref="ECodeMap">The text is no name for a file.</exception>
    class function FileOf(const pDbPath, pTyped: string): string; static;
    /// <summary>The name of a map: its file name without CODE_MAP_EXT.</summary>
    /// <param name="pFile">The file.</param>
    /// <returns>The name.</returns>
    class function NameOf(const pFile: string): string; static;
    /// <summary>The map files of an index, by name.</summary>
    /// <param name="pDbPath">Full path of the index.</param>
    /// <returns>Full paths; empty when there is none.</returns>
    class function Files(const pDbPath: string): TArray<string>; static;
    /// <summary>Reads a map.</summary>
    /// <param name="pFile">The file.</param>
    /// <returns>The map; the caller frees it.</returns>
    /// <exception cref="ECodeMap">No such file, no JSON, another schema, an unknown key, or a value of the wrong type.</exception>
    class function Load(const pFile: string): TCodeMap; static;
    /// <summary>Writes a map in one step: the file is the old one or the new one, never a part.</summary>
    /// <param name="pMap">The map; the caller keeps it.</param>
    /// <param name="pFile">The file; its folder is made when needed.</param>
    /// <remarks>Same map, same bytes: UTF-8 without a mark, CRLF. The exceptions of the file system pass through. Of two
    /// writers at one moment the last one wins.</remarks>
    class procedure Save(const pMap: TCodeMap; const pFile: string); static;
  end;

implementation

uses
  System.Character,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.DirWalk,
  DRagLint.Core.JsonFile;

const
  MAPS_FOLDER = 'maps';
  DEVICE_LENGTH = Length('COM1');
  KEY_SCHEMA = 'schema';
  KEY_NOTE = 'note';
  KEY_NODES = 'nodes';
  KEY_NAME = 'name';
  KEY_KIND = 'kind';
  KEY_GROUP = 'group';
  KEY_X = 'x';
  KEY_Y = 'y';

class function TCodeMapStore.Folder(const pDbPath: string): string;
begin
  Result:= TPath.Combine(ExtractFilePath(pDbPath), MAPS_FOLDER);
end;

function IsPlainName(const pName: string): Boolean;
begin
  if (pName <> pName.Trim) or pName.StartsWith('.') or pName.EndsWith('.') or (pName = '') then Exit(False);
  for var C: Char in pName do
    if not (C.IsLetterOrDigit or CharInSet(C, [' ', '-', '_', '.'])) then Exit(False);
  { CON, NUL, COM1 ... are devices, also with an extension }
  Result:= not MatchText(pName.Split(['.'])[0], ['CON', 'PRN', 'AUX', 'NUL']) and
    not ((pName.Split(['.'])[0].Length = DEVICE_LENGTH) and (pName.StartsWith('COM', True) or pName.StartsWith('LPT', True)) and pName[DEVICE_LENGTH].IsDigit);
end;

class function TCodeMapStore.FileOf(const pDbPath, pTyped: string): string;
begin
  if pTyped.EndsWith(CODE_MAP_EXT, {IgnoreCase=}True) and (pTyped.IndexOfAny(['\', '/', ':']) >= 0) then Exit(ExpandFileName(pTyped));
  var Name: string:= if pTyped.EndsWith(CODE_MAP_EXT, {IgnoreCase=}True) then NameOf(pTyped) else pTyped;
  if not IsPlainName(Name) then
    raise ECodeMap.CreateFmt('"%s" is no name for a map: use letters, digits, space, "-", "_" and ".", or the path of a *%s file', [pTyped, CODE_MAP_EXT]);
  Result:= TPath.Combine(Folder(pDbPath), Name + CODE_MAP_EXT);
end;

class function TCodeMapStore.NameOf(const pFile: string): string;
begin
  Result:= ExtractFileName(pFile);
  if Result.EndsWith(CODE_MAP_EXT, {IgnoreCase=}True) then Result:= Result.Substring(0, Result.Length - Length(CODE_MAP_EXT));
end;

class function TCodeMapStore.Files(const pDbPath: string): TArray<string>;
begin
  if not TDirectory.Exists(Folder(pDbPath)) then Exit(nil);
  Result:= TDirectory.GetFiles(Folder(pDbPath), '*' + CODE_MAP_EXT);
  TArray.Sort<string>(Result, TComparer<string>.Construct(CompareNames));
end;

{ ---------- reading ---------- }

{ An unknown key is refused; pWhere names the place for the message. }
procedure CheckKeys(const pObject: TJSONObject; const pKnown: array of string; const pWhere: string);
begin
  for var Pair: TJSONPair in pObject do
    if not MatchStr(Pair.JsonString.Value, pKnown) then
      raise ECodeMap.CreateFmt('unknown key "%s" in %s', [Pair.JsonString.Value, pWhere]);
end;

function TextOf(const pObject: TJSONObject; const pKey, pWhere: string): string;
begin
  var Value: TJSONValue:= pObject.GetValue(pKey);
  if Value = nil then Exit('');
  if Value is not TJSONString or (Value is TJSONNumber) then raise ECodeMap.CreateFmt('"%s" in %s is no text', [pKey, pWhere]);
  Result:= Value.Value;
end;

function NumberOf(const pObject: TJSONObject; const pKey, pWhere: string): Integer;
begin
  var Value: TJSONValue:= pObject.GetValue(pKey);
  if Value is not TJSONNumber or not TryStrToInt(Value.Value, Result) then
    raise ECodeMap.CreateFmt('"%s" in %s is no whole number', [pKey, pWhere]);
end;

function NodeOf(const pValue: TJSONValue; pNumber: Integer): TCodeMapNode;
begin
  var Where: string:= Format('node %d', [pNumber]);
  if pValue is not TJSONObject then raise ECodeMap.CreateFmt('%s is no object', [Where]);
  var Item: TJSONObject:= TJSONObject(pValue);
  CheckKeys(Item, [KEY_NAME, KEY_KIND, KEY_GROUP, KEY_NOTE, KEY_X, KEY_Y], Where);
  Result:= Default(TCodeMapNode);
  Result.Name:= TextOf(Item, KEY_NAME, Where);
  if Result.Name = '' then raise ECodeMap.CreateFmt('%s has no "name"', [Where]);
  Result.Kind:= TextOf(Item, KEY_KIND, Where);
  Result.Group:= TextOf(Item, KEY_GROUP, Where);
  Result.Note:= TextOf(Item, KEY_NOTE, Where);
  Result.Placed:= (Item.GetValue(KEY_X) <> nil) or (Item.GetValue(KEY_Y) <> nil);
  if not Result.Placed then Exit;
  Result.X:= NumberOf(Item, KEY_X, Where);
  Result.Y:= NumberOf(Item, KEY_Y, Where);
end;

procedure ReadInto(const pMap: TCodeMap; const pText: string);
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    if Doc is not TJSONObject then raise ECodeMap.Create('it is no JSON object');
    var Root: TJSONObject:= TJSONObject(Doc);
    var Schema: string:= TextOf(Root, KEY_SCHEMA, 'the map');
    if Schema <> CODE_MAP_SCHEMA then
      raise ECodeMap.CreateFmt('its schema is "%s"; this version of drag-lint reads "%s"', [Schema, CODE_MAP_SCHEMA]);
    CheckKeys(Root, [KEY_SCHEMA, KEY_NOTE, KEY_NODES], 'the map');
    pMap.Note:= TextOf(Root, KEY_NOTE, 'the map');
    var Nodes: TJSONValue:= Root.GetValue(KEY_NODES);
    if Nodes is not TJSONArray then raise ECodeMap.Create('it has no list "nodes"');
    var Number: Integer:= 0;
    for var Item: TJSONValue in TJSONArray(Nodes) do
    begin
      Inc(Number);
      var Node: TCodeMapNode:= NodeOf(Item, Number);
      if not pMap.Add(Node) then raise ECodeMap.Create('it has the node twice: ' + Node.Name);
    end;
  finally
    Doc.Free;
  end;
end;

class function TCodeMapStore.Load(const pFile: string): TCodeMap;
begin
  if not TFile.Exists(pFile) then
    raise ECodeMap.CreateFmt('no such map: %s (%s). `drag-lint codemap list` shows the maps, `codemap new` makes one', [NameOf(pFile), pFile]);
  Result:= TCodeMap.Create;
  try
    ReadInto(Result, TFile.ReadAllText(pFile, TEncoding.UTF8));
  except
    on E: Exception do
    begin
      Result.Free;
      Exception.RaiseOuterException(ECodeMap.CreateFmt('the map %s cannot be used: %s', [pFile, E.Message]));
    end;
  end;
end;

{ ---------- writing ---------- }

procedure AddText(const pObject: TJSONObject; const pKey, pValue: string);
begin
  if pValue <> '' then pObject.AddPair(pKey, pValue);
end;

class procedure TCodeMapStore.Save(const pMap: TCodeMap; const pFile: string);
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair(KEY_SCHEMA, CODE_MAP_SCHEMA);
    AddText(Root, KEY_NOTE, pMap.Note);
    var Nodes: TJSONArray:= TJSONArray.Create;
    Root.AddPair(KEY_NODES, Nodes);
    for var Node: TCodeMapNode in pMap.Nodes do
    begin
      var Item: TJSONObject:= TJSONObject.Create;
      Nodes.AddElement(Item);
      Item.AddPair(KEY_NAME, Node.Name);
      AddText(Item, KEY_KIND, Node.Kind);
      AddText(Item, KEY_GROUP, Node.Group);
      AddText(Item, KEY_NOTE, Node.Note);
      if not Node.Placed then Continue;
      Item.AddPair(KEY_X, TJSONNumber.Create(Node.X));
      Item.AddPair(KEY_Y, TJSONNumber.Create(Node.Y));
    end;
    CreateFolderIfMissing(ExtractFilePath(pFile));
    WriteFileAtomic(pFile, TEncoding.UTF8.GetBytes(JsonDocText(Root) + sLineBreak));
  finally
    Root.Free;
  end;
end;

end.