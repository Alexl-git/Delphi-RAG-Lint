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
  finding per value. A type none of whose values is named is left to
  `unused-public-symbol` / implicit use and never reported.

  ENUMRULES (2026-10-28, owner): ON by default. Two more silences, both for the
  owner's DB-ordinal enums -- a type padded with FILLER values so a legacy value
  lands on its stored ordinal (65 dummies put LotStatus_InspNotStarted at 65):
    * a value named for its OWN ordinal (Dummy0 at 0, None64 at 64; the index
      stores the computed ordinal as the enum_value signature) is padding and
      never reported;
    * every finding carries the type's declaration as its SCOPE (ScopeFile /
      ScopeLine), so ONE `// dl:ok unused-enum-value -- <reason>` on the type
      line reviews every value of it (DRagLint.CLI.ApplyLineMarkers). }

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
/// GetEnumName / GetEnumValue; no cast bound to the type; no for-in loop (for K in TKind do) over the type itself (ORDINALUSE25; a loop over a SET variable does not count); no property declared
/// of the type; no parameter of an `external` routine declared of the type (an FFI mirror enum, FPFIX25-10B). A type with five or more such values is reported ONCE, at its first unused value (FPFIX25-10). A filler value -- named for its own ordinal, Dummy0 at 0 -- is
/// never reported. Each finding's ScopeFile / ScopeLine is the enum type's
/// declaration, where one dl:ok reviews every value of the type.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem; via System.Generics.Collections.TDictionary.SetItem</exception>
/// <remarks>
/// Reads refs file by file (one query per file) and symbols by kind;
/// never reads source text. A same-named enum pair makes typed symbols ambiguous:
/// they bind to neither, so an implicit use through such a variable is missed
/// and its type may be reported -- the documented false-positive shape.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Model.TLintFinding.SortByLocation, DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report, DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.ScanFile, DRagLint.Lint.UnusedEnumValue.DeclaredTypeName, DRagLint.Lint.UnusedEnumValue.IsOrdinalFiller, Format, SameText, System.Generics.Collections.TDictionary.Add (+13 more)</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 143 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Model.TLintFinding.SortByLocation"/>
/// <seealso cref="DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report"/>
/// <seealso cref="DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.ScanFile"/>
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
/// <para>Called from: DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted (DRagLint.Lint.EnumOrdinalPersisted.pas), DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue (DRagLint.Lint.UnusedEnumValue.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.CharInSet/2, System.SysUtils.LastDelimiter, System.SysUtils.TrimLeft</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <seealso cref="System.SysUtils.TrimLeft"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeclaredTypeName(const ASignature: string): string;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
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
  NAME_GET_ENUMERATOR = 'getenumerator';
  NO_ORDINAL    = -1;
  { FPFIX25-10: a type with this many unused values or more is ONE finding (anchored at its first unused value), not one per value }
  COLLAPSE_MIN_VALUES = 5;
  { FPFIX25-10B: the routine kinds an `external` import is declared as, and the directive word }
  ROUTINE_KINDS: array[0..1] of string = ('procedure', 'function');
  KIND_PARAM = 'param';
  DIRECTIVE_EXTERNAL = 'external';
  SET_OF_WORDS = 'set of ';
  { UNUSEDENUMFN25: the symbol kinds whose signature can spell `array[TEnum] of X` / `set of TEnum` }
  CONTAINER_KINDS: array[0..4] of string = ('type', 'const', 'var', 'field', 'local_var');

{ True when AWord appears in AText as a whole word (letters, digits and _ bound a word). }
function ContainsWord(const AText, AWord: string): Boolean;
begin
  var P: Integer:= Pos(AWord, AText);
  while P > 0 do
  begin
    var Before: Boolean:= (P = 1) or not CharInSet(AText[P - 1], ['a'..'z', '0'..'9', '_']);
    var AfterIx: Integer:= P + Length(AWord);
    var After: Boolean:= (AfterIx > Length(AText)) or not CharInSet(AText[AfterIx], ['a'..'z', '0'..'9', '_']);
    if Before and After then Exit(True);
    P:= Pos(AWord, AText, P + 1);
  end;
  Result:= False;
end;

{ UNUSEDENUMFN25: True when ASignature (lower case) indexes an array by the enum (`array[TKind] of X`) or is a `set of` it. }
function IsOrdinalContainer(const ASignature, AEnumLc: string): Boolean;
begin
  var P: Integer:= Pos('array[', ASignature);
  if P > 0 then
  begin
    var Q: Integer:= Pos(']', ASignature, P);
    if (Q > P) and ContainsWord(Copy(ASignature, P, Q - P), AEnumLc) then Exit(True);
  end;
  P:= Pos(SET_OF_WORDS, ASignature);
  var Tail: string:= Copy(ASignature, P + Length(SET_OF_WORDS), MaxInt);
  Result:= (P > 0) and (Copy(Tail, 1, Length(AEnumLc)) = AEnumLc) and ContainsWord(Tail, AEnumLc);
end;

{ ORDINALUSE25: True when ARefs[AFrom..ATo] (one source line) hold the synthetic GetEnumerator call of a `for K in <expr>` loop. }
function LineHasForIn(const ARefs: TArray<TReference>; AFrom, ATo: Integer): Boolean;
begin
  for var I:= AFrom to ATo do
    if SameText(ARefs[I].Kind, REF_CALL) and SameText(ARefs[I].NameText, NAME_GET_ENUMERATOR) then Exit(True);
  Result:= False;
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
  while (I <= Length(S)) and CharInSet(S[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do Inc(I);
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

function CollectUnusedEnumValue(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Enums      : TDictionary<Int64, TSymbol>;   { enum type id -> type }
  EnumByName : TDictionary<string, Int64>;    { lower name -> type id; 0 when two share it }
  ValueOf    : TDictionary<Int64, TSymbol>;   { value id -> value }
  BoundToEnum: TDictionary<Int64, Int64>;     { value / typed symbol id -> type id }
  Named      : TDictionary<Int64, Boolean>;   { value ids some ref names }
  Implicit   : TDictionary<Int64, Boolean>;   { type ids with an implicit use }
  Implicits  : TDictionary<string, Boolean>;
  Findings   : TList<TLintFinding>;

  procedure ScanFile(AFileId: Int64);
  var
    Refs     : TArray<TReference>;
    LineStart: Integer;
  begin
    Refs:= AStore.GetReferencesFromFile(AFileId);
    { refs arrive ordered by line: walk one line at a time }
    LineStart:= 0;
    while LineStart < Length(Refs) do
    begin
      var LineEnd: Integer:= LineStart;
      while (LineEnd + 1 < Length(Refs)) and (Refs[LineEnd + 1].StartLine = Refs[LineStart].StartLine) do
        Inc(LineEnd);
      var HasImplicitName: Boolean:= False;
      var HasForIn: Boolean:= LineHasForIn(Refs, LineStart, LineEnd);
      for var I:= LineStart to LineEnd do
        { UNUSEDENUMFN25: only a CALL-shaped ref (Ord(X), Integer(X), Low(T)) is an implicit use; the type word in a
          signature, `function F(K: TKind): Integer`, is a type_use ref }
        if SameText(Refs[I].Kind, REF_CALL) and Implicits.ContainsKey(LowerCase(Refs[I].NameText)) then HasImplicitName:= True;
      for var I:= LineStart to LineEnd do
      begin
        var R: TReference:= Refs[I];
        { an UNBOUND ref spelled like a (unique) enum type on an implicit-use line:
          `Low(TFlag)` whose TFlag the resolver left unbound (measured on the engine tree) }
        var ByNm: Int64;
        if HasImplicitName and (R.SymbolId <= 0) and EnumByName.TryGetValue(LowerCase(R.NameText), ByNm) and (ByNm > 0) then
          Implicit.AddOrSetValue(ByNm, True);
        { ORDINALUSE25: for K in TKind do iterates every member; the TYPE is read on the loop line. A set variable
          (for K in S) names no enum type there, so it never lands here. }
        if HasForIn and SameText(R.Kind, REF_READ) and (R.SymbolId <= 0) and EnumByName.TryGetValue(LowerCase(R.NameText), ByNm) and (ByNm > 0) then
          Implicit.AddOrSetValue(ByNm, True);
        if R.SymbolId <= 0 then Continue;
        var V: TSymbol;
        if ValueOf.TryGetValue(R.SymbolId, V) then
        begin
          { a ref sitting on the value's own declaration is not a use }
          if not ((R.FileId = V.FileId) and (R.StartLine = V.StartLine) and (R.StartCol = V.StartCol)) then
            Named.AddOrSetValue(R.SymbolId, True);
        end
        else if Enums.ContainsKey(R.SymbolId) and (SameText(R.Kind, REF_CALL) or (HasForIn and SameText(R.Kind, REF_READ))) then
          Implicit.AddOrSetValue(R.SymbolId, True);              { cast-in TEnum(x); for K in TEnum }
        var E: Int64;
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
  EnumByName := TDictionary<string, Int64>.Create;
  ValueOf    := TDictionary<Int64, TSymbol>.Create;
  BoundToEnum:= TDictionary<Int64, Int64>.Create;
  Named      := TDictionary<Int64, Boolean>.Create;
  Implicit   := TDictionary<Int64, Boolean>.Create;
  Implicits  := TDictionary<string, Boolean>.Create;
  Findings   := TList<TLintFinding>.Create;
  try
    for var E in AStore.FindSymbolsByKind('enum', False, MaxInt) do
    begin
      Enums.AddOrSetValue(E.Id, E);
      var Lc: string:= LowerCase(E.Name);
      { a name two enums share types nothing by name }
      if EnumByName.ContainsKey(Lc) then EnumByName[Lc]:= 0 else EnumByName.Add(Lc, E.Id);
    end;
    if Enums.Count = 0 then Exit;
    for var V in AStore.FindSymbolsByKind('enum_value', False, MaxInt) do
      if Enums.ContainsKey(V.ParentId) then
      begin
        ValueOf.AddOrSetValue(V.Id, V);
        BoundToEnum.AddOrSetValue(V.Id, V.ParentId);
      end;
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
          var E: Int64;
          if not EnumByName.TryGetValue(LowerCase(DeclaredTypeName(S.Signature)), E) or (E <= 0) then Continue;
          BoundToEnum.AddOrSetValue(S.Id, E);
          { a property of the type may be streamed (DFM) by name }
          if K = KIND_PROPERTY then Implicit.AddOrSetValue(E, True);
          { a parameter of an external routine: the enum is an FFI mirror }
          if (K = KIND_PARAM) and ExternalIds.ContainsKey(S.ParentId) then Implicit.AddOrSetValue(E, True);
        end;
    finally
      ExternalIds.Free;
    end;
    { UNUSEDENUMFN25: `array[TEnum] of X` / `set of TEnum` index or hold the enum by ordinal }
    for var CK: string in CONTAINER_KINDS do
      for var S: TSymbol in AStore.FindSymbolsByKind(CK, False, MaxInt) do
        for var EnumPair in EnumByName do
          if (EnumPair.Value > 0) and IsOrdinalContainer(LowerCase(S.Signature), EnumPair.Key) then Implicit.AddOrSetValue(EnumPair.Value, True);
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
      for var Pair in ByEnum do
      begin
        if Implicit.ContainsKey(Pair.Key) then Continue;
        var AnyNamed: Boolean:= False;
        for var V in Pair.Value do
          if Named.ContainsKey(V.Id) then AnyNamed:= True;
        if not AnyNamed then Continue;
        var Unused: TList<TSymbol>:= TList<TSymbol>.Create;
        try
          for var V in Pair.Value do
            if not Named.ContainsKey(V.Id) and not IsOrdinalFiller(V) then Unused.Add(V);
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
