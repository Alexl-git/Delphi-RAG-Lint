unit DRagLint.Lint.DeclBody;

{ The comparable content of a record / class / interface / enum DECLARATION (1.69 EXT-FP, duplicate-global-decl),
  and of a routine's IMPLEMENTATION (1.69 LINT-FP2).

  Such a declaration has an EMPTY symbols.signature, so a compare of signatures calls two same-named records equal
  whatever they hold (ORM3: Z141Rec of iPLANLIST and Z19b5, `Letter: array [-2..4] of TCodeLetter` against `string[1]`,
  a real data bug). The index does hold the content: one child row per member, with its own signature. What no child
  row holds -- `packed`, a variant part, a directive, a visibility section -- is in the source text of the span, so:

    texts equal (comments and spacing apart)    -> the same body
    texts not equal, member rows not equal      -> different bodies
    texts not equal or unreadable, rows equal   -> not proven either way

  A routine's signature is its header only. Its text is the implementation; it has no member rows, so two routines are
  the same body (equal text) or not proven identical.

  Read side only: no extraction, no schema. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>Answer of TDeclBodyReader.Compare.</summary>
  TBodyCompare = (bcUnproven, bcSame, bcDiffer);

  /// <summary>One declaration body as the index and the source show it.</summary>
  TDeclBody = record
    /// <summary>False when the index holds no such declaration: nothing can be said.</summary>
    Known: Boolean;
    /// <summary>One entry per member in source order, `name: signature`; a class or interface starts with its ancestor list.</summary>
    Members: TArray<string>;
    /// <summary>The declaration's source without comments, normalized; '' when unreadable or no longer at the indexed place.</summary>
    Text: string;
    /// <summary>Names the members' signatures reference, ', '-separated (see ReferencedNames).</summary>
    Refs: string;
    /// <summary>The nested types whose own members are not read, ', '-separated; '' when none.</summary>
    Nested: string;
    /// <summary>A routine's implementation names, lower-cased, each once; a member name after a dot is not one. nil for the other kinds.</summary>
    Words: TArray<string>;
  end;

  /// <summary>Reads and compares declaration bodies, each declaration and each file once.</summary>
  /// <remarks>
  /// Run-scoped, single-threaded; borrows the store. Never raises for an unreadable source file.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CompareName (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CompareReferencedTypes (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CompareSites (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.RefsOfSite (DRagLint.Lint.ProjectRules.pas)</para>
  /// <para>Used in units: DRagLint.Lint.ProjectRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDeclBodyReader = class
  strict private
    FStore : ISymbolStore;
    FLines : TDictionary<Int64, TArray<string>>;
    FBodies: TDictionary<string, TDeclBody>;
    FPrivate: TDictionary<string, TDictionary<Int64, string>>; { lower-case name -> file -> the name as declared there }
    FNamed: string; { the last name BodyOf asked for, and its symbols }
    FNamedRows: TArray<TSymbol>;
    function PrivateNames(const AName: string): TDictionary<Int64, string>;
    function LinesOf(AFileId: Int64): TArray<string>;
    function TextOf(const ASym: TSymbol): string;
    function RoutineTextOf(const ASym: TSymbol): string;
    function Load(const ASym: TSymbol): TDeclBody;
  public
    /// <summary>Binds the reader to the project index.</summary>
    /// <param name="AStore">The index; borrowed.</param>
    constructor Create(const AStore: ISymbolStore);
    /// <summary>Frees the caches.</summary>
    destructor Destroy; override;
    /// <summary>Whether a declaration of this kind has a body to compare.</summary>
    /// <param name="AKind">The symbols.kind text.</param>
    /// <returns>True for record, class, interface and enum.</returns>
    class function HasBody(const AKind: string): Boolean; static;
    /// <summary>Whether a declaration of this kind is a routine: a header with its body elsewhere.</summary>
    /// <param name="AKind">The symbols.kind text.</param>
    /// <returns>True for procedure and function.</returns>
    class function IsRoutine(const AKind: string): Boolean; static;
    /// <summary>The declaration of a name at the unit level of one file, outside its interface section.</summary>
    /// <param name="AName">The name, in any letter case.</param>
    /// <param name="AFileId">The unit's file.</param>
    /// <returns>The name as declared; '' when the file declares no such constant, variable, type or routine there.</returns>
    function PrivateName(const AName: string; AFileId: Int64): string;
    /// <summary>The body of the declaration at a site; a forward stub answers with the full declaration.</summary>
    /// <param name="ASite">A site whose kind HasBody or IsRoutine accepts.</param>
    /// <returns>The body; Known = False when the index does not hold it.</returns>
    function BodyOf(const ASite: TDuplicateDeclSite): TDeclBody;
    /// <summary>Compares two bodies; the names they reference are the caller's to compare.</summary>
    /// <param name="A">One body.</param>
    /// <param name="B">The other body.</param>
    /// <returns>bcSame for equal source text, bcDiffer for unequal member rows, else bcUnproven.</returns>
    class function Compare(const A, B: TDeclBody): TBodyCompare; static;
    /// <summary>The first member the bodies do not share, for a message.</summary>
    /// <param name="A">One body.</param>
    /// <param name="B">The other body.</param>
    /// <returns>`member of A vs member of B`, '(none)' for a missing one; '' when every member row is equal.</returns>
    class function FirstDifference(const A, B: TDeclBody): string; static;
  end;

/// <summary>A declaration text made comparable: lower-cased, white space kept only between two word characters; a string
/// literal stays as written.</summary>
/// <param name="AText">The text as written.</param>
/// <returns>The normalized text; for comparison only, messages print the raw text.</returns>
/// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.Create; via System.SysUtils.TStringBuilder.GetChars: Index</exception>
/// <remarks>
/// Case and spacing are not differences (ORM3 tbltdistrcount `integer` / `Integer`; `[1 .. 43]` / `[1..43]`): an
/// escalation over a formatter's habit teaches the reader to distrust it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.DeclBody.TDeclBodyReader.FirstDifference (DRagLint.Lint.DeclBody.pas), DRagLint.Lint.DeclBody.TDeclBodyReader.RoutineTextOf (DRagLint.Lint.DeclBody.pas), DRagLint.Lint.DeclBody.TDeclBodyReader.TextOf (DRagLint.Lint.DeclBody.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking.LibSameSignature (DRagLint.Lint.ProjectRules.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.IsNameChar, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.GetChars, System.SysUtils.TStringBuilder.GetLength, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormSig(const AText: string): string;

/// <summary>The names a declaration signature references: words that are neither keywords / built-in types, nor
/// numbers, nor declarators (a word before ':' or ',' outside [..] and &lt;..&gt;).</summary>
/// <param name="ASig">A signature as indexed.</param>
/// <returns>The names as written, each once, ', '-separated; '' when nothing is referenced.</returns>
/// <remarks>
/// FPBATCH2 class 6 (v154): two text-equal signatures that name Z141Rec can still mean different things in
/// each unit.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.DeclBody.TDeclBodyReader.Load (DRagLint.Lint.DeclBody.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.RefsOfSite (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Encoding.IsNameChar, DRagLint.Lint.DeclBody.WithName, System.StrUtils.IndexText, System.SysUtils.CharInSet/2</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 25 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
/// <seealso cref="DRagLint.Lint.DeclBody.WithName"/>
/// <seealso cref="System.StrUtils.IndexText"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReferencedNames(const ASig: string): string;

/// <summary>A source text without its comments, each replaced by one blank.</summary>
/// <param name="ASource">The text; string literals and compiler directives in it are kept.</param>
/// <returns>The text; the line breaks inside a comment are gone, so the lines do not match the source.</returns>
function WithoutComments(const ASource: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  DRagLint.Core.Encoding;

const
  SPACE_CHARS = [' ', #9, #13, #10];
  NAME_SEP    = ', ';
  KNOWN_WORDS: array[0..43] of string = ('integer', 'string', 'boolean', 'byte', 'word', 'cardinal',
    'int64', 'uint64', 'smallint', 'shortint', 'longint', 'longword', 'double', 'single', 'real',
    'extended', 'currency', 'char', 'ansichar', 'widechar', 'ansistring', 'widestring',
    'unicodestring', 'shortstring', 'pointer', 'variant', 'tdatetime', 'array', 'of', 'record',
    'end', 'packed', 'set', 'true', 'false', 'nil', 'nativeint', 'nativeuint', 'pchar',
    'pansichar', 'pwidechar', 'const', 'var', 'tobject');

function NormSig(const AText: string): string;
begin
  var SB: TStringBuilder:= TStringBuilder.Create(Length(AText));
  try
    var Gap: Boolean:= False;
    var InText: Boolean:= False;  { inside a string literal }
    for var Ch: Char in AText do
      if CharInSet(Ch, SPACE_CHARS) and not InText then Gap:= True
      else
      begin
        if Gap and (SB.Length > 0) and IsNameChar(SB[SB.Length - 1]) and IsNameChar(Ch) then SB.Append(' ');
        Gap:= False;
        if InText then SB.Append(Ch) else SB.Append(LowerCase(Ch));
        if Ch = '''' then InText:= not InText;
      end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ AName appended to the ', '-separated AList unless it is there already. }
function WithName(const AList, AName: string): string;
begin
  if AList = '' then Exit(AName);
  Result:= if ContainsText(NAME_SEP + AList + NAME_SEP, NAME_SEP + AName + NAME_SEP) then AList else AList + NAME_SEP + AName;
end;

function ReferencedNames(const ASig: string): string;
var
  I, S, Nx, Depth: Integer;
begin
  Result:= '';
  Depth:= 0;  { open [ and <: a comma in there separates types or bounds, not declarators }
  I:= 1;
  while I <= Length(ASig) do
  begin
    if not IsNameChar(ASig[I]) then
    begin
      if CharInSet(ASig[I], ['[', '<']) then Inc(Depth)
      else if CharInSet(ASig[I], [']', '>']) and (Depth > 0) then Dec(Depth);
      Inc(I);
      Continue;
    end;
    S:= I;
    while (I <= Length(ASig)) and IsNameChar(ASig[I]) do Inc(I);
    var W: string:= Copy(ASig, S, I - S);
    if CharInSet(W[1], ['0'..'9']) or ((S > 1) and (ASig[S - 1] = '$')) or (IndexText(W, KNOWN_WORDS) >= 0) then Continue;
    Nx:= I;
    while (Nx <= Length(ASig)) and CharInSet(ASig[Nx], SPACE_CHARS) do Inc(Nx);
    if (Nx <= Length(ASig)) and ((ASig[Nx] = ':') or ((ASig[Nx] = ',') and (Depth = 0))) then Continue;
    Result:= WithName(Result, W);
  end;
end;

{ A directive is code here: it can change the layout. }
function WithoutComments(const ASource: string): string;
var
  I, Stop: Integer;

  { Just past the AClose that follows I, or past the end. }
  function After(const AClose: string): Integer;
  begin
    Result:= PosEx(AClose, ASource, I + 1);
    Result:= if Result = 0 then Length(ASource) + 1 else Result + Length(AClose);
  end;

begin
  var SB: TStringBuilder:= TStringBuilder.Create(Length(ASource));
  try
    I:= 1;
    while I <= Length(ASource) do
    begin
      Stop:= I;
      while (Stop <= Length(ASource)) and not CharInSet(ASource[Stop], ['''', '{', '(', '/']) do Inc(Stop); { code up to the next place that can start something }
      if Stop > I then
      begin
        SB.Append(ASource, I - 1, Stop - I);
        I:= Stop;
        Continue;
      end;
      var Two: string:= Copy(ASource, I, 2);
      var Keep: Boolean:= True;
      Stop:= I + 1;
      if ASource[I] = '''' then Stop:= After('''')
      else if ASource[I] = '{' then
      begin
        Stop:= After('}');
        Keep:= Two = '{$';
      end
      else if Two = '(*' then
      begin
        Stop:= After('*)');
        Keep:= Copy(ASource, I + Length(Two), 1) = '$';
      end
      else if Two = '//' then
      begin
        Stop:= After(#10);
        Keep:= False;
      end;
      if Keep then SB.Append(Copy(ASource, I, Stop - I)) else SB.Append(' ');
      I:= Stop;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ The words of ANorm (a NormSig text) outside its string literals, each once; numbers and a name after a dot apart. }
function WordsOf(const ANorm: string): TArray<string>;
var
  I, S: Integer;
begin
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    I:= 1;
    while I <= Length(ANorm) do
    begin
      S:= I;
      if ANorm[I] = '''' then
      begin
        I:= PosEx('''', ANorm, I + 1) + 1;
        if I <= S then Break;  { an unclosed literal }
      end
      else if not IsNameChar(ANorm[I]) then Inc(I)
      else
      begin
        while (I <= Length(ANorm)) and IsNameChar(ANorm[I]) do Inc(I);
        if CharInSet(ANorm[S], ['0'..'9']) or ((S > 1) and CharInSet(ANorm[S - 1], ['.', '$', '#'])) then Continue;
        Seen.TryAdd(Copy(ANorm, S, I - S), True);
      end;
    end;
    Result:= Seen.Keys.ToArray;
  finally
    Seen.Free;
  end;
  TArray.Sort<string>(Result);
end;

{ TDeclBodyReader }

constructor TDeclBodyReader.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore := AStore;
  FLines := TDictionary<Int64, TArray<string>>.Create;
  FBodies:= TDictionary<string, TDeclBody>.Create;
  FPrivate:= TObjectDictionary<string, TDictionary<Int64, string>>.Create([doOwnsValues]);
end;

destructor TDeclBodyReader.Destroy;
begin
  FPrivate.Free;
  FBodies.Free;
  FLines.Free;
  inherited Destroy;
end;

class function TDeclBodyReader.HasBody(const AKind: string): Boolean;
begin
  Result:= MatchText(AKind, ['record', 'class', 'interface', 'enum']);
end;

class function TDeclBodyReader.IsRoutine(const AKind: string): Boolean;
begin
  Result:= MatchText(AKind, ['procedure', 'function']);
end;

{ The caller asks for the same few words with every file of a group of equal routines. A name that hundreds of units declare was read from
  the index for each of them: minutes for 100 small units (2.11). }
function TDeclBodyReader.PrivateNames(const AName: string): TDictionary<Int64, string>;
begin
  var Key: string:= LowerCase(AName);
  if FPrivate.TryGetValue(Key, Result) then Exit;
  Result:= TDictionary<Int64, string>.Create;
  FPrivate.Add(Key, Result);
  for var S: TSymbol in FStore.FindSymbolsByNameAnyCase(AName) do
    if not SameText(S.Section, 'interface') and (S.Kind not in [skUnit, skProgram, skPackage]) and not Result.ContainsKey(S.FileId)
      and ((S.ParentId <= 0) or (FStore.GetSymbolById(S.ParentId).Kind in [skUnit, skProgram, skPackage])) then Result.Add(S.FileId, S.Name);
end;

function TDeclBodyReader.PrivateName(const AName: string; AFileId: Int64): string;
begin
  if not PrivateNames(AName).TryGetValue(AFileId, Result) then Result:= '';
end;

function TDeclBodyReader.LinesOf(AFileId: Int64): TArray<string>;
begin
  if FLines.TryGetValue(AFileId, Result) then Exit;
  try
    Result:= ReadSourceFileLines(FStore.GetFilePath(AFileId));
  except  { an unreadable source is "not proven" (empty text), never an aborted lint run }
    on E: Exception do Result:= nil;
  end;
  FLines.Add(AFileId, Result);
end;

function TDeclBodyReader.TextOf(const ASym: TSymbol): string;
begin
  Result:= '';
  var L: TArray<string>:= LinesOf(ASym.FileId);
  if (ASym.StartLine < 1) or (ASym.StartCol < 1) or (ASym.EndLine < ASym.StartLine) or (ASym.EndLine > Length(L)) then Exit;
  var Span: TArray<string>:= Copy(L, ASym.StartLine - 1, ASym.EndLine - ASym.StartLine + 1);
  Span[0]:= Copy(Span[0], ASym.StartCol, MaxInt);
  if not StartsText(ASym.Name, Span[0]) then Exit;  { the source moved since it was indexed }
  Result:= NormSig(WithoutComments(string.Join(#10, Span)));
end;

{ The implementation, header included; '' for a routine without one (external), or whose source moved or is unreadable. }
function TDeclBodyReader.RoutineTextOf(const ASym: TSymbol): string;
begin
  Result:= '';
  if (ASym.ImplStartLine < 1) or (ASym.ImplEndLine < ASym.ImplStartLine) then Exit;
  var L: TArray<string>:= LinesOf(if ASym.ImplFileId > 0 then ASym.ImplFileId else ASym.FileId);
  if ASym.ImplEndLine > Length(L) then Exit;
  var Span: TArray<string>:= Copy(L, ASym.ImplStartLine - 1, ASym.ImplEndLine - ASym.ImplStartLine + 1);
  if not ContainsText(Span[0], ASym.Name) then Exit;  { the source moved since it was indexed }
  Result:= NormSig(WithoutComments(string.Join(#10, Span)));
end;

function TDeclBodyReader.Load(const ASym: TSymbol): TDeclBody;
begin
  Result:= Default(TDeclBody);
  Result.Known:= True;
  if ASym.Kind in [skProcedure, skFunction] then
  begin
    Result.Text := RoutineTextOf(ASym);
    Result.Refs := ReferencedNames(ASym.Signature);
    Result.Words:= WordsOf(Result.Text);
    Exit;
  end;
  Result.Text := TextOf(ASym);
  if ASym.Kind in [skClass, skInterface] then
  begin
    Result.Members:= ['ancestors: ' + ASym.Heritage];
    Result.Refs   := ReferencedNames(ASym.Heritage.Replace(',', ';'));
  end;
  var Kids: TArray<TSymbol>:= FStore.FindAllChildSymbols(ASym.Id);
  TArray.Sort<TSymbol>(Kids, TComparer<TSymbol>.Construct(
    function(const L, R: TSymbol): Integer
    begin
      Result:= L.StartLine - R.StartLine;
      if Result = 0 then Result:= L.StartCol - R.StartCol;
    end));
  for var K: TSymbol in Kids do
  begin
    Result.Members:= Result.Members + [K.Name + ': ' + K.Signature];
    for var N: string in ReferencedNames(K.Signature).Split([NAME_SEP], TStringSplitOptions.ExcludeEmpty) do Result.Refs:= WithName(Result.Refs, N);
    if K.Kind in [skRecord, skClass, skInterface] then Result.Nested:= WithName(Result.Nested, K.Name);
  end;
end;

function TDeclBodyReader.BodyOf(const ASite: TDuplicateDeclSite): TDeclBody;
begin
  var Key: string:= Format('%d:%d:%s', [ASite.FileId, ASite.StartLine, LowerCase(ASite.Name)]);
  if FBodies.TryGetValue(Key, Result) then Exit;
  Result:= Default(TDeclBody);
  if FNamed <> ASite.Name then { the sites of a name come one after the other }
  begin
    FNamedRows:= FStore.FindSymbolsByExactName(ASite.Name);
    FNamed:= ASite.Name;
  end;
  for var S: TSymbol in FNamedRows do
    if (S.FileId = ASite.FileId) and ((S.StartLine = ASite.StartLine) or (S.ForwardLine = ASite.StartLine)) then
    begin
      Result:= Load(S);
      Break;
    end;
  FBodies.Add(Key, Result);
end;

class function TDeclBodyReader.Compare(const A, B: TDeclBody): TBodyCompare;
begin
  if not (A.Known and B.Known) then Exit(bcUnproven);
  if (A.Text <> '') and (A.Text = B.Text) then Exit(bcSame);
  Result:= if FirstDifference(A, B) <> '' then bcDiffer else bcUnproven;
end;

class function TDeclBodyReader.FirstDifference(const A, B: TDeclBody): string;

  function MemberAt(const AList: TArray<string>; AIndex: Integer): string;
  begin
    Result:= if (AIndex >= 0) and (AIndex < Length(AList)) then AList[AIndex] else '(none)';
  end;

begin
  Result:= '';
  var Last: Integer:= if Length(A.Members) > Length(B.Members) then High(A.Members) else High(B.Members);
  for var I: Integer:= 0 to Last do
    if NormSig(MemberAt(A.Members, I)) <> NormSig(MemberAt(B.Members, I)) then Exit(MemberAt(A.Members, I) + ' vs ' + MemberAt(B.Members, I));
end;

end.
