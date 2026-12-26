unit DRagLint.V270.FieldNeverRead;

{ field-written-never-read (2.7): a field of a class is assigned, and nothing reads it. The value is stored for nobody.

  WHICH FIELDS. Only fields that no other unit can see: private and strict private fields, and every field of a class
  declared in the implementation section. For these the declaring unit (with its include files) is the whole scope, so
  "never read" is exact whatever other projects compile the unit. A protected or public field of an interface-section class
  can be read by a unit this index does not hold and is not judged.

  THE PROOF is made twice. The index must hold at least one plain write of the field and no other reference to it (a read,
  a var / out argument, @, an Inc, a write through it, a property accessor). Then every place where the name stands in the
  unit's text must be the declaration, one of those writes, or a name the index binds to something else. A place in a
  string, in a directive, in a branch no configuration of the index compiled, in asm or in an include file is unexplained
  and keeps the field silent. So does a source file that changed since it was indexed.

  NEVER REPORTED: published fields and the unlabelled first section (streaming), a field or class with an attribute, all
  fields of a unit that asks RTTI for fields, a field whose type is an interface, a procedural type or a variant or
  contains one (the assignment keeps the object alive; a call through a procedural field is no stored read), a field
  written through a hard cast to its class (TAccess(X).FField := v: the class is a view of another object's memory), any
  field declared after one whose address is taken (the memory behind it can be read as another type, as TQueue<T> does), and
  records (their layout is the point).

  Equal findings: when GROUP_MIN or more classes declare a field of the same name and type that nothing reads -- generated
  code -- one finding stands for all of them, on the first declaration, with the count and the first class names. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id.</summary>
  FIELD_WRITTEN_NEVER_READ_RULE = 'field-written-never-read';

/// <summary>Runs field-written-never-read over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <param name="ALibStore">The platform library index, or nil. It tells whether a library type is an interface or a
/// procedural type; without it only the I-prefix of the name does.</param>
/// <returns>One 'hint' per field, on its declaration, in file and line order; one for a whole group of equal fields (see the
/// unit comment); one 'info' finding 'NOT RUN' when the index has no access modes (built before 1.65).</returns>
/// <remarks>Reads the source text of the units that declare a suspect.</remarks>
function CollectFieldWrittenNeverRead(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.V270.Support
  ;

const
  GROUP_MIN   = 5;   { this many equal declarations are one finding: a generated pattern, not single mistakes }
  GROUP_NAMES = 3;   { class names a group message spells out }
  { Names that read fields through RTTI: any of them in the unit silences its fields. }
  RTTI_READERS: array[0..3] of string = ('GetFields', 'GetField', 'GetDeclaredFields', 'TRttiField');

  SQL_SUSPECTS =
    'SELECT f.id, f.name, f.signature, f.file_id, f.start_line, f.start_col, p.name AS owner, fi.path ' +
    'FROM symbols f JOIN symbols p ON p.id = f.parent_id JOIN files fi ON fi.id = f.file_id ' +
    'WHERE f.kind = ''field'' AND p.kind = ''class'' AND f.modifiers <> ''published'' ' +
    'AND ((f.vis_explicit = 1 AND f.modifiers IN (''private'', ''strict private'')) ' +
    '  OR (p.section = ''implementation'' AND (f.vis_explicit = 1 OR COALESCE(p.heritage, '''') IN ('''', ''TObject'')))) ' +
    'AND EXISTS (SELECT 1 FROM refs r WHERE r.symbol_id = f.id AND (r.kind = ''write'' OR r.access_mode = ''write'')) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs r WHERE r.symbol_id = f.id AND r.kind <> ''write'' AND COALESCE(r.access_mode, '''') <> ''write'') ' +
    'AND NOT EXISTS (SELECT 1 FROM attributes a WHERE a.symbol_id = f.id OR a.symbol_id = p.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM symbols s JOIN refs r ON r.symbol_id = s.id WHERE s.parent_id = p.id AND s.kind = ''field'' AND r.access_mode = ''addr'' ' +
    'AND (s.start_line < f.start_line OR (s.start_line = f.start_line AND s.start_col < f.start_col))) ' +
    'ORDER BY fi.path, f.start_line, f.start_col';
  SQL_NAMED_REFS = 'SELECT symbol_id, kind, access_mode, start_line, start_col, receiver_text FROM refs ' +
    'WHERE file_id = :p0 AND LOWER(name_text) = :p1';
  SQL_NAMED_DECLS = 'SELECT id, start_line, start_col FROM symbols WHERE file_id = :p0 AND LOWER(name) = :p1';
  SQL_INCLUDES = 'SELECT inc_path FROM file_includes WHERE file_id = :p0';

type
  TSuspect = record
    Id, FileId: Int64;
    Name, TypeText, Owner, Path: string;
    Line, Col : Integer;
    Writes    : Integer;
    FirstWrite: Integer;
    { Equal name and type, any case: one generated field. }
    function GroupKey: string;
  end;

  TScan = class
  private
    FDb : TIndexReader;
    FLib: ISymbolStore;
    { place 'line|col' -> the symbol bound there, or 0 }
    function BoundPlaces(const ASuspect: TSuspect; out ACastWrite: Boolean; out AWriteLines: TArray<Integer>): TDictionary<string, Int64>;
    function IncludesNeverName(const ASuspect: TSuspect): Boolean;
    function ReadsFieldsByRtti(const APath: string): Boolean;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    { The fields the index holds only writes of. }
    function Suspects: TArray<TSuspect>;
    { Whether the source text agrees that nothing reads the field; fills the write count. }
    function NeverRead(var ASuspect: TSuspect): Boolean;
  end;

function TSuspect.GroupKey: string;
begin
  Result:= LowerCase(Name + '|' + TypeText);
end;

function PlaceKey(ALine, ACol: Integer): string;
begin
  Result:= IntToStr(ALine) + '|' + IntToStr(ACol);
end;

constructor TScan.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FDb := TIndexReader.Create(AStore);
  FLib:= ALibStore;
end;

destructor TScan.Destroy;
begin
  FDb.Free;
  inherited Destroy;
end;

function TScan.Suspects: TArray<TSuspect>;
begin
  Result:= nil;
  var Q: TFDQuery:= FDb.Open(SQL_SUSPECTS, []);
  try
    while not Q.Eof do
    begin
      var S: TSuspect:= Default(TSuspect);
      S.Id      := Q.FieldByName('id').AsLargeInt;  // dl:ok field-by-name-in-loop@1c85 -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per suspect; the names keep the SQL and the reader in step
      S.FileId  := Q.FieldByName('file_id').AsLargeInt;
      S.Name    := Q.FieldByName('name').AsString;
      S.TypeText:= Q.FieldByName('signature').AsString;
      S.Owner   := Q.FieldByName('owner').AsString;
      S.Path    := Q.FieldByName('path').AsString;
      S.Line    := Q.FieldByName('start_line').AsInteger;
      S.Col     := Q.FieldByName('start_col').AsInteger;
      Result:= Result + [S];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TScan.BoundPlaces(const ASuspect: TSuspect; out ACastWrite: Boolean; out AWriteLines: TArray<Integer>): TDictionary<string, Int64>;
var
  Q: TFDQuery;
begin
  ACastWrite := False;
  AWriteLines:= nil;
  var Low: string:= LowerCase(ASuspect.Name);
  Result:= TDictionary<string, Int64>.Create;
  try
    Q:= FDb.Open(SQL_NAMED_REFS, [ASuspect.FileId, Low]);
    try
      while not Q.Eof do
      begin
        var Id: Int64:= Q.FieldByName('symbol_id').AsLargeInt;   { 0 when unbound }  // dl:ok field-by-name-in-loop@5e22 -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per suspect; the names keep the SQL and the reader in step
        var Key: string:= PlaceKey(Q.FieldByName('start_line').AsInteger, Q.FieldByName('start_col').AsInteger);
        var Known: Int64;
        if (Id > 0) or not Result.TryGetValue(Key, Known) then Result.AddOrSetValue(Key, Id);
        if Id = ASuspect.Id then
        begin
          AWriteLines:= AWriteLines + [Q.FieldByName('start_line').AsInteger];
          if StartsText(ASuspect.Owner + '(', Q.FieldByName('receiver_text').AsString) then ACastWrite:= True;
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Q:= FDb.Open(SQL_NAMED_DECLS, [ASuspect.FileId, Low]);
    try
      while not Q.Eof do
      begin
        Result.AddOrSetValue(PlaceKey(Q.FieldByName('start_line').AsInteger, Q.FieldByName('start_col').AsInteger), Q.FieldByName('id').AsLargeInt);  // dl:ok field-by-name-in-loop@286d -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per suspect; the names keep the SQL and the reader in step
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ An include file that names the field, or that cannot be read, may read it. }
function TScan.IncludesNeverName(const ASuspect: TSuspect): Boolean;
begin
  Result:= True;
  var Q: TFDQuery:= FDb.Open(SQL_INCLUDES, [ASuspect.FileId]);
  try
    while Result and not Q.Eof do
    begin
      var Src: TSourceText:= FDb.TextOf(Q.Fields[0].AsString);
      Result:= Src.Readable and (Src.Places(ASuspect.Name) = nil);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TScan.ReadsFieldsByRtti(const APath: string): Boolean;
begin
  Result:= False;
  for var W: string in RTTI_READERS do
    if FDb.TextOf(APath).Places(W) <> nil then Exit(True);
end;

function TScan.NeverRead(var ASuspect: TSuspect): Boolean;
var
  CastWrite : Boolean;
  WriteLines: TArray<Integer>;
  Bound     : Int64;
begin
  Result:= False;
  var Src: TSourceText:= FDb.TextOf(ASuspect.Path);
  if not Src.Readable or HoldsLifetimeOrCode(FDb.Store, FLib, ASuspect.TypeText, ASuspect.FileId) then Exit;
  var Places: TDictionary<string, Int64>:= BoundPlaces(ASuspect, CastWrite, WriteLines);
  try
    if CastWrite or (WriteLines = nil) then Exit;
    for var At: TWordAt in Src.Places(ASuspect.Name) do
      if At.InText or not Places.TryGetValue(PlaceKey(At.Line, At.Col), Bound) or (Bound <= 0) then Exit;
  finally
    Places.Free;
  end;
  if not IncludesNeverName(ASuspect) or ReadsFieldsByRtti(ASuspect.Path) then Exit;
  TArray.Sort<Integer>(WriteLines);
  ASuspect.Writes    := Length(WriteLines);
  ASuspect.FirstWrite:= WriteLines[0];
  Result:= True;
end;

function FindingOf(const ASuspect: TSuspect; const AOthers: TArray<string>): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId    := FIELD_WRITTEN_NEVER_READ_RULE;
  Result.Severity  := 'hint';
  Result.FileId    := ASuspect.FileId;
  Result.FilePath  := ASuspect.Path;
  Result.StartLine := ASuspect.Line;
  Result.EndLine   := ASuspect.Line;
  Result.StartCol  := ASuspect.Col;
  Result.EndCol    := ASuspect.Col + Length(ASuspect.Name);
  Result.SymbolName:= ASuspect.Name;
  var Where: string:= if ASuspect.Writes = 1 then Format('line %d', [ASuspect.FirstWrite])
    else Format('%d places, first line %d', [ASuspect.Writes, ASuspect.FirstWrite]);
  Result.Message:= Format('Field %s.%s is assigned (%s) but nothing reads it -- remove the field with its assignments, or use it where it was meant',
    [ASuspect.Owner, ASuspect.Name, Where]);
  if AOthers = nil then Exit;
  var Names: string:= string.Join(', ', Copy(AOthers, 0, GROUP_NAMES));
  if Length(AOthers) > GROUP_NAMES then Names:= Names + ', ..';
  Result.Message:= Result.Message + Format('. The same field is assigned and never read in %d more classes (%s); this one finding stands for all of them',
    [Length(AOthers), Names]);
end;

function CollectFieldWrittenNeverRead(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  var Scan: TScan:= TScan.Create(AStore, ALibStore);
  var Groups: TObjectDictionary<string, TList<TSuspect>>:= TObjectDictionary<string, TList<TSuspect>>.Create([doOwnsValues]);
  try
    if not Scan.FDb.HasColumn('refs', 'access_mode') then
      Exit(NotRunFinding(AStore, FIELD_WRITTEN_NEVER_READ_RULE, 'access modes (it was built before 1.65)'));
    var Kept: TArray<TSuspect>:= nil;
    for var One: TSuspect in Scan.Suspects do
    begin
      var S: TSuspect:= One;
      if not Scan.NeverRead(S) then Continue;
      Kept:= Kept + [S];
      var L: TList<TSuspect>;
      if not Groups.TryGetValue(S.GroupKey, L) then
      begin
        L:= TList<TSuspect>.Create;
        Groups.Add(S.GroupKey, L);
      end;
      L.Add(S);
    end;
    for var S: TSuspect in Kept do   { file and line order: SQL_SUSPECTS }
    begin
      var L: TList<TSuspect>:= Groups[S.GroupKey];
      if L.Count < GROUP_MIN then Result:= Result + [FindingOf(S, nil)]
      else if L[0].Id = S.Id then
      begin
        var Others: TArray<string>:= nil;
        for var I: Integer:= 1 to L.Count - 1 do Others:= Others + [L[I].Owner];
        Result:= Result + [FindingOf(S, Others)];
      end;
    end;
  finally
    Groups.Free;
    Scan.Free;
  end;
end;

end.
