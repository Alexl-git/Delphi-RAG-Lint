unit DRagLint.LSP.Feature.CallView;

(* `draglint/callView`, `draglint/callViewLevel`, `draglint/callViewUses` and `draglint/callViewReach` -- the callers view of
  the RAD Studio plugin and of the DL Console. The answers come from DRagLint.Query.CallView.

  callView      {file, line, character} (0-based), {file, name} or {file, db, id, name}: the symbol there, its callers and
                callees (CallViewAnswer), plus fileChanged (the file differs from what the index read) and unsaved (the
                editor's text differs from the disk). state "no-index" = no index answers for the file.
  callViewLevel {file, db, id, name, direction: "callers" | "callees"}: one more level of the tree. "gone": true when the
                index was rebuilt and no longer knows the symbol.
  callViewUses  {file, db, id, name}: every use.
  callViewGroup {file, db, id, name, group}: its callers in every project of the group. callView names the group ("group") when
                the manifest has one with this project; asked when the user opens it, it reads every index of the group.
  callViewBorder {file, db, id, name, group}: who sends the constant and who handles it, over the group (BorderViewAnswer). callView
                has "border" {sentBy, handledBy} when the symbol has to do with a protocol of the manifest.
  callViewReach {file, db, id, name}: form events and tests that reach it, changed files. Both can be slower than the first
                answer; the client asks them after it, one at a time, so that a hover gets its turn between them. *)

interface

uses
  System.JSON,
  DRagLint.LSP.Context;

type
  /// <summary>Answers the requests of the callers view.</summary>
  /// <remarks>Stateless; registered from this unit's initialization. Read-only.</remarks>
  TLspCallViewFeature = class(TLspFeature)
  public
    /// <summary>The methods this feature answers.</summary>
    /// <returns>callView, callViewLevel, callViewUses, callViewReach, callViewGroup, callViewBorder.</returns>
    class function Methods: TArray<string>; override;
    /// <summary>Advertises nothing: only our own clients ask.</summary>
    /// <param name="ACaps">initialize.result.capabilities under construction.</param>
    class procedure AddCapabilities(ACaps: TJSONObject); override;
    /// <summary>Answers one request with an object (see the unit header); a notification gets no reply.</summary>
    /// <param name="ACtx">The server surface.</param>
    /// <param name="AMethod">One of Methods.</param>
    /// <param name="AId">The request id.</param>
    /// <param name="AParams">The place or the row.</param>
    procedure Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject); override;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DRagLint.Core.Encoding,
  DRagLint.Core.Interfaces,
  DRagLint.Core.LiveDocs,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.BorderView,
  DRagLint.Query.CallView,
  DRagLint.Query.GroupCallers,
  DRagLint.Storage.SQLite;

const
  VIEW_METHOD = 'draglint/callView';
  LEVEL_METHOD = 'draglint/callViewLevel';
  USES_METHOD = 'draglint/callViewUses';
  REACH_METHOD = 'draglint/callViewReach';
  GROUP_METHOD = 'draglint/callViewGroup';
  BORDER_METHOD = 'draglint/callViewBorder';
  { the view asks at each rest of the cursor; the manifest is read again after this time }
  GROUP_NAME_MS = 10000;
  { the server's index of one file that no project owns: it cannot say who calls anything }
  SINGLE_FILE_INDEX = 'drag-lint-lsp-ephem-';

function ProjectStores(const ACtx: ILspServerContext; const AFile: string): TArray<ISymbolStore>;
begin
  Result:= nil;
  for var Store in ACtx.StoresForFile(AFile) do
  begin
    if not TPath.GetFileName(Store.DbPath).StartsWith(SINGLE_FILE_INDEX, True) then
      Result:= Result + [Store];
  end;
end;

function HasUnsavedText(const AFile: string): Boolean;
begin
  Result:= TLiveDocuments.HasText(AFile) and TFile.Exists(AFile)
    and (string.Join(#10, TLiveDocuments.ReadLines(AFile)) <> string.Join(#10, TSourceFile.ReadAllLines(AFile)));
end;

function RowSubject(const AStores: TArray<ISymbolStore>; const AParams: TJSONObject): TCallViewSubject;
begin
  Result:= CallViewSubjectOf(AStores, AParams.GetValue<string>('db', ''), AParams.GetValue<Int64>('id', 0), AParams.GetValue<string>('name', ''));
end;

var
  { the last index asked about, and its group }
  GroupDb: string;
  GroupName: string;
  GroupProtocols: TArray<TIndexProtocol>;
  GroupReadAt: UInt64;

function GroupNameOf(const AHome: ISymbolStore): string;
begin
  if AHome = nil then
    Exit('');
  if (GroupReadAt = 0) or not SameText(GroupDb, AHome.DbPath) or (TThread.GetTickCount64 - GroupReadAt > GROUP_NAME_MS) then
  begin
    var Manifest: TIndexManifest;
    GroupName:= if LoadGroupManifest('', Manifest) = '' then GroupOfIndex(Manifest, AHome.DbPath) else '';
    GroupProtocols:= if GroupName = '' then nil else Manifest.Protocols;
    GroupDb:= AHome.DbPath;
    GroupReadAt:= TThread.GetTickCount64;
  end;
  Result:= GroupName;
end;

{ nil: the manifest has no such group, or no index knows the row any more. }
function GroupResult(const AStores: TArray<ISymbolStore>; const AParams: TJSONObject): TJSONObject;
begin
  var Manifest: TIndexManifest;
  if LoadGroupManifest('', Manifest) <> '' then
    Exit(nil);
  var Group:= ResolveProjectGroup(Manifest, AParams.GetValue<string>('group', ''), '', '');
  if Group.Error <> '' then
    Exit(nil);
  var Stores:= AStores;
  { a row of another project of the group }
  var Db:= AParams.GetValue<string>('db', '');
  for var Member in Group.Members do
    if (Member.DbPath <> '') and SameText(Member.DbPath, Db) and TFile.Exists(Db) then
      Stores:= Stores + [TSQLiteSymbolStore.Create(Db, {AReadOnly=}True) as ISymbolStore];
  var Subject:= RowSubject(Stores, AParams);
  if Subject.State <> cvsFound then
    Exit(nil);
  Result:= GroupCallersToView(BuildGroupCallers(Group, QuestionAbout(Subject), nil));
end;

{ nil as for GroupResult. The symbol is one of the project at hand: the branches stand under the subject only. }
function BorderResult(const AStores: TArray<ISymbolStore>; const AParams: TJSONObject): TJSONObject;
begin
  var Manifest: TIndexManifest;
  if LoadGroupManifest('', Manifest) <> '' then
    Exit(nil);
  var Group:= ResolveProjectGroup(Manifest, AParams.GetValue<string>('group', ''), '', '');
  var Subject:= RowSubject(AStores, AParams);
  if (Group.Error <> '') or (Subject.State <> cvsFound) or not Assigned(Subject.Found.Store) then
    Exit(nil);
  Result:= BorderViewAnswer(Group, Subject.Found.Store, Manifest.Protocols, Subject.Found.Symbol, nil);
end;

function GoneResult: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('gone', TJSONTrue.Create);
end;

function ViewResult(const ACtx: ILspServerContext; const AStores: TArray<ISymbolStore>; const AFile: string; const AParams: TJSONObject): TJSONObject;
begin
  var Subject: TCallViewSubject;
  if Assigned(AParams.GetValue('db')) then
    Subject:= RowSubject(AStores, AParams)
  else if Assigned(AParams.GetValue('name')) then
  begin
    Subject:= CallViewSubjectNamed(AStores, AParams.GetValue<string>('name', ''))
  end
  else
  begin
    var Line:= AParams.GetValue<Integer>('line', 0);
    var Col:= AParams.GetValue<Integer>('character', 0);
    Subject:= CallViewSubjectAt(AStores, AFile, ACtx.IdentifierAtPosition(AFile, Line, Col), Line + 1, Col + 1);
  end;
  Result:= CallViewAnswer(AStores, Subject);
  var Group:= GroupNameOf(Subject.Home);
  if Group <> '' then
  begin
    Result.AddPair('group', Group);
    var Border:= if (Subject.State = cvsFound) and (GroupProtocols <> nil) then BorderBranchesOf(Subject.Found.Store, GroupProtocols, Subject.Found.Symbol) else nil;
    if Assigned(Border) then
      Result.AddPair('border', Border);
  end;
  Result.AddPair('fileChanged', TJSONBool.Create(CallViewFileChanged(Subject.Home, AFile)));
  Result.AddPair('unsaved', TJSONBool.Create(HasUnsavedText(AFile)));
end;

function RowResult(const AStores: TArray<ISymbolStore>; const AMethod: string; const AParams: TJSONObject): TJSONObject;
begin
  var Subject:= RowSubject(AStores, AParams);
  if Subject.State <> cvsFound then
    Result:= GoneResult
  else if AMethod = USES_METHOD then
    Result:= CallViewUses(Subject)
  else if AMethod = REACH_METHOD then
    Result:= CallViewReach(Subject)
  else
    Result:= CallViewLevel(AStores, Subject, if AParams.GetValue<string>('direction', '') = 'callees' then cvdCallees else cvdCallers);
end;

class function TLspCallViewFeature.Methods: TArray<string>;
begin
  Result:= [VIEW_METHOD, LEVEL_METHOD, USES_METHOD, REACH_METHOD, GROUP_METHOD, BORDER_METHOD];
end;

class procedure TLspCallViewFeature.AddCapabilities(ACaps: TJSONObject);
begin
  { not announced: the view asks, and says so when the engine refuses }
end;

procedure TLspCallViewFeature.Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject);
begin
  if not Assigned(AId) then
    Exit;
  var Answer: TJSONObject;
  var FileName:= if not Assigned(AParams) then '' else AParams.GetValue<string>('file', '');
  var Stores:= ProjectStores(ACtx, FileName);
  if (not Assigned(AParams)) or (not Assigned(Stores)) then
  begin
    Answer:= TJSONObject.Create;
    Answer.AddPair('state', 'no-index');
  end
  else if AMethod = VIEW_METHOD then
    Answer:= ViewResult(ACtx, Stores, FileName, AParams)
  else if (AMethod = GROUP_METHOD) or (AMethod = BORDER_METHOD) then
  begin
    Answer:= if AMethod = GROUP_METHOD then GroupResult(Stores, AParams) else BorderResult(Stores, AParams);
    if Answer = nil then
      Answer:= GoneResult;
  end
  else
    Answer:= RowResult(Stores, AMethod, AParams);
  ACtx.Reply(AId, Answer);
end;

initialization
  RegisterLspFeature(TLspCallViewFeature);

end.
