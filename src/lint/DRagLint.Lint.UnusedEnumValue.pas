unit DRagLint.Lint.UnusedEnumValue;

{ The `unused-enum-value` project rule (INBOX-lint-rules-from-new-facts-2026-09-23.md
  rule 2, lane B-ENUM).

  An enum value that nothing in the project names. Possible only since enum
  reads bind (refs.symbol_id, 1.6.0-alpha); `unused-public-symbol` does not
  cover it (its kind set has no enum_value).

  The flood risk is the IMPLICIT use: a value is reached without being named by
  `for V := Low(T) to High(T)`, Succ / Pred / Inc / Dec, a cast `TEnum(N)`, an
  ordinal cast out (`Ord(V)` stored as an integer), RTTI (TypeInfo,
  GetEnumName, GetEnumValue) and DFM streaming of a property of the type. Any
  of those on the TYPE silences the whole type -- the decision is per type, the
  finding per value. A `set of TEnum` is not one of them (ENUMSET26): a set holds
  only what was put into it. The same uses of the SET (a cast `TSet(N)`, `Byte(S)`,
  RTTI, a streamed property, an external parameter) are. A range `kA..kC` names
  every value between its ends. A type none of whose values is named is left to
  `unused-public-symbol` / implicit use and never reported.

  ENUMRULES (2026-10-28, owner): ON by default. Two more silences, both for the
  owner's DB-ordinal enums -- a type padded with FILLER values so a legacy value
  lands on its stored ordinal (65 dummies put LotStatus_InspNotStarted at 65):
    * a value named for its OWN ordinal (Dummy0 at 0, None64 at 64; the index
      stores the computed ordinal as the enum_value signature) is padding and
      never reported;
    * every finding carries the type's declaration as its SCOPE (ScopeFile /
      ScopeLine), so ONE `// dl:ok unused-enum-value -- <reason>` on the type
      line reviews every value of it (DRagLint.CLI.ApplyLineMarkers).
  2.11 SELF311: the value with ordinal 0 is never reported -- a new object, a Default(T) and a global hold it unnamed.
  2.20 FALSE320: a type name that several units declare stands for the one of the same unit, else for all of them; a type
  named as in a C header (SYM_TYPE, cairo_status_t) repeats foreign numbers. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  UNUSED_ENUM_VALUE_RULE = 'unused-enum-value';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <returns>One 'unused-enum-value' hint per enum value no ref names, anchored
/// at the value's declaration, for every enum type that (1) has at least one
/// value some ref DOES name and (2) shows no implicit use: no line holding a ref
/// bound to the type, one of its values, or a symbol declared of the type also
/// names Low / High / Succ / Pred / Inc / Dec / an ordinal cast / TypeInfo /
/// GetEnumName / GetEnumValue; no cast bound to the type; no for-in loop (for K in TKind do) over the type itself, on one line or several (ORDINALUSE25, ENUMSET26; a loop over a SET variable does not count); no array indexed by the type; no property declared
/// of the type; no parameter of an `external` routine declared of the type (an FFI mirror enum, FPFIX25-10B). A `set of` the type is no implicit use by itself; a cast, RTTI, property or external parameter of the SET type is, and a range `kA..kC` names the values between its ends (ENUMSET26). A type with five or more such values is reported ONCE, at its first unused value (FPFIX25-10). A filler value -- named for its own ordinal, Dummy0 at 0 -- is
/// never reported. Each finding's ScopeFile / ScopeLine is the enum type's
/// declaration, where one dl:ok reviews every value of the type.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem; via System.Generics.Collections.TDictionary.SetItem</exception>
/// <remarks>
/// Reads refs file by file (one query per file) and symbols by kind. Reads source
/// text only to tell the range `kA..kC` from the list `kA, kC`, for two neighbouring
/// refs with a never named value between them; a missing file reads as a list. An unbound
/// ref keeps every value of its name silent, and never makes the other values of an enum reportable. A same-named enum pair makes typed symbols ambiguous:
/// they bind to neither, so an implicit use through such a variable is missed
/// and its type may be reported -- the documented false-positive shape.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: DeclaredTypeName, Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Model.TLintFinding.SortByLocation, DRagLint.Lint.UnusedEnumValue.ArrayIndexText, DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.BindSetTypes, DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.EnumOfSignature, DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.NameRangeMembers, DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report (+39 more)</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Complexity: 27 (cyclomatic, outer body), 315 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Model.TLintFinding.SortByLocation"/>
/// <seealso cref="DRagLint.Lint.UnusedEnumValue.ArrayIndexText"/>
/// <seealso cref="DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.BindSetTypes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectUnusedEnumValue(const AStore: ISymbolStore): TArray<TLintFinding>;

/// <summary>The bare type name a symbol's signature declares, as written:
/// `pK: TKind` -> `TKind`, `X: Unit.TKind` -> `TKind`.</summary>
/// <param name="ASignature">A symbols.signature value (`name: type ...`, or a bare type).</param>
/// <returns>The identifier run after the first colon with any unit / outer-type
/// qualifier dropped; '' when there is none. Case is preserved.</returns>
/// <remarks>
/// Shared by unused-enum-value and enum-ordinal-persisted (DUPCODE-LEGACY, 1.41):
/// both match a typed symbol to an enum type by this name. Pure string function.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted (DRagLint.Lint.EnumOrdinalPersisted.pas), DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.BindSetTypes (DRagLint.Lint.UnusedEnumValue.pas), DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.EnumOfSignature (DRagLint.Lint.UnusedEnumValue.pas), DRagLint.Lint.UnusedEnumValue.SetElementName (DRagLint.Lint.UnusedEnumValue.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Encoding.IsNameChar, Pos, System.SysUtils.LastDelimiter, System.SysUtils.TrimLeft</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <seealso cref="System.SysUtils.TrimLeft"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeclaredTypeName(const ASignature: string): string;

implementation

uses
  System.SysUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.IOUtils
  , System.Generics.Collections
  , DRagLint.Core.Encoding
  ;

const
  { Names that, on a line holding a ref bound to an enum, use the enum's values
    without naming them. }
  IMPLICIT_USE: array[0..21] of string = (
    'low', 'high', 'succ', 'pred', 'inc', 'dec', 'typeinfo', 'getenumname',
    'getenumvalue', 'ord', 'integer', 'cardinal', 'byte', 'word', 'smallint',
    'shortint', 'longint', 'longword', 'int64', 'nativeint', 'getname', 'getvalue');
  { The symbol kinds whose declared type can be an enum. }
  TYPED_KINDS: array[0..4] of string = ('field', 'var', 'local_var', 'param', 'property');
  KIND_PROPERTY = 'property';
  REF_CALL      = 'call';
  REF_READ      = 'read';
  REF_MEMBER    = 'member-access';
  KIND_TYPE     = 'type';
  NAME_GET_ENUMERATOR = 'getenumerator';
  NO_ORDINAL    = -1;
  ZERO_ORDINAL  = '0';
  { FPFIX25-10: a type with this many unused values or more is ONE finding (anchored at its first unused value), not one per value }
  COLLAPSE_MIN_VALUES = 5;
  { FPFIX25-10B: the routine kinds an `external` import is declared as, and the directive word }
  ROUTINE_KINDS: array[0..1] of string = ('procedure', 'function');
  KIND_PARAM = 'param';
  DIRECTIVE_EXTERNAL = 'external';
  SET_OF_WORDS = 'set of ';
  ARRAY_OPEN   = 'array[';
  ARRAY_SPACED = 'array [';
  C_TYPE_TAIL  = '_t';
  RANGE_DOTS   = '..';
  { UNUSEDENUMFN25: the symbol kinds whose signature can spell `array[TEnum] of X` }
  CONTAINER_KINDS: array[0..4] of string = (KIND_TYPE, 'const', 'var', 'field', 'local_var');

type
  { ENUMSET26: two neighbouring refs to values of one enum that leave values out between them: a range or a list. }
  TValuePair = record
    EnumId: Int64;
    FirstRef: TReference;
    LastRef: TReference;
    FirstOrdinal: Integer;
    LastOrdinal: Integer;
  end;

{ True when AWord appears in AText as a whole word (letters, digits and _ bound a word). }
function ContainsWord(const AText, AWord: string): Boolean;
begin
  var P: Integer:= Pos(AWord, AText);
  while P > 0 do
  begin
    var Before: Boolean:= (P = 1) or not IsNameChar(AText[P - 1]);
    var AfterIx: Integer:= P + Length(AWord);
    var After: Boolean:= (AfterIx > Length(AText)) or not IsNameChar(AText[AfterIx]);
    if Before and After then Exit(True);
    P:= Pos(AWord, AText, P + 1);
  end;
  Result:= False;
end;

{ UNUSEDENUMFN25: the index part of the first `array[...]` in ASignature (lower case), '' when there is none. }
function ArrayIndexText(const ASignature: string): string;
begin
  var Text: string:= ASignature.Replace(ARRAY_SPACED, ARRAY_OPEN);
  var P: Integer:= Pos(ARRAY_OPEN, Text);
  if P = 0 then Exit('');
  Result:= Copy(Text, P, Pos(']', Text, P) - P);
end;

{ 2.20 FALSE320: True when AName is written as in a C header: words joined by _ without a small letter (J_COLOR_SPACE), or a
  name that ends in _t. Such a type repeats the numbers of foreign code; a value nobody names here has to stay. }
function IsHeaderTypeName(const AName: string): Boolean;
begin
  Result:= AName.EndsWith(C_TYPE_TAIL) or (AName.Contains('_') and (AName = AName.ToUpper));
end;

{ ENUMSET26: the element type of the `set of X` ASignature (lower case) spells, '' when it spells none. }
function SetElementName(const ASignature: string): string;
begin
  var P: Integer:= Pos(SET_OF_WORDS, ASignature);
  if P = 0 then Exit('');
  Result:= DeclaredTypeName(Copy(ASignature, P + Length(SET_OF_WORDS), MaxInt));
end;

{ True when position (ALine, ACol) is not after (AEndLine, AEndCol). }
function NotAfter(ALine, ACol, AEndLine, AEndCol: Integer): Boolean;
begin
  Result:= (ALine < AEndLine) or ((ALine = AEndLine) and (ACol <= AEndCol));
end;

{ True when position (ALine, ACol) lies in the span of ARef, both ends included. }
function InSpan(const ARef: TReference; ALine, ACol: Integer): Boolean;
begin
  Result:= NotAfter(ARef.StartLine, ARef.StartCol, ALine, ACol) and NotAfter(ALine, ACol, ARef.EndLine, ARef.EndCol);
end;

{ ORDINALUSE25 / ENUMSET26: True when ARefs[AIndex], a ref that spells an enum type, is what a `for K in <expr>` loop runs over.
  The synthetic GetEnumerator call spans <expr>, on however many lines; `TKind.kA` in it only qualifies a value. }
function IsIteratedType(const ARefs: TArray<TReference>; AIndex: Integer; const AEnumerators: TArray<TReference>): Boolean;
begin
  Result:= False;
  var R: TReference:= ARefs[AIndex];
  if not SameText(R.Kind, REF_READ) and not SameText(R.Kind, REF_MEMBER) then Exit;
  if (AIndex < High(ARefs)) and (ARefs[AIndex + 1].StartLine = R.EndLine) and (ARefs[AIndex + 1].StartCol = R.EndCol + 1) then Exit;
  for var G: TReference in AEnumerators do
    if InSpan(G, R.StartLine, R.StartCol) and InSpan(G, R.EndLine, R.EndCol) then Exit(True);
end;

{ The synthetic GetEnumerator calls among ARefs, one per for-in loop. }
function EnumeratorCalls(const ARefs: TArray<TReference>): TArray<TReference>;
begin
  Result:= nil;
  for var R: TReference in ARefs do
    if SameText(R.Kind, REF_CALL) and SameText(R.NameText, NAME_GET_ENUMERATOR) then Result:= Result + [R];
end;

{ ENUMSET26: True when only `..` (and the qualifier of the second value) stands between the two refs of APair in ALines. }
function IsRangeInSource(const APair: TValuePair; const ALines: TArray<string>): Boolean;
begin
  if APair.LastRef.StartLine > Length(ALines) then Exit(False);
  var Between: string:= Copy(ALines[APair.FirstRef.EndLine - 1], APair.FirstRef.EndCol, MaxInt);
  Between:= if APair.FirstRef.EndLine = APair.LastRef.StartLine then Copy(Between, 1, APair.LastRef.StartCol - APair.FirstRef.EndCol)
    else Between + ' ' + Copy(ALines[APair.LastRef.StartLine - 1], 1, APair.LastRef.StartCol - 1);
  Between:= Trim(Between);
  if not Between.StartsWith(RANGE_DOTS) then Exit(False);
  for var C: Char in Between do
    if not (IsNameChar(C) or CharInSet(C, [' ', '.', #9])) then Exit(False);
  Result:= True;
end;

function DeclaredTypeName(const ASignature: string): string;
var
  S: string;
  I: Integer;
begin
  S:= ASignature;
  I:= Pos(':', S);
  if I > 0 then S:= Copy(S, I + 1, MaxInt);
  S:= TrimLeft(S);
  I:= 1;
  while (I <= Length(S)) and (IsNameChar(S[I]) or (S[I] = '.')) do Inc(I);
  Result:= Copy(S, 1, I - 1);
  I:= LastDelimiter('.', Result);
  if I > 0 then Result:= Copy(Result, I + 1, MaxInt);
end;

{ True for a FILLER value: its name ends in a decimal number equal to its own
  ordinal (Dummy0 at 0, None64 at 64). The index records the computed ordinal
  as the enum_value's signature. Padding of this shape exists so a later value
  lands on a stored ordinal (a DB byte, RTTI / streaming) and is never meant to
  be named. }
function IsOrdinalFiller(const AValue: TSymbol): Boolean;
var
  I: Integer;
begin
  I:= Length(AValue.Name);
  while (I >= 1) and CharInSet(AValue.Name[I], ['0'..'9']) do Dec(I);
  if (I = Length(AValue.Name)) or (I = 0) then Exit(False);
  var Ordinal: Integer:= StrToIntDef(Trim(AValue.Signature), NO_ORDINAL);
  Result:= (Ordinal <> NO_ORDINAL) and (StrToIntDef(Copy(AValue.Name, I + 1, MaxInt), NO_ORDINAL) = Ordinal);
end;

type
  { A lower-case type name as a file writes it. }
  TTypeNameUse = record
    NameLc: string;
    FileId: Int64;
  end;

{ 2.20 FALSE320: an enum in a variable, field or type `function(..): T; stdcall` mirrors a foreign header, as with an external
  routine. The index keeps no calling convention of these, so the source is read where the signature names an enum or a set type. }
function ForeignCallTypeNames(const AStore: ISymbolStore; const AEnums: TObjectDictionary<string, TList<TSymbol>>;
  const ASets: TDictionary<string, Int64>): TArray<TTypeNameUse>;
const
  HOLDERS: array[0..3] of string = (KIND_TYPE, 'const', 'var', 'field');
  LINES_READ = 20;
  TYPE_NAME  = ':\s*(\w+)';
  FOREIGN    = '^\w+\s*[:=]\s*(function|procedure)\s*(\([^()]*\))?\s*(:\s*[\w.]+)?\s*;?\s*(stdcall|cdecl)\b';
begin
  Result:= nil;
  var Words: TRegEx:= TRegEx.Create(TYPE_NAME);
  var Header: TRegEx:= TRegEx.Create(FOREIGN, [roIgnoreCase]);
  var LinesOf: TDictionary<Int64, TArray<string>>:= TDictionary<Int64, TArray<string>>.Create;
  try
    for var K: string in HOLDERS do
      for var S: TSymbol in AStore.FindSymbolsByKind(K, False, MaxInt) do
      begin
        var Sig: string:= LowerCase(Trim(S.Signature));
        if not Sig.StartsWith('function') and not Sig.StartsWith('procedure') then Continue;
        for var Word: TMatch in Words.Matches(Sig) do
        begin
          var Use: TTypeNameUse;
          Use.NameLc:= Word.Groups[1].Value;
          Use.FileId:= S.FileId;
          if not AEnums.ContainsKey(Use.NameLc) and not ASets.ContainsKey(Use.NameLc) then Continue;
          var Lines: TArray<string>;
          if not LinesOf.TryGetValue(S.FileId, Lines) then
          begin
            var Path: string:= AStore.GetFilePath(S.FileId);
            Lines:= if TFile.Exists(Path) then ReadSourceFileLines(Path) else nil;
            LinesOf.Add(S.FileId, Lines);
          end;
          var Text: string:= string.Join(' ', Copy(Lines, S.StartLine - 1, LINES_READ));
          if Header.IsMatch(Copy(Text, Pos(LowerCase(S.Name), LowerCase(Text)), MaxInt)) then Result:= Result + [Use];
        end;
      end;
  finally
    LinesOf.Free;
  end;
end;

function CollectUnusedEnumValue(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Enums      : TDictionary<Int64, TSymbol>;   { enum type id -> type }
  EnumByName : TObjectDictionary<string, TList<TSymbol>>; { lower name -> the types of that name, in index order }
  ValueOf    : TDictionary<Int64, TSymbol>;   { value id -> value }
  BoundToEnum: TDictionary<Int64, Int64>;     { value / typed symbol id -> type id }
  SetTypes   : TDictionary<Int64, Int64>;     { set type id -> its enum id }
  Named      : TDictionary<Int64, Boolean>;   { value ids some ref names }
  Implicit   : TDictionary<Int64, Boolean>;   { type ids with an implicit use }
  Implicits  : TDictionary<string, Boolean>;
  SetByName  : TDictionary<string, Int64>;    { lower name of a set type -> its enum id; 0 when two share it }
  ValueByName: TDictionary<string, Int64>;    { lower value name -> value id; 0 when two share it }
  Spelled    : TDictionary<string, Boolean>;  { lower value names an unbound ref spells }
  InRange    : TDictionary<Int64, Boolean>;   { value ids inside a range `kA..kC` }
  Pairs      : TList<TValuePair>;             { neighbouring value refs that may be a range }
  Findings   : TList<TLintFinding>;

  { The enum a lower-case name stands for in file AFileId: the only one, the one of that file, else the id of the first one
    with a minus sign, which stands for all of them; 0 when there is none. }
  function EnumNamed(const ANameLc: string; AFileId: Int64): Int64;
  begin
    var Same: TList<TSymbol>;
    if not EnumByName.TryGetValue(ANameLc, Same) then Exit(0);
    for var E: TSymbol in Same do
      if E.FileId = AFileId then Exit(E.Id);
    Result:= if Same.Count = 1 then Same[0].Id else -Same[0].Id;
  end;

  { The enum a lower-case type name stands for, directly or as the name of a set type; 0 when none or ambiguous. }
  function EnumOfTypeName(const ANameLc: string; AFileId: Int64): Int64;
  begin
    Result:= EnumNamed(ANameLc, AFileId);
    if Result = 0 then SetByName.TryGetValue(ANameLc, Result);
  end;

  { The enum the declared type of a symbol stands for: TKind, a set type of it, or `set of TKind` in place. }
  function EnumOfSignature(const ASymbol: TSymbol): Int64;
  begin
    Result:= EnumOfTypeName(LowerCase(DeclaredTypeName(ASymbol.Signature)), ASymbol.FileId);
    if Result = 0 then Result:= EnumNamed(LowerCase(SetElementName(LowerCase(ASymbol.Signature))), ASymbol.FileId);
  end;

  { True when something reaches the values of AEnum by number, or those of every type of its name. }
  function IsReachedByNumber(const AEnum: TSymbol): Boolean;
  begin
    Result:= Implicit.ContainsKey(AEnum.Id) or Implicit.ContainsKey(-EnumByName[LowerCase(AEnum.Name)][0].Id);
  end;

  { ENUMSET26: a set type (`TKinds = set of TKind`, or an alias of one) stands for its enum: a cast to it, or an implicit-use
    call on it, reaches the members by ordinal. The declaration alone does not. }
  procedure BindSetTypes;
  begin
    for var S: TSymbol in AStore.FindSymbolsByKind(KIND_TYPE, False, MaxInt) do
    begin
      var Lc: string:= LowerCase(S.Name);
      var E: Int64:= EnumNamed(LowerCase(SetElementName(LowerCase(S.Signature))), S.FileId);
      if E = 0 then SetByName.TryGetValue(LowerCase(DeclaredTypeName(S.Signature)), E);
      if E = 0 then Continue;
      SetTypes.AddOrSetValue(S.Id, E);
      var Known: Int64;
      if not SetByName.TryGetValue(Lc, Known) then Known:= if EnumByName.ContainsKey(Lc) then 0 else E;
      SetByName.AddOrSetValue(Lc, if Known = E then E else 0);
      { set types of two enums share the name: a use by that name cannot be told apart, so both enums stay silent }
      if Known <> E then Implicit.AddOrSetValue(E, True);
      if (Known <> E) and (Known <> 0) then Implicit.AddOrSetValue(Known, True);
    end;
  end;

  { ENUMSET26: the value an UNBOUND ref spells when one enum value alone has that name (a unit whose uses the resolver could
    not follow, `Result := [capCanWrite]`), else 0. The spelling keeps the value silent; it is no proof that the TYPE is
    used, so it never makes the other values of an enum reportable. }
  function UnboundValue(const ARef: TReference): Int64;
  begin
    Result:= 0;
    if not SameText(ARef.Kind, REF_READ) and not SameText(ARef.Kind, REF_MEMBER) then Exit;
    var Lc: string:= LowerCase(ARef.NameText);
    if ValueByName.TryGetValue(Lc, Result) then Spelled.AddOrSetValue(Lc, True);
  end;

  { ENUMSET26: remembers ARef and the value ref before it when they may be the ends of a range over other values. }
  procedure NotePair(const APrev, ARef: TReference);
  var
    First: TSymbol;
    Last : TSymbol;
    P: TValuePair;
  begin
    if not ValueOf.TryGetValue(APrev.SymbolId, First) or not ValueOf.TryGetValue(ARef.SymbolId, Last) then Exit;
    if (First.ParentId <> Last.ParentId) or (ARef.StartLine > APrev.EndLine + 1) then Exit;
    P.EnumId      := First.ParentId;
    P.FirstRef    := APrev;
    P.LastRef     := ARef;
    P.FirstOrdinal:= StrToIntDef(Trim(First.Signature), NO_ORDINAL);
    P.LastOrdinal := StrToIntDef(Trim(Last.Signature), NO_ORDINAL);
    if (P.FirstOrdinal <> NO_ORDINAL) and (P.LastOrdinal > P.FirstOrdinal + 1) then Pairs.Add(P);
  end;

  { ENUMSET26: the values inside a range `kA..kC` are used. Source is read only for a pair with an unnamed value between. }
  procedure NameRangeMembers(const AByEnum: TObjectDictionary<Int64, TList<TSymbol>>);
  begin
    var LinesOf: TDictionary<Int64, TArray<string>>:= TDictionary<Int64, TArray<string>>.Create;
    try
      for var P: TValuePair in Pairs do
      begin
        if IsReachedByNumber(Enums[P.EnumId]) then Continue;
        for var V: TSymbol in AByEnum[P.EnumId] do
        begin
          var Ordinal: Integer:= StrToIntDef(Trim(V.Signature), NO_ORDINAL);
          if (Ordinal <= P.FirstOrdinal) or (Ordinal >= P.LastOrdinal) or Named.ContainsKey(V.Id) then Continue;
          var Lines: TArray<string>;
          if not LinesOf.TryGetValue(P.FirstRef.FileId, Lines) then
          begin
            var Path: string:= AStore.GetFilePath(P.FirstRef.FileId);
            Lines:= if TFile.Exists(Path) then ReadSourceFileLines(Path) else nil;
            LinesOf.Add(P.FirstRef.FileId, Lines);
          end;
          if not IsRangeInSource(P, Lines) then Break;
          InRange.AddOrSetValue(V.Id, True);
        end;
      end;
    finally
      LinesOf.Free;
    end;
  end;

  procedure ScanFile(AFileId: Int64);
  var
    Refs     : TArray<TReference>;
    ForIns   : TArray<TReference>;
    PrevValue: TReference;
    LineStart: Integer;
  begin
    Refs:= AStore.GetReferencesFromFile(AFileId);
    ForIns:= EnumeratorCalls(Refs);
    PrevValue:= Default(TReference);
    { refs arrive ordered by line: walk one line at a time }
    LineStart:= 0;
    while LineStart < Length(Refs) do
    begin
      var LineEnd: Integer:= LineStart;
      while (LineEnd + 1 < Length(Refs)) and (Refs[LineEnd + 1].StartLine = Refs[LineStart].StartLine) do
        Inc(LineEnd);
      var HasImplicitName: Boolean:= False;
      for var I:= LineStart to LineEnd do
        { UNUSEDENUMFN25: only a CALL-shaped ref (Ord(X), Integer(X), Low(T)) is an implicit use; the type word in a
          signature, `function F(K: TKind): Integer`, is a type_use ref }
        if SameText(Refs[I].Kind, REF_CALL) and Implicits.ContainsKey(LowerCase(Refs[I].NameText)) then HasImplicitName:= True;
      for var I:= LineStart to LineEnd do
      begin
        var R: TReference:= Refs[I];
        { an UNBOUND ref spelled like a (unique) enum type on an implicit-use line:
          `Low(TFlag)` whose TFlag the resolver left unbound (measured on the engine tree) }
        if R.SymbolId <= 0 then
        begin
          var ByNm: Int64:= EnumOfTypeName(LowerCase(R.NameText), AFileId);
          { ORDINALUSE25: for K in TKind do iterates every member. A set variable (for K in S) names no enum type there. }
          if (ByNm <> 0) and (HasImplicitName or SameText(R.Kind, REF_CALL) or IsIteratedType(Refs, I, ForIns)) then Implicit.AddOrSetValue(ByNm, True);
          R.SymbolId:= UnboundValue(R);
          if R.SymbolId > 0 then
          begin
            NotePair(PrevValue, R);
            PrevValue:= R;
          end;
          Continue;
        end;
        var V: TSymbol;
        if ValueOf.TryGetValue(R.SymbolId, V) then
        begin
          { a ref sitting on the value's own declaration is not a use }
          if not ((R.FileId = V.FileId) and (R.StartLine = V.StartLine) and (R.StartCol = V.StartCol)) then
            Named.AddOrSetValue(R.SymbolId, True);
          NotePair(PrevValue, R);
          PrevValue:= R;
        end
        else if Enums.ContainsKey(R.SymbolId) and (SameText(R.Kind, REF_CALL) or IsIteratedType(Refs, I, ForIns)) then
          Implicit.AddOrSetValue(R.SymbolId, True);              { cast-in TEnum(x); for K in TEnum }
        var E: Int64;
        if SetTypes.TryGetValue(R.SymbolId, E) and (HasImplicitName or SameText(R.Kind, REF_CALL)) then
          Implicit.AddOrSetValue(E, True);                       { cast-in TSet(x); TypeInfo(TSet) }
        if HasImplicitName then
          if Enums.ContainsKey(R.SymbolId) then Implicit.AddOrSetValue(R.SymbolId, True)
          else if BoundToEnum.TryGetValue(R.SymbolId, E) then Implicit.AddOrSetValue(E, True);
      end;
      LineStart:= LineEnd + 1;
    end;
  end;

  procedure Report(const AEnum: TSymbol; const AValue: TSymbol; AUnusedCount: Integer);
  begin
    var Fd: TLintFinding:= TLintFinding.AtSymbol(UNUSED_ENUM_VALUE_RULE, AStore.GetFilePath(AValue.FileId), AValue, 'hint');
    { the TYPE scope: one dl:ok on the enum's declaration reviews every value }
    Fd.ScopeFile := AStore.GetFilePath(AEnum.FileId);
    Fd.ScopeLine := AEnum.StartLine;
    Fd.Message   := Format(
      'Enum value %s.%s is never named in the project, and %s shows no implicit use (Low/High, ' +
      'Succ/Pred, a cast, RTTI, a streamed property) -- remove it, or name it where it is meant.',
      [AEnum.Name, AValue.Name, AEnum.Name]);
    if AUnusedCount > 1 then
      Fd.Message:= Format('Enum %s has %d values never named in the project (first: %s), and it shows no implicit use (Low/High, ' +
        'Succ/Pred, a cast, RTTI, a streamed property) -- remove them, or name them where they are meant.',
        [AEnum.Name, AUnusedCount, AValue.Name]);
    Findings.Add(Fd);
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;
  Enums      := TDictionary<Int64, TSymbol>.Create;
  EnumByName := TObjectDictionary<string, TList<TSymbol>>.Create([doOwnsValues]);
  ValueOf    := TDictionary<Int64, TSymbol>.Create;
  BoundToEnum:= TDictionary<Int64, Int64>.Create;
  Named      := TDictionary<Int64, Boolean>.Create;
  Implicit   := TDictionary<Int64, Boolean>.Create;
  Implicits  := TDictionary<string, Boolean>.Create;
  SetTypes   := TDictionary<Int64, Int64>.Create;
  SetByName  := TDictionary<string, Int64>.Create;
  ValueByName:= TDictionary<string, Int64>.Create;
  Spelled    := TDictionary<string, Boolean>.Create;
  InRange    := TDictionary<Int64, Boolean>.Create;
  Pairs      := TList<TValuePair>.Create;
  Findings   := TList<TLintFinding>.Create;
  try
    for var E in AStore.FindSymbolsByKind('enum', False, MaxInt) do
    begin
      Enums.AddOrSetValue(E.Id, E);
      var Lc: string:= LowerCase(E.Name);
      if not EnumByName.ContainsKey(Lc) then EnumByName.Add(Lc, TList<TSymbol>.Create);
      EnumByName[Lc].Add(E);
    end;
    if Enums.Count = 0 then Exit;
    for var V in AStore.FindSymbolsByKind('enum_value', False, MaxInt) do
      if Enums.ContainsKey(V.ParentId) then
      begin
        ValueOf.AddOrSetValue(V.Id, V);
        BoundToEnum.AddOrSetValue(V.Id, V.ParentId);
        var ValueLc: string:= LowerCase(V.Name);
        if ValueByName.ContainsKey(ValueLc) then ValueByName[ValueLc]:= 0 else ValueByName.Add(ValueLc, V.Id);
      end;
    BindSetTypes;
    { FPFIX25-10B: routines declared `external` (a DLL / C import). An enum typing one of their parameters mirrors the
      foreign header value for value; its values are the foreign ABI, not the project's to remove. }
    var ExternalIds: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    try
      for var K: string in ROUTINE_KINDS do
        for var S: TSymbol in AStore.FindSymbolsByKind(K, False, MaxInt) do
          if ContainsWord(LowerCase(S.Directives), DIRECTIVE_EXTERNAL) then ExternalIds.AddOrSetValue(S.Id, True);
      for var K: string in TYPED_KINDS do
        for var S: TSymbol in AStore.FindSymbolsByKind(K, False, MaxInt) do
        begin
          var E: Int64:= EnumOfSignature(S);
          if E = 0 then Continue;
          BoundToEnum.AddOrSetValue(S.Id, E);
          { a property of the type may be streamed (DFM) by name }
          if K = KIND_PROPERTY then Implicit.AddOrSetValue(E, True);
          { a parameter of an external routine: the enum is an FFI mirror }
          if (K = KIND_PARAM) and ExternalIds.ContainsKey(S.ParentId) then Implicit.AddOrSetValue(E, True);
        end;
    finally
      ExternalIds.Free;
    end;
    { UNUSEDENUMFN25: `array[TEnum] of X` indexes by ordinal }
    for var CK: string in CONTAINER_KINDS do
      for var S: TSymbol in AStore.FindSymbolsByKind(CK, False, MaxInt) do
      begin
        var IndexText: string:= ArrayIndexText(LowerCase(S.Signature));
        if IndexText = '' then Continue;
        for var EnumPair in EnumByName do
          if ContainsWord(IndexText, EnumPair.Key) then Implicit.AddOrSetValue(EnumNamed(EnumPair.Key, S.FileId), True);
      end;
    for var Use: TTypeNameUse in ForeignCallTypeNames(AStore, EnumByName, SetByName) do
    begin
      var Mirrored: Int64:= EnumOfTypeName(Use.NameLc, Use.FileId);
      if Mirrored <> 0 then Implicit.AddOrSetValue(Mirrored, True);
    end;
    for var N in IMPLICIT_USE do Implicits.AddOrSetValue(N, True);
    for var Fi in AStore.GetAllFileIds do ScanFile(Fi);

    { per TYPE: values grouped by their enum, in declaration order }
    var ByEnum: TObjectDictionary<Int64, TList<TSymbol>>:= TObjectDictionary<Int64, TList<TSymbol>>.Create([doOwnsValues]);
    try
      for var V in ValueOf.Values do
      begin
        var L: TList<TSymbol>;
        if not ByEnum.TryGetValue(V.ParentId, L) then
        begin
          L:= TList<TSymbol>.Create;
          ByEnum.Add(V.ParentId, L);
        end;
        L.Add(V);
      end;
      NameRangeMembers(ByEnum);
      for var Pair in ByEnum do
      begin
        if IsReachedByNumber(Enums[Pair.Key]) or IsHeaderTypeName(Enums[Pair.Key].Name) then Continue;
        var AnyNamed: Boolean:= False;
        for var V in Pair.Value do
          if Named.ContainsKey(V.Id) then AnyNamed:= True;
        if not AnyNamed then Continue;
        var Unused: TList<TSymbol>:= TList<TSymbol>.Create;
        try
          for var V in Pair.Value do
            if not (Named.ContainsKey(V.Id) or InRange.ContainsKey(V.Id) or Spelled.ContainsKey(LowerCase(V.Name)) or IsOrdinalFiller(V)
              or (Trim(V.Signature) = ZERO_ORDINAL)) then { 2.11: what every variable and field of the type holds before it is set }
              Unused.Add(V);
          if Unused.Count >= COLLAPSE_MIN_VALUES then
          begin
            var First: TSymbol:= Unused[0];
            for var V in Unused do
              if (V.StartLine < First.StartLine) or ((V.StartLine = First.StartLine) and (V.StartCol < First.StartCol)) then First:= V;
            Report(Enums[Pair.Key], First, Integer(Unused.Count));  // dl:ok nativeint-truncation@a5c7 -- REVIEWED 2026-12-23 INT25-B: number of members of one enum, far below 2^31
          end
          else
            for var V in Unused do Report(Enums[Pair.Key], V, 1);
        finally
          Unused.Free;
        end;
      end;
    finally
      ByEnum.Free;
    end;
    TLintFinding.SortByLocation(Findings);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
    Pairs.Free;
    InRange.Free;
    Spelled.Free;
    ValueByName.Free;
    SetByName.Free;
    SetTypes.Free;
    Implicits.Free;
    Implicit.Free;
    Named.Free;
    BoundToEnum.Free;
    ValueOf.Free;
    EnumByName.Free;
    Enums.Free;
  end;
end;

end.
