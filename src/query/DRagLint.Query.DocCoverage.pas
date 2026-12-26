unit DRagLint.Query.DocCoverage;

{ How much of the public surface of a project has documentation of its own, from the index alone: the population is that of
  the rule missing-doc (DRagLint.Lint.DocRules.TDocSurface), so the number and the rule can never disagree about what needs
  a comment. A comment that holds only what `document` writes (callers, types, raised exceptions) says nothing a person
  thought of: it is counted on its own and is not documentation.

  A baseline is the list of the declarations that had no documentation on one day. New = not in it. }

interface

uses
  System.SysUtils
  , DRagLint.Core.Interfaces
  , DRagLint.Doc.OwnText
  , DRagLint.Project.OwnRoots
  ;

type
  /// <summary>One public declaration.</summary>
  TDocSurfaceItem = record
    /// <summary>The qualified name; overloads share it.</summary>
    Name: string;
    /// <summary>The kind as the index names it (class, method, property ...).</summary>
    Kind: string;
    /// <summary>The unit, from the file name.</summary>
    UnitName: string;
    /// <summary>The full path of the source file.</summary>
    Path: string;
    /// <summary>The line of the declaration, from 1.</summary>
    Line: Integer;
    /// <summary>What stands above it.</summary>
    State: TDocState;
  end;

  /// <summary>Raised for a baseline file that is missing or is not one.</summary>
  EDocBaseline = class(Exception);

/// <summary>Every public declaration that needs documentation, with its state.</summary>
/// <param name="AStore">The project index; must not be nil.</param>
/// <param name="AOwn">The folders of the project's own code; other files are not counted, as in lint-all.</param>
/// <param name="AForeign">The number of files with public declarations that were left out for it.</param>
/// <returns>The declarations by unit, line and name. A declaration that needs no comment (an override, an event handler, the
/// getter of a documented property, a test method) is listed only when it has one of its own.</returns>
function DocSurface(const AStore: ISymbolStore; const AOwn: TOwnRoots; out AForeign: Integer): TArray<TDocSurfaceItem>;

/// <summary>Writes the baseline: the names without documentation and how many declarations share each.</summary>
/// <param name="AFile">The JSON file; replaced.</param>
/// <param name="AItems">The surface.</param>
/// <returns>The number of declarations without documentation.</returns>
function WriteDocBaseline(const AFile: string; const AItems: TArray<TDocSurfaceItem>): Integer;

/// <summary>The declarations without documentation that a baseline does not hold.</summary>
/// <param name="AFile">A file WriteDocBaseline wrote.</param>
/// <param name="AItems">The surface.</param>
/// <returns>The new ones, in the order of AItems. When a name has more undocumented overloads than the baseline counts, all
/// of them are returned: which one is new cannot be told.</returns>
/// <exception cref="EDocBaseline">The file cannot be read or is no baseline.</exception>
function NotInDocBaseline(const AFile: string; const AItems: TArray<TDocSurfaceItem>): TArray<TDocSurfaceItem>;

implementation

uses
  DRagLint.Core.DirWalk,
  System.Generics.Collections
  , System.Generics.Defaults
  , System.IOUtils
  , System.JSON
  , DRagLint.Core.Encoding
  , DRagLint.Core.Model
  , DRagLint.Lint.DocRules
  ;

const
  J_TOOL = 'tool';
  J_LIST = 'undocumented';
  TOOL = 'drag-lint doc-coverage';

function MakeItem(const AStore: ISymbolStore; const ASymbol: TSymbol; AState: TDocState): TDocSurfaceItem;
begin
  Result.Name:= ASymbol.QualifiedName;
  Result.Kind:= ASymbol.Kind.ToText;
  Result.Path:= AStore.GetFilePath(ASymbol.FileId);
  Result.UnitName:= TPath.GetFileNameWithoutExtension(Result.Path);
  Result.Line:= ASymbol.StartLine;
  Result.State:= AState;
end;

procedure SortItems(var AItems: TArray<TDocSurfaceItem>);
begin
  TArray.Sort<TDocSurfaceItem>(AItems, TComparer<TDocSurfaceItem>.Construct(
    function(const ALeft, ARight: TDocSurfaceItem): Integer
    begin
      Result:= CompareText(ALeft.UnitName, ARight.UnitName);
      if Result = 0 then Result:= CompareText(ALeft.Path, ARight.Path);
      if Result = 0 then Result:= ALeft.Line - ARight.Line;
      if Result = 0 then Result:= CompareText(ALeft.Name, ARight.Name);
    end));
end;

type
  { which files are the project's own; asked once per file }
  TOwnFiles = class
  strict private
    FStore: ISymbolStore;
    FOwn: TOwnRoots;
    FKnown: TDictionary<Int64, Boolean>;
    FForeign: Integer;
  public
    constructor Create(const AStore: ISymbolStore; const AOwn: TOwnRoots);
    destructor Destroy; override;
    function Holds(AFileId: Int64): Boolean;
    property Foreign: Integer read FForeign;
  end;

constructor TOwnFiles.Create(const AStore: ISymbolStore; const AOwn: TOwnRoots);
begin
  inherited Create;
  FStore:= AStore;
  FOwn:= AOwn;
  FKnown:= TDictionary<Int64, Boolean>.Create;
end;

destructor TOwnFiles.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

function TOwnFiles.Holds(AFileId: Int64): Boolean;
begin
  if FKnown.TryGetValue(AFileId, Result) then Exit;
  Result:= FOwn.IsOurs(FStore.GetFilePath(AFileId));
  FKnown.Add(AFileId, Result);
  if not Result then Inc(FForeign);
end;

function DocSurface(const AStore: ISymbolStore; const AOwn: TOwnRoots; out AForeign: Integer): TArray<TDocSurfaceItem>;
begin
  var LFiles: TOwnFiles:= TOwnFiles.Create(AStore, AOwn);
  var LItems: TList<TDocSurfaceItem>:= TList<TDocSurfaceItem>.Create;
  var LSurface: TDocSurface:= TDocSurface.Create(AStore);
  try
    for var LSymbol: TSymbol in AStore.FindUndocumented('', True) do
    begin
      if not LFiles.Holds(LSymbol.FileId) then Continue;
      if LSurface.NeedsDoc(LSymbol) then LItems.Add(MakeItem(AStore, LSymbol, dsNone));
    end;
    for var LSymbol: TSymbol in AStore.ListDocumentedSymbols(MaxInt) do
    begin
      if not LSurface.IsPublicDeclaration(LSymbol) then Continue;
      if not LFiles.Holds(LSymbol.FileId) then Continue;
      var LState: TDocState:= DocStateOf(AStore.GetSymbolDoc(LSymbol.Id).RawBlock);
      { one that needs no comment counts only when it has one }
      if (LState = dsOwn) or LSurface.NeedsDoc(LSymbol) then  // dl:ok side-effect-in-short-circuit@b333 -- REVIEWED 2026-12-24: the effect is what NeedsDoc keeps of the forms it read
        LItems.Add(MakeItem(AStore, LSymbol, LState));
    end;
    Result:= LItems.ToArray;
    AForeign:= LFiles.Foreign;
  finally
    LFiles.Free;
    LSurface.Free;
    LItems.Free;
  end;
  SortItems(Result);
end;

{ name -> how many undocumented declarations have it; names compare without regard to case }
function CountMissing(const AItems: TArray<TDocSurfaceItem>): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  for var LItem: TDocSurfaceItem in AItems do
  begin
    if LItem.State = dsOwn then Continue;
    var LCount: Integer:= 0;
    Result.TryGetValue(LItem.Name, LCount);
    Result.AddOrSetValue(LItem.Name, LCount + 1);
  end;
end;

function WriteDocBaseline(const AFile: string; const AItems: TArray<TDocSurfaceItem>): Integer;
begin
  Result:= 0;
  var LRoot: TJSONObject:= nil;
  var LCounts: TDictionary<string, Integer>:= CountMissing(AItems);
  try
    var LNames: TArray<string>:= LCounts.Keys.ToArray;
    TArray.Sort<string>(LNames, TIStringComparer.Ordinal);
    LRoot:= TJSONObject.Create;
    LRoot.AddPair(J_TOOL, TOOL);
    var LList: TJSONObject:= TJSONObject.Create;
    LRoot.AddPair(J_LIST, LList);
    for var LName: string in LNames do
    begin
      LList.AddPair(LName, TJSONNumber.Create(LCounts[LName]));
      Inc(Result, LCounts[LName]);
    end;
    { one name per line: the file lives in version control and is merged there }
    CreateFolderOf(AFile);
    TFile.WriteAllText(AFile, LRoot.Format + sLineBreak, TUTF8Encoding.Create(False));
  finally
    LRoot.Free;
    LCounts.Free;
  end;
end;

function ReadDocBaseline(const AFile: string): TDictionary<string, Integer>;
begin
  if not FileExists(AFile) then raise EDocBaseline.CreateFmt('no baseline at %s; write it with --write-baseline', [AFile]);
  Result:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(AFile));
    try
      var LList: TJSONObject;
      if not Assigned(LRoot) or (LRoot.GetValue<string>(J_TOOL, '') <> TOOL) or not LRoot.TryGetValue<TJSONObject>(J_LIST, LList) then
        raise EDocBaseline.CreateFmt('%s is no baseline of doc-coverage', [AFile]);
      for var LPair: TJSONPair in LList do
        Result.AddOrSetValue(LPair.JsonString.Value, StrToIntDef(LPair.JsonValue.Value, 0));
    finally
      LRoot.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function NotInDocBaseline(const AFile: string; const AItems: TArray<TDocSurfaceItem>): TArray<TDocSurfaceItem>;
begin
  Result:= nil;
  var LNow: TDictionary<string, Integer>:= nil;
  var LOld: TDictionary<string, Integer>:= ReadDocBaseline(AFile);
  try
    LNow:= CountMissing(AItems);
    for var LItem: TDocSurfaceItem in AItems do
    begin
      if LItem.State = dsOwn then Continue;
      var LCount: Integer:= 0;
      var LBefore: Integer:= 0;
      LNow.TryGetValue(LItem.Name, LCount);
      LOld.TryGetValue(LItem.Name, LBefore);
      if LCount > LBefore then Result:= Result + [LItem];
    end;
  finally
    LNow.Free;
    LOld.Free;
  end;
end;

end.
