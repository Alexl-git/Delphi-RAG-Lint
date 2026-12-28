unit DRagLint.Query.UsageScope;

{ Find Usages scope (1.52 lane FUSCOPE, owner N3 2026-11-17) -- the ONE place the
  four scopes are named, parsed, bound and turned into a database set, so the CLI
  verb, the LSP and the MCP tool cannot disagree on what a scope means.

  THE FOUR SCOPES (same words on every surface; the IDE captions are in brackets):
    symbol     [This symbol] -- the declaration the cursor (or a qualified name) is
                                BOUND to, in this project's index. The default.
    project    [Project]     -- every object of that NAME in this project's index
                                (the pre-1.52 answer: kind-blind, unbound rows too).
    group      [Group]       -- the name in every index of the project group.
    everywhere [Everywhere]  -- the name in every index the manifest knows.

  Symbol ids are per database, so only 'symbol' is bound; the three wider scopes
  match by name. }

interface

uses
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>The scope of one Find Usages question.</summary>
  /// <remarks>
  /// usSymbol = the bound declaration in this project (default);
  /// usProject = the name in this project; usGroup = the name in the project
  /// group; usEverywhere = the name in every indexed database.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Server.pas) ?, DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas) ?, DRagLint.LSP.Server.TLSPServer.ExtraScopeStores (DRagLint.LSP.Server.pas) ?, DRagLint.Query.UsageScope.TryParseUsageScope (DRagLint.Query.UsageScope.pas), DRagLint.Query.UsageScope.UsageScopeChoices (DRagLint.Query.UsageScope.pas) (+7 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsageScope = (usSymbol, usProject, usGroup, usEverywhere);

  /// <summary>What a Find Usages question is bound to in ONE store.</summary>
  /// <remarks>
  /// Bound = False means nothing was bound: the caller answers by name
  /// (scope project) and says so. When Bound, either HasDecl (Decl is a
  /// declaration of that store) or QName is a library target the store records
  /// as refs.external_target (no declaration in a project index).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Query.UsageScope.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.Query.CallView.BindingAt (DRagLint.Query.CallView.pas), [drag-lint]DRagLint.Query.CallView.BindingOf (DRagLint.Query.CallView.pas), [drag-lint]DRagLint.Query.UsageScope.BindUsageAt (DRagLint.Query.UsageScope.pas), [drag-lint]DRagLint.Query.UsageScope.BoundUsageRefs (DRagLint.Query.UsageScope.pas) ?, [drag-lint]DRagLint.Query.UsageScope.DeclBinding (DRagLint.Query.UsageScope.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Query.CallView, [drag-lint]DRagLint.Query.UsageScope</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsageBinding = record
    /// <summary>The bare identifier asked about, e.g. 'Run'.</summary>
    Ident: string;
    /// <summary>True when a declaration or an external target was bound.</summary>
    Bound: Boolean;
    /// <summary>True when Decl holds the bound declaration.</summary>
    HasDecl: Boolean;
    /// <summary>The bound declaration (valid only when HasDecl).</summary>
    Decl: TSymbol;
    /// <summary>The bound qualified name: Decl.QualifiedName, or the external
    /// target; '' when not Bound.</summary>
    QName: string;
  end;

const
  /// <summary>The scope words, as every surface spells them.</summary>
  USAGE_SCOPE_NAMES: array[TUsageScope] of string = ('symbol', 'project', 'group', 'everywhere');
  /// <summary>The IDE captions of the four scopes (submenu and panel combo).</summary>
  USAGE_SCOPE_CAPTIONS: array[TUsageScope] of string = ('This symbol', 'Project', 'Group', 'Everywhere');
  /// <summary>The scope a question gets when none is named.</summary>
  USAGE_SCOPE_DEFAULT = usSymbol;
  /// <summary>The note of a bare name asked in scope symbol (answered as scope project);
  /// one text for the CLI, the LSP and the MCP tool, so their documents agree.</summary>
  USAGE_NOTE_BARE_NAME = 'a bare name binds no symbol; answered scope project (a qualified name or a position binds one)';

/// <summary>Parses a scope word.</summary>
/// <param name="AText">'symbol' | 'project' | 'group' | 'everywhere', case-insensitive;
/// the IDE captions ('This symbol', ...) are accepted too.</param>
/// <param name="AScope">Receives the scope on True; USAGE_SCOPE_DEFAULT otherwise.</param>
/// <returns>True when AText names a scope. '' is not a scope (False).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.ApplyUsageSettings (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: AScope (out)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryParseUsageScope(const AText: string; out AScope: TUsageScope): Boolean;

/// <summary>The scope words joined for a message: 'symbol|project|group|everywhere'.</summary>
/// <returns>The four words, '|'-separated, in enum order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.ApplyUsageSettings (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UsageScopeChoices: string;

/// <summary>Binds the identifier at a source position to what the resolver bound
/// it to in AStore.</summary>
/// <param name="AStore">The project's store; must not be nil.</param>
/// <param name="AFile">The source file, absolute.</param>
/// <param name="AIdent">The identifier at the position (bare).</param>
/// <param name="ALine1">1-based line.</param>
/// <param name="ACol1">1-based column; 0 or less = any reference of AIdent on the line.</param>
/// <returns>The binding. A reference at the position wins: bound to its
/// refs.symbol_id declaration, else to its external target. With no reference
/// there, a declaration of AIdent in AFile whose declaration, forward or
/// implementation header line is ALine1 is bound. Otherwise Bound = False.</returns>
/// <remarks>
/// Uses the index's own binding (refs.symbol_id), the same one the
/// symbol-scope filter reads, so the cursor's symbol and its usage set agree.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas), DRagLint.Query.CallView.BindingAt (DRagLint.Query.CallView.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameAnyCase, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Query.UsageScope.DeclBinding, System.SysUtils.SameText/2</para>
/// <para>Returns: Default(TUsageBinding); DeclBinding(AIdent, D)</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 30 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameAnyCase"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
/// <seealso cref="DRagLint.Query.UsageScope.DeclBinding"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BindUsageAt(const AStore: ISymbolStore; const AFile, AIdent: string; ALine1, ACol1: Integer): TUsageBinding;

/// <summary>The identifier at a 1-based position of a source file (a position
/// with no name: `usages --in F --line L --col C`, the MCP find_usages tool).</summary>
/// <param name="AFile">The source file.</param>
/// <param name="ALine1">1-based line.</param>
/// <param name="ACol1">1-based column; 0 or less = the first identifier on the line.</param>
/// <returns>The identifier, or '' when the file, line or column has none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas), DRagLint.Query.GroupCallers.TGroupAsker.ReadPlace (DRagLint.Query.GroupCallers.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1, DRagLint.Resolver.TypeAt.TTypeAtResolver.ExtractTokenAt, System.SysUtils.CharInSet/2</para>
/// <para>Returns: ''; TTypeAtResolver.ExtractTokenAt(Text, Col, PrecedingDot, Lhs)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
/// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.ExtractTokenAt"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IdentifierAtFilePosition(const AFile: string; ALine1, ACol1: Integer): string;

/// <summary>The usage rows of a binding: the refs the resolver bound to it.</summary>
/// <param name="AStore">The store the binding was made in.</param>
/// <param name="ABinding">A Bound binding.</param>
/// <param name="ADecls">Receives the declaration rows to report: [Decl] or empty.</param>
/// <returns>DRagLint.Query.Callers.UsageRefsForName over the bound name and
/// declaration -- unbound and other same-named rows are left out.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas), DRagLint.Query.CallView.AddForeignCallers (DRagLint.Query.CallView.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Query.Callers.UsageRefsForName, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: nil; UsageRefsForName(AStore, QName, ADecls)</para>
/// <para>Mutates: ADecls (out)</para>
/// <seealso cref="DRagLint.Query.Callers.UsageRefsForName"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BoundUsageRefs(const AStore: ISymbolStore; const ABinding: TUsageBinding;
  out ADecls: TArray<TSymbol>): TArray<TReference>;

/// <summary>The databases a scope reads.</summary>
/// <param name="AScope">The effective scope.</param>
/// <param name="AProjectDbs">The project's own databases (the --db list or the
/// database --in resolved); they come first, in order.</param>
/// <param name="AGroupFile">A .groupproj; read for usGroup only. '' = no group file.</param>
/// <param name="APlatform">The platform for usEverywhere ('' = the manifest default).</param>
/// <param name="ANote">Receives a one-line note when the set is narrower than
/// asked (no group file, manifest unreadable, a project of the group without an index: its name and
/// the command that builds it); '' otherwise.</param>
/// <returns>usSymbol / usProject: AProjectDbs WithoutLibraryDbs (1.52 INT8: a
/// library-*.sqlite is not this project's index). usGroup: AProjectDbs plus the
/// database of every project the group file lists (manifest owner first, else
/// &lt;project folder&gt;\_D-RAG\&lt;base&gt;.sqlite) that exists; ANote names the others. usEverywhere:
/// AProjectDbs plus every existing database the manifest selects for the
/// platform; ANote names those nobody has built. Case-insensitive duplicates are dropped.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.ExtraScopeStores (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: Default, DRagLint.Index.DbSelect.TDbSelect.Resolve, DRagLint.Index.Manifest.TManifestIO.Load, DRagLint.Index.ProjectGroup.GroupProjectFiles, DRagLint.Index.ProjectGroup.ResolveProjectGroup, DRagLint.Project.Resolver.TProjectResolver.Create, DRagLint.Query.UsageScope.AddMissingIndex, DRagLint.Query.UsageScope.AddUnfinishedIndexes, DRagLint.Query.UsageScope.AddUnique, DRagLint.Query.UsageScope.GroupMemberDb, DRagLint.Query.UsageScope.UsageScopeExcludesLibraries, DRagLint.Query.UsageScope.WithoutLibraryDbs, ParamStr, System.SysUtils.ExtractFilePath, System.SysUtils.GetCurrentDir</para>
/// <para>Returns: nil</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: ANote (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Index.DbSelect.TDbSelect.Resolve"/>
/// <seealso cref="DRagLint.Index.Manifest.TManifestIO.Load"/>
/// <seealso cref="DRagLint.Index.ProjectGroup.GroupProjectFiles"/>
/// <seealso cref="DRagLint.Index.ProjectGroup.ResolveProjectGroup"/>
/// <seealso cref="DRagLint.Project.Resolver.TProjectResolver.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UsageScopeDbs(AScope: TUsageScope; const AProjectDbs: TArray<string>;
  const AGroupFile, APlatform: string; out ANote: string): TArray<string>;

/// <summary>Adds to a scope's note that an index exists and could not be read.</summary>
/// <param name="pNote">UsageScopeDbs's note, or ''.</param>
/// <param name="pDbPath">The index the caller could not open.</param>
procedure AddUnreadIndex(var pNote: string; const pDbPath: string);

/// <summary>Is APath a platform LIBRARY index (file name library-&lt;platform&gt;.sqlite,
/// the convention the LSP's caller scoping has always used)?</summary>
/// <param name="APath">A database path; only its file name is read.</param>
/// <returns>True when the file name starts with 'library-' (case-insensitive).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.Query.UsageScope.WithoutLibraryDbs (DRagLint.Query.UsageScope.pas)</para>
/// <para>Calls: System.StrUtils.StartsText, System.SysUtils.ExtractFileName</para>
/// <para>Returns: StartsText('library-', ExtractFileName(APath))</para>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsLibraryDbPath(const APath: string): Boolean;

/// <summary>Does AScope answer from this project's own index only? symbol and project do
/// (a library database's rows are not "in this project", INT8 1.52); group and everywhere
/// read every database they name.</summary>
/// <param name="AScope">The scope answered.</param>
/// <returns>True for usSymbol and usProject.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.Query.UsageScope.UsageScopeDbs (DRagLint.Query.UsageScope.pas)</para>
/// <para>Returns: AScope in [usSymbol, usProject]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UsageScopeExcludesLibraries(AScope: TUsageScope): Boolean;

/// <summary>APaths without the library databases (IsLibraryDbPath), for a scope that
/// UsageScopeExcludesLibraries.</summary>
/// <param name="APaths">The databases a question was given, in order.</param>
/// <returns>The non-library paths in order; APaths unchanged when every one is a library
/// (a library asked alone is still answered) or none is.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.UsageScope.UsageScopeDbs (DRagLint.Query.UsageScope.pas)</para>
/// <para>Calls: DRagLint.Query.UsageScope.IsLibraryDbPath</para>
/// <seealso cref="DRagLint.Query.UsageScope.IsLibraryDbPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WithoutLibraryDbs(const APaths: TArray<string>): TArray<string>;


implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils,
  System.StrUtils,
  DRagLint.Query.Callers,
  DRagLint.Query.UnfinishedIndex,
  DRagLint.Resolver.TypeAt,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,  // dl:unit DRagLint.Index.ProjectGroup accepted -- the name that stands for all projects belongs to the reader of groups
  DRagLint.Index.DbSelect,
  DRagLint.Project.Resolver;

const
  DRAG_DIR = '_D-RAG';
  DB_EXT = '.sqlite';

function TryParseUsageScope(const AText: string; out AScope: TUsageScope): Boolean;
begin
  AScope:= USAGE_SCOPE_DEFAULT;
  var Word: string:= Trim(AText);
  for var S:= Low(TUsageScope) to High(TUsageScope) do
    if SameText(Word, USAGE_SCOPE_NAMES[S]) or SameText(Word, USAGE_SCOPE_CAPTIONS[S]) then
    begin
      AScope:= S;
      Exit(True);
    end;
  Result:= False;
end;

function UsageScopeChoices: string;
begin
  Result:= '';
  for var S:= Low(TUsageScope) to High(TUsageScope) do
    Result:= Result + (if Result = '' then '' else '|') + USAGE_SCOPE_NAMES[S];
end;

{ A binding to one declaration of AStore. }
function DeclBinding(const AIdent: string; const ADecl: TSymbol): TUsageBinding;
begin
  Result:= Default(TUsageBinding);
  Result.Ident  := AIdent;
  Result.Bound  := True;
  Result.HasDecl:= True;
  Result.Decl   := ADecl;
  Result.QName  := ADecl.QualifiedName;
end;

function BindUsageAt(const AStore: ISymbolStore; const AFile, AIdent: string; ALine1, ACol1: Integer): TUsageBinding;
begin
  Result:= Default(TUsageBinding);
  Result.Ident:= AIdent;
  if (AStore = nil) or (AIdent = '') or (ALine1 <= 0) then Exit;
  var FileId: Int64:= AStore.FindFileIdByPath(AFile);
  if FileId <= 0 then Exit;

  { 1. A reference at the position: what the resolver bound it to. }
  for var R: TReference in AStore.FindCallersByName(AIdent) do
  begin
    if (R.FileId <> FileId) or (R.StartLine <> ALine1) then Continue;
    if (ACol1 > 0) and ((ACol1 < R.StartCol) or (ACol1 > R.EndCol)) then Continue;
    if R.SymbolId > 0 then
    begin
      var D: TSymbol:= AStore.GetSymbolById(R.SymbolId);
      if D.Id > 0 then Exit(DeclBinding(AIdent, D));
    end;
    if (R.ExternalTarget <> '') and not SameText(R.ExternalKind, EXTERNAL_KIND_INTRINSIC) then { 2.2 EXTRNREAD: an intrinsic's synthetic target names no symbol to scope by (a namespace's dotted name does: usages counts every spelling) }
    begin
      Result.Bound:= True;
      Result.QName:= R.ExternalTarget;
      Exit;
    end;
  end;

  { 2. The cursor is ON a declaration: its own, forward or implementation header line. }
  for var D: TSymbol in AStore.FindSymbolsByNameAnyCase(AIdent) do { 1.67 STORE-CASE: a header may spell it differently }
    if (D.FileId = FileId) and ((D.StartLine = ALine1) or (D.ForwardLine = ALine1) or (D.ImplStartLine = ALine1)) then
      Exit(DeclBinding(AIdent, D));
end;

function IdentifierAtFilePosition(const AFile: string; ALine1, ACol1: Integer): string;
begin
  Result:= '';
  if not TFile.Exists(AFile) then Exit;
  var Lines: TArray<string>:= TSourceFile.ReadAllLines(AFile);
  if (ALine1 < 1) or (ALine1 > Length(Lines)) then Exit;
  var Text: string:= Lines[ALine1 - 1];
  var Col: Integer:= ACol1;
  if Col <= 0 then
  begin
    Col:= 1;
    while (Col <= Length(Text)) and not CharInSet(Text[Col], ['A'..'Z', 'a'..'z', '_']) do Inc(Col);
  end;
  var PrecedingDot: Boolean;
  var Lhs: string;
  Result:= TTypeAtResolver.ExtractTokenAt(Text, Col, PrecedingDot, Lhs);
end;

function BoundUsageRefs(const AStore: ISymbolStore; const ABinding: TUsageBinding;
  out ADecls: TArray<TSymbol>): TArray<TReference>;
begin
  ADecls:= nil;
  Result:= nil;
  if (AStore = nil) or not ABinding.Bound then Exit;
  if ABinding.HasDecl then ADecls:= [ABinding.Decl];
  { UsageRefsForName takes the qualified (bound) path for a dotted name: the refs of
    its last segment the resolver bound to ADecls, plus the external-target rows. A
    declaration whose qualified name carries no dot gets one, so it still takes that
    path; the external match cannot hit a leading-dot name. }
  var QName: string:= ABinding.QName;
  if not QName.Contains('.') then QName:= '.' + QName;
  Result:= UsageRefsForName(AStore, QName, ADecls);
end;


procedure AddUnique(var AList: TArray<string>; const APath: string);
begin
  if APath = '' then Exit;
  var Full: string:= ExpandFileName(APath);
  for var Have: string in AList do
    if SameText(ExpandFileName(Have), Full) then Exit;
  AList:= AList + [Full];
end;

function QuotedPath(const pPath: string): string;
begin
  Result:= if pPath.Contains(' ') then '"' + pPath + '"' else pPath;
end;

procedure AddNote(var pNote: string; const pText: string);
begin
  pNote:= pNote + (if pNote = '' then '' else '; ') + pText;
end;

{ The index of one project of a group: the manifest's owner, else the conventional path. '' = it has none, which pNote then says. }
function GroupMemberDb(const AManifest: TIndexManifest; AHaveManifest: Boolean; const AProject: string; var pNote: string): string;
begin
  var Conventional: string:= TPath.Combine(TPath.Combine(ExtractFilePath(AProject), DRAG_DIR),
    ChangeFileExt(ExtractFileName(AProject), DB_EXT));
  var Expected: string:= Conventional;
  if AHaveManifest then
  begin
    var Db: string;
    var Claimants: TArray<string>;
    var Match: TProjectDbMatch:= ResolveProjectDb(AManifest, AProject, Db, Claimants);
    if Match = pdmUnique then
    begin
      if TFile.Exists(Db) then Exit(Db);
      Expected:= Db;
    end;
    if Match = pdmAmbiguous then AddNote(pNote, TPath.GetFileNameWithoutExtension(AProject) + ': ' + SeveralSectionsText(Claimants));
  end;
  if TFile.Exists(Conventional) then Exit(Conventional);
  Result:= '';
  AddNote(pNote, Format('%s: NOT INDEXED, no answer from it (repair: drag-lint index --project %s --db %s)',
    [TPath.GetFileNameWithoutExtension(AProject), QuotedPath(AProject), QuotedPath(Expected)]));
end;

procedure AddUnreadIndex(var pNote: string; const pDbPath: string);
begin
  AddNote(pNote, Format('%s: NOT READ, no answer from it (damaged, or of another version: %s)', [TPath.GetFileNameWithoutExtension(pDbPath), pDbPath]));
end;

{ An index the manifest names and nobody has built. }
procedure AddMissingIndex(var pNote: string; const pProjects: TProjectGroup; const pDbPath: string);
begin
  var Name: string:= TPath.GetFileNameWithoutExtension(pDbPath);
  var Repair: string:= 'drag-lint index --all';
  for var Member: TGroupMember in pProjects.Members do
    if SameText(Member.DbPath, ExpandFileName(pDbPath)) then
    begin
      Name:= Member.Name;
      Repair:= Member.Repair;
    end;
  AddNote(pNote, Format('%s: NOT INDEXED, no answer from it (repair: %s)', [Name, Repair]));
end;

{ An index no run has completed answers for the files it has; the rest is missing without a sign. }
procedure AddUnfinishedIndexes(var pNote: string; const pDbs: TArray<string>);
begin
  for var Db: string in pDbs do
  begin
    var Why: string:= UnfinishedIndexReason(Db);
    if Why <> '' then
      AddNote(pNote, Format('%s: UNFINISHED: %s, so files are missing from it', [TPath.GetFileNameWithoutExtension(Db), Why]));
  end;
end;

function UsageScopeDbs(AScope: TUsageScope; const AProjectDbs: TArray<string>;
  const AGroupFile, APlatform: string; out ANote: string): TArray<string>;
begin
  ANote:= '';
  Result:= nil;
  for var Db: string in AProjectDbs do AddUnique(Result, Db);
  if UsageScopeExcludesLibraries(AScope) then Exit(WithoutLibraryDbs(Result));

  var Manifest: TIndexManifest:= Default(TIndexManifest);
  var HaveManifest: Boolean:= False;
  try
    Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    HaveManifest:= True;
  except
    on E: Exception do ANote:= 'manifest not read (' + E.Message + ')';
  end;

  if AScope = usGroup then
  begin
    if AGroupFile = '' then
    begin
      ANote:= 'scope group: no project group file given (--group <x.groupproj>); the group is the --db list';
      Exit;
    end;
    if not TFile.Exists(AGroupFile) then
    begin
      ANote:= 'scope group: project group file not found: ' + AGroupFile;
      Exit;
    end;
    for var Proj: string in GroupProjectFiles(AGroupFile) do AddUnique(Result, GroupMemberDb(Manifest, HaveManifest, Proj, ANote));
    AddUnfinishedIndexes(ANote, Result);
    Exit;
  end;

  { usEverywhere }
  if not HaveManifest then Exit;
  var Platform: string:= if APlatform <> '' then APlatform else Manifest.Settings.DefaultPlatform;
  var Resolver: TProjectResolver:= TProjectResolver.Create;
  var Missing: TArray<string>:= nil;
  try
    for var Db: string in TDbSelect.Resolve(Manifest, Platform, Resolver, False) do
      if TFile.Exists(Db) then AddUnique(Result, Db)
      else AddUnique(Missing, Db);
  finally
    Resolver.Free;
  end;
  AddUnfinishedIndexes(ANote, Result);
  if Missing = nil then Exit;
  var Projects: TProjectGroup:= ResolveProjectGroup(Manifest, GROUP_OF_ALL, Platform, '');
  for var Db: string in Missing do AddMissingIndex(ANote, Projects, Db);
end;

function IsLibraryDbPath(const APath: string): Boolean;
begin
  Result:= StartsText('library-', ExtractFileName(APath));
end;

function UsageScopeExcludesLibraries(AScope: TUsageScope): Boolean;
begin
  Result:= AScope in [usSymbol, usProject];
end;

function WithoutLibraryDbs(const APaths: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var P: string in APaths do
    if not IsLibraryDbPath(P) then Result:= Result + [P];
  if Result = nil then Result:= APaths;
end;

end.
