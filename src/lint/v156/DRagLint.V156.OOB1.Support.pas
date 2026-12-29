unit DRagLint.V156.OOB1.Support;

{ Wave v156 lane OOB-1 -- helpers of DRagLint.V156.OOB1 (private to the lane).

  field-could-be-local (G-23): a PRIVATE field of a class that is referenced inside ONE routine of
  its own file only, and whose first reference in that routine is a write. The state never outlives
  a call, so a local variable does the same job. Silent when it cannot prove that: a reference
  outside any routine body (property accessor, initialization), a second routine, a second file,
  a first reference that reads (a cache), a qualified access of the same name elsewhere in the
  file (another class of the unit may reach the private field), an attribute on the field, an
  anonymous method in the routine, a published or non-private field, a type that counts references
  (an interface: the field keeps its object alive after the routine) unless the routine ends by
  setting the field to nil.

  repeated-string-literal (G-25): the same string literal of 9 or more characters typed at 5 or
  more sites of the project (kind `literal` of source `pas`; units whose file name holds `test`
  are neither counted nor reported). One finding per literal text, at its first site. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Evaluates field-could-be-local and repeated-string-literal over one project index.</summary>
  /// <remarks>
  /// Stateless; class methods only. Reads the store, never writes it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V156.OOB1.TV156OOB1Rules.CheckFile (DRagLint.V156.OOB1.pas), DRagLint.V156.OOB1.TV156OOB1Rules.CheckProject (DRagLint.V156.OOB1.pas)</para>
  /// <para>Used in units: DRagLint.V156.OOB1</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOOB1Checks = class
  public
    /// <summary>Private fields of one file that live inside a single routine.</summary>
    /// <param name="AStore">Project index; nil returns nil.</param>
    /// <param name="ALibStore">Platform library index, for the type of a field; nil = none.</param>
    /// <param name="AFileId">files.id of APath in AStore; 0 returns nil.</param>
    /// <param name="APath">The file path stamped on each finding.</param>
    /// <param name="ARuleId">Rule id to stamp on each finding.</param>
    /// <returns>One hint per field, at its declaration; nil when none.</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.OOB1.TV156OOB1Rules.CheckFile (DRagLint.V156.OOB1.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Core.Interfaces.ISymbolStore.GetAttributes, DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Core.Interfaces.ISymbolStore.HasAttributes, DRagLint.V156.OOB1.Support.IsPrivateField, DRagLint.V156.OOB1.Support.RoutineHasAnonymous, DRagLint.V156.OOB1.Support.WriteIsUnconditional, System.Generics.Collections.TDictionary.Add (+12 more)</para>
    /// <para>Complexity: 33 (cyclomatic, outer body), 106 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAttributes"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.HasAttributes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FieldsCouldBeLocal(const AStore, ALibStore: ISymbolStore; AFileId: Int64;
      const APath, ARuleId: string): TArray<TLintFinding>; static;
    /// <summary>String literals typed at 5 or more sites of the project.</summary>
    /// <param name="AStore">Project index; nil returns nil.</param>
    /// <param name="ARuleId">Rule id to stamp on each finding.</param>
    /// <returns>One hint per repeated text, at its first site (file path, then line); nil when none.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// Cost: one GetLiteralsByKind per indexed file. Meant for lint-all only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.OOB1.TV156OOB1Rules.CheckProject (DRagLint.V156.OOB1.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetLiteralsByKind, DRagLint.Diagnostics.TestUnits.IsTestSource, DRagLint.V156.OOB1.Support.InExternalClause, DRagLint.V156.OOB1.Support.IsDataAccessText, DRagLint.V156.OOB1.Support.IsGeneratedUnitHeader, DRagLint.V156.OOB1.Support.ReadLinesOf, System.Generics.Collections.TDictionary.AddOrSetValue (+12 more)</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 70 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetLiteralsByKind"/>
    /// <seealso cref="DRagLint.Diagnostics.TestUnits.IsTestSource"/>
    /// <seealso cref="DRagLint.V156.OOB1.Support.InExternalClause"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RepeatedLiterals(const AStore: ISymbolStore; const ARuleId: string): TArray<TLintFinding>; static;
  end;

/// <summary>Whether the heading of a unit says that a tool wrote it and forbids editing.</summary>
/// <param name="ALines">The source, by line.</param>
/// <returns>True when a comment before the first section names a generator and says do not edit / do not modify.</returns>
function IsGeneratedUnitHeader(const ALines: TArray<string>): Boolean;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , System.Math
  , DRagLint.Diagnostics.TestUnits
  , DRagLint.V312.KeepsAlive
  ;

const
  MIN_LITERAL_LEN = 9;
  MIN_LITERAL_SITES = 5;
  COL_WEIGHT = 1000;  // a line difference outweighs any column difference when ordering two sites

function IsPrivateField(const ASym: TSymbol): Boolean;
begin
  var Mods: string:= Trim(LowerCase(ASym.Modifiers));
  Result:= (ASym.Kind = skField) and ((Mods = 'private') or (Mods = 'strict private'));
end;

{ True when the write at (ALine, ACol) is a statement of the routine body itself: at begin-depth 1 and not behind then / else /
  do / of / a case label. A conditional write proves nothing about the next call, so the field may be state (v156 FP-1). }
function WriteIsUnconditional(const ALines: TArray<string>; AFromLine, ALine, ACol: Integer): Boolean;
begin
  Result:= False;
  try
    var Lines: TArray<string>:= ALines;
    var Body: TStringBuilder:= TStringBuilder.Create;
    try
      for var I: Integer:= AFromLine to ALine do
        if InRange(I, 1, Length(Lines)) then
          if I = ALine then Body.Append(Copy(Lines[I - 1], 1, ACol - 1)) else Body.AppendLine(Lines[I - 1]);
      var Text: string:= TRegEx.Replace(Body.ToString, '//[^\r\n]*|\{[^}]*\}|\(\*.*?\*\)|''[^''\r\n]*''', ' ', [roSingleLine]);
      var Depth: Integer:= 0;
      var Prefix: string:= '';
      for var M: TMatch in TRegEx.Matches(Text, '\b(begin|try|case|asm|end|finally|except|repeat|else|then|do|of)\b|;', [roIgnoreCase]) do
      begin
        var Tok: string:= LowerCase(M.Value);
        if (Tok = 'begin') or (Tok = 'try') or (Tok = 'case') or (Tok = 'asm') then Inc(Depth)
        else if Tok = 'end' then Dec(Depth);
        Prefix:= if MatchText(Tok, [';', 'begin', 'try', 'end', 'finally', 'except', 'repeat', 'case']) then '' else Prefix + ' ' + Tok;
      end;
      Result:= (Depth = 1) and (Prefix = '');
    finally
      Body.Free;
    end;
  except
    on Exception do
    Result:= False;
  end;
end;

{ The source lines of a file; nil when it cannot be read. }
function ReadLinesOf(const APath: string): TArray<string>;
begin
  Result:= nil;
  try
    if TFile.Exists(APath) then Result:= TSourceFile.ReadAllLines(APath);
  except
    on Exception do
    Result:= nil;
  end;
end;

{ True when the literal at (ALine, ACol) stands in an external clause: external 'x.dll' name 'Foo'. The clause is the text since
  the last semicolon before the literal (at most two lines back); a literal of an unreadable file is kept. }
function InExternalClause(const ALines: TArray<string>; ALine, ACol: Integer): Boolean;
const
  CLAUSE_LINES = 2;
begin
  Result:= False;
  if not InRange(ALine, 1, Length(ALines)) then Exit;
  var Clause: string:= Copy(ALines[ALine - 1], 1, ACol - 1);
  var Back: Integer:= 1;
  while (not Clause.Contains(';')) and (Back <= CLAUSE_LINES) and (ALine - Back >= 1) do
  begin
    Clause:= ALines[ALine - Back - 1] + ' ' + Clause;
    Inc(Back);
  end;
  Clause:= Copy(Clause, LastDelimiter(';', Clause) + 1, MaxInt);
  Result:= TRegEx.IsMatch(Clause, '\bexternal\b', [roIgnoreCase]);
end;

function RoutineHasAnonymous(const ALines: TArray<string>; AFromLine, AToLine: Integer): Boolean;
begin
  Result:= True;  { unreadable source: not provable, stay silent }
  try
    var Lines: TArray<string>:= ALines;
    var Body: TStringBuilder:= TStringBuilder.Create;
    try
      for var I: Integer:= AFromLine to AToLine do
        if InRange(I, 1, Length(Lines)) then Body.AppendLine(Lines[I - 1]);
      Result:= TRegEx.IsMatch(Body.ToString, '\b(procedure|function)\s*\(', [roIgnoreCase]);
    finally
      Body.Free;
    end;
  except
    on Exception do
    Result:= True;
  end;
end;

{ The routine gives the field up itself: its last reference is an unconditional `Field:= nil`. }
function EndsGivenUp(const ALines: TArray<string>; AFromLine: Integer; const ARefs: TList<TReference>): Boolean;
begin
  var Last: TReference:= ARefs[0];
  for var R: TReference in ARefs do
    if (R.StartLine > Last.StartLine) or ((R.StartLine = Last.StartLine) and (R.StartCol > Last.StartCol)) then Last:= R;
  Result:= (Last.Kind = 'write') and InRange(Last.StartLine, 1, Length(ALines))
    and TRegEx.IsMatch(Copy(ALines[Last.StartLine - 1], Last.StartCol, MaxInt), '^\w+\s*:=\s*nil\b', [roIgnoreCase])
    and WriteIsUnconditional(ALines, AFromLine, Last.StartLine, Last.StartCol);
end;

{ The address of the field, or of a part of it, is taken: what gets it may use it after the routine has ended. }
function AddressTaken(const ALines: TArray<string>; const ARefs: TList<TReference>): Boolean;
begin
  for var R: TReference in ARefs do
    if InRange(R.StartLine, 1, Length(ALines)) and Copy(ALines[R.StartLine - 1], 1, R.StartCol - 1).TrimRight.EndsWith('@') then
      Exit(True);
  Result:= False;
end;

type
  { Where the references of one field stand }
  TFieldUse = record
    { the routine that holds them all; 0 = more than one, or outside a routine }
    Routine: Int64;
    FirstLine, FirstCol: Integer;
    FirstKind: string;
    ReadCount: Integer;
  end;

function UseOf(const ARefs: TList<TReference>): TFieldUse;
begin
  Result:= Default(TFieldUse);
  Result.FirstLine:= MaxInt;
  Result.FirstCol := MaxInt;
  for var R: TReference in ARefs do
  begin
    if (R.EnclosingSymbolId = 0) or ((Result.Routine <> 0) and (R.EnclosingSymbolId <> Result.Routine)) then
    begin
      Result.Routine:= 0;
      Exit;
    end;
    Result.Routine:= R.EnclosingSymbolId;
    if R.Kind <> 'write' then Inc(Result.ReadCount);
    if (R.StartLine < Result.FirstLine) or ((R.StartLine = Result.FirstLine) and (R.StartCol < Result.FirstCol)) then
    begin
      Result.FirstLine:= R.StartLine;
      Result.FirstCol := R.StartCol;
      Result.FirstKind:= R.Kind;
    end;
  end;
end;

class function TOOB1Checks.FieldsCouldBeLocal(const AStore, ALibStore: ISymbolStore; AFileId: Int64;
  const APath, ARuleId: string): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AStore = nil) or (AFileId = 0) then Exit;
  var Refs: TArray<TReference>:= AStore.GetReferencesFromFile(AFileId);
  var Syms: TArray<TSymbol>:= AStore.FindSymbolsByFile(APath);
  var ById: TDictionary<Int64, TSymbol>:= TDictionary<Int64, TSymbol>.Create;
  var Attr: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var Elsewhere: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  { the references of the file grouped by the symbol they name, in index order: one pass instead of one per field (1.69 BUDGET2) }
  var RefsOf: TObjectDictionary<Int64, TList<TReference>>:= TObjectDictionary<Int64, TList<TReference>>.Create([doOwnsValues]);
  { the source lines, read once and only when a field reaches the text checks (1.69 BUDGET2) }
  var Lines: TArray<string>:= nil;
  var LinesTried: Boolean:= False;
  try
    for var S: TSymbol in Syms do ById.AddOrSetValue(S.Id, S);
    if AStore.HasAttributes then
      for var A: TAttributeRow in AStore.GetAttributes(AFileId) do Attr.AddOrSetValue(A.SymbolId, True);
    for var R: TReference in Refs do
    begin
      if not ById.ContainsKey(R.SymbolId) then
        Elsewhere.AddOrSetValue(LowerCase(R.NameText), True);
      var Group: TList<TReference>;
      if not RefsOf.TryGetValue(R.SymbolId, Group) then
      begin
        Group:= TList<TReference>.Create;
        RefsOf.Add(R.SymbolId, Group);
      end;
      Group.Add(R);
    end;
    for var Fld: TSymbol in Syms do
    begin
      if not IsPrivateField(Fld) then Continue;
      var Cls: TSymbol;
      if not ById.TryGetValue(Fld.ParentId, Cls) or (Cls.Kind <> skClass) then Continue;
      if Attr.ContainsKey(Fld.Id) or Elsewhere.ContainsKey(LowerCase(Fld.Name)) then Continue;
      var FieldRefs: TList<TReference>;
      if not RefsOf.TryGetValue(Fld.Id, FieldRefs) then Continue;
      var Use: TFieldUse:= UseOf(FieldRefs);
      { a field that is never read is a write-only field, not a local-in-waiting (v156 FP-1) }
      if (Use.Routine = 0) or (Use.ReadCount = 0) or (Use.FirstKind <> 'write') then Continue;
      var Rtn: TSymbol;
      if not ById.TryGetValue(Use.Routine, Rtn) then Continue;
      var ToLine: Integer:= Rtn.ImplEndLine;
      if ToLine < Rtn.ImplStartLine then ToLine:= Rtn.EndLine;
      if not LinesTried then
      begin
        LinesTried:= True;
        try
          if TFile.Exists(APath) then Lines:= TSourceFile.ReadAllLines(APath);
        except
          on Exception do
          Lines:= nil;
        end;
      end;
      if Lines = nil then Continue;  { unreadable source: not provable, stay silent }
      if RoutineHasAnonymous(Lines, Rtn.ImplStartLine, ToLine) then Continue;
      { X := X + 1 reads before it writes; a conditional first write may leave state from an earlier call (v156 FP-1) }
      var ReadsOnFirstLine: Boolean:= False;
      for var R: TReference in FieldRefs do
        if (R.Kind <> 'write') and (R.StartLine = Use.FirstLine) then ReadsOnFirstLine:= True;
      if ReadsOnFirstLine or not WriteIsUnconditional(Lines, Rtn.ImplStartLine, Use.FirstLine, Use.FirstCol) then Continue;
      if AddressTaken(Lines, FieldRefs) then Continue;
      if KeepsAlive(AStore, ALibStore, AFileId, Fld.Signature) and not EndsGivenUp(Lines, Rtn.ImplStartLine, FieldRefs) then Continue;
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId    := ARuleId;
      F.Severity  := 'hint';
      F.FileId    := AFileId;
      F.FilePath  := APath;
      F.StartLine := Fld.StartLine;
      F.StartCol  := Fld.StartCol;
      F.EndLine   := Fld.EndLine;
      F.EndCol    := Fld.EndCol;
      F.SymbolName:= Fld.Name;
      F.Message   := Format('Private field %s.%s is only used inside %s and written before it is read -- it could be a local variable',
        [Cls.Name, Fld.Name, Rtn.Name]);
      Result:= Result + [F];
    end;
  finally
    RefsOf.Free;
    Elsewhere.Free;
    Attr.Free;
    ById.Free;
  end;
end;

{ FPFIX25-10: a SQL fragment or a database identifier. The text names a table or column in the database, so it cannot be a
  named constant without hiding what the query says: an UPPER_CASE_WORD (FOLDERCOUNT, OLDFLDRID), or a text holding two or more
  SQL keywords as whole words. }
function IsDataAccessText(const AText: string): Boolean;
const
  { keyword pairs of one statement: select..from, insert..into, update..set, delete..where }
  SQL_PAIRS: array[0..7] of string = ('select', 'from', 'insert', 'into', 'update', 'set', 'delete', 'where');

  function Has(const AWords: TArray<string>; const AWord: string): Boolean;
  begin
    Result:= TArray.IndexOf<string>(AWords, AWord) >= 0;
  end;

begin
  Result:= False;
  var Upper: Boolean:= True;
  for var Ch: Char in AText do
    if not CharInSet(Ch, ['A'..'Z', '0'..'9', '_', '.']) then
    begin
      Upper:= False;
      Break;
    end;
  if Upper then Exit(True);
  var W: TArray<string>:= AText.ToLower.Split([' ', #9, ',', '(', ')', '=']);
  for var I: Integer:= 0 to High(SQL_PAIRS) div 2 do
    if Has(W, SQL_PAIRS[I * 2]) and Has(W, SQL_PAIRS[I * 2 + 1]) then Exit(True);
end;

{ FPFIX25-10B: a unit its header declares GENERATED (featuregen's verb table, a generated registry): its literals are
  the generator's output table, maintained by regenerating, never by hand. The header is every line before the first
  `interface` / `implementation` / `uses` / `program` / `library` line (at most HEADER_MAX_LINES); it must name the
  generator ("generat...") AND forbid editing ("do not edit" / "do not modify"). Both, or the unit is hand-written. }
function IsGeneratedUnitHeader(const ALines: TArray<string>): Boolean;
const
  HEADER_MAX_LINES = 30;
  SECTION_WORDS: array[0..4] of string = ('interface', 'implementation', 'uses', 'program', 'library');
begin
  var NamesGenerator: Boolean:= False;
  var ForbidsEdit: Boolean:= False;
  for var I: Integer:= 0 to High(ALines) do
  begin
    if I >= HEADER_MAX_LINES then Break;
    var Ln: string:= ALines[I].Trim.ToLower;
    var Stop: Boolean:= False;
    for var W: string in SECTION_WORDS do
      if SameText(Ln, W) or Ln.StartsWith(W + ' ') then Stop:= True;
    if Stop then Break;
    NamesGenerator:= NamesGenerator or Ln.Contains('generat');
    ForbidsEdit:= ForbidsEdit or Ln.Contains('do not edit') or Ln.Contains('do not modify');
  end;
  Result:= NamesGenerator and ForbidsEdit;
end;

class function TOOB1Checks.RepeatedLiterals(const AStore: ISymbolStore; const ARuleId: string): TArray<TLintFinding>;
type
  TSite = record
    FileId: Int64;
    Path  : string;
    Line  : Integer;
    Col   : Integer;
  end;
begin
  Result:= nil;
  if AStore = nil then Exit;
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var First : TDictionary<string, TSite>:= TDictionary<string, TSite>.Create;
  try
    for var FileId: Int64 in AStore.GetAllFileIds do
    begin
      var Path: string:= AStore.GetFilePath(FileId);
      if LowerCase(ExtractFileName(Path)).Contains('test') then Continue;
      var Lines: TArray<string>:= nil;  // read when the file has a long literal
      var LinesRead: Boolean:= False;
      for var L: TStringLiteral in AStore.GetLiteralsByKind(FileId, 'literal') do
      begin
        if (L.Source <> 'pas') or (Length(L.Text) < MIN_LITERAL_LEN) or IsDataAccessText(L.Text) then Continue;
        if not LinesRead then
        begin
          Lines:= ReadLinesOf(Path);
          LinesRead:= True;
          if IsGeneratedUnitHeader(Lines) then Break;  { FPFIX25-10B: a generated table counts no site }
          if IsTestSource(string.Join(#10, Lines)) then Break;  { a test spells the expected text out at the check }
        end;
        if InExternalClause(Lines, L.StartLine, L.StartCol) then Continue;
        var N: Integer;
        if not Counts.TryGetValue(L.Text, N) then N:= 0;
        Counts.AddOrSetValue(L.Text, N + 1);
        var Site: TSite;
        Site.FileId:= FileId;
        Site.Path:= Path;
        Site.Line:= L.StartLine;
        Site.Col:= L.StartCol;
        var Old: TSite;
        var Cmp: Integer;
        if First.TryGetValue(L.Text, Old) then
        begin
          Cmp:= CompareText(Site.Path, Old.Path);
          if Cmp = 0 then Cmp:= (Site.Line - Old.Line) * COL_WEIGHT + (Site.Col - Old.Col);
        end
        else Cmp:= -1;
        if Cmp < 0 then First.AddOrSetValue(L.Text, Site);
      end;
    end;
    for var Pair in Counts do
    begin
      if Pair.Value < MIN_LITERAL_SITES then Continue;
      var S: TSite:= First[Pair.Key];
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId    := ARuleId;
      F.Severity  := 'hint';
      F.FileId    := S.FileId;
      F.FilePath  := S.Path;
      F.StartLine := S.Line;
      F.StartCol  := S.Col;
      F.EndLine   := S.Line;
      F.EndCol    := S.Col + Length(Pair.Key) + 2;
      F.Message   := Format('The text ''%s'' is typed %d times in the project -- declare it once as a constant', [Pair.Key, Pair.Value]);
      Result:= Result + [F];
    end;
  finally
    First.Free;
    Counts.Free;
  end;
end;

end.
