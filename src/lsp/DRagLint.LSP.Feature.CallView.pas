unit DRagLint.LSP.Feature.CallView;

(* `draglint/callView`, `draglint/callViewLevel`, `draglint/callViewUses` and `draglint/callViewReach` -- the callers view of
  the RAD Studio plugin and of the DL Console. The answers come from DRagLint.Query.CallView.

  callView      {file, line, character} (0-based), {file, name} or {file, db, id, name}: the symbol there, its callers and
                callees (CallViewAnswer), plus fileChanged (the file differs from what the index read) and unsaved (the
                editor's text differs from the disk). state "no-index" = no index answers for the file.
  callViewLevel {file, db, id, name, direction: "callers" | "callees"}: one more level of the tree. "gone": true when the
                index was rebuilt and no longer knows the symbol.
  callViewUses  {file, db, id, name}: every use.
  callViewReach {file, db, id, name}: form events and tests that reach it, changed files. Both can be slower than the first
                answer; the client asks them after it, one at a time, so that a hover gets its turn between them. *)

interface

uses
  System.JSON,
  DRagLint.LSP.Context;

type
  /// <summary>Answers the four requests of the callers view.</summary>
  /// <remarks>Stateless; registered from this unit's initialization. Read-only.</remarks>
  TLspCallViewFeature = class(TLspFeature)
  public
    /// <summary>The methods this feature answers.</summary>
    /// <returns>callView, callViewLevel, callViewUses, callViewReach.</returns>
    class function Methods: TArray<string>; override;
    /// <summary>Advertises nothing: only our own clients ask.</summary>
    /// <param name="ACaps">initialize.result.capabilities under construction.</param>
    class procedure AddCapabilities(ACaps: TJSONObject); override;
    /// <summary>Answers one request with an object (see the unit header); a notification gets no reply.</summary>
    /// <param name="ACtx">The server surface.</param>
    /// <param name="AMethod">One of the four methods.</param>
    /// <param name="AId">The request id.</param>
    /// <param name="AParams">The place or the row.</param>
    procedure Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject); override;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.Interfaces,
  DRagLint.Core.LiveDocs,
  DRagLint.Query.CallView;

const
  VIEW_METHOD = 'draglint/callView';
  LEVEL_METHOD = 'draglint/callViewLevel';
  USES_METHOD = 'draglint/callViewUses';
  REACH_METHOD = 'draglint/callViewReach';
  { the server's index of one file that no project owns: it cannot say who calls anything }
  SINGLE_FILE_INDEX = 'drag-lint-lsp-ephem-';

function ProjectStores(const ACtx: ILspServerContext; const AFile: string): TArray<ISymbolStore>;
begin
  Result:= nil;
  for var Store in ACtx.StoresForFile(AFile) do
  begin
    if not TPath.GetFileName(Store.DbPath).StartsWith(SINGLE_FILE_INDEX, True) then
    begin
      Result:= Result + [Store];
    end;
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

function ViewResult(const ACtx: ILspServerContext; const AStores: TArray<ISymbolStore>; const AFile: string; const AParams: TJSONObject): TJSONObject;
begin
  var Subject: TCallViewSubject;
  if Assigned(AParams.GetValue('db')) then
  begin
    Subject:= RowSubject(AStores, AParams)
  end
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
  Result.AddPair('fileChanged', TJSONBool.Create(CallViewFileChanged(Subject.Home, AFile)));
  Result.AddPair('unsaved', TJSONBool.Create(HasUnsavedText(AFile)));
end;

function RowResult(const AStores: TArray<ISymbolStore>; const AMethod: string; const AParams: TJSONObject): TJSONObject;
begin
  var Subject:= RowSubject(AStores, AParams);
  if Subject.State <> cvsFound then
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('gone', TJSONTrue.Create);
  end
  else if AMethod = USES_METHOD then
  begin
    Result:= CallViewUses(Subject)
  end
  else if AMethod = REACH_METHOD then
  begin
    Result:= CallViewReach(Subject)
  end
  else
  begin
    Result:= CallViewLevel(AStores, Subject, if AParams.GetValue<string>('direction', '') = 'callees' then cvdCallees else cvdCallers);
  end;
end;

class function TLspCallViewFeature.Methods: TArray<string>;
begin
  Result:= [VIEW_METHOD, LEVEL_METHOD, USES_METHOD, REACH_METHOD];
end;

class procedure TLspCallViewFeature.AddCapabilities(ACaps: TJSONObject);
begin
end;

procedure TLspCallViewFeature.Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject);
begin
  if not Assigned(AId) then
  begin
    Exit;
  end;
  var Answer: TJSONObject;
  var FileName:= if not Assigned(AParams) then '' else AParams.GetValue<string>('file', '');
  var Stores:= ProjectStores(ACtx, FileName);
  if (not Assigned(AParams)) or (not Assigned(Stores)) then
  begin
    Answer:= TJSONObject.Create;
    Answer.AddPair('state', 'no-index');
  end
  else if AMethod = VIEW_METHOD then
  begin
    Answer:= ViewResult(ACtx, Stores, FileName, AParams)
  end
  else
  begin
    Answer:= RowResult(Stores, AMethod, AParams);
  end;
  ACtx.Reply(AId, Answer);
end;

initialization
  RegisterLspFeature(TLspCallViewFeature);

end.
