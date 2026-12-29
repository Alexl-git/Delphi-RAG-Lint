unit DRagLint.V167.RCG4;

{ Wave v167 (1.67.0-alpha) lane RC-G4 -- the four index-backed rules of PLAN-RULES-167 P2.4 (research rows
  #64 #65 #69 #73). dfm-component-unused is ON by default since 2.9, the other three are OFF
  (explicit-default-property-reference since 2.12, profile style). Every check reads the project index (ACtx.Store) and the
  platform library (ACtx.LibStore); without a SQLite Store each one returns nil, and a class whose ancestry the
  index cannot follow keeps the rule that asks about it silent.

  dfm-input-control-on-form-root (G4.1, CheckDfm): an input control (edit, memo, combo box, list box, check box,
    radio button / group, date picker, DevExpress editor) placed directly on the client area of a form. Frames and
    data modules are no forms; objects nested in a panel or group box are not on the root; inherited / inline
    objects are placed by the ancestor.
  explicit-default-property-reference (G4.2, CheckFile): `X.Items[I]` where Items is a default array property
    (its project or library declaration carries `default`) -- `X[I]` is the same access. A bare `Items[I]` inside
    the class, a `with` subject and a cast receiver `T(P).Items[I]` stay silent.
  unused-guard-interface (G4.3, CheckFile): a call in statement position whose resolved target (call_edges) returns
    an interface and looks like a guard (the routine is named Lock / Guard / Acquire / Enter / Scope / Hold /
    Suspend / Disable / Batch / Begin, or the result type Guard / Lock / Scope / Auto): the interface is released
    at the end of the statement, so the guard protects nothing.
  dfm-component-unused (G4.4, CheckProject, lint-all): a non-visual component of a form file (no control,
    persistent field, collection item, menu item, grid column or image collection item, and no component that acts
    by itself, such as a look-and-feel controller or a LiveBindings link that names its control) that no form-file property links, that binds no event (neither
    it nor an object nested in it), that no code names and that no string literal names (FindComponent). A form
    another project compiles too is asked there as well; a project whose index cannot answer withholds the finding.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism); INT adds the RuleCatalog, HelpText and
  compliance rows from the lane's catalog-rows.txt. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id G4.1: an input control placed directly on the client area of a form.</summary>
  RULE_ROOT_INPUT = 'dfm-input-control-on-form-root';
  /// <summary>Rule id G4.2: `X.Items[I]` names a default array property explicitly.</summary>
  RULE_DEFAULT_PROP = 'explicit-default-property-reference';
  /// <summary>Rule id G4.3: a guard interface returned by a call in statement position is released at once.</summary>
  RULE_UNUSED_GUARD = 'unused-guard-interface';
  /// <summary>Rule id G4.4: a non-visual form-file component that nothing links, binds, names or looks up.</summary>
  RULE_DFM_UNUSED = 'dfm-component-unused';

type
  /// <summary>Checker entry points of v167 lane RC-G4; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. Every check needs the project index: without a SQLite Store it
  /// returns nil and never raises for a missing index. Findings for ids not declared in Catalog are a lane bug.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCG4Rules = class
  public
    /// <summary>Declares the four rule ids of the lane.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: explicit-default-property-reference and unused-guard-interface.</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil, FileId is 0 when the file is not in Store.</param>
    /// <returns>Findings located in the .pas; nil when none, when neither rule is enabled, or without a SQLite Store.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V167.RCG4.FileWants, DRagLint.V167.RCG4.IsSqlStore, DRagLint.V167.RCG4.TDefaultPropRun.Create, DRagLint.V167.RCG4.TDefaultPropRun.Run, DRagLint.V167.RCG4.TGuardRun.Create, DRagLint.V167.RCG4.TGuardRun.Run, TreeSitter.TTSTree.RootNode</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V167.RCG4.FileWants"/>
    /// <seealso cref="DRagLint.V167.RCG4.IsSqlStore"/>
    /// <seealso cref="DRagLint.V167.RCG4.TDefaultPropRun.Create"/>
    /// <seealso cref="DRagLint.V167.RCG4.TDefaultPropRun.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file: dfm-input-control-on-form-root.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings located in the .dfm; nil when none, when the rule is off, without a SQLite Store, when the
    /// form file is not in Store, or when the root class is not proven to descend from TCustomForm.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V167.RCG4.CheckRootInput, DRagLint.V167.RCG4.FileWants, DRagLint.V167.RCG4.IsSqlStore</para>
    /// <para>Returns: nil; CheckRootInput(ACtx)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG4.CheckRootInput"/>
    /// <seealso cref="DRagLint.V167.RCG4.FileWants"/>
    /// <seealso cref="DRagLint.V167.RCG4.IsSqlStore"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check (lint-all): dfm-component-unused over every form file of the index.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings located in the .dfm files; nil when none, when the rule is off or the Store is not SQLite.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V167.RCG4.IsSqlStore, DRagLint.V167.RCG4.TUnusedRun.Create, DRagLint.V167.RCG4.TUnusedRun.Run</para>
    /// <para>Returns: nil; R.Run</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V167.RCG4.IsSqlStore"/>
    /// <seealso cref="DRagLint.V167.RCG4.TUnusedRun.Create"/>
    /// <seealso cref="DRagLint.V167.RCG4.TUnusedRun.Run"/>
    /// <seealso cref="DRagLint.V167.RCG4.TV167RCG4Rules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.Lint.Config
  , DRagLint.Lint.RefTypeRules
  , DRagLint.Lint.SharedScope { FPFIX26-3: a form another project compiles is judged there too }
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V167.RCG4.Support
  , DRagLint.V290.ActingComponents
  , DRagLint.V312.ActsWhenLoaded
  , DRagLint.V167.DataModule { RULE_DM_COMPONENT_UNUSED }
  ;

const
  CAT_STRUCT   = 'structure';
  CAT_LIFETIME = 'resource-lifetime';
  CAT_DEAD     = 'dead-code';
  SEV_HINT     = 'hint';
  SEV_WARNING  = 'warning';
  KIND_OBJECT  = 'object';
  KIND_FIELD   = 'field';
  KIND_PROP    = 'property';
  KIND_INTF    = 'interface';
  KIND_FUNC    = 'function';
  KIND_METHOD  = 'method';
  KIND_TYPES   = 'class,record';
  REF_MEMBER   = 'member-access';
  REF_CALL     = 'call';
  PAS_EXT      = '.pas';
  BYTE_LF      = 10;
  BYTE_TAB     = 9;
  WORD_DEFAULT = 'default';
  SELF_NAME    = 'Self';
  ANC_FORM     = 'TCustomForm';
  ANC_INTF     = 'IInterface';
  N_STATEMENT  = 'statement';
  N_CALL       = 'exprCall';
  N_DOT        = 'exprDot';
  N_IDENT      = 'identifier';
  F_ENTITY     = 'entity';
  F_RHS        = 'rhs';
  RX_GUARD_ROUTINE = 'Lock|Guard|Acquire|Enter|Scope|Hold|Suspend|Disable|Batch|Begin';
  RX_GUARD_TYPE    = 'Guard|Lock|Scope|Auto';
  { G4.1 item 2: the input-control bases of the VCL and DevExpress. }
  INPUT_BASES: array[0..7] of string = ('TCustomEdit', 'TCustomComboBox', 'TCustomListBox', 'TCustomCheckBox',
    'TRadioButton', 'TCustomRadioGroup', 'TCommonCalendar', 'TcxCustomEdit');
  { G4.1 item 3 (labels are no input class): DevExpress display / container classes that derive from TcxCustomEdit. }
  NON_INPUT_BASES: array[0..3] of string = ('TcxCustomLabel', 'TcxCustomGroupBox', 'TcxCustomProgressBar', 'TcxCustomImage');
  { G4.4 item 2: objects of these bases belong to a control, a dataset, a collection, a menu, a grid view (also a
    view that sits in a view repository: its columns show because they stand in the view) or an image collection
    (its items are reached by index). [0] is asked alone by IsControl. }
  OWNED_BASES: array[0..5] of string = ('TControl', 'TField', 'TCollectionItem', 'TMenuItem', 'TcxCustomGridTableItem',
    'TcxImageCollectionItem');
  { G4.4 (FPFIX26-3): components that act by existing -- they set program-wide state or link a unit, and no property
    ever names them. TcxEditStyleController is NOT here: an edit names it in Style.StyleController. }
  ACTS_BY_EXISTING: array[0..7] of string = ('TcxCustomLookAndFeelController', 'TcxDefaultEditStyleController',
    'TcxCustomHintStyleController', 'TdxPSEngineController', 'TdxTabbedMDIManager', 'TFDPhysDriverLink',
    'TFDGUIxWaitCursor', 'TXPManifest');

{ ---------------------------------------------------------------------------
  shared
  --------------------------------------------------------------------------- }

{ True when AStore is an index this lane can query (a SQLite store). }
function IsSqlStore(const AStore: ISymbolStore): Boolean;
begin
  Result:= (AStore <> nil) and (AStore is TSQLiteSymbolStore);
end;

{ A query on AStore's connection; the caller frees it. }
function NewQuery(const AStore: ISymbolStore; const ASql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
  Result.SQL.Text  := ASql;
end;

{ The per-file frame test the other v16x lanes use: --rule names the rule, or the configuration keeps it. }
function FileWants(const ACtx: TV151FileCtx; const ARule: string): Boolean;
begin
  Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
end;

type
  { Where a finding sits: one line, Len characters from Col. }
  TSpot = record
    Path  : string;
    FileId: Int64;
    Line  : Integer;
    Col   : Integer;
    Len   : Integer;
  end;

function Spot(const APath: string; AFileId: Int64; ALine, ACol, ALength: Integer): TSpot;
begin
  Result.Path  := APath;
  Result.FileId:= AFileId;
  Result.Line  := ALine;
  Result.Col   := ACol;
  Result.Len   := ALength;
end;

function NewFinding(const ACfg: TLintConfig; const ARule, ADefaultSev: string; const ASpot: TSpot;
  const AMessage: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := ARule;
  Result.FilePath := ASpot.Path;
  Result.FileId   := ASpot.FileId;
  Result.StartLine:= ASpot.Line;
  Result.StartCol := ASpot.Col;
  Result.EndLine  := ASpot.Line;
  Result.EndCol   := ASpot.Col + ASpot.Len;
  Result.Severity := ACfg.ApplySeverity(ARule, ADefaultSev);
  Result.Message  := AMessage;
end;

{ The id of APath in AStore, 0 when the index does not hold it. }
function FileIdOf(const AStore: ISymbolStore; const APath: string): Int64;
var
  Q: TFDQuery;
begin
  Result:= 0;
  if APath = '' then Exit;
  Q:= NewQuery(AStore, 'SELECT id FROM files WHERE LOWER(path) = LOWER(:p)');
  try
    BindText(Q.ParamByName('p'), ExpandFileName(APath));
    Q.Open;
    if not Q.Eof then Result:= Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G4.1 dfm-input-control-on-form-root
  --------------------------------------------------------------------------- }

{ The first of ABases AClass is proven to descend from, '' when none (tdNo or tdUnknown for all). }
function FirstProvenBase(AWalker: TFormClassWalker; const AClass: string; const ABases: array of string;
  const AUses: TArray<string>): string;
begin
  Result:= '';
  for var B: string in ABases do
    if AWalker.Descends(AClass, B, AUses) = tdYes then Exit(B);
end;

{ True unless AClass is proven to descend from none of ABases (a tdYes or a tdUnknown answers True). }
function NotProvenNone(AWalker: TFormClassWalker; const AClass: string; const ABases: array of string;
  const AUses: TArray<string>): Boolean;
begin
  for var B: string in ABases do
    if AWalker.Descends(AClass, B, AUses) <> tdNo then Exit(True);
  Result:= False;
end;

function CheckRootInput(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  Q        : TFDQuery;
  Walker   : TFormClassWalker;
  Found    : TList<TLintFinding>;
  RootName : string;
  RootClass: string;
begin
  Result:= nil;
  var DfmId: Int64:= FileIdOf(ACtx.Store, ACtx.DfmPath);
  if DfmId = 0 then Exit;
  Q:= NewQuery(ACtx.Store, 'SELECT name, class_name FROM dfm_objects WHERE file_id = :f AND depth = 0 ORDER BY ordinal LIMIT 1');
  try
    Q.ParamByName('f').AsLargeInt:= DfmId;
    Q.Open;
    if Q.Eof then Exit;
    RootName := Q.Fields[0].AsString;
    RootClass:= Q.Fields[1].AsString;
  finally
    Q.Free;
  end;
  var UsesList: TArray<string>:= UsesOf(ACtx.Store, ACtx.FileId);
  Walker:= TFormClassWalker.Create(ACtx.Store, ACtx.LibStore);
  try
    if Walker.Descends(RootClass, ANC_FORM, UsesList) <> tdYes then Exit;
    Found:= TList<TLintFinding>.Create;
    Q:= NewQuery(ACtx.Store, 'SELECT name, class_name, start_line, start_col FROM dfm_objects WHERE file_id = :f ' +
      'AND depth = 1 AND obj_kind = :k AND parent_name = :p COLLATE NOCASE ORDER BY ordinal');
    try
      Q.ParamByName('f').AsLargeInt:= DfmId;
      BindText(Q.ParamByName('k'), KIND_OBJECT);
      BindText(Q.ParamByName('p'), RootName);
      Q.Open;
      while not Q.Eof do
      begin
        var ObjName: string:= Q.Fields[0].AsString;
        var ObjClass: string:= Q.Fields[1].AsString;
        var Base: string:= FirstProvenBase(Walker, ObjClass, INPUT_BASES, UsesList);
        if (Base <> '') and not NotProvenNone(Walker, ObjClass, NON_INPUT_BASES, UsesList) then
          Found.Add(NewFinding(ACtx.Cfg, RULE_ROOT_INPUT, SEV_HINT,
            Spot(ACtx.DfmPath, DfmId, Q.Fields[2].AsInteger, Q.Fields[3].AsInteger, Length(ObjName)),
            Format('%s: %s (an input control, %s) sits directly on the form %s -- place it in a panel or group box ' +
              'so layout, tab order and resizing are handled by one container.', [ObjName, ObjClass, Base, RootName])));
        Q.Next;
      end;
      Result:= Found.ToArray;
    finally
      Q.Free;
      Found.Free;
    end;
  finally
    Walker.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G4.2 explicit-default-property-reference
  --------------------------------------------------------------------------- }

{ True when the directive list holds the word default (nodefault is another word). }
function HasDefaultWord(const ADirectives: string): Boolean;
begin
  for var W: string in ADirectives.Split([' ', ',', ';', #9], TStringSplitOptions.ExcludeEmpty) do
    if SameText(W, WORD_DEFAULT) then Exit(True);
  Result:= False;
end;

type
  { One G4.2 run over one unit: the member-access refs of the file, checked against the source bytes. }
  TDefaultPropRun = class
  private
    FCtx      : TV151FileCtx;
    FSrc      : TBytes;
    FLineStart: TList<Integer>;
    FBySymbol : TDictionary<Int64, Boolean>;
    FByTarget : TDictionary<string, Boolean>;
    function OffsetOf(ALine, ACol: Integer): Integer;
    function NameAt(AOffset: Integer; const AName: string): Boolean;
    function BracketAfter(AOffset: Integer): Boolean;
    function ProjectDefault(ASymbolId: Int64): Boolean;
    function LibraryDefault(const ATarget: string): Boolean;
    function IsDefaultTarget(ASymbolId, ATarget: TField): Boolean;
  public
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TDefaultPropRun.Create(const ACtx: TV151FileCtx; const ASrc: TBytes);
begin
  inherited Create;
  FCtx      := ACtx;
  FSrc      := ASrc;
  FLineStart:= TList<Integer>.Create;
  FBySymbol := TDictionary<Int64, Boolean>.Create;
  FByTarget := TDictionary<string, Boolean>.Create;
  FLineStart.Add(0);
  for var I: Integer:= 0 to Length(FSrc) - 1 do
    if FSrc[I] = BYTE_LF then FLineStart.Add(I + 1);
end;

destructor TDefaultPropRun.Destroy;
begin
  FByTarget.Free;
  FBySymbol.Free;
  FLineStart.Free;
  inherited Destroy;
end;

{ Byte offset of a 1-based (line, column) of the index; -1 outside the source. }
function TDefaultPropRun.OffsetOf(ALine, ACol: Integer): Integer;
begin
  Result:= -1;
  if (ALine < 1) or (ALine > FLineStart.Count) or (ACol < 1) then Exit;
  Result:= FLineStart[ALine - 1] + ACol - 1;
  if Result >= Length(FSrc) then Result:= -1;
end;

{ True when the bytes at AOffset spell AName (ASCII, case-insensitive): the index column points at the member. }
function TDefaultPropRun.NameAt(AOffset: Integer; const AName: string): Boolean;
begin
  Result:= (AName <> '') and (AOffset >= 0) and (AOffset + Length(AName) <= Length(FSrc));
  if not Result then Exit;
  for var I: Integer:= 1 to Length(AName) do
    if UpCase(Char(FSrc[AOffset + I - 1])) <> UpCase(AName[I]) then Exit(False);
end;

{ True when the first non-blank byte at or after AOffset is '['. }
function TDefaultPropRun.BracketAfter(AOffset: Integer): Boolean;
begin
  var J: Integer:= AOffset;
  if J < 0 then Exit(False);
  while (J < Length(FSrc)) and ((FSrc[J] = Ord(' ')) or (FSrc[J] = BYTE_TAB)) do Inc(J);
  Result:= (J < Length(FSrc)) and (FSrc[J] = Ord('['));
end;

function TDefaultPropRun.ProjectDefault(ASymbolId: Int64): Boolean;
var
  Q: TFDQuery;
begin
  if FBySymbol.TryGetValue(ASymbolId, Result) then Exit;
  Result:= False;
  Q:= NewQuery(FCtx.Store, 'SELECT kind, directives FROM symbols WHERE id = :id');
  try
    Q.ParamByName('id').AsLargeInt:= ASymbolId;
    Q.Open;
    if not Q.Eof then Result:= SameText(Q.Fields[0].AsString, KIND_PROP) and HasDefaultWord(Q.Fields[1].AsString);
  finally
    Q.Free;
  end;
  FBySymbol.Add(ASymbolId, Result);
end;

{ Every library property of that qualified name is a default one (and there is at least one). }
function TDefaultPropRun.LibraryDefault(const ATarget: string): Boolean;
var
  Q: TFDQuery;
begin
  if FByTarget.TryGetValue(LowerCase(ATarget), Result) then Exit;
  Result:= False;
  if IsSqlStore(FCtx.LibStore) then
  begin
    Q:= NewQuery(FCtx.LibStore, 'SELECT directives FROM symbols WHERE qualified_name = :q COLLATE NOCASE AND kind = :k');
    try
      BindText(Q.ParamByName('q'), ATarget);
      BindText(Q.ParamByName('k'), KIND_PROP);
      Q.Open;
      Result:= not Q.Eof;
      while Result and not Q.Eof do
      begin
        Result:= HasDefaultWord(Q.Fields[0].AsString);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  FByTarget.Add(LowerCase(ATarget), Result);
end;

{ Item 2: the member is a project property or a library property declared `default`. }
function TDefaultPropRun.IsDefaultTarget(ASymbolId, ATarget: TField): Boolean;
begin
  Result:= (not ASymbolId.IsNull) and ProjectDefault(ASymbolId.AsLargeInt);
  if not Result and (ATarget.AsString <> '') then Result:= LibraryDefault(ATarget.AsString);
end;

function TDefaultPropRun.Run: TArray<TLintFinding>;
var
  Q    : TFDQuery;
  Found: TList<TLintFinding>;
begin
  Found:= TList<TLintFinding>.Create;
  Q:= NewQuery(FCtx.Store, 'SELECT name_text, receiver_text, start_line, start_col, symbol_id, external_target ' +
    'FROM refs WHERE file_id = :f AND kind = :k ORDER BY start_line, start_col');
  try
    Q.ParamByName('f').AsLargeInt:= FCtx.FileId;
    BindText(Q.ParamByName('k'), REF_MEMBER);
    Q.Open;
    while not Q.Eof do
    begin
      var Member: string:= Q.Fields[0].AsString;
      var Recv: string:= Trim(Q.Fields[1].AsString);
      var Line: Integer:= Q.Fields[2].AsInteger;
      var Off: Integer:= OffsetOf(Line, Q.Fields[3].AsInteger);
      { item 3: no receiver (bare Items[I], a with subject), Self, or a cast / call receiver -> silent;
        2.12: inherited Items[I] too, because inherited needs the name }
      var Named: Boolean:= (Recv <> '') and not MatchText(Recv, [SELF_NAME, 'inherited']) and not Recv.EndsWith(')');
      var Indexed: Boolean:= Named and NameAt(Off, Member) and BracketAfter(Off + Length(Member));
      if Indexed and IsDefaultTarget(Q.Fields[4], Q.Fields[5]) then
      begin
        var P: TTSPoint;
        P.row   := UInt32(Line - 1);
        P.column:= UInt32(Off - FLineStart[Line - 1]);
        Found.Add(NewFinding(FCtx.Cfg, RULE_DEFAULT_PROP, SEV_HINT,
          Spot(FCtx.Path, FCtx.FileId, Line, TAstParseCache.CharCol(FCtx.Path, P), Length(Member)),
          Format('%s.%s[..]: %s is the default array property -- %s[..] is the same access.',
            [Recv, Member, Member, Recv])));
      end;
      Q.Next;
    end;
    Result:= Found.ToArray;
  finally
    Q.Free;
    Found.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G4.3 unused-guard-interface
  --------------------------------------------------------------------------- }

{ The result type of a symbols.signature: the text after the parameter list's closing ')' and ':' (or after the
  leading ':' of a parameterless function), '' for a procedure. }
function ReturnTypeOf(const ASignature: string): string;
begin
  Result:= '';
  var S: string:= Trim(ASignature);
  if S = '' then Exit;
  var I: Integer:= 1;
  if S[1] = '(' then
  begin
    var Depth: Integer:= 0;
    while I <= Length(S) do
    begin
      if S[I] = '(' then Inc(Depth)
      else if S[I] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then Break;
      end;
      Inc(I);
    end;
    if I > Length(S) then Exit;
    Inc(I);
  end;
  while (I <= Length(S)) and (S[I] = ' ') do Inc(I);
  if (I > Length(S)) or (S[I] <> ':') then Exit;
  Result:= Trim(Copy(S, I + 1, MaxInt));
  var Semi: Integer:= Pos(';', Result);
  if Semi > 0 then Result:= Trim(Copy(Result, 1, Semi - 1));
end;

{ The callee's name token when the statement is a bare call (`F(x);`, `F;`, `O.M(x);`, `O.M;`), else a null node. }
function StatementCallee(const AStmt: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var Only: TTSNode:= Default(TTSNode);
  var Named: Integer:= 0;
  for var I: Integer:= 0 to AStmt.NamedChildCount - 1 do
  begin
    var C: TTSNode:= AStmt.NamedChild(I);
    if C.IsExtra then Continue;
    Inc(Named);
    Only:= C;
  end;
  if Named <> 1 then Exit;
  var N: TTSNode:= Only;
  if N.NodeType = N_CALL then N:= N.ChildByField(F_ENTITY);
  if N.IsNull then Exit;
  if N.NodeType = N_DOT then N:= N.ChildByField(F_RHS);
  if (not N.IsNull) and (N.NodeType = N_IDENT) then Result:= N;
end;

type
  { One resolved target of a call ref. }
  TCallTarget = record
    Kind     : string;
    Name     : string;
    Signature: string;
  end;

  { One G4.3 run over one unit. }
  TGuardRun = class
  private
    FCtx    : TV151FileCtx;
    FSrc    : TBytes;
    FRoot   : TTSNode;
    FReader : TExprTypeReader;
    FTargets: TObjectDictionary<string, TList<TCallTarget>>;
    FIntf   : TDictionary<string, Boolean>;
    procedure LoadTargets;
    function HasSymbol(const AStore: ISymbolStore; const ALeaf, AKinds: string): Boolean;
    function IsInterfaceType(const AType: string): Boolean;
    function IsGuard(const ATarget: TCallTarget; out AType: string): Boolean;
  public
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TGuardRun.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FCtx    := ACtx;
  FSrc    := ASrc;
  FRoot   := ARoot;
  FReader := TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, ASrc);
  FTargets:= TObjectDictionary<string, TList<TCallTarget>>.Create([doOwnsValues]);
  FIntf   := TDictionary<string, Boolean>.Create;
end;

destructor TGuardRun.Destroy;
begin
  FIntf.Free;
  FTargets.Free;
  FReader.Free;
  inherited Destroy;
end;

{ Every call ref of the file with its call_edges targets, keyed 'line:col' of the callee token. }
procedure TGuardRun.LoadTargets;
var
  Q   : TFDQuery;
  List: TList<TCallTarget>;
begin
  Q:= NewQuery(FCtx.Store, 'SELECT r.start_line, r.start_col, s.kind, s.name, s.signature FROM refs r ' +
    'JOIN call_edges e ON e.ref_id = r.id JOIN symbols s ON s.id = e.target_symbol_id ' +
    'WHERE r.file_id = :f AND r.kind = :k');
  try
    Q.ParamByName('f').AsLargeInt:= FCtx.FileId;
    BindText(Q.ParamByName('k'), REF_CALL);
    Q.Open;
    while not Q.Eof do
    begin
      var Key: string:= Q.Fields[0].AsString + ':' + Q.Fields[1].AsString;
      if not FTargets.TryGetValue(Key, List) then
      begin
        List:= TList<TCallTarget>.Create;
        FTargets.Add(Key, List);
      end;
      var T: TCallTarget;
      T.Kind     := Q.Fields[2].AsString;
      T.Name     := Q.Fields[3].AsString;
      T.Signature:= Q.Fields[4].AsString;
      List.Add(T);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ True when AStore declares a symbol named ALeaf of one of AKinds (comma-separated). 2.9: of the project those that this file can
  see; when it sees none, all of them (the type can come from the header of a called routine). }
function TGuardRun.HasSymbol(const AStore: ISymbolStore; const ALeaf, AKinds: string): Boolean;
begin
  Result:= False;
  if AStore = nil then Exit;
  var Named: TArray<TSymbol>:= AStore.FindSymbolsByNameAnyCase(ALeaf);
  var InSight: TArray<TSymbol>:= InReach(AStore, if AStore = FCtx.Store then FCtx.FileId else 0, Named);
  if InSight = nil then InSight:= Named;
  for var S: TSymbol in InSight do
    if MatchText(S.Kind.ToText, AKinds.Split([','])) then Exit(True);
end;

{ Item 2: an interface by name in the project or the library; else proven to descend from IInterface while no
  class or record of that name exists (a class implementing IInterface is an object reference, no guard). }
function TGuardRun.IsInterfaceType(const AType: string): Boolean;
begin
  var Key: string:= LowerCase(AType);
  if FIntf.TryGetValue(Key, Result) then Exit;
  var Leaf: string:= CmpLeaf(AType);
  Result:= HasSymbol(FCtx.Store, Leaf, KIND_INTF) or HasSymbol(FCtx.LibStore, Leaf, KIND_INTF);
  if not Result and (FReader.Descends(Leaf, ANC_INTF) = tdYes) then
    Result:= not HasSymbol(FCtx.Store, Leaf, KIND_TYPES) and not HasSymbol(FCtx.LibStore, Leaf, KIND_TYPES);
  FIntf.Add(Key, Result);
end;

function TGuardRun.IsGuard(const ATarget: TCallTarget; out AType: string): Boolean;
begin
  Result:= False;
  AType := '';
  if not (SameText(ATarget.Kind, KIND_FUNC) or SameText(ATarget.Kind, KIND_METHOD)) then Exit;
  AType:= ReturnTypeOf(ATarget.Signature);
  if AType = '' then Exit;
  if not (TRegEx.IsMatch(ATarget.Name, RX_GUARD_ROUTINE, [roIgnoreCase])
    or TRegEx.IsMatch(CmpLeaf(AType), RX_GUARD_TYPE, [roIgnoreCase])) then Exit;
  Result:= IsInterfaceType(AType);
end;

function TGuardRun.Run: TArray<TLintFinding>;
var
  Stmts: TList<TTSNode>;
  Found: TList<TLintFinding>;
  Hits : TList<TCallTarget>;
begin
  Result:= nil;
  Stmts:= TList<TTSNode>.Create;
  Found:= TList<TLintFinding>.Create;
  try
    CmpCollect(FRoot, N_STATEMENT, Stmts);
    var Loaded: Boolean:= False;
    for var S: TTSNode in Stmts do
    begin
      var Leaf: TTSNode:= StatementCallee(S);
      if Leaf.IsNull then Continue;
      if not Loaded then
      begin
        LoadTargets;
        Loaded:= True;
      end;
      var Line: Integer:= Integer(Leaf.StartPoint.row) + 1;
      if not FTargets.TryGetValue(IntToStr(Line) + ':' + IntToStr(Integer(Leaf.StartPoint.column) + 1), Hits) then Continue;
      { every resolved target must be a guard (an ambiguous edge to a non-guard keeps the call silent) }
      var RetType: string:= '';
      var AllGuards: Boolean:= Hits.Count > 0;
      for var T: TCallTarget in Hits do
        if not IsGuard(T, RetType) then AllGuards:= False;
      if not AllGuards then Continue;
      var Callee: string:= CmpText(FSrc, Leaf);
      Found.Add(NewFinding(FCtx.Cfg, RULE_UNUSED_GUARD, SEV_WARNING,
        Spot(FCtx.Path, FCtx.FileId, Line, TAstParseCache.CharCol(FCtx.Path, Leaf.StartPoint), Length(Callee)),
        Format('%s returns the guard interface %s and the statement drops it: the interface is released at once, so ' +
          'the guard protects nothing after this line -- keep it in a local (Guard := %s(..)) while the protection ' +
          'must last.', [Callee, RetType, Callee])));
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Stmts.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G4.4 dfm-component-unused
  --------------------------------------------------------------------------- }

type
  { One dfm_objects row. }
  TFormObject = record
    Ordinal : Integer;
    SymbolId: Int64;
    Name    : string;
    ClsName : string;
    Kind    : string;
    Depth   : Integer;
    Line    : Integer;
    Col     : Integer;
  end;

  { One G4.4 run over the project index; the F* form fields hold the form file being checked. }
  TUnusedRun = class
  private
    FCtx      : TV151ProjectCtx;
    FWalker   : TFormClassWalker;
    FLoads    : TLoadedComponents;
    FQualified: TDictionary<string, Boolean>;
    FLiterals : TDictionary<string, Boolean>;
    FUses     : TArray<string>;
    FRootClass: string;
    FObjs     : TList<TFormObject>;
    FEvents   : TDictionary<Integer, Boolean>;
    FValues   : TDictionary<string, Boolean>;
    FActing   : TDictionary<string, Boolean>;  { class + '|' + base: may descend from it, as this form sees the class }
    FOwned    : TDictionary<string, TDescent>;
    FControl  : TDictionary<string, Boolean>;
    FFileId   : Int64;   { its row in files }
    FLoaded   : string;  { the form file the F* form fields hold }
    FShared   : TSharedScope;
    FSiblings : TObjectDictionary<Pointer, TUnusedRun>;
    FDataSaid : TDictionary<string, Boolean>;  { what datamodule-component-unused reports; nil until it is asked for }
    procedure LoadProjectNames;
    function UsedInSibling(const ASibling: ISymbolStore; const APath, AName: string): Boolean;
    function UsedByOtherProject(const APath: string; const AObj: TFormObject): Boolean;
    procedure LoadNames(const ASql: string; ASuffixOnly: Boolean; ATarget: TDictionary<string, Boolean>);
    procedure LoadForm(AFileId: Int64; const APath: string);
    function OwnedClass(const AClass: string): TDescent;
    function IsControl(const AClass: string): Boolean;
    function DataRuleSaysIt(AFileId: Int64; const AName: string): Boolean;
    function CodeNames(const AObj: TFormObject): Boolean;
    function ActsAlone(const AObj: TFormObject): Boolean;
    function UsedHere(AIndex: Integer): Boolean;
    function SubtreeUsed(AIndex: Integer): Boolean;
    procedure CheckForm(AFileId: Int64; const APath: string; AOut: TList<TLintFinding>);
  public
    constructor Create(const ACtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ The text after the last '.', lower case ('dmData.qryShared' -> 'qryshared'). }
function LowSuffix(const AValue: string): string;
begin
  Result:= LowerCase(Copy(AValue, LastDelimiter('.', AValue) + 1, MaxInt));
end;

constructor TUnusedRun.Create(const ACtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx      := ACtx;
  FWalker   := TFormClassWalker.Create(ACtx.Store, ACtx.LibStore);
  FLoads    := TLoadedComponents.Create(ACtx.Store, ACtx.LibStore);
  FQualified:= TDictionary<string, Boolean>.Create;
  FLiterals := TDictionary<string, Boolean>.Create;
  FObjs     := TList<TFormObject>.Create;
  FEvents   := TDictionary<Integer, Boolean>.Create;
  FValues   := TDictionary<string, Boolean>.Create;
  FActing   := TDictionary<string, Boolean>.Create;
  FOwned    := TDictionary<string, TDescent>.Create;
  FControl  := TDictionary<string, Boolean>.Create;
  FShared   := TSharedScope.Create(ACtx.Store, ACtx.SiblingStore, ACtx.SiblingNames);
  FSiblings := TObjectDictionary<Pointer, TUnusedRun>.Create([doOwnsValues]);
end;

destructor TUnusedRun.Destroy;
begin
  FDataSaid.Free;
  FSiblings.Free;
  FShared.Free;
  FControl.Free;
  FOwned.Free;
  FActing.Free;
  FValues.Free;
  FEvents.Free;
  FObjs.Free;
  FLiterals.Free;
  FQualified.Free;
  FLoads.Free;
  FWalker.Free;
  inherited Destroy;
end;

{ Fills ATarget with the lower-case first column of ASql (its suffix after the last '.' when ASuffixOnly). }
procedure TUnusedRun.LoadNames(const ASql: string; ASuffixOnly: Boolean; ATarget: TDictionary<string, Boolean>);
var
  Q: TFDQuery;
begin
  Q:= NewQuery(FCtx.Store, ASql);
  try
    Q.Open;
    while not Q.Eof do
    begin
      var V: string:= if ASuffixOnly then LowSuffix(Q.Fields[0].AsString) else LowerCase(Q.Fields[0].AsString);
      if V <> '' then ATarget.AddOrSetValue(V, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Reads one form file: its objects in stream order, the objects that bind an event (item 2 (2): On<X>, also a
  nested Properties.On<X>), every property value whole and as its suffix after the last '.' (item 2 (1)), and the
  uses clause of the form unit (the class walker resolves the object classes against it). }
procedure TUnusedRun.LoadForm(AFileId: Int64; const APath: string);
var
  Q: TFDQuery;
begin
  FLoaded:= APath;
  FFileId:= AFileId;
  FObjs.Clear;
  FEvents.Clear;
  FValues.Clear;
  FActing.Clear;
  FOwned.Clear;
  FControl.Clear;
  Q:= NewQuery(FCtx.Store, 'SELECT ordinal, symbol_id, name, class_name, obj_kind, depth, start_line, start_col ' +
    'FROM dfm_objects WHERE file_id = :f ORDER BY ordinal');
  try
    Q.ParamByName('f').AsLargeInt:= AFileId;
    Q.Open;
    while not Q.Eof do
    begin
      var O: TFormObject;
      O.Ordinal := Q.Fields[0].AsInteger;
      O.SymbolId:= if Q.Fields[1].IsNull then 0 else Q.Fields[1].AsLargeInt;
      O.Name    := Q.Fields[2].AsString;
      O.ClsName := Q.Fields[3].AsString;
      O.Kind    := Q.Fields[4].AsString;
      O.Depth   := Q.Fields[5].AsInteger;
      O.Line    := Q.Fields[6].AsInteger;
      O.Col     := Q.Fields[7].AsInteger;
      FObjs.Add(O);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  if (FObjs.Count < 2) or (FObjs[0].Depth <> 0) then Exit;
  FRootClass:= FObjs[0].ClsName;
  FUses:= UsesOf(FCtx.Store, FileIdOf(FCtx.Store, ChangeFileExt(APath, PAS_EXT)));
  Q:= NewQuery(FCtx.Store, 'SELECT DISTINCT object_ordinal FROM dfm_properties WHERE file_id = :f ' +
    'AND (name LIKE ''On%'' OR name LIKE ''%.On%'')');
  try
    Q.ParamByName('f').AsLargeInt:= AFileId;
    Q.Open;
    while not Q.Eof do
    begin
      FEvents.AddOrSetValue(Q.Fields[0].AsInteger, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  Q:= NewQuery(FCtx.Store, 'SELECT value_text FROM dfm_properties WHERE file_id = :f AND value_text <> ''''');
  try
    Q.ParamByName('f').AsLargeInt:= AFileId;
    Q.Open;
    while not Q.Eof do
    begin
      FValues.AddOrSetValue(LowerCase(Q.Fields[0].AsString), True);
      FValues.AddOrSetValue(LowSuffix(Q.Fields[0].AsString), True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ tdYes = a part of its owner (OWNED_BASES) or a component that acts by existing (ACTS_BY_EXISTING); tdNo = proven
  none of them; tdUnknown = not proven. Resolved as the current form unit (FUses) sees the class; the cache is per form. }
function TUnusedRun.OwnedClass(const AClass: string): TDescent;

  { Folds the bases of one list into Result; True once a base is proven. }
  function AnyOf(const ABases: array of string; var AAnswer: TDescent): Boolean;
  begin
    for var B: string in ABases do
    begin
      var D: TDescent:= FWalker.Descends(AClass, B, FUses);
      if D <> tdNo then AAnswer:= D;
      if D = tdYes then Exit(True);
    end;
    Result:= False;
  end;

begin
  if FOwned.TryGetValue(LowerCase(AClass), Result) then Exit;
  Result:= tdNo;
  if not AnyOf(OWNED_BASES, Result) then AnyOf(ACTS_BY_EXISTING, Result);
  FOwned.Add(LowerCase(AClass), Result);
end;
{ Proven to be a control (OWNED_BASES[0], TControl) as the current form unit sees the class. }
function TUnusedRun.IsControl(const AClass: string): Boolean;
begin
  if FControl.TryGetValue(LowerCase(AClass), Result) then Exit;
  Result:= FWalker.Descends(AClass, OWNED_BASES[0], FUses) = tdYes;
  FControl.Add(LowerCase(AClass), Result);
end;

{ Item 2 (3): code names the object -- a ref to its form-class field (or to the component symbol), or an
  unresolved ref of that name anywhere in the project (`with DM do qryX.Open`). }
function TUnusedRun.CodeNames(const AObj: TFormObject): Boolean;
var
  Q: TFDQuery;
begin
  Q:= NewQuery(FCtx.Store, 'SELECT 1 FROM symbols c JOIN symbols s ON s.parent_id = c.id JOIN refs r ON r.symbol_id = s.id ' +
    'WHERE c.name = :c COLLATE NOCASE AND s.name = :n COLLATE NOCASE AND s.kind = :k ' +
    'UNION ALL SELECT 1 FROM refs WHERE symbol_id = :sid ' +
    'UNION ALL SELECT 1 FROM refs WHERE name_text = :n2 COLLATE NOCASE AND symbol_id IS NULL LIMIT 1');
  try
    BindText(Q.ParamByName('c'), FRootClass);
    BindText(Q.ParamByName('n'), AObj.Name);
    BindText(Q.ParamByName('k'), KIND_FIELD);
    Q.ParamByName('sid').AsLargeInt:= AObj.SymbolId;
    BindText(Q.ParamByName('n2'), AObj.Name);
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

{ 2.9: the object works without being named, see DRagLint.V290.ActingComponents. 2.11: so does one that names a control of
  its form (TreeView = ContactsTreeView): it works on that control. }
function TUnusedRun.ActsAlone(const AObj: TFormObject): Boolean;
var
  Q: TFDQuery;
begin
  var Values: TArray<string>:= nil;
  Q:= NewQuery(FCtx.Store, 'SELECT name || ''='' || value_text FROM dfm_properties WHERE file_id = :f AND object_ordinal = :o ' +
    'AND value_kind IN (''ident'', ''integer'')');
  try
    Q.ParamByName('f').AsLargeInt:= FFileId;
    Q.ParamByName('o').AsInteger := AObj.Ordinal;
    Q.Open;
    while not Q.Eof do
    begin
      Values:= Values + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for var V: string in Values do
    for var O: TFormObject in FObjs do
      if (O.Depth > 0) and V.EndsWith('=' + O.Name, True) and IsControl(O.ClsName) then Exit(True);
  var MayDescend: TMayDescend:= function(const ABase: string): Boolean
    begin
      var Key: string:= LowerCase(AObj.ClsName + '|' + ABase);
      if FActing.TryGetValue(Key, Result) then Exit;
      Result:= FWalker.Descends(AObj.ClsName, ABase, FUses) <> tdNo;
      FActing.Add(Key, Result);
    end;
  Result:= ActsByItself(AObj.ClsName, Values, MayDescend)
    or (not IsKnownActing(MayDescend) and FLoads.Acts(AObj.ClsName, FUses)); { 2.12 }
end;

{ Item 2 (1)-(4) for one object: a form-file property links it (this file, or qualified from another form file),
  it binds an event, a string literal names it, code names it, or it works by itself. }
function TUnusedRun.UsedHere(AIndex: Integer): Boolean;
begin
  var O: TFormObject:= FObjs[AIndex];
  var Low: string:= LowerCase(O.Name);
  Result:= FValues.ContainsKey(Low) or FQualified.ContainsKey(Low) or FLiterals.ContainsKey(Low)
    or FEvents.ContainsKey(O.Ordinal) or CodeNames(O);
  if not Result then Result:= ActsAlone(O);
end;

{ The object or an object nested in it is used: a used style keeps its repository, a used action its list. }
function TUnusedRun.SubtreeUsed(AIndex: Integer): Boolean;
begin
  var Depth: Integer:= FObjs[AIndex].Depth;
  var J: Integer:= AIndex;
  while (J < FObjs.Count) and ((J = AIndex) or (FObjs[J].Depth > Depth)) do
  begin
    if UsedHere(J) then Exit(True);
    Inc(J);
  end;
  Result:= False;
end;

{ FPFIX26-3: True when ASibling compiles form file APath and uses its object AName. The same tests as here, over the
  sibling's own form files and code; a sibling that indexed no such form file or object does not use it. }
function TUnusedRun.UsedInSibling(const ASibling: ISymbolStore; const APath, AName: string): Boolean;
var
  Run: TUnusedRun;
begin
  Result:= False;
  if not IsSqlStore(ASibling) then Exit;
  if not FSiblings.TryGetValue(Pointer(ASibling), Run) then
  begin
    var Ctx: TV151ProjectCtx:= FCtx;
    Ctx.Store:= ASibling;
    Run:= TUnusedRun.Create(Ctx);
    FSiblings.Add(Pointer(ASibling), Run);
    Run.LoadProjectNames;
  end;
  if not SameText(Run.FLoaded, APath) then Run.LoadForm(FileIdOf(ASibling, APath), APath);
  for var I: Integer:= 1 to Run.FObjs.Count - 1 do
    if SameText(Run.FObjs[I].Name, AName) then Exit(Run.SubtreeUsed(I));
end;

{ True when another project that compiles the form uses the object, or when such a project cannot be asked (no
  index, or a stale one): then nothing is proven and the site is noted as undecided. }
function TUnusedRun.UsedByOtherProject(const APath: string; const AObj: TFormObject): Boolean;
begin
  var Projects: string;
  var Verdict: TSharedVerdict:= FShared.Judge(ChangeFileExt(APath, PAS_EXT),
    function(const ASibling: ISymbolStore): Boolean
    begin
      Result:= UsedInSibling(ASibling, APath, AObj.Name);
    end, Projects);
  if Verdict = svUndecided then NoteUndecidedSite(APath, AObj.Line, RULE_DFM_UNUSED, FShared.Blocker);
  Result:= Verdict in [svUsedElsewhere, svUndecided];
end;

{ datamodule-component-unused reports this component of a data module. Not every one: it takes each use of the same name in
  the program for a use, where this rule asks whose name it is. }
function TUnusedRun.DataRuleSaysIt(AFileId: Int64; const AName: string): Boolean;
begin
  if FDataSaid = nil then
  begin
    FDataSaid:= TDictionary<string, Boolean>.Create;
    TV167DataModuleRules.AddUnused(FCtx, FDataSaid);
  end;
  Result:= FDataSaid.ContainsKey(TV167DataModuleRules.UnusedKey(AFileId, AName));
end;

procedure TUnusedRun.CheckForm(AFileId: Int64; const APath: string; AOut: TList<TLintFinding>);
var
  Chain: TList<Integer>;
begin
  LoadForm(AFileId, APath);
  if (FObjs.Count < 2) or (FObjs[0].Depth <> 0) then Exit;
  { 2.11: the code of a C++ form is not read, so "named by no code" is not known }
  if not FileExists(ChangeFileExt(APath, '.pas')) then Exit;
  { InControl[I]: an object between I and the root is a control -- I is a part of that control (a grid view,
    column or level, a layout item, a ribbon tab) and belongs to the control's domain, like the control itself }
  var InControl: TArray<Boolean>;
  SetLength(InControl, FObjs.Count);
  Chain:= TList<Integer>.Create;
  try
    Chain.Add(0);
    for var I: Integer:= 1 to FObjs.Count - 1 do
    begin
      var O: TFormObject:= FObjs[I];
      while (Chain.Count > 1) and (FObjs[Chain.Last].Depth >= O.Depth) do Chain.Delete(Chain.Count - 1);
      var Parent: Integer:= Chain.Last;
      InControl[I]:= (Parent > 0) and (InControl[Parent] or IsControl(FObjs[Parent].ClsName));
      Chain.Add(I);
      if not SameText(O.Kind, KIND_OBJECT) or InControl[I] or (OwnedClass(O.ClsName) <> tdNo) or SubtreeUsed(I) then
        Continue;
      if UsedByOtherProject(APath, O) or DataRuleSaysIt(AFileId, O.Name) then Continue;
      AOut.Add(NewFinding(FCtx.Cfg, RULE_DFM_UNUSED, SEV_HINT, Spot(APath, AFileId, O.Line, O.Col, Length(O.Name)),
        Format('%s: %s is not linked by any form-file property, binds no event, is named by no code and looked up ' +
          'by no string (FindComponent) -- remove it from %s or wire it up.', [O.Name, O.ClsName, FObjs[0].Name])));
    end;
  finally
    Chain.Free;
  end;
end;

{ item 2 (1), qualified link from another form file (DataSet = dmData.qryShared); (4) Pascal string literals }
procedure TUnusedRun.LoadProjectNames;
begin
  LoadNames('SELECT DISTINCT value_text FROM dfm_properties WHERE value_text LIKE ''%.%'' AND value_kind = ''ident''',  // dl:ok sql-like-leading-wildcard@1f12 -- REVIEWED 2026-12-24 FPFIX26-3: one whole-table read per project run
    True, FQualified);
  LoadNames('SELECT DISTINCT text FROM string_literals WHERE source = ''pas'' AND kind NOT IN (''comment'', ''doc'') ' +
    'AND LENGTH(text) BETWEEN 1 AND 128', False, FLiterals);
end;

function TUnusedRun.Run: TArray<TLintFinding>;
var
  Q    : TFDQuery;
  Found: TList<TLintFinding>;
  Forms: TList<TPair<Int64, string>>;
begin
  LoadProjectNames;
  Found:= TList<TLintFinding>.Create;
  Forms:= TList<TPair<Int64, string>>.Create;
  try
    Q:= NewQuery(FCtx.Store, 'SELECT f.id, f.path FROM files f WHERE EXISTS (SELECT 1 FROM dfm_objects o ' +
      'WHERE o.file_id = f.id) ORDER BY f.path');
    try
      Q.Open;
      while not Q.Eof do
      begin
        Forms.Add(TPair<Int64, string>.Create(Q.Fields[0].AsLargeInt, Q.Fields[1].AsString));
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    for var F: TPair<Int64, string> in Forms do CheckForm(F.Key, F.Value, Found);
    Result:= Found.ToArray;
  finally
    Forms.Free;
    Found.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  entry points
  --------------------------------------------------------------------------- }

class procedure TV167RCG4Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ROOT_INPUT, CAT_STRUCT, SEV_HINT,
    'An input control (edit, memo, combo box, list box, check box, radio button, date picker, DevExpress editor) sits ' +
    'directly on a form instead of a panel or group box', False));
  ADecls.Add(V151Rule(RULE_DEFAULT_PROP, CAT_STRUCT, SEV_HINT,
    'X.Items[I] names a default array property explicitly -- X[I] is the same access', False)); { OFF since 2.12, profile style }
  ADecls.Add(V151Rule(RULE_UNUSED_GUARD, CAT_LIFETIME, SEV_WARNING,
    'A routine that returns a lock / guard interface is called as a statement -- the interface is released at once ' +
    'and the guard protects nothing (CWE-667)', False));
  ADecls.Add(V151Rule(RULE_DFM_UNUSED, CAT_DEAD, SEV_HINT,
    'Non-visual form-file component that no form-file property links, that binds no event, that no code names and ' +
    'that no string looks up (FindComponent); lint-all only', True));
end;

class function TV167RCG4Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not IsSqlStore(ACtx.Store) or (ACtx.FileId = 0) then Exit;
  var WantDefault: Boolean:= FileWants(ACtx, RULE_DEFAULT_PROP);
  var WantGuard: Boolean:= FileWants(ACtx, RULE_UNUSED_GUARD);
  if not (WantDefault or WantGuard) then Exit;
  var Parsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (Parsed.Tree = nil) or (Parsed.Src = nil) then Exit;
  if WantDefault then
  begin
    var R: TDefaultPropRun:= TDefaultPropRun.Create(ACtx, Parsed.Src);
    try
      Result:= Result + R.Run;
    finally
      R.Free;
    end;
  end;
  if WantGuard then
  begin
    var G: TGuardRun:= TGuardRun.Create(ACtx, Parsed.Src, Parsed.Tree.RootNode);
    try
      Result:= Result + G.Run;
    finally
      G.Free;
    end;
  end;
end;

class function TV167RCG4Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not IsSqlStore(ACtx.Store) or (ACtx.DfmPath = '') or not FileWants(ACtx, RULE_ROOT_INPUT) then Exit;
  Result:= CheckRootInput(ACtx);
end;

class function TV167RCG4Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@e281 -- REVIEWED 2026-12-05 v167 RC-G4: fixed TV151 frame hook signature; the lane has no raw-byte check
begin
  Result:= nil;
end;

class function TV167RCG4Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not IsSqlStore(ACtx.Store) or not ACtx.Wants(RULE_DFM_UNUSED) then Exit;
  var R: TUnusedRun:= TUnusedRun.Create(ACtx);
  try
    Result:= R.Run;
  finally
    R.Free;
  end;
end;

end.
