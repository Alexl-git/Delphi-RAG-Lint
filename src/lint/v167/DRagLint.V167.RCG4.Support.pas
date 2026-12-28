unit DRagLint.V167.RCG4.Support;

{ Wave v167 (1.67.0-alpha) lane RC-G4 -- class descent for the classes a form file names (G4.1, G4.4).

  TypeDescendsFrom (DRagLint.Lint.RefTypeRules) intersects every declaration of a name: a VCL class with an FMX or
  WinRT namesake (TMemo, TCheckBox, TComboBox, TTimer, TImageList) answers tdUnknown, and a rule that needs a proven
  answer stays silent on it. The compiler sees only the declaration the form unit's uses clause brings in, and a
  form file is streamed into exactly those classes. TFormClassWalker asks TypeDescendsFrom first and, only when that
  answer is tdUnknown, walks the parent chain of the declaration a used unit declares: project classes first, then
  the platform library, following the library's bound ancestor ids. A name it cannot pin to one declaration (or
  to declarations that all agree) stays tdUnknown. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.RefTypeRules
  ;

type
  /// <summary>Class descent with the homonyms the compiler would not see removed, for form-file classes.</summary>
  /// <remarks>
  /// Not thread-safe. Owns its caches and a TExprTypeReader on the stores, so it must not outlive them.
  /// One walker serves a whole run: a library chain that is bound by symbol id up to its end does not depend on the uses clause
  /// and is cached by symbol id; a hop from a name is resolved against the caller's uses list. Every answer is
  /// cached per (class, ancestor, uses list).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V167.RCG4.pas) ?, DRagLint.V167.RCG4.CheckRootInput (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.FirstProvenBase (DRagLint.V167.RCG4.pas) ?, DRagLint.V167.RCG4.NotProvenNone (DRagLint.V167.RCG4.pas) ?, DRagLint.V167.RCG4.TUnusedRun.Create (DRagLint.V167.RCG4.pas)</para>
  /// <para>Used in units: DRagLint.V167.RCG4</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFormClassWalker = class
  strict private
    FStore : ISymbolStore;
    FLib   : ISymbolStore;
    FReader: TExprTypeReader;
    FWalked: TDictionary<string, TDescent>;
    FAnswer: TDictionary<string, TDescent>;
    FVisits: TDictionary<string, TDescent>;  { declarations of the present Descends call: tdUnknown until the walk of one is done }
    FByUses: Integer;                        { steps of the present call whose answer the uses list decides }
    function MeansLibraryClass(const AName: string; const AUses: TArray<string>): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The chain from one declaration (project when
    /// not AInLib, else library) up to the root.</summary>
    /// <param name="AInLib"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AAncestor"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->TDescent -- Observed: tdUnknown; tdYes;
    /// WalkFrom(AInLib, FullId, AAncestor, AUses); if SameText(Name,
    /// ROOT_CLASS) or not SameText(AAncestor, ROOT_CLASS) then tdNo; WalkFrom(AInLib,
    /// ParentId, AAncestor, AUses); ByName(Parent, AAncestor, AUses).</returns>
    /// <remarks>
    /// Walks a declaration once in a Descends call. A declaration that is met again while its own walk runs is a
    /// circle of names (two units that each declare TEdit = class(TEdit)): tdUnknown, for all that lead into it.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG4.Support.TFormClassWalker.ByName (DRagLint.V167.RCG4.Support.pas), DRagLint.V167.RCG4.Support.TFormClassWalker.WalkFrom (DRagLint.V167.RCG4.Support.pas)</para>
    /// <para>Calls: DRagLint.V167.RCG4.Support.FullDeclarationOf, DRagLint.V167.RCG4.Support.LeafOfName, DRagLint.V167.RCG4.Support.OpenQuery, DRagLint.V167.RCG4.Support.TFormClassWalker.ByName, DRagLint.V167.RCG4.Support.TFormClassWalker.WalkFrom, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.IfThen, System.SysUtils.Format/2, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Reads: FWalked, FVisits, FByUses, FLib, FStore   Writes: FByUses, FVisits</para>
    /// <para>Recursive</para>
    /// <para>SQL: reads SYMBOLS, TYPE_ANCESTORS</para>
    /// <seealso cref="DRagLint.V167.RCG4.Support.FullDeclarationOf"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.LeafOfName"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.OpenQuery"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.ByName"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WalkFrom(AInLib: Boolean; AId: Int64; const AAncestor: string; const AUses: TArray<string>): TDescent;
    /// <summary><!-- drag-lint:auto sum -->A name resolved as the uses clause sees it:
    /// project classes of that name, else the library classes declared in a used unit
    /// (every library class of that name when no used unit declares one); all candidates
    /// must agree.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAncestor"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->TDescent -- Observed: WalkFrom(InLib, Cand[0],
    /// AAncestor, AUses).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG4.Support.TFormClassWalker.Descends (DRagLint.V167.RCG4.Support.pas), DRagLint.V167.RCG4.Support.TFormClassWalker.WalkFrom (DRagLint.V167.RCG4.Support.pas)</para>
    /// <para>Calls: DRagLint.Sql.WideBind.BindText, DRagLint.V167.RCG4.Support.DeclaredInUsedUnit, DRagLint.V167.RCG4.Support.OpenQuery, DRagLint.V167.RCG4.Support.TFormClassWalker.MeansLibraryClass, DRagLint.V167.RCG4.Support.TFormClassWalker.WalkFrom, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 62 lines (full implementation)</para>
    /// <para>Reads: FStore, FLib   Writes: FByUses</para>
    /// <para>SQL: reads SYMBOLS</para>
    /// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.DeclaredInUsedUnit"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.OpenQuery"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.MeansLibraryClass"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.WalkFrom"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ByName(const AName, AAncestor: string; const AUses: TArray<string>): TDescent;
  public
    /// <summary>Opens the walker over a project index and the platform library.</summary>
    /// <param name="AStore">The project index (SQLite); not nil.</param>
    /// <param name="ALibStore">The platform library index, or nil (then a library class answers tdUnknown).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG4.CheckRootInput (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.TUnusedRun.Create (DRagLint.V167.RCG4.pas)</para>
    /// <para>Calls: DRagLint.Lint.RefTypeRules.TExprTypeReader.Create, DRagLint.V167.RCG4.Support.IsSql, System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FStore, FLib, FReader, FWalked, FAnswer, FVisits</para>
    /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.IsSql"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.ByName"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.Descends"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore, ALibStore: ISymbolStore);
    /// <summary>Frees the caches and the reader.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FVisits, FAnswer, FWalked, FReader</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.ByName"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.Create"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.Descends"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.MeansLibraryClass"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.WalkFrom"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Whether AClass descends from AAncestor as the unit with uses list AUses sees AClass.</summary>
    /// <param name="AClass">The class name as the form file writes it (leaf).</param>
    /// <param name="AAncestor">The ancestor's leaf name; the class itself counts.</param>
    /// <param name="AUses">Lower-case unit names of the form unit's uses clause (UsesOf); may be empty.</param>
    /// <returns>TypeDescendsFrom's answer when it is tdYes or tdNo; else the walk of the declaration a used unit
    /// declares (all candidates must agree), tdUnknown when the walk cannot finish.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG4.CheckRootInput (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.FirstProvenBase (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.NotProvenNone (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.TUnusedRun.ActsAlone (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.TUnusedRun.IsControl (DRagLint.V167.RCG4.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends, DRagLint.V167.RCG4.Support.LeafOfName, DRagLint.V167.RCG4.Support.TFormClassWalker.ByName, DRagLint.V167.RCG4.Support.TFormClassWalker.MeansLibraryClass, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: if MeansLibraryClass(LeafOfName(AClass), AUses) then tdUnknown; ByName(LeafOfName(AClass), AAncestor, AUses)</para>
    /// <para>Reads: FAnswer, FReader, FVisits</para>
    /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Descends"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.LeafOfName"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.ByName"/>
    /// <seealso cref="DRagLint.V167.RCG4.Support.TFormClassWalker.MeansLibraryClass"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Descends(const AClass, AAncestor: string; const AUses: TArray<string>): TDescent;
  end;

/// <summary>The lower-case unit names a file's uses clauses name (interface and implementation).</summary>
/// <param name="AStore">The project index (SQLite).</param>
/// <param name="AFileId">The unit's id in AStore; 0 gives an empty list.</param>
/// <returns>Unit names as written, lower case; nil when none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V167.RCG4.CheckRootInput (DRagLint.V167.RCG4.pas), DRagLint.V167.RCG4.TUnusedRun.LoadForm (DRagLint.V167.RCG4.pas)</para>
/// <para>Calls: DRagLint.V167.RCG4.Support.IsSql, DRagLint.V167.RCG4.Support.OpenQuery, System.SysUtils.LowerCase/1</para>
/// <para>SQL: reads SYMBOLS, UNIT_USES</para>
/// <seealso cref="DRagLint.V167.RCG4.Support.IsSql"/>
/// <seealso cref="DRagLint.V167.RCG4.Support.OpenQuery"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UsesOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils
  , System.StrUtils
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.Storage.SQLite
  ;

const
  KIND_CLASS = 'class';
  ROOT_CLASS = 'TObject';
  { 2.11: a class in an implementation section is no class of a form file, nor the ancestor of one in another unit }
  NOT_HIDDEN = ' AND COALESCE(section, '''') <> ''implementation''';

function IsSql(const AStore: ISymbolStore): Boolean;
begin
  Result:= (AStore <> nil) and (AStore is TSQLiteSymbolStore);
end;

function OpenQuery(const AStore: ISymbolStore; const ASql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
  Result.SQL.Text  := ASql;
end;

function LeafOfName(const AName: string): string;
begin
  Result:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

{ True when the qualified library name AQName (unit + '.' + ALeaf) is declared in a unit of AUses; a used name
  without its scope prefix (StdCtrls) matches the scoped unit (Vcl.StdCtrls). }
function DeclaredInUsedUnit(const AQName, ALeaf: string; const AUses: TArray<string>): Boolean;
begin
  Result:= False;
  if Length(AQName) <= Length(ALeaf) + 1 then Exit;
  var LUnit: string:= LowerCase(Copy(AQName, 1, Length(AQName) - Length(ALeaf) - 1));
  for var U: string in AUses do
    if (LUnit = U) or EndsStr('.' + U, LUnit) then Exit(True);
end;

function UsesOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
var
  Q: TFDQuery;
begin
  Result:= nil;
  if (AFileId = 0) or not IsSql(AStore) then Exit;
  { the unit itself too: it sees its own classes }
  Q:= OpenQuery(AStore, 'SELECT unit_name FROM unit_uses WHERE file_id = :f UNION ALL SELECT name FROM symbols WHERE file_id = :f AND kind = ''unit''');
  try
    Q.ParamByName('f').AsLargeInt:= AFileId;
    Q.Open;
    while not Q.Eof do
    begin
      Result:= Result + [LowerCase(Q.Fields[0].AsString)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ A forward declaration (`TFoo = class;`) is a class row without ancestors: the id of the full declaration of the
  same qualified name that has them, 0 when there is none. }
function FullDeclarationOf(const AStore: ISymbolStore; AId: Int64): Int64;
var
  Q: TFDQuery;
begin
  Result:= 0;
  Q:= OpenQuery(AStore, 'SELECT s2.id FROM symbols s1 JOIN symbols s2 ON s2.qualified_name = s1.qualified_name ' +
    'AND s2.id <> s1.id AND s2.kind = s1.kind WHERE s1.id = :id ' +
    'AND EXISTS (SELECT 1 FROM type_ancestors a WHERE a.symbol_id = s2.id) LIMIT 1');
  try
    Q.ParamByName('id').AsLargeInt:= AId;
    Q.Open;
    if not Q.Eof then Result:= Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

{ TFormClassWalker }

constructor TFormClassWalker.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore := AStore;
  FLib   := if IsSql(ALibStore) then ALibStore else nil;
  FReader:= TExprTypeReader.Create(AStore, ALibStore, 0, nil);
  FWalked:= TDictionary<string, TDescent>.Create;
  FAnswer:= TDictionary<string, TDescent>.Create;
  FVisits:= TDictionary<string, TDescent>.Create;
end;

destructor TFormClassWalker.Destroy;
begin
  FVisits.Free;
  FAnswer.Free;
  FWalked.Free;
  FReader.Free;
  inherited Destroy;
end;

{ The chain from one declaration (project when not AInLib, else library) up to the root. }
function TFormClassWalker.WalkFrom(AInLib: Boolean; AId: Int64; const AAncestor: string; const AUses: TArray<string>): TDescent;
var
  Q: TFDQuery;
begin
  var Key: string:= Format('%s|%d|%s', [IfThen(AInLib, 'L', 'P'), AId, LowerCase(AAncestor)]);
  if FWalked.TryGetValue(Key, Result) then Exit;
  if FVisits.TryGetValue(Key, Result) then
  begin
    Inc(FByUses); { not in FWalked: it depends on the uses list, or its walk still runs }
    Exit;
  end;
  FVisits.Add(Key, tdUnknown);
  var Before: Integer:= FByUses;
  var Store: ISymbolStore:= if AInLib then FLib else FStore;
  var Name: string:= '';
  var Parent: string:= '';
  var ParentId: Int64:= 0;
  Q:= OpenQuery(Store, 'SELECT s.name, a.ancestor_name, a.ancestor_symbol_id FROM symbols s ' +
    'LEFT JOIN type_ancestors a ON a.symbol_id = s.id AND a.ordinal = 0 WHERE s.id = :id');
  try
    Q.ParamByName('id').AsLargeInt:= AId;
    Q.Open;
    if not Q.Eof then
    begin
      Name    := Q.Fields[0].AsString;
      Parent  := LeafOfName(Q.Fields[1].AsString);
      ParentId:= if Q.Fields[2].IsNull then 0 else Q.Fields[2].AsLargeInt;
    end;
  finally
    Q.Free;
  end;
  var FullId: Int64:= 0;
  if (Name <> '') and (Parent = '') and not SameText(Name, ROOT_CLASS) then FullId:= FullDeclarationOf(Store, AId);
  if Name = '' then Result:= tdUnknown
  else if SameText(Name, AAncestor) then Result:= tdYes
  else if FullId <> 0 then Result:= WalkFrom(AInLib, FullId, AAncestor, AUses)
  else if Parent = '' then
    { no parent row: TObject itself, or a class with the implicit parent TObject }
    Result:= if SameText(Name, ROOT_CLASS) or not SameText(AAncestor, ROOT_CLASS) then tdNo else tdYes
  else if ParentId <> 0 then Result:= WalkFrom(AInLib, ParentId, AAncestor, AUses)
  else Result:= ByName(Parent, AAncestor, AUses);
  FVisits[Key]:= Result;
  { a chain that leaves through an unbound name depends on AUses: over calls, cache only the library walks that do not }
  if AInLib and (FByUses = Before) then FWalked.AddOrSetValue(Key, Result);
end;

{ True when the project has classes AName, the units AUses declare none of them, and one of these units is a library unit with
  a class AName: the name means the library's class (2.8). }
function TFormClassWalker.MeansLibraryClass(const AName: string; const AUses: TArray<string>): Boolean;

  function AnyIn(const AStore: ISymbolStore; out AFound: Boolean): Boolean;
  begin
    AFound:= False;
    Result:= False;
    var Q: TFDQuery:= OpenQuery(AStore, 'SELECT CASE WHEN COALESCE(section, '''') = ''implementation'' THEN '''' ELSE qualified_name END ' +
      'FROM symbols WHERE name = :n COLLATE NOCASE AND kind = :k');
    try
      BindText(Q.ParamByName('n'), AName);
      BindText(Q.ParamByName('k'), KIND_CLASS);
      Q.Open;
      while not (Q.Eof or Result) do
      begin
        AFound:= True;
        Result:= DeclaredInUsedUnit(Q.Fields[0].AsString, AName, AUses);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;

begin
  var Exists: Boolean;
  if (FLib = nil) or (AUses = nil) or AnyIn(FStore, Exists) or not Exists then Exit(False);
  Result:= AnyIn(FLib, Exists);
end;

{ A name resolved as the uses clause sees it: project classes of that name, else the library classes declared in
  a used unit (every library class of that name when no used unit declares one); all candidates must agree. }
function TFormClassWalker.ByName(const AName, AAncestor: string; const AUses: TArray<string>): TDescent;
var
  Q: TFDQuery;
  Project, Scoped, Any: TList<Int64>;
  Cand: TList<Int64>;
  InLib: Boolean;
begin
  if SameText(AName, AAncestor) then Exit(tdYes);
  Inc(FByUses);
  Project:= TList<Int64>.Create;
  Scoped := TList<Int64>.Create;
  Any    := TList<Int64>.Create;
  try
    var Near: TArray<Int64>:= nil; { 2.8: of several classes of the project, those that the uses clause reaches }
    Q:= OpenQuery(FStore, 'SELECT id, qualified_name FROM symbols WHERE name = :n COLLATE NOCASE AND kind = :k' + NOT_HIDDEN);
    try
      BindText(Q.ParamByName('n'), AName);
      BindText(Q.ParamByName('k'), KIND_CLASS);
      Q.Open;
      while not Q.Eof do
      begin
        Project.Add(Q.Fields[0].AsLargeInt);
        if DeclaredInUsedUnit(Q.Fields[1].AsString, AName, AUses) then Near:= Near + [Q.Fields[0].AsLargeInt];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Near <> nil then
    begin
      Project.Clear;
      Project.AddRange(Near);
    end;
    if (Project.Count > 0) and MeansLibraryClass(AName, AUses) then Project.Clear;
    if (Project.Count = 0) and (FLib <> nil) then
    begin
      Q:= OpenQuery(FLib, 'SELECT id, qualified_name FROM symbols WHERE name = :n COLLATE NOCASE AND kind = :k' + NOT_HIDDEN);
      try
        BindText(Q.ParamByName('n'), AName);
        BindText(Q.ParamByName('k'), KIND_CLASS);
        Q.Open;
        while not Q.Eof do
        begin
          Any.Add(Q.Fields[0].AsLargeInt);
          if DeclaredInUsedUnit(Q.Fields[1].AsString, AName, AUses) then Scoped.Add(Q.Fields[0].AsLargeInt);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
    InLib:= Project.Count = 0;
    Cand := if not InLib then Project else if Scoped.Count > 0 then Scoped else Any;
    if Cand.Count = 0 then Exit(tdUnknown);
    Result:= WalkFrom(InLib, Cand[0], AAncestor, AUses);
    for var I: Integer:= 1 to Cand.Count - 1 do
      if WalkFrom(InLib, Cand[I], AAncestor, AUses) <> Result then Exit(tdUnknown);
  finally
    Any.Free;
    Scoped.Free;
    Project.Free;
  end;
end;

function TFormClassWalker.Descends(const AClass, AAncestor: string; const AUses: TArray<string>): TDescent;
begin
  var Key: string:= LowerCase(AClass + '|' + AAncestor + '|') + string.Join(',', AUses);
  if FAnswer.TryGetValue(Key, Result) then Exit;
  Result:= if MeansLibraryClass(LeafOfName(AClass), AUses) then tdUnknown else FReader.Descends(AClass, AAncestor);
  if Result = tdUnknown then
  begin
    FVisits.Clear;
    Result:= ByName(LeafOfName(AClass), AAncestor, AUses);
  end;
  FAnswer.Add(Key, Result);
end;

end.
