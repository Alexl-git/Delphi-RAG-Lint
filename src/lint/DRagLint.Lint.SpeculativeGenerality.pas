unit DRagLint.Lint.SpeculativeGenerality;

{ drag-lint 1.62 -- rule `speculative-generality` (G-59, promoted from the metrics section of DRagLint.Query.Metrics): an
  abstraction that has exactly one user -- an interface with a single implementor, or a class with a single direct
  descendant, counted inside this index.
  Owned by lane Q2RULES (contract docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4). OFF by default.

  The rule is the `metrics` section "single heirs" as a lint rule (it asks LoadMetrics, so the two cannot disagree).
  Only ancestor references the index resolved are counted: a heir in a unit outside the index is not seen, which is why
  the rule is a hint and OFF by default. One finding per base type, anchored at its declaration. A dl:ok on that line
  records "the second implementor / the mock is planned".

  Silent: an interface whose ancestor interface has other implementing classes in the project (one contract per entity
  is a family, not speculation) and an interface a container registers or resolves. The ancestor may be declared in
  a unit of a package the project requires.
  Silent since 2.7 (RULETAILS27), each only when code other than the heir's own heritage list names the base: an
  exception class (its base is what a caller names in `on E: EBase`); an interface whose one direct implementor has
  descendants (they implement it too, so there are several); an interface whose one implementor is a
  TInterfacedObject of the same unit (it is there for the reference count, inlining it would need a Free). A base
  nothing names, or an interface kept in another unit than its implementor, is still reported.
  Silent since 2.18 (FALSE318B): a class whose one heir is an empty class of another unit that code only casts to
  (TPartAccess(APart).Hidden, the way to a protected method); and a class TCustomX whose one heir TX publishes its
  properties, the VCL form of a component that others may derive from. An empty heir that is created, asked for with
  `is`, passed as a class or named by the head of a routine is a class of its own: its base is still reported.
  Silent too: a class with a field vTable, whose place in memory a C++ library knows (Firebird.pas: IStatus and the heir
  IStatusImpl for one's own code); and a base whose one heir is a test double by its name, as the double is the reason
  for the base. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  SPECULATIVE_GENERALITY_RULE = 'speculative-generality';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil, or a store without an on-disk file, yields no findings.</param>
/// <returns>One 'hint' finding per interface with exactly one implementor and per class with exactly one direct
/// descendant, anchored at the base declaration; the message names the single heir. None for a base in use that is an
/// exception class, an interface whose implementor has descendants, or an interface whose implementor is a
/// TInterfacedObject of the same unit. None for a class whose heir is empty, of another unit and only cast to, or for
/// TCustomX with the heir TX that publishes inherited properties, a class laid out for C++ and a base whose heir is a test double.</returns>
/// <remarks>
/// Project-wide (lint-all and lint --project). Reads the index file again through LoadMetrics (read-only); an
/// index LoadMetrics cannot read yields no findings. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Model.TLintFinding.SortByLocation, DRagLint.Lint.SchemaRules.IndexRecordedProject, DRagLint.Lint.SpeculativeGenerality.IsExceptionBase, DRagLint.Lint.SpeculativeGenerality.IsSeamInterface, DRagLint.Lint.SpeculativeGenerality.TFileMemo.Create, DRagLint.Project.RequiredPackages.TRequiredPackages.Create, DRagLint.Query.Metrics.LoadSingleHeirs, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Catches: EMetricsError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
/// <seealso cref="DRagLint.Core.Model.TLintFinding.SortByLocation"/>
/// <seealso cref="DRagLint.Lint.SchemaRules.IndexRecordedProject"/>
/// <seealso cref="DRagLint.Lint.SpeculativeGenerality.IsExceptionBase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectSpeculativeGenerality(const AStore: ISymbolStore): TArray<TLintFinding>;

/// <summary>Drops each speculative-generality finding whose base type has another heir in a companion index
/// (`lint-all --companion-db`), for example the test double in the index of the test program.</summary>
/// <param name="AStore">The project index the findings come from.</param>
/// <param name="ACompanions">The companion indexes, open for reading; none returns AFindings unchanged.</param>
/// <param name="AFindings">Findings of any rules; those of other rules pass unchanged.</param>
/// <returns>The findings that stay. A speculative-generality finding among them names the companions that were asked.</returns>
/// <remarks>The base counts as the same type only with the same qualified name in the same source file. A heir the project
/// index holds itself is no other heir. Only ancestor references the companion resolved count. Not thread-safe.</remarks>
function DropHeirsInCompanions(const AStore: ISymbolStore; const ACompanions: TArray<ISymbolStore>;
  const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.DelphiName, { TNameRegEx }
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.RegularExpressions { roIgnoreCase }
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite { GetConnection: the direct heirs of one type }
  , DRagLint.Query.Metrics { LoadSingleHeirs -- the G-59 section this rule promotes }
  , DRagLint.Project.RequiredPackages { FPFIX26-3: a family root declared in a required package }
  , DRagLint.Lint.SchemaRules { IndexRecordedProject }
  ;

const
  SEVERITY_HINT = 'hint';
  KIND_INTERFACE = 'interface';
  KIND_CLASS = 'class';
  EXCEPTION_BASE = 'Exception';
  REF_COUNTED_BASE = 'TInterfacedObject';
  CUSTOM_PART = 'Custom';
  { the field for the method table of C++, in the class itself or above it }
  CPP_TABLE = 'vtable';
  { TMockStore, TStoreFake, TTestDoubleOfStore; no TMockery }
  TEST_DOUBLE = '^[TI]?(Mock|Fake|Stub|Spy|Dummy|TestDouble)(?![a-z])|(Mock|Fake|Stub|Spy|Dummy|TestDouble)\d*$';
  { behind the heritage list of a class without members }
  EMPTY_CLASS = '\)\s*(;|end\s*;)';
  { before the type of a variable, on its line }
  DECLARES_VARIABLE = '^\s*(var\s+)?\w+(\s*,\s*\w+)*\s*:\s*$';
  { source-line markers of a Spring4D container registration or lookup of an interface }
  CONTAINER_MARKERS: array[0..4] of string =
    ('RegisterType<', 'RegisterInstance<', 'RegisterFactory<', 'Implements<', 'Resolve<');

type
  { What one run knows of a file already. An import unit has hundreds of interfaces with one heir each and thousands of
    references: its symbols were loaded for each of them, its text for each reference. }
  TFileMemo = class
  strict private
    FStore  : ISymbolStore;
    FSymPath: string;                                { the file FIds belongs to: the sites of one file follow each other }
    FIds    : TDictionary<string, Int64>;            { line and lower-case qualified name -> symbol id }
    FMarked : TDictionary<Int64, TArray<Integer>>;   { file id -> the lines with a container marker }
    FTextPath: string;                               { the file FText belongs to }
    FText   : TArray<string>;
    FRefsOf : Int64;                                 { the symbol FRefs belongs to: two questions about one base follow each other }
    FRefs   : TArray<TReference>;
    FClasses: TDictionary<string, TArray<string>>;   { name -> the classes below it: IDispatch is an ancestor of every import interface }
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    function SymbolAt(const ASite: TMetricSite): Int64;
    function IsMarked(AFileId: Int64; ALine: Integer): Boolean;
    function HeritageEndLine(const ASite: TMetricSite): Integer;
    function IsEmptyClass(const ASite: TMetricSite): Boolean;
    function IsOnlyCastTo(const AHeir: TMetricSite): Boolean;
    function IsLaidOutForCpp(const ABase: TMetricSite): Boolean;
    function PublishesAgain(const AHeir: TMetricSite): Boolean;
    function ReferencesTo(AId: Int64): TArray<TReference>;
    function ClassesBelow(const AName: string): TArray<string>;
  end;

{ The last segment of a qualified type name. }
function ShortName(const AName: string): string;
begin
  Result:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

constructor TFileMemo.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore := AStore;
  FIds   := TDictionary<string, Int64>.Create;
  FMarked:= TDictionary<Int64, TArray<Integer>>.Create;
  FClasses:= TDictionary<string, TArray<string>>.Create;
end;

destructor TFileMemo.Destroy;
begin
  FClasses.Free;
  FMarked.Free;
  FIds.Free;
  inherited;
end;

function TFileMemo.ReferencesTo(AId: Int64): TArray<TReference>;
begin
  if AId <> FRefsOf then
  begin
    FRefs  := FStore.FindReferencesTo(AId);
    FRefsOf:= AId;
  end;
  Result:= FRefs;
end;

function TFileMemo.ClassesBelow(const AName: string): TArray<string>;
begin
  if FClasses.TryGetValue(AName, Result) then Exit;
  Result:= FStore.FindDescendantNamesOfKind(AName, KIND_CLASS);
  FClasses.Add(AName, Result);
end;

{ The symbol id of the type declared at ASite, 0 when the index has no such row. }
function TFileMemo.SymbolAt(const ASite: TMetricSite): Int64;
begin
  if FSymPath <> ASite.FilePath then
  begin
    FSymPath:= ASite.FilePath;
    FIds.Clear;
    for var Sym: TSymbol in FStore.FindSymbolsByFile(FSymPath) do FIds.TryAdd(Sym.StartLine.ToString + ' ' + LowerCase(Sym.QualifiedName), Sym.Id);
  end;
  if not FIds.TryGetValue(ASite.Line.ToString + ' ' + LowerCase(ASite.Name), Result) then Result:= 0;
end;

{ True when the line registers or resolves something through the container. }
function TFileMemo.IsMarked(AFileId: Int64; ALine: Integer): Boolean;
var
  Marked: TArray<Integer>;
begin
  if not FMarked.TryGetValue(AFileId, Marked) then
  begin
    var Path: string:= FStore.GetFilePath(AFileId);
    if (Path <> '') and TFile.Exists(Path) then
    begin
      var Lines: TArray<string>:= TSourceFile.ReadAllLines(Path);
      for var I: Integer:= 0 to High(Lines) do
        for var Marker: string in CONTAINER_MARKERS do
          if Lines[I].Contains(Marker) then Marked:= Marked + [I + 1];
    end;
    FMarked.Add(AFileId, Marked);
  end;
  Result:= TArray.IndexOf<Integer>(Marked, ALine) >= 0;
end;

{ The last line of the heritage list of the class declared at ASite: the line that closes its parenthesis. }
function TFileMemo.HeritageEndLine(const ASite: TMetricSite): Integer;
begin
  if FTextPath <> ASite.FilePath then
  begin
    FTextPath:= ASite.FilePath;
    FText:= if TFile.Exists(FTextPath) then ReadSourceFileLines(FTextPath) else nil;
  end;
  Result:= ASite.Line;
  while (Result < Length(FText)) and not FText[Result - 1].Contains(')') do Inc(Result);
end;

{ True for class(TBase); and class(TBase) end;. A forward declaration has no parenthesis, so it is none. }
function TFileMemo.IsEmptyClass(const ASite: TMetricSite): Boolean;
begin
  var LastLine: Integer:= HeritageEndLine(ASite);
  if LastLine > Length(FText) then Exit(False);
  var Text: string:= FText[LastLine - 1];
  if LastLine < Length(FText) then Text:= Text + ' ' + FText[LastLine];
  Result:= TNameRegEx.IsMatch(Text, EMPTY_CLASS, [roIgnoreCase]);
end;

{ True when code casts to the class and otherwise at most declares a variable of it. A routine that has it as a parameter
  or a result needs the class itself. }
function TFileMemo.IsOnlyCastTo(const AHeir: TMetricSite): Boolean;
begin
  Result:= False;
  var HeirId: Int64:= SymbolAt(AHeir);
  if HeirId <= 0 then Exit;
  var Name: string:= ShortName(AHeir.Name);
  var DeclaresVariable: TNameRegEx:= TNameRegEx.Create(DECLARES_VARIABLE, [roIgnoreCase]);
  for var Ref: TReference in FStore.FindReferencesTo(HeirId) do
  begin
    var Path: string:= FStore.GetFilePath(Ref.FileId);
    if not TFile.Exists(Path) then Exit(False);
    var Lines: TArray<string>:= ReadSourceFileLines(Path);
    if (Ref.StartLine < 1) or (Ref.StartLine > Length(Lines)) then Exit(False);
    var Line: string:= Lines[Ref.StartLine - 1];
    if not SameText(Copy(Line, Ref.StartCol, Length(Name)), Name) then Exit(False);
    if Copy(Line, Ref.StartCol + Length(Name), MaxInt).TrimLeft.StartsWith('(') then Result:= True
    else if not DeclaresVariable.IsMatch(Copy(Line, 1, Ref.StartCol - 1)) then Exit(False);
  end;
end;

{ True when the class or one above it in the index has the field vTable. }
function TFileMemo.IsLaidOutForCpp(const ABase: TMetricSite): Boolean;

  function HasTable(AClassId: Int64): Boolean;
  begin
    Result:= False;
    for var Member: TSymbol in FStore.FindAllChildSymbols(AClassId) do
      if (Member.Kind = skField) and SameText(Member.Name, CPP_TABLE) then Exit(True);
  end;

begin
  var BaseId: Int64:= SymbolAt(ABase);
  if BaseId <= 0 then Exit(False);
  Result:= HasTable(BaseId);
  for var Above in FStore.GetTransitiveAncestors(BaseId) do
    Result:= Result or (Above.Resolved and (Above.SymbolId > 0) and HasTable(Above.SymbolId));
end;

{ True when the class lists a property of its base again: neither read nor write stands there. }
function TFileMemo.PublishesAgain(const AHeir: TMetricSite): Boolean;
begin
  Result:= False;
  for var Sym: TSymbol in FStore.FindSymbolsByFile(AHeir.FilePath) do
    if (Sym.Kind = skProperty) and (Sym.PropAccess = '') and SameText(Sym.QualifiedName, AHeir.Name + '.' + Sym.Name) then Exit(True);
end;

{ True when the interface descends from a project interface whose implementing classes are more than the one heir:
  the single heir is then one member of a family (an ORM contract, a DI or mock seam), not speculation.
  FPFIX26-3: the family root may sit in a unit of a required package, which the index does not hold; the package
  source then says whether the name is an interface. Any other name the index did not resolve proves nothing. }
function InSharedFamily(const AStore: ISymbolStore; AMemo: TFileMemo; const APackages: TRequiredPackages; ABaseId: Int64; const AHeir: TMetricSite): Boolean;
begin
  Result:= False;
  var HeirShort: string:= ShortName(AHeir.Name);
  for var Anc in AStore.GetTransitiveAncestors(ABaseId) do
  begin
    var Declared: TRequiredPackageType;
    if Anc.Resolved then
    begin
      if (Anc.SymbolId <= 0) or (AStore.GetFilePath(AStore.GetSymbolById(Anc.SymbolId).FileId) = '') then Continue;
    end
    else if not APackages.FindType(Anc.Name, Declared) or (Declared.Kind <> KIND_INTERFACE) then Continue;
    for var Impl in AMemo.ClassesBelow(Anc.Name) do
      if not SameText(Impl, AHeir.Name) and not SameText(Impl, HeirShort) then Exit(True);
  end;
end;

{ True when a reference to the interface sits on a source line that registers or resolves it through the container. }
function IsContainerResolved(AMemo: TFileMemo; ABaseId: Int64): Boolean;
begin
  Result:= False;
  for var Ref: TReference in AMemo.ReferencesTo(ABaseId) do
    if AMemo.IsMarked(Ref.FileId, Ref.StartLine) then Exit(True);
end;

{ True when code other than the heritage list of its one heir names the base type. Without that no caller needs the
  base, whatever its kind. }
function IsHeld(const AStore: ISymbolStore; AMemo: TFileMemo; ABaseId: Int64; const AHeir: TMetricSite): Boolean;
begin
  Result:= False;
  var HeirFile: Int64:= AStore.FindFileIdByPath(AHeir.FilePath);
  var LastLine: Integer:= AMemo.HeritageEndLine(AHeir);
  for var Ref: TReference in AMemo.ReferencesTo(ABaseId) do
    if (Ref.FileId <> HeirFile) or (Ref.StartLine < AHeir.Line) or (Ref.StartLine > LastLine) then Exit(True);
end;

{ True when the implementor is reference-counted and of the unit of the interface: the interface is its handle. }
function IsLifetimeHandle(const AStore: ISymbolStore; const AItem: TSingleHeir): Boolean;
begin
  Result:= SameText(AItem.Base.FilePath, AItem.Heir.FilePath)
    and AStore.IsDescendantOf(ShortName(AItem.Heir.Name), REF_COUNTED_BASE, AStore.FindFileIdByPath(AItem.Heir.FilePath));
end;

{ ORM contract / DI / mock seam; or, for an interface that code really names, several implementors in fact or a
  lifetime handle: an interface that is no speculation. }
function IsSeamInterface(const AStore: ISymbolStore; AMemo: TFileMemo; const APackages: TRequiredPackages; const AItem: TSingleHeir): Boolean;
begin
  Result:= False;
  if not SameText(AItem.Kind, KIND_INTERFACE) then Exit;
  var BaseId: Int64:= AMemo.SymbolAt(AItem.Base);
  if BaseId <= 0 then Exit;
  Result:= InSharedFamily(AStore, AMemo, APackages, BaseId, AItem.Heir) or IsContainerResolved(AMemo, BaseId)
    or (((Length(AMemo.ClassesBelow(ShortName(AItem.Heir.Name))) > 0) or IsLifetimeHandle(AStore, AItem))
      and IsHeld(AStore, AMemo, BaseId, AItem.Heir));
end;

{ True for an exception class that code raises or catches: the base of a family is what `on E: EBase do` names. }
function IsExceptionBase(const AStore: ISymbolStore; AMemo: TFileMemo; const AItem: TSingleHeir): Boolean;
begin
  Result:= False;
  if not SameText(AItem.Kind, KIND_CLASS) then Exit;
  if not AStore.IsDescendantOf(ShortName(AItem.Base.Name), EXCEPTION_BASE, AStore.FindFileIdByPath(AItem.Base.FilePath)) then Exit;
  var BaseId: Int64:= AMemo.SymbolAt(AItem.Base);
  Result:= (BaseId > 0) and IsHeld(AStore, AMemo, BaseId, AItem.Heir);
end;

{ True when the heir is a test double by its name. Case counts: TFakeStore, not Tfakestore. }
function IsTestDouble(const AHeir: TMetricSite): Boolean;
begin
  Result:= TNameRegEx.IsMatch(ShortName(AHeir.Name), TEST_DOUBLE);
end;

{ True for a class that has its one heir for the language or the framework, not for a second level: see the unit header. }
function IsClassOpenedOnly(AMemo: TFileMemo; const AItem: TSingleHeir): Boolean;
begin
  Result:= False;
  if not SameText(AItem.Kind, KIND_CLASS) then Exit;
  if AMemo.IsLaidOutForCpp(AItem.Base) then Exit(True);
  var BaseName: string:= ShortName(AItem.Base.Name);
  if BaseName.Contains(CUSTOM_PART) and SameText(BaseName.Replace(CUSTOM_PART, ''), ShortName(AItem.Heir.Name)) then Exit(AMemo.PublishesAgain(AItem.Heir));
  Result:= not SameText(AItem.Base.FilePath, AItem.Heir.FilePath) and AMemo.IsEmptyClass(AItem.Heir) and AMemo.IsOnlyCastTo(AItem.Heir);
end;

function CollectSpeculativeGenerality(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Heirs: TArray<TSingleHeir>;
  Findings: TList<TLintFinding>;
  Packages: TRequiredPackages;
  Memo: TFileMemo;
  Fd: TLintFinding;
begin
  Result:= nil;
  if (AStore = nil) or (AStore.DbPath = '') or not TFile.Exists(AStore.DbPath) then Exit;
  try
    Heirs:= LoadSingleHeirs(AStore.DbPath);
  except  // an index the metrics reader cannot open (old schema) must give no findings, not abort the lint run
    on EMetricsError do Exit;
  end;
  Findings:= TList<TLintFinding>.Create;
  Packages:= TRequiredPackages.Create(IndexRecordedProject(AStore.DbPath));
  Memo:= TFileMemo.Create(AStore);
  try
    for var Item: TSingleHeir in Heirs do
    begin
      if IsTestDouble(Item.Heir) or IsSeamInterface(AStore, Memo, Packages, Item) or IsExceptionBase(AStore, Memo, Item) or IsClassOpenedOnly(Memo, Item) then Continue;
      Fd:= Default(TLintFinding);
      Fd.RuleId   := SPECULATIVE_GENERALITY_RULE;
      Fd.FilePath := Item.Base.FilePath;
      Fd.FileId   := AStore.FindFileIdByPath(Fd.FilePath);
      Fd.StartLine:= Item.Base.Line;
      Fd.EndLine  := Fd.StartLine;
      Fd.StartCol := 1;
      Fd.EndCol   := 1 + Length(Item.Base.Name);
      Fd.Severity := SEVERITY_HINT;
      Fd.SymbolName:= Item.Base.Name;
      Fd.Message:= if SameText(Item.Kind, KIND_INTERFACE) then
        Format('Speculative generality: interface %s has exactly one implementor (%s) in this project -- ' +
          'inline it, or review with dl:ok if a second implementor or a test double is planned.', [Item.Base.Name, Item.Heir.Name])
      else
        Format('Speculative generality: class %s has exactly one descendant (%s) in this project -- ' +
          'merge them, or review with dl:ok if a second descendant is planned.', [Item.Base.Name, Item.Heir.Name]);
      Findings.Add(Fd);
    end;
    TLintFinding.SortByLocation(Findings);
    Result:= Findings.ToArray;
  finally
    Memo.Free;
    Packages.Free;
    Findings.Free;
  end;
end;

{ The direct heirs of the type AName of the source file AFile, each as 'file|qualified name'. }
function DirectHeirs(const AStore: ISymbolStore; const AFile, AName: string): TArray<string>;
const
  SQL_HEIRS = 'SELECT DISTINCT f.path, s.qualified_name FROM symbols b JOIN type_ancestors t ON t.ancestor_symbol_id = b.id ' +
    'JOIN symbols s ON s.id = t.symbol_id JOIN files f ON f.id = s.file_id WHERE b.file_id = :file AND b.qualified_name = :name COLLATE NOCASE';
begin
  Result:= nil;
  var FileId: Int64:= AStore.FindFileIdByPath(AFile);
  if FileId <= 0 then Exit;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text:= SQL_HEIRS;
    Q.ParamByName('file').AsLargeInt:= FileId;
    BindText(Q.ParamByName('name'), AName);
    Q.Open;
    while not Q.Eof do
    begin
      Result:= Result + [Q.Fields[0].AsString + '|' + Q.Fields[1].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function DropHeirsInCompanions(const AStore: ISymbolStore; const ACompanions: TArray<ISymbolStore>;
  const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;

  { True when a companion holds a heir of the base of AFinding that the project index does not hold. }
  function HasOtherHeir(const AFinding: TLintFinding): Boolean;
  begin
    Result:= False;
    var Known: TArray<string>:= DirectHeirs(AStore, AFinding.FilePath, AFinding.SymbolName);
    for var Companion: ISymbolStore in ACompanions do
      for var Heir: string in DirectHeirs(Companion, AFinding.FilePath, AFinding.SymbolName) do
        if not MatchText(Heir, Known) then Exit(True);
  end;

begin
  if ACompanions = nil then Exit(AFindings);
  Result:= nil;
  var Asked: TArray<string>:= nil;
  for var Companion: ISymbolStore in ACompanions do Asked:= Asked + [TPath.GetFileName(Companion.DbPath)];
  for var Finding: TLintFinding in AFindings do
  begin
    var Kept: TLintFinding:= Finding;
    if SameText(Kept.RuleId, SPECULATIVE_GENERALITY_RULE) then
    begin
      if HasOtherHeir(Kept) then Continue;
      Kept.Message:= Kept.Message + ' No other heir in ' + string.Join(', ', Asked) + ' either.';
    end;
    Result:= Result + [Kept];
  end;
end;

end.
