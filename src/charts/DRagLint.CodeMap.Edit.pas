unit DRagLint.CodeMap.Edit;

{ drag-lint 2.9 -- one step of work on a map in a window of drag-lint. The steps change a working copy below the temporary folder;
  only `save` and `save-as` write a map file, and `new` makes an empty one. The working copy stays until it is saved or given up, so closing the window
  loses nothing, and the DL Console and RAD Studio go on with the same one.

  Beside the working copy lies the map as it was when the work began. When the file of the map is no longer that one, somebody else
  changed it, and `save` refuses. }

interface

uses
  DRagLint.CodeMap.Index,
  DRagLint.CodeMap.Model,
  DRagLint.CodeMap.Steps,
  DRagLint.CodeMap.EditPage;

const
  /// <summary>The most nodes one step adds: a drawing with hundreds of callers helps nobody.</summary>
  CODE_MAP_MAX_ADD = 60;

type
  /// <summary>The working copy of one map.</summary>
  /// <remarks>Not thread-safe. Of two programs that change one working copy at the same moment the last one wins.</remarks>
  TCodeMapEdit = class
  strict private
    FIndex: TCodeMapIndex;
    FDb: string;
    FFile: string;
    FState: TCodeMapEditState;
    function WorkFile: string;
    function BaseFile: string;
    procedure Prepare;
    procedure DropWork;
    procedure Take(const pMap: TCodeMap; const pName: string);
    procedure TakeRelated(const pMap: TCodeMap; const pName: string; pKin: TCodeMapKin);
    procedure Change(pStep: TCodeMapStep; const pName, pText: string);
    procedure Save;
    procedure SaveAs(const pName: string);
  public
    /// <summary>Opens the working copy, or starts one.</summary>
    /// <param name="pDbPath">Full path of an existing index.</param>
    /// <param name="pMap">The name of the map, or the full path of its file.</param>
    /// <param name="pIsNew">True makes an empty map first. When there is one of that name, it is opened and Said says so.</param>
    /// <exception cref="ECodeMap">No such map, a file that cannot be used, or a text that is no name.</exception>
    constructor Create(const pDbPath, pMap: string; pIsNew: Boolean);
    /// <summary>Closes the index; the working copy stays.</summary>
    destructor Destroy; override;
    /// <summary>Does one step. A refused step changes nothing.</summary>
    /// <param name="pStep">The step.</param>
    /// <param name="pName">The node.</param>
    /// <param name="pText">The group, the note or the new name.</param>
    /// <remarks>State says how it ended. The exceptions of the file system pass through.</remarks>
    procedure Run(pStep: TCodeMapStep; const pName, pText: string);
    /// <summary>The page of the working copy.</summary>
    /// <returns>The document of CodeMapEditHtml.</returns>
    function Page: string;
    /// <summary>The map, whether it is saved, and what the last step said.</summary>
    property State: TCodeMapEditState read FState;
  end;

implementation

uses
  System.Hash,
  System.IOUtils,
  System.SysUtils,
  DRagLint.Core.DirWalk,
  DRagLint.Core.JsonFile,
  DRagLint.CodeMap.Store;

const
  WORK_FOLDER = 'drag-lint-maps';
  BASE_NAME = 'opened.json';
  HASH_LETTERS = 16;

function SameBytes(const pFileA, pFileB: string): Boolean;
begin
  var A: TBytes:= TFile.ReadAllBytes(pFileA);
  var B: TBytes:= TFile.ReadAllBytes(pFileB);
  Result:= (Length(A) = Length(B)) and CompareMem(A, B, Length(A));
end;

constructor TCodeMapEdit.Create(const pDbPath, pMap: string; pIsNew: Boolean);  // dl:ok boolean-flag-parameter@6744 -- REVIEWED 2026-12-25 SAVEDMAP29-B: the step `new` is data of the caller
begin
  inherited Create;
  FDb:= pDbPath;
  FState.Map:= pMap;
  FFile:= TCodeMapStore.FileOf(FDb, pMap);
  FState.Refused:= pIsNew and TFile.Exists(FFile);
  if FState.Refused then FState.Said:= 'There is a map of that name already; this is it.'
  else if pIsNew then
  begin
    var Map: TCodeMap:= TCodeMap.Create;
    try
      TCodeMapStore.Save(Map, FFile);
    finally
      Map.Free;
    end;
    DropWork; { of an older map of that name }
    FState.Said:= 'New map. Add the first unit, type or routine by its name.';
  end;
  Prepare;
  FIndex:= TCodeMapIndex.Create(FDb);
end;

destructor TCodeMapEdit.Destroy;
begin
  FIndex.Free;
  inherited Destroy;
end;

function TCodeMapEdit.WorkFile: string;
begin
  var Name: string:= TCodeMapStore.NameOf(FFile);
  Result:= TPath.Combine(TPath.Combine(TPath.Combine(TPath.GetTempPath, WORK_FOLDER), Format('%s-%s', [Name, THashSHA2.GetHashString(FFile.ToLowerInvariant).Substring(0, HASH_LETTERS)])),
    Name + CODE_MAP_EXT);
end;

function TCodeMapEdit.BaseFile: string;
begin
  Result:= TPath.Combine(TPath.GetDirectoryName(WorkFile), BASE_NAME);
end;

{ A working copy without changes follows the file of the map. }
procedure TCodeMapEdit.Prepare;
begin
  TCodeMapStore.Load(FFile).Free; { it must be there and be usable }
  FState.Unsaved:= TFile.Exists(WorkFile) and TFile.Exists(BaseFile) and not SameBytes(WorkFile, BaseFile);
  if FState.Unsaved then Exit;
  CreateFolderIfMissing(TPath.GetDirectoryName(WorkFile));
  { the base last: without it the copy does not count }
  WriteFileAtomic(WorkFile, TFile.ReadAllBytes(FFile));
  WriteFileAtomic(BaseFile, TFile.ReadAllBytes(WorkFile));
end;

procedure TCodeMapEdit.DropWork;
begin
  { the base first: without it the copy does not count }
  for var Path: string in [BaseFile, WorkFile] do
    if not System.SysUtils.DeleteFile(Path) and TFile.Exists(Path) then RaiseLastOSError;
end;

{ One symbol by its name. }
procedure TCodeMapEdit.Take(const pMap: TCodeMap; const pName: string);
begin
  var Target: TCodeMapTarget:= FIndex.Resolve(pName);
  var Node: TCodeMapNode:= Default(TCodeMapNode);
  Node.Name:= Target.Name;
  Node.Kind:= Target.Kind;
  FState.Said:= (if pMap.Add(Node) then 'Added: ' else 'On the map already: ') + Target.Name;
end;

{ The neighbours of a node: all of them or none. }
procedure TCodeMapEdit.TakeRelated(const pMap: TCodeMap; const pName: string; pKin: TCodeMapKin);
begin
  var Subject: TCodeMapTarget:= FIndex.Resolve(pMap.NodeNamed(pName));
  var Found: TArray<TCodeMapCandidate>:= FIndex.Related(Subject, pKin);
  var What: string:= Format('%s of %s', [CODE_MAP_KINS[pKin], Subject.Name]);
  var Fresh: Integer:= 0;
  for var One: TCodeMapCandidate in Found do
    if not pMap.Has(One.Target.Name) then Inc(Fresh);
  if Fresh > CODE_MAP_MAX_ADD then
    raise ECodeMapName.CreateFmt('%s: %d are not on the map yet, and one step adds at most %d. Add the ones you want by name; `drag-lint codemap related` lists them',
      [What, Fresh, CODE_MAP_MAX_ADD]);
  for var One: TCodeMapCandidate in Found do
  begin
    var Node: TCodeMapNode:= Default(TCodeMapNode);
    Node.Name:= One.Target.Name;
    Node.Kind:= One.Target.Kind;
    pMap.Add(Node);
  end;
  FState.Said:= Format('%s: %d found, %d added', [What, Length(Found), Fresh]);
  if FIndex.Outside <> nil then FState.Said:= FState.Said + '. Not in this index: ' + string.Join(', ', FIndex.Outside);
end;

procedure TCodeMapEdit.Change(pStep: TCodeMapStep; const pName, pText: string);
begin
  var Held: IInterface:= LockForUpdate(WorkFile);  // dl:ok write-only-local@c99b -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  var Map: TCodeMap:= TCodeMapStore.Load(WorkFile);
  try
    case pStep of
      cpAdd: Take(Map, pName);
      cpCallers..cpFields: TakeRelated(Map, pName, TCodeMapKin(Ord(pStep) - Ord(cpCallers)));
      cpRemove:
        begin
          var Node: string:= Map.NodeNamed(pName);
          Map.Remove(Node);
          FState.Said:= 'Removed from the map: ' + Node;
        end;
      cpGroup, cpUngroup:
        begin
          var Node: string:= Map.NodeNamed(pName);
          Map.SetGroup(Node, if pStep = cpGroup then pText else '');
          FState.Said:= if pStep = cpGroup then Format('In the group %s: %s', [pText, Node]) else 'Out of its group: ' + Node;
        end;
      cpNote:
        begin
          var Node: string:= Map.NodeNamed(pName);
          Map.SetNote(Node, pText);
          FState.Said:= (if pText = '' then 'Note removed: ' else 'Note: ') + Node;
        end;
    end;
    TCodeMapStore.Save(Map, WorkFile);
  finally
    Map.Free;
  end;
end;

procedure TCodeMapEdit.Save;
begin
  var Held: IInterface:= LockForUpdate(FFile);  // dl:ok write-only-local@d74f -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  if not SameBytes(FFile, BaseFile) then
    raise ECodeMap.Create('Not saved: the file of the map was changed by somebody else since you opened it. Save your map under another name, or discard your changes');
  WriteFileAtomic(FFile, TFile.ReadAllBytes(WorkFile));
  WriteFileAtomic(BaseFile, TFile.ReadAllBytes(WorkFile));
  FState.Said:= 'Saved: ' + FFile;
end;

{ The work goes on in the new map; the old one is as it was. }
procedure TCodeMapEdit.SaveAs(const pName: string);
begin
  var Target: string:= TCodeMapStore.FileOf(FDb, pName);
  var Held: IInterface:= LockForUpdate(Target);  // dl:ok write-only-local@b02d -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  if TFile.Exists(Target) then raise ECodeMap.CreateFmt('Not saved: there is a map of that name already: %s. Choose another name', [Target]);
  CreateFolderIfMissing(TPath.GetDirectoryName(Target));
  WriteFileAtomic(Target, TFile.ReadAllBytes(WorkFile));
  DropWork;
  FFile:= Target;
  FState.Map:= pName;
  DropWork; { of an older map of that name }
  FState.Said:= 'Saved: ' + FFile;
end;

procedure TCodeMapEdit.Run(pStep: TCodeMapStep; const pName, pText: string);
begin
  try
    case pStep of
      cpOpen, cpNew: ; { done by Create }
      cpSave: Save;
      cpSaveAs: SaveAs(pText);
      cpDiscard:
        begin
          DropWork;
          FState.Said:= 'Your changes are gone; this is the saved map.';
        end;
    else
      Change(pStep, pName, pText);
    end;
  except
    on E: ECodeMap do
    begin
      FState.Said:= E.Message;
      FState.Refused:= True;
    end;
  end;
  Prepare;
end;

function TCodeMapEdit.Page: string;
begin
  var Map: TCodeMap:= TCodeMapStore.Load(WorkFile);
  try
    Result:= CodeMapEditHtml(FIndex.Picture(Map, TCodeMapStore.NameOf(FFile)), FState);
  finally
    Map.Free;
  end;
end;

end.
