unit DRagLint.LSP.Feature.Rename;

{ `textDocument/prepareRename` and `textDocument/rename` (spec
  docs\superpowers\specs\2026-05-29-v024-rename-design.md), both starting from
  ILspServerContext.ResolveSymbolAt (the hover resolution).

  rename is a WRITE surface, so this unit only ever DESCRIBES the edit: it
  replies a WorkspaceEdit from the proof `rename --apply` runs (ProveRename; a
  case-only rename takes TRenameRefactoring.Build: it cannot change a binding) and
  never calls TRenameRefactoring.Apply -- the client applies the edit to its buffers.
  It refuses (error -32803, RequestFailed) everything the CLI `rename` verb
  refuses: a reserved word, a sibling-name collision (skipped for a case-only
  rename, the spec's case-insensitive rule), a use inside an indexed .inc, any
  occurrence the proof cannot decide (its first refusal, by kind), plus
  a new name that is not an identifier, a position that resolves to nothing
  this document's store declares, and an edit whose token is no longer where
  the index says (stale index or unsaved buffer), the declaration's
  edit included -- no edit is ever retargeted by a forward scan.

  Column units (1.52 COLS): the client's position, the store's .pas columns (since
  1.52 EXTGAPS2), Build's edit columns and IdentifierAtPosition's argument are all
  CHARACTER (UTF-16) columns; only IdentifierAtPosition maps to the tree's UTF-8 byte
  column, inside. A non-ASCII character earlier on the line is fine.

  Compile gate (GATE-B, 1.66): with the client setting renameCompileGate (default
  off) the proved edits are built on a scratch MIRROR of the project before the
  reply (ScratchGate.ProveInScratch: build 1, the edits in the mirror, build 2,
  GATE-A's proof that build 2 compiled every renamed unit); a failure is a
  -32803 naming the gate's refusal kind. The project is the client's
  (initializationOptions / setContext / settingsFile), else the one
  ResolveFixerGate finds for the index. Still never writes the tree.
  Pinned by tests\autotest\run_v166_GATE_B_rename_proof.ps1 (l1-l4).

  Registered through the S0 feature registry exactly as
  DRagLint.LSP.Feature.ImplDecl is. No extractor change. }

interface

uses
  System.JSON
  , DRagLint.LSP.Context
  ;

type
  /// <summary>Answers `textDocument/prepareRename` and `textDocument/rename`
  /// and advertises `renameProvider: {prepareProvider: true}`.</summary>
  /// <remarks>
  /// Stateless; registered from this unit's initialization. Never
  /// writes a file and never mutates the server's store list. Lines and
  /// characters in the replies are 0-based.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.LSP.Feature.Rename.initialization (DRagLint.LSP.Feature.Rename.pas)</para>
  /// <para>Used in units: DRagLint.LSP.Feature.Rename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspRenameFeature = class(TLspFeature)
  public
    /// <summary>The two methods this feature answers.</summary>
    /// <returns>['textDocument/prepareRename', 'textDocument/rename'].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: [PREPARE_METHOD, RENAME_METHOD]</para>
    /// <para>Overrides: DRagLint.LSP.Context.TLspFeature.Methods</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.TLspRenameFeature.AddCapabilities"/>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.TLspRenameFeature.Handle"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Methods: TArray<string>; override;
    /// <summary>Adds `renameProvider: {prepareProvider: true}`.</summary>
    /// <param name="ACaps">initialize.result.capabilities under construction.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: System.JSON.TJSONBool.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
    /// <para>Overrides: DRagLint.LSP.Context.TLspFeature.AddCapabilities</para>
    /// <para>Directives: override</para>
    /// <seealso cref="System.JSON.TJSONBool.Create"/>
    /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
    /// <seealso cref="System.JSON.TJSONObject.Create"/>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.TLspRenameFeature.Handle"/>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.TLspRenameFeature.Methods"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure AddCapabilities(ACaps: TJSONObject); override;
    /// <summary>prepareRename replies {range, placeholder} -- the identifier
    /// token under the cursor and the resolved symbol's Name -- or null when
    /// the position resolves to no symbol the document's own store
    /// (StoresForFile[0]) declares. rename replies a WorkspaceEdit
    /// {changes: {uri: TextEdit[]}}: one TextEdit per proved edit (ProveRename, the
    /// document's own store with the rest of StoresForFile as its libraries), its range the OldName token starting exactly at the edit's column
    /// as a whole word (every edit, the declaration included), newText the new name.</summary>
    /// <param name="ACtx">The server surface.</param>
    /// <param name="AMethod">One of the two methods.</param>
    /// <param name="AId">The request id; a notification gets no reply.</param>
    /// <param name="AParams">{textDocument:{uri}, position:{line, character}}
    /// and, for rename, newName. A missing position answers null
    /// (prepareRename) or -32803 (rename).</param>
    /// <remarks>
    /// A refusal is an error reply, never an exception: -32602 for a
    /// missing newName, -32803 for every rule in the unit header.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.LSP.Feature.Rename.HandlePrepare, DRagLint.LSP.Feature.Rename.HandleRename</para>
    /// <para>Overrides: DRagLint.LSP.Context.TLspFeature.Handle</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.HandlePrepare"/>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.HandleRename"/>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.TLspRenameFeature.AddCapabilities"/>
    /// <seealso cref="DRagLint.LSP.Feature.Rename.TLspRenameFeature.Methods"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject); override;
  end;

implementation

uses
  DRagLint.Core.DelphiName,
  System.Math,
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Refactor.Rename
  , DRagLint.Resolver.TypeAt  { ResolveRenameTarget }
  , DRagLint.Refactor.RenameProof
  , DRagLint.Refactor.TextEdit
  , DRagLint.Refactor.CompileGate  // dl:ok uses-global-census@3e61 -- REVIEWED 2026-12-04 INT-166: GATE-B -- the LSP rename gate bounds each scratch-mirror build through CompileGate.GBuildTimeoutMs (600 s when the server runs without --build-timeout); one deliberate shared setting, not-thread-safe noted for 1.67
  , DRagLint.Refactor.ScratchGate
  , DRagLint.Refactor.ExtractMethod
  ;

const
  PREPARE_METHOD    = 'textDocument/prepareRename';
  RENAME_METHOD     = 'textDocument/rename';
  ERR_INVALID_PARAMS = -32602;
  ERR_REQUEST_FAILED = -32803;
  { GATE-B (1.66): the bound on each mirror build when the server runs without --build-timeout }
  CGateBuildTimeoutMs = 600000;
  CGateScratchPrefix  = 'drag-lint-lsp-rename-';
  CGateVerb           = 'rename (LSP)';

type
  /// Disk lines per file, read once per request (ANSI, as the indexer reads).
  TLineCache = TObjectDictionary<string, TStringList>;

function IntField(const AObj: TJSONObject; const AName: string; out AValue: Integer): Boolean;
begin
  var V: TJSONValue:= nil;
  if AObj <> nil then V:= AObj.GetValue(AName);
  Result:= V is TJSONNumber;
  AValue:= if Result then (V as TJSONNumber).AsInt else 0;
end;

function IsIdentChar(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

// The 1-based line ALine1 of APath from disk; '' when the file or line is missing.
function DiskLine(const ACache: TLineCache; const APath: string; ALine1: Integer): string;
begin
  var Lines: TStringList;
  if not ACache.TryGetValue(APath, Lines) then
  begin
    Lines:= TStringList.Create;
    ACache.Add(APath, Lines);
    { W5-D: the shared reader, so the text is the one TRenameRefactoring.Build
      counted its CHARACTER columns in (ANSI, or UTF-8 with or without a BOM) }
    var Text: string;
    TTextFileFormat.ReadFile(APath, Text);
    Lines.Text:= Text;
  end;
  Result:= if InRange(ALine1, 1, Lines.Count) then Lines[ALine1 - 1] else '';
end;

// True when AName sits at the 1-based UTF-16 column ACol1 of ALine as a whole word (case-insensitive).
function IsWholeWordAt(const ALine: string; ACol1: Integer; const AName: string): Boolean;
begin
  Result:= SameText(Copy(ALine, ACol1, Length(AName)), AName)
    and ((ACol1 = 1) or not IsIdentChar(ALine[ACol1 - 1]))
    and ((ACol1 + Length(AName) > Length(ALine)) or not IsIdentChar(ALine[ACol1 + Length(AName)]));
end;

function PositionJson(ALine0, AChar0: Integer): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('line'     , TJSONNumber.Create(ALine0));
  Result.AddPair('character', TJSONNumber.Create(AChar0));
end;

function RangeJson(ALine0, AStart0, AEnd0: Integer): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('start', PositionJson(ALine0, AStart0));
  Result.AddPair('end'  , PositionJson(ALine0, AEnd0));
end;

type
  /// What a request position resolves to, shared by both methods.
  TRenameTarget = record
    Path : string;
    Line0: Integer;
    Col0 : Integer;      // the client's UTF-16 column: RangeJson, text scans, ResolveSymbolAt, IdentifierAtPosition
    Sym  : TSymbol;
    Store: ISymbolStore; // the document's own store: StoresForFile(Path)[0]
    Reason: string;      // why ResolveTarget answered False; '' when the request itself is malformed
  end;

// True when textDocument is an object holding a uri and position is an object (no EInvalidCast on a malformed request).
function ParamsShapeOk(const AParams: TJSONObject; out ADoc, APos: TJSONObject): Boolean;
begin
  ADoc:= nil;
  APos:= nil;
  if AParams = nil then Exit(False);
  if AParams.GetValue('textDocument') is TJSONObject then ADoc:= TJSONObject(AParams.GetValue('textDocument'));
  if AParams.GetValue('position') is TJSONObject then APos:= TJSONObject(AParams.GetValue('position'));
  Result:= (ADoc <> nil) and (APos <> nil) and (ADoc.GetValue('uri') <> nil);
end;

// True when the position names a symbol that the document's own store declares (so Build can find it by qualified name).
function ResolveTarget(const ACtx: ILspServerContext; const AParams: TJSONObject; out ATarget: TRenameTarget): Boolean;
begin
  Result:= False;
  ATarget:= Default(TRenameTarget);
  if AParams = nil then Exit;
  var Doc: TJSONObject:= nil;
  var PosObj: TJSONObject:= nil;
  if not ParamsShapeOk(AParams, Doc, PosObj) then Exit;
  ATarget.Path:= ACtx.FileFromUri(Doc.GetValue('uri').Value);
  if (ATarget.Path = '') or not IntField(PosObj, 'line', ATarget.Line0) or not IntField(PosObj, 'character', ATarget.Col0) then Exit;
  var Own: TArray<ISymbolStore>:= ACtx.StoresForFile(ATarget.Path); // a copy; the server's list is untouched
  if Length(Own) = 0 then Exit;
  ATarget.Store:= Own[0];
  // 1.69 RENAME-FIX: not ResolveSymbolAt -- hover's rule falls back to the first symbol of that name, and Rename would
  // then rewrite another class's member. S7 / 1.52 COLS: the client's UTF-16 column is the resolver's unit too.
  var At: TRenameTargetAt:= TTypeAtResolver.ResolveRenameTarget(Own, ATarget.Path, ATarget.Line0 + 1, ATarget.Col0 + 1);
  ATarget.Sym   := At.Target;
  ATarget.Reason:= At.Reason;
  Result:= (ATarget.Sym.QualifiedName <> '') and (Length(ATarget.Store.FindSymbolsByQualifiedName(ATarget.Sym.QualifiedName)) > 0);
end;

procedure HandlePrepare(const ACtx: ILspServerContext; const AId: TJSONValue; const AParams: TJSONObject);
begin
  var T: TRenameTarget;
  if not ResolveTarget(ACtx, AParams, T) then
  begin
    ACtx.Reply(AId, nil);
    Exit;
  end;
  var Ident: string:= ACtx.IdentifierAtPosition(T.Path, T.Line0, T.Col0);
  { the caret right behind the last letter still means that name }
  if (Ident = '') and (T.Col0 > 0) then
    Ident:= ACtx.IdentifierAtPosition(T.Path, T.Line0, T.Col0 - 1);
  if Ident = '' then
  begin
    ACtx.Reply(AId, nil);
    Exit;
  end;
  var Start0: Integer:= T.Col0;
  var Cache: TLineCache:= TLineCache.Create([doOwnsValues]);
  try
    var Ln: string:= DiskLine(Cache, T.Path, T.Line0 + 1);
    var S0: Integer:= T.Col0;
    while (S0 > 0) and (S0 <= Length(Ln)) and IsIdentChar(Ln[S0]) do Dec(S0);
    if SameText(Copy(Ln, S0 + 1, Length(Ident)), Ident) then Start0:= S0;
  finally
    Cache.Free;
  end;
  var Res: TJSONObject:= TJSONObject.Create;
  try
    Res.AddPair('range', RangeJson(T.Line0, Start0, Start0 + Length(Ident)));
    Res.AddPair('placeholder', T.Sym.Name);
  except
    on Exception do
    begin
      Res.Free;
      raise;
    end;
  end;
  ACtx.Reply(AId, Res);
end;

// '' and AResult = the WorkspaceEdit, or the refusal message and AResult = nil.
function BuildWorkspaceEdit(const ACtx: ILspServerContext; const AEdits: TArray<TRenameEdit>; out AResult: TJSONObject): string;
begin
  Result:= '';
  AResult:= nil;
  var Changes: TJSONObject:= TJSONObject.Create;
  var Cache: TLineCache:= TLineCache.Create([doOwnsValues]);
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Ed: TRenameEdit in AEdits do
    begin
      var DiskTxt: string:= DiskLine(Cache, Ed.FilePath, Ed.Line);
      var Col0: Integer;
      // S7 / W5-D: Ed.Col is a 1-based CHARACTER (UTF-16) column of the decoded file, so it is the edit range's
      // column as is -- and (1.52 COLS) IdentifierAtPosition's unit too.
      var Col16   : Integer:= if (Ed.Col >= 1) and (Ed.Col <= Length(DiskTxt) + 1) then Ed.Col else 0;
      // Build reports the identifier token's column for EVERY edit, the declaration included: each must start exactly there
      // as a whole word, or the file changed after indexing (a forward scan could retarget a shifted token).
      Col0:= if (Col16 > 0) and IsWholeWordAt(DiskTxt, Col16, Ed.OldName) then Col16 - 1 else -1;
      // The live buffer must hold the same token, or the client would rewrite the wrong text.
      if (Col0 < 0) or not SameText(ACtx.IdentifierAtPosition(Ed.FilePath, Ed.Line - 1, Col0), Ed.OldName) then
        Exit(Format('index out of date for %s:%d (no "%s" there) -- save and reindex, then retry', [Ed.FilePath, Ed.Line, Ed.OldName]));
      var Key: string:= UpperCase(Ed.FilePath) + '|' + IntToStr(Ed.Line) + '|' + IntToStr(Col0);
      if Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key, True);
      var Uri: string:= ACtx.FileToUri(Ed.FilePath);
      var Arr: TJSONArray:= Changes.GetValue(Uri) as TJSONArray;
      if Arr = nil then
      begin
        Arr:= TJSONArray.Create;
        Changes.AddPair(Uri, Arr);
      end;
      var TE: TJSONObject:= TJSONObject.Create;
      Arr.AddElement(TE);
      TE.AddPair('range', RangeJson(Ed.Line - 1, Col0, Col0 + Length(Ed.OldName)));
      TE.AddPair('newText', Ed.NewName);
    end;
    AResult:= TJSONObject.Create;
    AResult.AddPair('changes', Changes);
    Changes:= nil;
  finally
    Changes.Free;
    Seen.Free;
    Cache.Free;
  end;
end;

{ GATE-B (1.66): '' when the client did not turn renameCompileGate on, or when the proved edits build on a scratch
  mirror of the project (ProveInScratch: build 1, write in the mirror, build 2, GATE-A's proof that build 2 compiled
  every renamed unit); else why the rename is refused. The tree is never written: the client applies the edit. }
function CompileGateReason(const ACtx: ILspServerContext; const ATarget: TRenameTarget; const AEdits: TArray<TRenameEdit>): string;
begin
  Result:= '';
  var ClientProject, Platform: string;
  if not ACtx.RenameCompileGate(ClientProject, Platform) then Exit;
  var Project, Msg: string;
  if ResolveFixerGate(CGateVerb, ClientProject, ATarget.Store.DbPath, ATarget.Path, False, Project, Msg) <> fgvGated then
    Exit('compile gate: ' + Msg);
  var Req:= Default(TGateRequest);
  Req.Project := ExpandFileName(Project);
  Req.Platform:= Platform;
  Req.Verb    := CGateVerb;
  Req.NoBackup:= True;
  Req.LogDir  := TPath.Combine(TPath.GetTempPath, CGateScratchPrefix + TGUID.NewGuid.ToString.Trim(['{', '}']));
  try
    Req.Files:= RenameGateFiles(AEdits);
  except
    on E: Exception do Exit('compile gate: the rewrite could not be computed: ' + E.Message);
  end;
  var Paths: TArray<string>:= nil;
  for var S in ATarget.Store.GetAllFileStamps do Paths:= Paths + [S.Path];
  var Saved:= GBuildTimeoutMs;
  if GBuildTimeoutMs = INFINITE then GBuildTimeoutMs:= CGateBuildTimeoutMs;
  var Outcome: TGateOutcome;
  try
    Outcome:= ProveInScratch(Paths, Req);
  finally
    GBuildTimeoutMs:= Saved;
  end;
  if Outcome.Applied then
    Writeln(ErrOutput, Format('drag-lint LSP: rename compile gate: proved -- %d renamed file(s) compiled on a mirror of %s',
      [Length(Outcome.Proved), ExtractFileName(Project)]))
  else
    Result:= Format('compile gate of %s refused [%s]: %s', [ExtractFileName(Project), Outcome.Refusal, Outcome.Detail]);
end;

procedure HandleRename(const ACtx: ILspServerContext; const AId: TJSONValue; const AParams: TJSONObject);
begin
  var NewNameVal: TJSONValue:= nil;
  if AParams <> nil then NewNameVal:= AParams.GetValue('newName');
  var ShapeDoc, ShapePos: TJSONObject;
  var ParamsErr: string:= '';
  if (NewNameVal is not TJSONString) then ParamsErr:= 'rename: newName (string) is required'
  else if not ParamsShapeOk(AParams, ShapeDoc, ShapePos) then ParamsErr:= 'rename: textDocument {uri} and position {line, character} are required';
  if ParamsErr <> '' then
  begin
    ACtx.ReplyError(AId, ERR_INVALID_PARAMS, ParamsErr);
    Exit;
  end;
  var NewName: string:= NewNameVal.Value;
  if TRenameRefactoring.IsReservedWord(NewName) then
  begin
    ACtx.ReplyError(AId, ERR_REQUEST_FAILED, Format('cannot rename -- "%s" is a reserved word', [NewName]));
    Exit;
  end;
  if not IsDelphiName(NewName) then
  begin
    ACtx.ReplyError(AId, ERR_REQUEST_FAILED, Format('cannot rename -- "%s" is not a valid identifier', [NewName]));
    Exit;
  end;
  var T: TRenameTarget;
  if not ResolveTarget(ACtx, AParams, T) then
  begin
    ACtx.ReplyError(AId, ERR_REQUEST_FAILED, 'cannot rename -- no symbol declared in this project''s index at this position'
      + (if T.Reason <> '' then ': ' + T.Reason else ''));
    Exit;
  end;
  var QN: string:= T.Sym.QualifiedName;
  var Reason: string:= '';
  // The spec's collision rule applies only when the names differ beyond case.
  if not SameText(T.Sym.Name, NewName) then Reason:= TRenameRefactoring.ConflictReason(T.Store, QN, NewName);
  if Reason = '' then Reason:= TRenameRefactoring.IncludeUseReason(T.Store, QN);
  if Reason = '' then Reason:= TRenameRefactoring.BinaryDfmReason(T.Store, QN);
  var Edits: TArray<TRenameEdit>;
  if Reason = '' then
  begin
    Edits:= TRenameRefactoring.Build(T.Store, QN, NewName);
    if Length(Edits) = 0 then Reason:= Format('no edits computed for %s', [QN]);
  end;
  var Res: TJSONObject:= nil;
  var GateEdits: TArray<TRenameEdit>:= Edits;
  // A moved token is "reindex", the answer it asks for: checked before the proof, which would call it unaccounted for.
  if Reason = '' then Reason:= BuildWorkspaceEdit(ACtx, Edits, Res);
  // E-RENAME-OTHER-PATHS: the same proof `rename --apply` runs; the editor reviews edits, not the tokens they leave out.
  // A re-casing skips it: identifiers are case-insensitive, so it cannot change a binding and a missed token still compiles.
  if (Reason = '') and not SameText(T.Sym.Name, NewName) then
  begin
    FreeAndNil(Res);
    var Proof: TRenameProof:= ProveRename(T.Store, Copy(ACtx.StoresForFile(T.Path), 1), QN, NewName);
    Reason:= if Length(Proof.Refusals) > 0 then RefusalLine(Proof.Refusals[0]) + Format(' (%d not proved)', [Length(Proof.Refusals)])
             else BuildWorkspaceEdit(ACtx, Proof.Edits, Res);
    GateEdits:= Proof.Edits;
  end;
  if Reason = '' then Reason:= CompileGateReason(ACtx, T, GateEdits);
  if Reason <> '' then
  begin
    FreeAndNil(Res);
    ACtx.ReplyError(AId, ERR_REQUEST_FAILED, 'cannot rename -- ' + Reason);
    Exit;
  end;
  ACtx.Reply(AId, Res);
end;

class function TLspRenameFeature.Methods: TArray<string>;
begin
  Result:= [PREPARE_METHOD, RENAME_METHOD];
end;

class procedure TLspRenameFeature.AddCapabilities(ACaps: TJSONObject);
begin
  var Opts: TJSONObject:= TJSONObject.Create;
  ACaps.AddPair('renameProvider', Opts);
  Opts.AddPair('prepareProvider', TJSONBool.Create(True));
end;

procedure TLspRenameFeature.Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject);
begin
  if AId = nil then Exit;
  if AMethod = PREPARE_METHOD then HandlePrepare(ACtx, AId, AParams)
  else HandleRename(ACtx, AId, AParams);
end;

initialization
  RegisterLspFeature(TLspRenameFeature);

end.
