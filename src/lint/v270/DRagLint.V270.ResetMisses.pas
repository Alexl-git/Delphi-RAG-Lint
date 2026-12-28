unit DRagLint.V270.ResetMisses;

{ reset-misses-field (2.7): a parameterless Clear, Reset or Initialize sets most fields of its class or record to a fixed
  value and leaves one out. After the reset the object still carries the old value of that field.

  A routine is judged only when it IS a reset: nearly every statement is an assignment of a literal, a constant or
  Default(..) (SHARE_ASSIGN), it sets at least MIN_SET fields itself, and MIN_SHARE of the class's own value fields are
  handled. A field is handled when the routine, or any routine it calls (an inherited one and an override it reaches
  included), names it in any way: assigned, passed, read, set through a property.

  A field that is left out is reported only when all hold:
    * its type is a value type the index knows: not a class, an interface, a procedural type or a variant -- an object, a
      service or a callback belongs to the owner's lifetime, not to a reset;
    * something other than a constructor, the destructor or this routine can change it (a method, a property that writes
      it): a value fixed at construction has nothing to reset;
    * its name does not say it is a reference count, an update / lock counter or a lock;
    * the routine does not name it, not even in a comment: "FOwnerId stays" is an answer;
    * the index holds a call of the routine (or of the method it overrides or implements) from outside construction. One
      that only a constructor or AfterConstruction runs meets a new object, whose fields are empty: nothing survives.
  Only the class's own fields are judged; the ancestor's reset answers for the inherited ones. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id.</summary>
  RESET_MISSES_FIELD_RULE = 'reset-misses-field';

/// <summary>Runs reset-misses-field over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <param name="ALibStore">The platform library index, or nil. It tells whether a library type is a class; a type neither
/// index knows is treated as one, so its field is not reported.</param>
/// <returns>One 'warning' per routine that leaves fields out, on the header of its body, naming the fields; one 'info'
/// finding 'NOT RUN' when the index has no access modes (built before 1.65).</returns>
/// <remarks>Reads the source text of the units that declare such a routine.</remarks>
function CollectResetMissesField(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.V270.Support
  ;

const
  MIN_SET      = 3;     { fields the routine assigns itself }
  MIN_SHARE    = 0.7;   { handled fields / value fields of the class }
  SHARE_ASSIGN = 0.8;   { assignments of a fixed value / statements }
  MAX_ROUTINES = 200;   { call closure; a larger one is no reset }
  MAX_NAMED    = 5;     { left-out fields a message spells out }

  SQL_ROUTINES =
    'SELECT m.id, m.name, m.parent_id, c.name AS owner, m.file_id, fi.path, m.impl_start_line, m.impl_end_line, m.signature ' +
    'FROM symbols m JOIN symbols c ON c.id = m.parent_id JOIN files fi ON fi.id = m.file_id ' +
    'WHERE LOWER(m.name) IN (''clear'', ''reset'', ''initialize'') AND c.kind IN (''class'', ''record'') ' +
    'AND m.impl_start_line > 0 AND COALESCE(m.is_class_method, 0) = 0 AND COALESCE(m.signature, '''') = '''' ' +
    'AND (SELECT COUNT(*) FROM symbols x WHERE x.parent_id = c.id AND x.kind = ''field'') > 3 ' +
    'ORDER BY fi.path, m.impl_start_line';
  SQL_FIELDS = 'SELECT id, name, signature FROM symbols WHERE parent_id = :p0 AND kind = ''field'' ORDER BY start_line, start_col';
  SQL_USES =
    'SELECT r.symbol_id, r.name_text, ma.member_symbol_id, ma.accessor_symbol_id, ce.target_symbol_id FROM refs r ' +
    'LEFT JOIN member_accesses ma ON ma.ref_id = r.id LEFT JOIN call_edges ce ON ce.ref_id = r.id WHERE r.enclosing_symbol_id = :p0';
  SQL_OVERRIDES = 'SELECT d.impl_symbol_id FROM dispatch_edges d JOIN symbols i ON i.id = d.impl_symbol_id ' +
    'WHERE d.base_symbol_id = :p0 AND i.parent_id = :p1';
  SQL_CHANGED_ELSEWHERE =
    'SELECT r.kind, r.start_line, r.start_col, fi.path FROM refs r JOIN files fi ON fi.id = r.file_id ' +
    'LEFT JOIN symbols e ON e.id = r.enclosing_symbol_id WHERE r.symbol_id = :p0 ' +
    'AND (r.kind IN (''write'', ''write-through'', ''property-spec'') OR r.access_mode IN (''write'', ''readwrite'', ''var'')) ' +
    'AND (e.id IS NULL OR (e.id <> :p1 AND e.kind NOT IN (''constructor'', ''destructor'')))';

  SQL_CALLERS = 'SELECT DISTINCT e.id, e.name, e.kind FROM call_edges ce JOIN refs r ON r.id = ce.ref_id ' +
    'LEFT JOIN symbols e ON e.id = r.enclosing_symbol_id WHERE ce.target_symbol_id = :p0';
  SQL_BASES = 'SELECT base_symbol_id FROM dispatch_edges WHERE impl_symbol_id = :p0';

  { A value a reset assigns: a literal, a constant or enum value, a typed cast of one, an empty set, Default(..). }
  FIXED_VALUE_RE = '^(?:[-+]?\$?[0-9][0-9a-f.]*(?:e[-+]?[0-9]+)?|''\s*''|#\$?[0-9a-f]+|\[\s*\]|[a-z_]\w*|t[a-z_]\w*\.\w+|' +
    'default\s*\([\w.<>, ]+\)|[a-z_]\w*\s*\(\s*[-+]?\$?[0-9a-f]+\s*\))$';
  { A statement that also empties state but assigns nothing: it counts neither way. }
  NEUTRAL_RE = '^(?:inherited\b.*|(?:freeandnil|setlength|finalize|fillchar)\s*\(.*|[\w.]+\.(?:clear|reset|free)(?:\s*\(\s*\))?)$';
  TARGET_RE  = '^(?:self\s*\.\s*)?[a-z_]\w*$';
  { Counters and locks a reset must leave alone. }
  KEPT_NAME_RE = '(?:ref|update|lock|nest|busy|disable)\w*(?:count|level|depth|counter)$|(?:lock|mutex|crit|critsec|section|monitor)$';
  LEAD_WORDS: array[0..4] of string = ('begin', 'try', 'finally', 'end', 'except');

type
  TRoutine = record
    Id, ClassId, FileId: Int64;
    Name, Owner, Path  : string;
    First, Last        : Integer;
  end;

  TFieldRow = record
    Id: Int64;
    Name, TypeText: string;
  end;

  { What a routine and everything it calls names. }
  TNamed = class
  public
    Ids  : TDictionary<Int64, Boolean>;
    Names: TDictionary<string, Boolean>;   { lower case; references the index could not bind }
    constructor Create;
    destructor Destroy; override;
  end;

  TResetScan = class
  private
    FDb : TIndexReader;
    FLib: ISymbolStore;
    function Fields(AClassId: Int64): TArray<TFieldRow>;
    function NamedBy(const ARoutine: TRoutine): TNamed;
    procedure VisitRoutine(AId: Int64; const ANamed: TNamed; const AQueue: TQueue<Int64>);
    function ChangedElsewhere(AFieldId, ARoutineId: Int64): Boolean;
    function IsValueField(const AField: TFieldRow; AFileId: Int64): Boolean;
    function RunsOnUsedObject(const ARoutine: TRoutine): Boolean;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    { The parameterless Clear / Reset / Initialize bodies of classes with more than three fields. }
    function Routines: TArray<TRoutine>;
    { The fields ARoutine leaves out; nil when it is no reset or complete. AHandled of ATotal fields are set. }
    function LeftOut(const ARoutine: TRoutine; out AHandled, ATotal: Integer): TArray<string>;
  end;

constructor TNamed.Create;
begin
  inherited Create;
  Ids  := TDictionary<Int64, Boolean>.Create;
  Names:= TDictionary<string, Boolean>.Create;
end;

destructor TNamed.Destroy;
begin
  Names.Free;
  Ids.Free;
  inherited Destroy;
end;

{ AStatement without the block keywords in front of it. }
function WithoutLead(const AStatement: string): string;
begin
  Result:= Trim(AStatement);
  var Again: Boolean:= True;
  while Again do
  begin
    Again:= False;
    for var W: string in LEAD_WORDS do
      if StartsText(W, Result) and ((Length(Result) = Length(W)) or not IsNameChar(Result[Length(W) + 1])) then
      begin
        Result:= Trim(Copy(Result, Length(W) + 1, MaxInt));
        Again := True;
      end;
  end;
end;

{ Whether the lower-case, blanked body is a reset; ATargets: the names it assigns a fixed value to. }
function IsReset(const ABody: string; out ATargets: TDictionary<string, Boolean>): Boolean;
begin
  ATargets:= TDictionary<string, Boolean>.Create;
  var Fixed: Integer:= 0;
  var Other: Integer:= 0;
  var Neutral: TRegEx:= TRegEx.Create(NEUTRAL_RE, [roSingleLine]);
  var Target : TRegEx:= TRegEx.Create(TARGET_RE);
  var Value  : TRegEx:= TRegEx.Create(FIXED_VALUE_RE);
  for var Piece: string in ABody.Split([';']) do
  begin
    var S: string:= WithoutLead(Piece);
    if (S = '') or Neutral.IsMatch(S) then Continue;
    var P: Integer:= Pos(':=', S);
    if (P > 0) and Target.IsMatch(Trim(Copy(S, 1, P - 1))) and Value.IsMatch(Trim(Copy(S, P + Length(':='), MaxInt))) then
    begin
      Inc(Fixed);
      var Words: TArray<string>:= WordsOf(Copy(S, 1, P - 1));
      ATargets.AddOrSetValue(Words[High(Words)], True);
    end
    else Inc(Other);
  end;
  Result:= (Fixed >= MIN_SET) and (Fixed >= SHARE_ASSIGN * (Fixed + Other));
end;

constructor TResetScan.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FDb := TIndexReader.Create(AStore);
  FLib:= ALibStore;
end;

destructor TResetScan.Destroy;
begin
  FDb.Free;
  inherited Destroy;
end;

function TResetScan.Routines: TArray<TRoutine>;
begin
  Result:= nil;
  var Q: TFDQuery:= FDb.Open(SQL_ROUTINES, []);
  try
    while not Q.Eof do
    begin
      var R: TRoutine;
      R.Id     := Q.FieldByName('id').AsLargeInt;  // dl:ok field-by-name-in-loop@7c6b -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per routine; the names keep the SQL and the reader in step
      R.ClassId:= Q.FieldByName('parent_id').AsLargeInt;
      R.FileId := Q.FieldByName('file_id').AsLargeInt;
      R.Name   := Q.FieldByName('name').AsString;
      R.Owner  := Q.FieldByName('owner').AsString;
      R.Path   := Q.FieldByName('path').AsString;
      R.First  := Q.FieldByName('impl_start_line').AsInteger;
      R.Last   := Q.FieldByName('impl_end_line').AsInteger;
      Result:= Result + [R];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TResetScan.Fields(AClassId: Int64): TArray<TFieldRow>;
begin
  Result:= nil;
  var Q: TFDQuery:= FDb.Open(SQL_FIELDS, [AClassId]);
  try
    while not Q.Eof do
    begin
      var F: TFieldRow;
      F.Id      := Q.Fields[0].AsLargeInt;
      F.Name    := Q.Fields[1].AsString;
      F.TypeText:= Q.Fields[2].AsString;
      Result:= Result + [F];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Adds what routine AId names to ANamed and the routines it calls to AQueue. }
procedure TResetScan.VisitRoutine(AId: Int64; const ANamed: TNamed; const AQueue: TQueue<Int64>);
begin
  var Q: TFDQuery:= FDb.Open(SQL_USES, [AId]);
  try
    while not Q.Eof do
    begin
      if Q.FieldByName('symbol_id').IsNull then ANamed.Names.AddOrSetValue(LowerCase(Q.FieldByName('name_text').AsString), True);  // dl:ok field-by-name-in-loop@81a2 -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per routine; the names keep the SQL and the reader in step
      for var Column: string in TArray<string>.Create('symbol_id', 'member_symbol_id', 'accessor_symbol_id', 'target_symbol_id') do
      begin
        var Id: Int64:= Q.FieldByName(Column).AsLargeInt;
        if (Id <= 0) or ANamed.Ids.ContainsKey(Id) then Continue;
        ANamed.Ids.Add(Id, True);
        AQueue.Enqueue(Id);   { a field or a type has no references of its own: the visit is empty }
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TResetScan.NamedBy(const ARoutine: TRoutine): TNamed;
begin
  Result:= TNamed.Create;
  var Queue: TQueue<Int64>:= TQueue<Int64>.Create;
  try
    Queue.Enqueue(ARoutine.Id);
    var Visited: Integer:= 0;
    while (Queue.Count > 0) and (Visited < MAX_ROUTINES) do
    begin
      var Id: Int64:= Queue.Dequeue;
      Inc(Visited);
      VisitRoutine(Id, Result, Queue);
      var Q: TFDQuery:= FDb.Open(SQL_OVERRIDES, [Id, ARoutine.ClassId]);   { a virtual callee: this class's own override runs }
      try
        while not Q.Eof do
        begin
          if Result.Ids.TryAdd(Q.Fields[0].AsLargeInt, True) then Queue.Enqueue(Q.Fields[0].AsLargeInt);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Queue.Free;
  end;
end;

{ A property accessor counts only as the `write` one, which the text in front of the name says. }
function TResetScan.ChangedElsewhere(AFieldId, ARoutineId: Int64): Boolean;
begin
  Result:= False;
  var Q: TFDQuery:= FDb.Open(SQL_CHANGED_ELSEWHERE, [AFieldId, ARoutineId]);
  try
    while not (Result or Q.Eof) do
    begin
      if Q.FieldByName('kind').AsString <> 'property-spec' then Result:= True  // dl:ok field-by-name-in-loop@8f27 -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per routine; the names keep the SQL and the reader in step
      else
      begin
        var Line: Integer:= Q.FieldByName('start_line').AsInteger;
        var Before: string:= Copy(FDb.TextOf(Q.FieldByName('path').AsString).CodeOf(Line, Line), 1, Q.FieldByName('start_col').AsInteger - 1);
        Result:= EndsText('write', TrimRight(Before));
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TResetScan.IsValueField(const AField: TFieldRow; AFileId: Int64): Boolean;
begin
  Result:= not TRegEx.IsMatch(LowerCase(AField.Name), KEPT_NAME_RE) and not IsClassOrUnknown(FDb.Store, FLib, AField.TypeText, AFileId)
    and not HoldsLifetimeOrCode(FDb.Store, FLib, AField.TypeText, AFileId);
end;

{ Whether a call from outside construction reaches the routine: directly, through the method it overrides or implements, or
  through an override that calls it by `inherited`. }
function TResetScan.RunsOnUsedObject(const ARoutine: TRoutine): Boolean;
var
  Q: TFDQuery;
begin
  Result:= False;
  var Seen : TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var Queue: TQueue<Int64>:= TQueue<Int64>.Create;
  try
    Seen.Add(ARoutine.Id, True);
    Queue.Enqueue(ARoutine.Id);
    while (Queue.Count > 0) and not Result do
    begin
      var Id: Int64:= Queue.Dequeue;
      Q:= FDb.Open(SQL_BASES, [Id]);
      try
        while not Q.Eof do
        begin
          if Seen.TryAdd(Q.Fields[0].AsLargeInt, True) then Queue.Enqueue(Q.Fields[0].AsLargeInt);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
      Q:= FDb.Open(SQL_CALLERS, [Id]);
      try
        while not (Result or Q.Eof) do
        begin
          var Caller: Int64 := Q.FieldByName('id').AsLargeInt;  // dl:ok field-by-name-in-loop@cb9e -- REVIEWED 2026-12-24 NEWRULE27-A: a few rows per routine; the names keep the SQL and the reader in step
          var Name  : string:= Q.FieldByName('name').AsString;
          if SameText(Name, ARoutine.Name) then   { an override's `inherited`: its callers decide }
          begin
            if Seen.TryAdd(Caller, True) then Queue.Enqueue(Caller);
          end
          else if (Q.FieldByName('kind').AsString <> 'constructor') and not SameText(Name, 'AfterConstruction') then Result:= True;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Queue.Free;
    Seen.Free;
  end;
end;

function TResetScan.LeftOut(const ARoutine: TRoutine; out AHandled, ATotal: Integer): TArray<string>;
var
  Targets: TDictionary<string, Boolean>;
begin
  Result  := nil;
  AHandled:= 0;
  ATotal  := 0;
  var Src: TSourceText:= FDb.TextOf(ARoutine.Path);
  if not Src.Readable then Exit;
  var Raw : string:= LowerCase(Src.RawOf(ARoutine.First, ARoutine.Last));
  var Code: string:= LowerCase(Src.CodeOf(ARoutine.First, ARoutine.Last));
  var Head: TMatch:= TRegEx.Match(Code, '\bbegin\b');
  if not Head.Success or TRegEx.IsMatch(Copy(Code, 1, Head.Index), ';[\s\S]*\b(?:procedure|function)\b') then Exit;   { nested routines: not read }
  var Body: string:= Copy(Code, Head.Index + Head.Length, MaxInt);
  if TRegEx.IsMatch(Body, '\bself\b(?!\s*\.)') then Exit;   { Self:= Default(..), FillChar(Self, ..), Self handed on }
  try
    if not IsReset(Body, Targets) then Exit;
    var Named: TNamed:= NamedBy(ARoutine);
    try
      var Own: Integer:= 0;
      for var F: TFieldRow in Fields(ARoutine.ClassId) do
      begin
        if Targets.ContainsKey(LowerCase(F.Name)) then Inc(Own);
        var Handled: Boolean:= Targets.ContainsKey(LowerCase(F.Name)) or Named.Ids.ContainsKey(F.Id) or Named.Names.ContainsKey(LowerCase(F.Name))
          or TRegEx.IsMatch(Raw, '\b' + LowerCase(F.Name) + '\b');
        if not Handled and not IsValueField(F, ARoutine.FileId) then Continue;
        Inc(ATotal);
        if Handled then Inc(AHandled)
        else if ChangedElsewhere(F.Id, ARoutine.Id) then Result:= Result + [F.Name];
      end;
      if (Own < MIN_SET) or (AHandled < MIN_SHARE * ATotal) or ((Result <> nil) and not RunsOnUsedObject(ARoutine)) then Result:= nil;
    finally
      Named.Free;
    end;
  finally
    Targets.Free;
  end;
end;

function CollectResetMissesField(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  Handled, Total: Integer;
begin
  Result:= nil;
  if AStore = nil then Exit;
  var Scan: TResetScan:= TResetScan.Create(AStore, ALibStore);
  try
    if not Scan.FDb.HasColumn('refs', 'access_mode') then
      Exit(NotRunFinding(AStore, RESET_MISSES_FIELD_RULE, 'access modes (it was built before 1.65)'));
    for var R: TRoutine in Scan.Routines do
    begin
      var Missing: TArray<string>:= Scan.LeftOut(R, Handled, Total);
      if Missing = nil then Continue;
      var Names: string:= string.Join(', ', Copy(Missing, 0, MAX_NAMED));
      if Length(Missing) > MAX_NAMED then Names:= Names + ', ..';
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId    := RESET_MISSES_FIELD_RULE;
      F.Severity  := 'warning';
      F.FileId    := R.FileId;
      F.FilePath  := R.Path;
      F.StartLine := R.First;
      F.EndLine   := R.First;
      F.StartCol  := 1;
      F.EndCol    := 1;
      F.SymbolName:= R.Owner + '.' + R.Name;
      F.Message   := Format('%s.%s sets %d of %d fields but not %s -- the old value survives the reset; set it here, or name it in a comment that says why it stays',
        [R.Owner, R.Name, Handled, Total, Names]);
      Result:= Result + [F];
    end;
  finally
    Scan.Free;
  end;
end;

end.
