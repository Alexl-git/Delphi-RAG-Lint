unit DRagLint.V270.OverrideDefault;

{ override-changes-default-param (2.7): a method declares another default value for a parameter than the method it
  overrides or the interface method it implements.

  A default value is filled in by the compiler at the call, from the declaration the variable's type shows it. With
  `procedure Save(Force: Boolean = False); virtual` and `procedure Save(Force: Boolean = True); override` the same object
  saves differently through a TBase and through a TChild variable.

  Compared is the nearest ancestor that declares the method with the same parameter types, and every interface the class
  lists (with that interface's ancestors); both may stand in another unit or in the platform library. VALUES are compared:
  False and 0, $FF and 255, a constant and its literal are the same. A value the index cannot tell -- a homonym, a cast, a
  text the index cut -- is no finding, and neither is a default that only one side declares: the compiler then asks the
  caller for the argument. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id.</summary>
  OVERRIDE_CHANGES_DEFAULT_RULE = 'override-changes-default-param';

/// <summary>Runs override-changes-default-param over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <param name="ALibStore">The platform library index, or nil; then a base method or interface of the library is not
/// compared.</param>
/// <returns>One 'warning' per parameter, on the overriding (implementing) declaration, naming both values and the other
/// declaration; one 'info' finding 'NOT RUN' when the index has no ancestor table (built before 0.94).</returns>
function CollectOverrideChangesDefault(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.V270.Support
  , DRagLint.V270.ConstValue
  ;

const
  MAX_CLIMB = 64;   { types visited per method; an ancestor cycle in a broken index ends here }

  SQL_METHODS =
    'SELECT m.id, m.name, m.signature, m.directives, m.file_id, m.start_line, m.start_col, m.parent_id, c.name AS owner, fi.path ' +
    'FROM symbols m JOIN symbols c ON c.id = m.parent_id JOIN files fi ON fi.id = m.file_id ' +
    'WHERE m.signature LIKE ''(%=%)%'' AND m.kind IN (''method'', ''constructor'') AND c.kind = ''class'' ' +
    'ORDER BY fi.path, m.start_line, m.start_col';
  SQL_ANCESTORS = 'SELECT ancestor_name, ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :p0 ORDER BY ordinal';
  SQL_SAME_NAME = 'SELECT m.signature, m.directives, m.file_id, m.start_line, fi.path FROM symbols m JOIN files fi ON fi.id = m.file_id ' +
    'WHERE m.parent_id = :p0 AND LOWER(m.name) = :p1';

type
  TParam = record
    Name, TypeText, Default: string;
  end;

  { A type in one of the two indexes. }
  TTypeRef = record
    Db    : TIndexReader;
    Id    : Int64;
    Name  : string;
    IsIntf: Boolean;
  end;

  TMethodRef = record
    Id, ClassId, FileId: Int64;
    Name, Signature, Directives, Owner, Path: string;
    Line, Col: Integer;
  end;

  { The method a default is compared with. }
  TOther = record
    Params: TArray<TParam>;
    Owner, Path: string;
    FileId: Int64;
    Line  : Integer;
    IsIntf, InLib: Boolean;
  end;

  TOverrideScan = class
  private
    FDb, FLibDb: TIndexReader;
    FConsts: TConstReader;
    FLibConsts: TConstReader;
    function AncestorsOf(const AType: TTypeRef): TArray<TTypeRef>;
    function FindIn(const AType: TTypeRef; const AMethod: TMethodRef; const AParams: TArray<TParam>; out AOther: TOther): Boolean;
    function Others(const AMethod: TMethodRef; const AParams: TArray<TParam>): TArray<TOther>;
    function Differ(const AMine: TParam; AFileId: Int64; const AOther: TOther; AIndex: Integer): Boolean;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    { The methods of project classes that declare a default value. }
    function Methods: TArray<TMethodRef>;
    { The findings of one method. }
    function Judge(const AMethod: TMethodRef): TArray<TLintFinding>;
  end;

{ Splits AText at ASep outside brackets and quotes. }
function SplitTop(const AText: string; ASep: Char): TArray<string>;
begin
  Result:= nil;
  var Depth: Integer:= 0;
  var Quoted: Boolean:= False;
  var From: Integer:= 1;
  for var I: Integer:= 1 to Length(AText) do
  begin
    if AText[I] = '''' then Quoted:= not Quoted;
    if Quoted then Continue;
    if CharInSet(AText[I], ['(', '[', '<']) then Inc(Depth)
    else if CharInSet(AText[I], [')', ']', '>']) then Dec(Depth)
    else if (AText[I] = ASep) and (Depth = 0) then
    begin
      Result:= Result + [Copy(AText, From, I - From)];
      From:= I + 1;
    end;
  end;
  Result:= Result + [Copy(AText, From, MaxInt)];
end;

{ The parameters of '(const A, B: T; C: U = 1): R'; nil when there are none or the text was cut. }
function ParamsOf(const ASignature: string): TArray<TParam>;
const
  MODES: array[0..2] of string = ('const', 'var', 'out');
begin
  Result:= nil;
  var S: string:= Trim(ASignature);
  if not S.StartsWith('(') then Exit;
  var Depth: Integer:= 0;
  var Close: Integer:= 0;
  var Quoted: Boolean:= False;
  for var I: Integer:= 1 to Length(S) do
  begin
    if S[I] = '''' then Quoted:= not Quoted
    else if not Quoted and (S[I] = '(') then Inc(Depth)
    else if not Quoted and (S[I] = ')') then Dec(Depth);
    if Depth = 0 then
    begin
      Close:= I;
      Break;
    end;
  end;
  if Close = 0 then Exit;
  for var Group: string in SplitTop(Copy(S, 2, Close - 2), ';') do
  begin
    var Text: string:= Trim(Group);
    while Text.StartsWith('[') and Text.Contains(']') do Text:= Trim(Copy(Text, Pos(']', Text) + 1, MaxInt));   { [ref] }
    var P: TParam:= Default(TParam);
    var Sides: TArray<string>:= SplitTop(Text, '=');
    if Length(Sides) = 2 then P.Default:= Trim(Sides[1]);
    var Parts: TArray<string>:= SplitTop(Sides[0], ':');
    if Length(Parts) > 1 then P.TypeText:= LowerCase(TypeLeaf(Parts[1]) + Copy(Trim(Parts[1]), Pos('<', Trim(Parts[1]) + '<'), MaxInt)).Replace(' ', '');
    for var One: string in Parts[0].Split([',']) do
    begin
      var Words: TArray<string>:= WordsOf(One);
      if Words = nil then Exit(nil);
      P.Name:= Words[High(Words)];
      if (Length(Words) = 1) and MatchText(P.Name, MODES) then Exit(nil);
      Result:= Result + [P];
    end;
  end;
end;

function SameTypes(const A, B: TArray<TParam>): Boolean;
begin
  Result:= Length(A) = Length(B);
  if Result then
    for var I: Integer:= 0 to High(A) do
      if A[I].TypeText <> B[I].TypeText then Exit(False);
end;

function HasWordIn(const ADirectives, AWord: string): Boolean;
begin
  Result:= MatchText(AWord, ADirectives.Split([' ']));
end;

constructor TOverrideScan.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FDb       := TIndexReader.Create(AStore);
  FLibDb    := TIndexReader.Create(ALibStore);
  FConsts   := TConstReader.Create(AStore, ALibStore);
  FLibConsts:= TConstReader.Create(if ALibStore = nil then AStore else ALibStore, nil);
end;

destructor TOverrideScan.Destroy;
begin
  FLibConsts.Free;
  FConsts.Free;
  FLibDb.Free;
  FDb.Free;
  inherited Destroy;
end;

function TOverrideScan.Methods: TArray<TMethodRef>;
begin
  Result:= nil;
  var Q: TFDQuery:= FDb.Open(SQL_METHODS, []);
  try
    while not Q.Eof do
    begin
      var M: TMethodRef;
      M.Id        := Q.FieldByName('id').AsLargeInt;  // dl:ok field-by-name-in-loop@57a8 -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per method; the names keep the SQL and the reader in step
      M.ClassId   := Q.FieldByName('parent_id').AsLargeInt;
      M.FileId    := Q.FieldByName('file_id').AsLargeInt;
      M.Name      := Q.FieldByName('name').AsString;
      M.Signature := Q.FieldByName('signature').AsString;
      M.Directives:= Q.FieldByName('directives').AsString;
      M.Owner     := Q.FieldByName('owner').AsString;
      M.Path      := Q.FieldByName('path').AsString;
      M.Line      := Q.FieldByName('start_line').AsInteger;
      M.Col       := Q.FieldByName('start_col').AsInteger;
      Result:= Result + [M];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The ancestors the type's declaration lists. One the project does not declare is looked up in the library, where only a
  single class or interface of that name counts. }
function TOverrideScan.AncestorsOf(const AType: TTypeRef): TArray<TTypeRef>;
begin
  Result:= nil;
  var Q: TFDQuery:= AType.Db.Open(SQL_ANCESTORS, [AType.Id]);
  try
    while not Q.Eof do
    begin
      var T: TTypeRef;
      T.Db  := AType.Db;
      T.Id  := Q.Fields[1].AsLargeInt;
      T.Name:= TypeLeaf(Q.Fields[0].AsString);
      if T.Id > 0 then
      begin
        T.IsIntf:= T.Db.Store.GetSymbolById(T.Id).Kind = skInterface;
        Result:= Result + [T];
      end
      else if FLibDb.Ready and (T.Db = FDb) then
      begin
        var Found: Integer:= 0;
        for var S: TSymbol in FLibDb.Store.FindSymbolsByExactName(T.Name) do
          if S.Kind in [skClass, skInterface] then
          begin
            Inc(Found);
            T.Db    := FLibDb;
            T.Id    := S.Id;
            T.IsIntf:= S.Kind = skInterface;
          end;
        if Found = 1 then Result:= Result + [T];
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The method of AType with AMethod's name and parameter types; in a class it must be virtual. }
function TOverrideScan.FindIn(const AType: TTypeRef; const AMethod: TMethodRef; const AParams: TArray<TParam>; out AOther: TOther): Boolean;
begin
  Result:= False;
  AOther:= Default(TOther);
  var Q: TFDQuery:= AType.Db.Open(SQL_SAME_NAME, [AType.Id, LowerCase(AMethod.Name)]);
  try
    while not (Result or Q.Eof) do
    begin
      var Dirs: string:= Q.FieldByName('directives').AsString;  // dl:ok field-by-name-in-loop@dc1b -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per method; the names keep the SQL and the reader in step
      AOther.Params:= ParamsOf(Q.FieldByName('signature').AsString);
      Result:= SameTypes(AOther.Params, AParams)
        and (AType.IsIntf or HasWordIn(Dirs, 'virtual') or HasWordIn(Dirs, 'dynamic') or HasWordIn(Dirs, 'override'));
      if Result then
      begin
        AOther.Owner := AType.Name;
        AOther.Path  := Q.FieldByName('path').AsString;
        AOther.FileId:= Q.FieldByName('file_id').AsLargeInt;
        AOther.Line  := Q.FieldByName('start_line').AsInteger;
        AOther.IsIntf:= AType.IsIntf;
        AOther.InLib := AType.Db = FLibDb;
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The nearest overridden method (only for an `override`), and the interface methods the class's own interface list asks for. }
function TOverrideScan.Others(const AMethod: TMethodRef; const AParams: TArray<TParam>): TArray<TOther>;
var
  Other: TOther;
begin
  Result:= nil;
  var Queue: TQueue<TTypeRef>:= TQueue<TTypeRef>.Create;
  try
    var Start: TTypeRef;
    Start.Db    := FDb;
    Start.Id    := AMethod.ClassId;
    Start.Name  := AMethod.Owner;
    Start.IsIntf:= False;
    var BaseDone: Boolean:= not HasWordIn(AMethod.Directives, 'override');
    for var A: TTypeRef in AncestorsOf(Start) do Queue.Enqueue(A);
    var Visited: Integer:= 0;
    while (Queue.Count > 0) and (Visited < MAX_CLIMB) do
    begin
      Inc(Visited);
      var T: TTypeRef:= Queue.Dequeue;
      if not T.IsIntf and BaseDone then Continue;
      if FindIn(T, AMethod, AParams, Other) then
      begin
        Result:= Result + [Other];
        if not T.IsIntf then BaseDone:= True;
        Continue;
      end;
      for var A: TTypeRef in AncestorsOf(T) do
        if A.IsIntf = T.IsIntf then Queue.Enqueue(A);   { an ancestor's interfaces are that ancestor's business }
    end;
  finally
    Queue.Free;
  end;
end;

function TOverrideScan.Differ(const AMine: TParam; AFileId: Int64; const AOther: TOther; AIndex: Integer): Boolean;
var
  Mine, Theirs: string;
begin
  var Its: TParam:= AOther.Params[AIndex];
  if (AMine.Default = '') or (Its.Default = '') or SameStr(LowerCase(AMine.Default).Replace(' ', ''), LowerCase(Its.Default).Replace(' ', ''))
    and not AMine.Default.Contains('''') then Exit(False);
  var Reader: TConstReader:= if AOther.InLib then FLibConsts else FConsts;
  Result:= FConsts.TryValue(AMine.Default, AFileId, AMine.TypeText, Mine) and Reader.TryValue(Its.Default, AOther.FileId, Its.TypeText, Theirs)
    and (Mine <> Theirs);
end;

function TOverrideScan.Judge(const AMethod: TMethodRef): TArray<TLintFinding>;
begin
  Result:= nil;
  var Params: TArray<TParam>:= ParamsOf(AMethod.Signature);
  if Params = nil then Exit;
  var Seen: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  try
    for var O: TOther in Others(AMethod, Params) do
      for var I: Integer:= 0 to High(Params) do
        if not Seen.ContainsKey(I) and Differ(Params[I], AMethod.FileId, O, I) then
        begin
          Seen.Add(I, True);   { one finding per parameter: the overridden method first, then the interfaces }
          var F: TLintFinding:= Default(TLintFinding);
          F.RuleId    := OVERRIDE_CHANGES_DEFAULT_RULE;
          F.Severity  := 'warning';
          F.FileId    := AMethod.FileId;
          F.FilePath  := AMethod.Path;
          F.StartLine := AMethod.Line;
          F.EndLine   := AMethod.Line;
          F.StartCol  := AMethod.Col;
          F.EndCol    := AMethod.Col + Length(AMethod.Name);
          F.SymbolName:= AMethod.Name;
          F.Message   := Format('%s.%s declares %s = %s, but %s.%s (%s:%d) declares %s = %s -- a call that leaves the argument out ' +
            'passes the default of the variable''s type, not of the object; give both the same value',
            [AMethod.Owner, AMethod.Name, Params[I].Name, Params[I].Default, O.Owner, AMethod.Name, ExtractFileName(O.Path), O.Line,
             O.Params[I].Name, O.Params[I].Default]);
          Result:= Result + [F];
        end;
  finally
    Seen.Free;
  end;
end;

function CollectOverrideChangesDefault(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  var Scan: TOverrideScan:= TOverrideScan.Create(AStore, ALibStore);
  try
    if not Scan.FDb.HasColumn('type_ancestors', 'ancestor_symbol_id') then
      Exit(NotRunFinding(AStore, OVERRIDE_CHANGES_DEFAULT_RULE, 'ancestor table (it was built before 0.94)'));
    for var M: TMethodRef in Scan.Methods do Result:= Result + Scan.Judge(M);
  finally
    Scan.Free;
  end;
end;

end.
