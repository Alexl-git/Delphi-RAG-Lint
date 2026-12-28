unit DRagLint.Convert.GlyphExpr;

{ Parser and static validator for the G[I/N] glyph-expression grammar that may
  follow a #link FromPath
  (docs\superpowers\specs\2026-09-17-glyph-strip-G-grammar-design.md, sections
  3.1-3.3 and 8):

      G-expr      := alternative ( ',' alternative )*
      alternative := term ( term )*        -- concatenation stitches, left to right
      term        := 'G[' I '/' N ']' | 'G[' I ']' | 'G[*/' N ']' | 'G[count]'

  Pure: no I/O, no globals, strings in and records out.

  This is the VALIDATE half (CV-4). Selecting an alternative for an actual N,
  extracting and stitching the slots, and realising the result in convert-apply
  are CV-2's build; they consume TGlyphExpr exactly as it is parsed here. }

interface


type
  /// <summary>The shape of one G[..] term of a glyph expression.</summary>
  /// <remarks>
  /// gtkSlotOfCount = 'G[I/N]', slot I of a source known to hold N glyphs.
  /// gtkSlot = 'G[I]', slot I of the ACTUAL count (no denominator).
  /// gtkAllOfCount = 'G[*/N]', all N slots in order (the identity for that N).
  /// gtkCount = 'G[count]', an integer: the number of terms in the alternative
  /// chosen for the sibling image link on the same FromPath.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphTermKind = (gtkSlotOfCount, gtkSlot, gtkAllOfCount, gtkCount);

  /// <summary>One parsed G[..] term.</summary>
  /// <remarks>
  /// Slot is I (1-based), 0 for gtkAllOfCount and gtkCount. Count is N, 0 for
  /// gtkSlot and gtkCount. Column is the 1-based column of the term's 'G' in the
  /// expression text, so an error can point at it. A parsed term is SYNTAX
  /// only; its ranges are checked by ValidateGlyphExpr.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.AlternativeDenominator (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.ParseGlyphExpr (DRagLint.Convert.GlyphExpr.pas), DRagLint.Convert.GlyphExpr.ParseTermBody (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.ValidateGlyphExpr (DRagLint.Convert.GlyphExpr.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.Convert.GlyphExpr</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphTerm = record
    Kind  : TGlyphTermKind;
    Slot  : Integer;
    Count : Integer;
    Column: Integer;
  end;

  /// <summary>One comma-separated alternative: terms stitched left to right.</summary>
  /// <remarks>
  /// Column is the 1-based column of the alternative's first term (or,
  /// for an empty alternative, where one was expected).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.AlternativeDenominator (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.BareSlotsFit (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.ParseGlyphExpr (DRagLint.Convert.GlyphExpr.pas), DRagLint.Convert.GlyphExpr.ValidateGlyphExpr (DRagLint.Convert.GlyphExpr.pas) ?</para>
  /// <para>Used in units: DRagLint.Convert.GlyphExpr</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphAlternative = record
    Terms : TArray<TGlyphTerm>;
    Column: Integer;
  end;

  /// <summary>A parsed glyph expression.</summary>
  /// <remarks>
  /// Text is the expression VERBATIM as it appeared on the #link line
  /// (the editor round-trips it byte-exact); Alternatives are in source
  /// order.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLink (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLinks (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.GlyphExpr.ParseGlyphExpr (DRagLint.Convert.GlyphExpr.pas), DRagLint.Convert.GlyphExpr.ValidateGlyphExpr (DRagLint.Convert.GlyphExpr.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Convert.GlyphExpr, DRagLint.Convert.Rules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphExpr = record
    Text        : string;
    Alternatives: TArray<TGlyphAlternative>;
  end;

  /// <summary>One problem found in a glyph expression.</summary>
  /// <remarks>
  /// Column is 1-based within the expression text; Message is
  /// ASCII-only prose that does NOT repeat the column.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.MakeError (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.OnlyError (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.ParseGlyphExpr (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.ParseTermBody (DRagLint.Convert.GlyphExpr.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Convert.GlyphExpr, DRagLint.Convert.Rules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphExprError = record
    Column : Integer;
    Message: string;
  end;

/// <summary>Parses the SYNTAX of a glyph expression.</summary>
/// <param name="AText">The expression as split off a #link FromPath, e.g.
/// 'G[*/4], G[1/5]G[2/5]'. Spaces are allowed between terms and around commas,
/// never inside G[..].</param>
/// <param name="AExpr">Receives the parsed expression. On a syntax error it
/// holds what was parsed before the error and must not be used.</param>
/// <returns>Empty when the text is well-formed. Otherwise exactly ONE error: the
/// first malformed position (parsing stops there, because every later column
/// would be a guess).</returns>
/// <remarks>
/// Total: never raises. Accepts 'count' case-insensitively, like the
/// DSL's directives. Numbers are plain decimals of at most six digits; range
/// checks (I in 1..N, N at least 1) are ValidateGlyphExpr's job, so 'G[0/4]'
/// parses cleanly and then fails validation. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLink (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLinks (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.Rules.IsGlyphImageLink (DRagLint.Convert.Rules.pas), DRagLint.Convert.Rules.ValidateBlocks.CheckGlyphLink (DRagLint.Convert.Rules.pas)</para>
/// <para>Calls: CharInSet, Copy, Default, DRagLint.Convert.GlyphExpr.OnlyError, DRagLint.Convert.GlyphExpr.ParseGlyphExpr.SkipBlanks, DRagLint.Convert.GlyphExpr.ParseTermBody, Pos</para>
/// <para>Returns: nil; OnlyError(P, 'expected "G[" to start a term'); OnlyError(Err.Column, Err.Message); OnlyError(Alt.Column, 'empty alternative: expected a G[..] term before or after the comma')</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 49 lines (full implementation)</para>
/// <para>Mutates: AExpr (out)</para>
/// <seealso cref="DRagLint.Convert.GlyphExpr.OnlyError"/>
/// <seealso cref="DRagLint.Convert.GlyphExpr.ParseGlyphExpr.SkipBlanks"/>
/// <seealso cref="DRagLint.Convert.GlyphExpr.ParseTermBody"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseGlyphExpr(const AText: string; out AExpr: TGlyphExpr): TArray<TGlyphExprError>;

/// <summary>Checks the static rules of a well-formed glyph expression.</summary>
/// <param name="AExpr">An expression ParseGlyphExpr accepted.</param>
/// <returns>Empty when valid; otherwise one error per problem, in source
/// order.</returns>
/// <remarks>
/// Errors: a slot below 1; a count below 1; a slot above its count ('G[5/4]',
/// or a 'G[I]' above the N its alternative's denominators fix); two different
/// denominators in one alternative; two alternatives with the same N; two
/// denominator-less alternatives; 'G[count]' anywhere but as the whole
/// expression. What this CANNOT check, because it needs other rules or the
/// index: that a 'G[count]' has exactly one sibling image link (done by
/// ValidateConversionRules over the #convert block), and that the source class
/// has an N reader (CV-2). Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Rules.ValidateBlocks.CheckGlyphLink (DRagLint.Convert.Rules.pas)</para>
/// <para>Calls: DRagLint.Convert.GlyphExpr.IsGlyphCountExpr, DRagLint.Convert.GlyphExpr.MakeError, System.SysUtils.Format/2</para>
/// <para>Returns: nil</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 79 lines (full implementation)</para>
/// <seealso cref="DRagLint.Convert.GlyphExpr.IsGlyphCountExpr"/>
/// <seealso cref="DRagLint.Convert.GlyphExpr.MakeError"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ValidateGlyphExpr(const AExpr: TGlyphExpr): TArray<TGlyphExprError>;

/// <summary>True when the expression is exactly 'G[count]'.</summary>
/// <param name="AExpr">A parsed expression.</param>
/// <returns>True for a single alternative holding a single gtkCount term.</returns>
/// <remarks>
/// A 'G[count]' link carries the target's glyph COUNT; every other
/// G-link is an IMAGE link. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLink (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLinks (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.GlyphExpr.ValidateGlyphExpr (DRagLint.Convert.GlyphExpr.pas), DRagLint.Convert.Rules.IsGlyphImageLink (DRagLint.Convert.Rules.pas), DRagLint.Convert.Rules.ValidateBlocks.CheckGlyphLink (DRagLint.Convert.Rules.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsGlyphCountExpr(const AExpr: TGlyphExpr): Boolean;

/// <summary>True when a property name is a known glyph-count property.</summary>
/// <param name="AName">A bare ('NumGlyphs') or dotted ('OptionsImage.NumGlyphs')
/// property path; only its LAST segment is compared, case-insensitively.</param>
/// <returns>True for NumGlyphs, GlyphCount, NumStates or ImageCount.</returns>
/// <remarks>
/// Shared by the glyph vacuum (which reads the count leaf off a .dfm
/// object) and convert-validate (which warns on a straight count carry beside a
/// G-link), so the two cannot disagree about which names count. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.GlyphVacuum.AddRow (DRagLint.Convert.GlyphVacuum.pas), DRagLint.Convert.GlyphVacuum.FindCountProp (DRagLint.Convert.GlyphVacuum.pas), DRagLint.Convert.Rules.ConversionRuleWarnings (DRagLint.Convert.Rules.pas)</para>
/// <para>Calls: Copy, System.SysUtils.LastDelimiter, System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsGlyphCountPropName(const AName: string): Boolean;

type
  /// <summary>What SelectGlyphAlternative chose for an actual glyph count.</summary>
  /// <remarks>
  /// Text is the alternative verbatim. Slots lists the source slots it takes, in
  /// stitch order, a G[*/N] term expanded (1-based). Dropped lists the slots of
  /// 1..N that the rule leaves out, ascending: named by the RULE, never inferred.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLink (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.GlyphExpr.SelectGlyphAlternative (DRagLint.Convert.GlyphExpr.pas)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Convert.GlyphExpr</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphSelection = record
    Text   : string;
    Slots  : TArray<Integer>;
    Dropped: TArray<Integer>;
  end;

  /// <summary>How the engine reads a class's glyph count.</summary>
  /// <remarks>
  /// gckProperty reads the leaf off the instance, the declared default when it is
  /// absent; gckFixed is always the same count; gckSingle holds exactly one glyph.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphCountKind = (gckProperty, gckFixed, gckSingle);

  /// <summary>One row of the per-class N reader table (grammar section 5).</summary>
  /// <remarks>
  /// ClassQName applies to the class and its descendants. PropName is for
  /// gckProperty; Value is the default of gckProperty and the count of gckFixed.
  /// docs\GLYPH-CLASSES.md is the record each row is seeded from.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.DfmReemit.ReemitBlock.ReadGlyphCount (DRagLint.Convert.DfmReemit.pas) ?, DRagLint.Convert.GlyphExpr.GlyphCountReaders (DRagLint.Convert.GlyphExpr.pas) ?, DRagLint.Convert.GlyphExpr.GlyphCountReaders.PropertyRow (DRagLint.Convert.GlyphExpr.pas), DRagLint.Convert.Rules.GlyphReaderIndexFor (DRagLint.Convert.Rules.pas) ?</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Convert.GlyphExpr, DRagLint.Convert.Rules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlyphCountReader = record
    ClassQName: string;
    Kind      : TGlyphCountKind;
    PropName  : string;
    Value     : Integer;
  end;

/// <summary>Picks the alternative of a parsed expression that applies to a source
/// holding AActualN glyphs (grammar 3.2).</summary>
/// <param name="AExpr">A parsed, validated image expression.</param>
/// <param name="AActualN">The source's actual glyph count.</param>
/// <param name="ASelection">The chosen alternative; Default when none applies.</param>
/// <returns>True when an alternative applies. A denominator match wins; otherwise
/// the denominator-less alternative, if every slot it names is at most
/// AActualN.</returns>
/// <remarks>
/// Pure. A G[count] term never matches: it is not an image expression.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock.RealiseGlyphLink (DRagLint.Convert.DfmReemit.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.GlyphExpr.AlternativeDenominator, DRagLint.Convert.GlyphExpr.AlternativeText, DRagLint.Convert.GlyphExpr.BareSlotsFit</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 44 lines (full implementation)</para>
/// <para>Mutates: ASelection (out)</para>
/// <seealso cref="DRagLint.Convert.GlyphExpr.AlternativeDenominator"/>
/// <seealso cref="DRagLint.Convert.GlyphExpr.AlternativeText"/>
/// <seealso cref="DRagLint.Convert.GlyphExpr.BareSlotsFit"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectGlyphAlternative(const AExpr: TGlyphExpr; AActualN: Integer;
  out ASelection: TGlyphSelection): Boolean;

/// <summary>The per-class N reader table, seeded from docs\GLYPH-CLASSES.md.</summary>
/// <returns>Every row, a fresh array.</returns>
/// <remarks>
/// Pure. A class outside the table cannot carry a G-link: that is the
/// investigation rule made mechanical (grammar 3.2).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock.ReadGlyphCount (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.Rules.GlyphReaderIndexFor (DRagLint.Convert.Rules.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.GlyphExpr.GlyphCountReaders.PropertyRow</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Convert.GlyphExpr.GlyphCountReaders.PropertyRow"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GlyphCountReaders: TArray<TGlyphCountReader>;

implementation

uses
  System.SysUtils;

const
  TermOpen       = 'G[';
  TermClose      = ']';
  CountWord      = 'count';
  AllSlots       = '*';
  CountSep       = '/';
  AltSep         = ',';
  MaxNumberDigits = 6;
  GlyphCountPropNames: array[0..3] of string = ('NumGlyphs', 'GlyphCount', 'NumStates', 'ImageCount');

function MakeError(AColumn: Integer; const AMessage: string): TGlyphExprError;
begin
  Result.Column := AColumn;
  Result.Message:= AMessage;
end;

// The single-error result ParseGlyphExpr returns when it stops. A function
// rather than an 'Exit([..])' literal: the compiler reads a bracket literal in
// Exit as a SET constructor (E2001).
function OnlyError(AColumn: Integer; const AMessage: string): TArray<TGlyphExprError>;
begin
  Result:= [MakeError(AColumn, AMessage)];
end;

// A plain decimal of 1..MaxNumberDigits ASCII digits; False on anything else
// (sign, blank, non-ASCII digit, overflow-sized).
function TryParseNumber(const AText: string; out AValue: Integer): Boolean;
var
  Ch: Char;
begin
  AValue:= 0;
  Result:= (AText <> '') and (Length(AText) <= MaxNumberDigits);
  if not Result then Exit;
  for Ch in AText do
    if not CharInSet(Ch, ['0'..'9']) then Exit(False);
  AValue:= StrToInt(AText);
end;

// The text between 'G[' and ']' -> ATerm.Kind/Slot/Count. ABodyCol is the
// body's first column in the whole expression.
function ParseTermBody(const ABody: string; ABodyCol: Integer; var ATerm: TGlyphTerm;
  out AError: TGlyphExprError): Boolean;
var
  SepAt    : Integer;
  SlotText : string;
  CountText: string;
begin
  Result:= False;
  AError:= Default(TGlyphExprError);
  if SameText(ABody, CountWord) then
  begin
    ATerm.Kind:= gtkCount;
    Exit(True);
  end;
  SepAt:= Pos(CountSep, ABody);
  if SepAt = 0 then
  begin
    if ABody = AllSlots then
      AError:= MakeError(ABodyCol, '"*" needs a count: write G[*/N]')
    else if TryParseNumber(ABody, ATerm.Slot) then
    begin
      ATerm.Kind:= gtkSlot;
      Result:= True;
    end
    else
      AError:= MakeError(ABodyCol, 'expected a decimal slot number, "*/N" or "count" inside G[..]');
    Exit;
  end;
  SlotText := Copy(ABody, 1, SepAt - 1);
  CountText:= Copy(ABody, SepAt + 1, MaxInt);
  if SlotText = AllSlots then
    ATerm.Kind:= gtkAllOfCount
  else if TryParseNumber(SlotText, ATerm.Slot) then
    ATerm.Kind:= gtkSlotOfCount
  else
  begin
    AError:= MakeError(ABodyCol, 'expected a decimal slot number or "*" before "/"');
    Exit;
  end;
  if not TryParseNumber(CountText, ATerm.Count) then
  begin
    AError:= MakeError(ABodyCol + SepAt, 'expected a decimal count after "/"');
    Exit;
  end;
  Result:= True;
end;

function ParseGlyphExpr(const AText: string; out AExpr: TGlyphExpr): TArray<TGlyphExprError>;
var
  P      : Integer;
  L      : Integer;
  CloseAt: Integer;
  BodyAt : Integer;
  Alt    : TGlyphAlternative;
  Term   : TGlyphTerm;
  Err    : TGlyphExprError;

  procedure SkipBlanks;
  begin
    while (P <= L) and CharInSet(AText[P], [' ', #9]) do
      Inc(P);
  end;

begin
  Result:= nil;
  AExpr := Default(TGlyphExpr);
  AExpr.Text:= AText;
  L:= Length(AText);
  P:= 1;
  SkipBlanks;
  if P > L then Exit(OnlyError(1, 'empty G-expression'));
  repeat
    Alt:= Default(TGlyphAlternative);
    SkipBlanks;
    Alt.Column:= P;
    while (P <= L) and (AText[P] <> AltSep) do
    begin
      if Copy(AText, P, Length(TermOpen)) <> TermOpen then
        Exit(OnlyError(P, 'expected "G[" to start a term'));
      BodyAt := P + Length(TermOpen);
      CloseAt:= Pos(TermClose, AText, BodyAt);
      if CloseAt = 0 then Exit(OnlyError(P, 'unterminated term: missing "]"'));
      Term:= Default(TGlyphTerm);
      Term.Column:= P;
      if not ParseTermBody(Copy(AText, BodyAt, CloseAt - BodyAt), BodyAt, Term, Err) then
        Exit(OnlyError(Err.Column, Err.Message));
      Alt.Terms:= Alt.Terms + [Term];
      P:= CloseAt + 1;
      SkipBlanks;
    end;
    if Length(Alt.Terms) = 0 then
      Exit(OnlyError(Alt.Column, 'empty alternative: expected a G[..] term before or after the comma'));
    AExpr.Alternatives:= AExpr.Alternatives + [Alt];
    if P > L then Break;
    Inc(P); { past the comma; an alternative must follow it }
  until False;
end;

function ValidateGlyphExpr(const AExpr: TGlyphExpr): TArray<TGlyphExprError>;
var
  Alt         : TGlyphAlternative;
  Term        : TGlyphTerm;
  AltN        : Integer;
  Limit       : Integer;
  HasDenom    : Boolean;
  HasCountTerm: Boolean;
  SeenBare    : Boolean;
  SeenN       : TArray<Integer>;
  N           : Integer;
  Duplicate   : Boolean;
begin
  Result  := nil;
  SeenBare:= False;
  SeenN   := nil;
  for Alt in AExpr.Alternatives do
  begin
    AltN        := 0;
    HasDenom    := False;
    HasCountTerm:= False;
    // Pass 1: G[count] placement, bounds below, and the alternative's agreed N.
    for Term in Alt.Terms do
    begin
      if Term.Kind = gtkCount then
      begin
        HasCountTerm:= True;
        if not IsGlyphCountExpr(AExpr) then
          Result:= Result + [MakeError(Term.Column,
            'G[count] must be the whole expression -- it is the number of terms the sibling image link chose, not a slot')];
        Continue;
      end;
      if Term.Kind in [gtkSlotOfCount, gtkAllOfCount] then
      begin
        HasDenom:= True;
        if Term.Count < 1 then
          Result:= Result + [MakeError(Term.Column,
            Format('count %d is out of range: N must be at least 1', [Term.Count]))]
        else if AltN = 0 then
          AltN:= Term.Count
        else if Term.Count <> AltN then
          Result:= Result + [MakeError(Term.Column,
            Format('mixed denominators in one alternative (/%d and /%d)', [AltN, Term.Count]))];
      end;
      if (Term.Kind in [gtkSlotOfCount, gtkSlot]) and (Term.Slot < 1) then
        Result:= Result + [MakeError(Term.Column,
          Format('slot %d is out of range: I must be at least 1', [Term.Slot]))];
    end;
    // Pass 2: slots against their bound -- a G[I/N] against its own N, a G[I]
    // against the N pass 1 fixed for the alternative (none -> any N, unchecked).
    for Term in Alt.Terms do
    begin
      if (Term.Kind not in [gtkSlotOfCount, gtkSlot]) then Continue;
      Limit:= if Term.Kind = gtkSlotOfCount then Term.Count else AltN;
      if (Term.Slot >= 1) and (Limit >= 1) and (Term.Slot > Limit) then
        Result:= Result + [MakeError(Term.Column,
          Format('slot %d exceeds its count %d', [Term.Slot, Limit]))];
    end;
    // Selection uniqueness (design 3.2): one alternative per N, and at most one
    // denominator-less alternative. An alternative whose every denominator was
    // already rejected above (HasDenom, AltN = 0) has no N to compare.
    if HasCountTerm or (HasDenom and (AltN = 0)) then Continue;
    if not HasDenom then
    begin
      if SeenBare then
        Result:= Result + [MakeError(Alt.Column,
          'two denominator-less alternatives -- at most one may match any N')];
      SeenBare:= True;
      Continue;
    end;
    Duplicate:= False;
    for N in SeenN do
      if N = AltN then Duplicate:= True;
    if Duplicate then
      Result:= Result + [MakeError(Alt.Column,
        Format('two alternatives for N=%d -- at most one alternative may apply to a given N', [AltN]))]
    else
      SeenN:= SeenN + [AltN];
  end;
end;

function IsGlyphCountExpr(const AExpr: TGlyphExpr): Boolean;
begin
  Result:= (Length(AExpr.Alternatives) = 1) and (Length(AExpr.Alternatives[0].Terms) = 1) and
           (AExpr.Alternatives[0].Terms[0].Kind = gtkCount);
end;

function IsGlyphCountPropName(const AName: string): Boolean;
var
  S   : string;
  Tail: string;
  P   : Integer;
begin
  Result:= False;
  P:= LastDelimiter('.', AName);
  Tail:= if P > 0 then Copy(AName, P + 1, MaxInt) else AName;
  for S in GlyphCountPropNames do
    if SameText(S, Tail) then Exit(True);
end;

// The denominator an alternative's terms agree on, 0 when it has none. A validated
// expression has at most one per alternative.
function AlternativeDenominator(const AAlt: TGlyphAlternative): Integer;
var
  T: TGlyphTerm;
begin
  Result:= 0;
  for T in AAlt.Terms do
    if T.Kind in [gtkSlotOfCount, gtkAllOfCount] then Exit(T.Count);
end;

// True when AAlt is made of G[I] terms only, each I at most AActualN.
function BareSlotsFit(const AAlt: TGlyphAlternative; AActualN: Integer): Boolean;
var
  T: TGlyphTerm;
begin
  Result:= True;
  for T in AAlt.Terms do
    if (T.Kind <> gtkSlot) or (T.Slot > AActualN) then Exit(False);
end;

// The alternative at AIndex as the author wrote it: from its first term up to the
// comma before the next one.
function AlternativeText(const AExpr: TGlyphExpr; AIndex: Integer): string;
var
  Stop: Integer;
begin
  Stop:= if AIndex < High(AExpr.Alternatives) then AExpr.Alternatives[AIndex + 1].Column else Length(AExpr.Text) + 1;
  Result:= Trim(Copy(AExpr.Text, AExpr.Alternatives[AIndex].Column, Stop - AExpr.Alternatives[AIndex].Column));
  if Result.EndsWith(AltSep) then Result:= Trim(Copy(Result, 1, Length(Result) - Length(AltSep)));
end;

function SelectGlyphAlternative(const AExpr: TGlyphExpr; AActualN: Integer;
  out ASelection: TGlyphSelection): Boolean;
var
  Chosen: Integer;
  I     : Integer;
  Slot  : Integer;
  T     : TGlyphTerm;
  Taken : TArray<Boolean>;
begin
  ASelection:= Default(TGlyphSelection);
  Result    := False;
  if AActualN < 1 then Exit;
  Chosen:= -1;
  for I:= 0 to High(AExpr.Alternatives) do
    if AlternativeDenominator(AExpr.Alternatives[I]) = AActualN then
    begin
      Chosen:= I;
      Break;
    end;
  if Chosen < 0 then
    for I:= 0 to High(AExpr.Alternatives) do
      if BareSlotsFit(AExpr.Alternatives[I], AActualN) then
      begin
        Chosen:= I;
        Break;
      end;
  if Chosen < 0 then Exit;
  SetLength(Taken, AActualN + 1);
  for T in AExpr.Alternatives[Chosen].Terms do
    if T.Kind = gtkAllOfCount then
      for Slot:= 1 to T.Count do
      begin
        ASelection.Slots:= ASelection.Slots + [Slot];
        Taken[Slot]:= True;
      end
    else
    begin
      ASelection.Slots:= ASelection.Slots + [T.Slot];
      Taken[T.Slot]:= True;
    end;
  for Slot:= 1 to AActualN do
    if not Taken[Slot] then ASelection.Dropped:= ASelection.Dropped + [Slot];
  ASelection.Text:= AlternativeText(AExpr, Chosen);
  Result:= True;
end;

function GlyphCountReaders: TArray<TGlyphCountReader>;

  function PropertyRow(const AClassQName: string): TGlyphCountReader;
  begin
    Result           := Default(TGlyphCountReader);
    Result.ClassQName:= AClassQName;
    Result.Kind      := gckProperty;
    Result.PropName  := 'NumGlyphs';
    Result.Value     := 1;
  end;

begin
  Result:= [PropertyRow('Abcbtn.TabcCustomPicSpeedBtn'),
            PropertyRow('Vcl.Buttons.TBitBtn'),
            PropertyRow('Vcl.Buttons.TSpeedButton')];
end;

end.
