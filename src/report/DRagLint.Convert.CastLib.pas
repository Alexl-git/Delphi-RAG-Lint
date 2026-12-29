unit DRagLint.Convert.CastLib;

{ Pure parser + resolver for the shipped cast library (.castlib).

  A .castlib defines two named block kinds the scalar TCastFn enum cannot
  express:

    cast <Name> ... end -- a CLASS cast (TPicture -> TdxSmartGlyph): which From
                             types it accepts, which To type it yields, plus
                             realization hints.
    enum <Name> ... end -- an ENUM cast (TabcButtonLayout -> TButtonLayout):
                             member-by-member value translation.

  Both are named by the DSL's '#link To <- From : <Name>' suffix.

  WHY THIS UNIT MOVED HERE (2026-09-05). It was ConvRules.CastLib under
  src\tools\convrules-editor\, so only the editor could read it -- and the
  ENGINE is what has to perform a cast. The editor still uses it (name/accepts/
  yields decide castability and emit the ': <name>' suffix); it now imports it
  from src\report\ instead of owning it. One parser, two consumers, no drift.

  The CLASS cast's realization hints are CONSUMED by convert-apply (row 6,
  2026-09-16): `pas` is rendered at a .pas access site, `dfm
  keep-bytes-if-compatible` carries a streamed graphic when its image format is
  in `compat`, and `dfmdata` (1.26.2) names the TARGET property's filer framing
  when the yields class is not a VCL graphic the engine knows. The ENUM cast IS
  executed too -- see EnumCastValue.

  Pure + headless (no VCL, no engine, no store, no process spawn), so it is
  unit-tested against inline fixtures. }

interface

uses
  System.Generics.Collections
  ;

type
  /// <summary>One named class cast from the .castlib.</summary>
  /// <remarks>
  /// Accepts/Yields are bare type names, matched case-insensitively by
  /// EXACT name (no ancestry walk in v1 -- list the concrete types). Dfm/Compat/
  /// DfmData/PasTemplate/Todo are engine realization hints; the editor stores them
  /// verbatim and does not interpret them. DfmData is the castlib `dfmdata` key:
  /// the target's filer framing (graphic | bitmap | metafile | picture), '' when
  /// the engine is to take it from the yields class.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Convert.CastLib.pas), [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.PlanAccessSites (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.LinkPasStatus (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.PlanValueCastSites (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.CastLib.ApplyValueCast (DRagLint.Convert.CastLib.pas) ?, [drag-lint]DRagLint.Convert.CastLib.ClassCastFor (DRagLint.Convert.CastLib.pas), [drag-lint]DRagLint.Convert.CastLib.FindClassCast (DRagLint.Convert.CastLib.pas), [drag-lint]DRagLint.Convert.CastLib.LoadCastLib (DRagLint.Convert.CastLib.pas) ?, [drag-lint]DRagLint.Convert.CastLib.LoadCastLibText (DRagLint.Convert.CastLib.pas) ?, [drag-lint]DRagLint.Convert.CastLib.ParseCastLibText (DRagLint.Convert.CastLib.pas), [drag-lint]DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas),
  /// [drag-lint]DRagLint.Convert.DfmReemit.ReemitBlock.CastTargetFraming (DRagLint.Convert.DfmReemit.pas) ?, [drag-lint]DRagLint.Convert.DfmReemit.ReemitBlock.ClassCastUnderPath (DRagLint.Convert.DfmReemit.pas), [drag-lint]DRagLint.Convert.DfmReemit.ReemitBlock.GlyphTargetFraming (DRagLint.Convert.DfmReemit.pas) ?, [drag-lint]DRagLint.Convert.DfmReemit.ReemitBlock.RemapLeaf (DRagLint.Convert.DfmReemit.pas), [drag-lint]DRagLint.Convert.DfmReemit.ReemitBlock.TranscodeKeptBytes (DRagLint.Convert.DfmReemit.pas)</para>
  /// <para>Used in units: ConvRules.CastLib, ConvRules.MainForm, ConvRulesModelTests, DRagLint.Convert.Apply, DRagLint.Convert.CastLib, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCastDef = record
    Name       : string        ;
    Accepts    : TArray<string>;
    Yields     : TArray<string>;
    Dfm        : string        ;
    Compat     : string        ;
    DfmData    : string        ;
    PasTemplate: string        ;
    Todo       : string        ;
    /// <summary>1.27.0: the castlib `value` key -- the BUILT-IN value
    /// transform this cast names (VALUE_CAST_STRIP_DB), '' for a class cast.
    /// A value cast rewrites a string VALUE; it has no pas template and is
    /// never refused the way a class cast's .pas access site is.</summary>
    Value      : string        ;
  end;

  /// <summary>One member pair of an enum cast: the source member name and the
  /// target member name it becomes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.CastLib.pas) ?, DRagLint.Convert.CastLib.EnumCastValue (DRagLint.Convert.CastLib.pas) ?, DRagLint.Convert.CastLib.ParseCastLibText (DRagLint.Convert.CastLib.pas)</para>
  /// <para>Used in units: DRagLint.Convert.CastLib</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumPair = record
    FromMember: string;
    ToMember  : string;
  end;

  /// <summary>One named ENUM cast: member-by-member value translation between
  /// two enum types.</summary>
  /// <remarks>
  /// The grammar mirrors the two DSLs it sits between, deliberately, so an
  /// author already writing rule books has nothing new to learn:
  /// <code>
  /// enum ButtonLayout
  /// from Abcbtn.TabcButtonLayout
  /// to Vcl.Buttons.TButtonLayout
  /// map ablGlyphLeft -&gt; blGlyphLeft
  /// map ablGlyphRight -&gt; blGlyphRight
  /// else blGlyphLeft
  /// todo 'ablGlyphTop has no counterpart'
  /// end
  /// </code>
  /// `from`/`to` match `#mapping &lt;Name&gt; from &lt;T&gt; to &lt;T&gt;`;
  /// the `-&gt;` in `map` matches a `#when ... -&gt; ...` branch; `else` matches
  /// `#else`. One pair per line so the file stays diffable and the editor can
  /// append a line without rewriting one.
  /// MATCHING IS BY NAME, NOT ORDINAL, and that is a deliberate rule rather
  /// than a limitation. Two enums being converted are different types whose
  /// members correspond by MEANING; equal ordinals across unrelated types are a
  /// coincidence, not evidence. (The index does store a correct ordinal for
  /// every member, explicit-valued ones included, so ordinal remains available
  /// as an editor SUGGESTION -- never as the rule.)
  /// Fallback is '' when the block declares no `else`, and an unmatched value
  /// is then reported rather than guessed at.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.CastLib.pas) ?, DRagLint.Convert.CastLib.EnumCastValue (DRagLint.Convert.CastLib.pas) ?, DRagLint.Convert.CastLib.FindEnumCast (DRagLint.Convert.CastLib.pas), DRagLint.Convert.CastLib.ParseCastLibText (DRagLint.Convert.CastLib.pas), DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas) ?</para>
  /// <para>Used in units: DRagLint.Convert.CastLib, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumDef = record
    Name    : string           ;
    FromType: string           ;
    ToType  : string           ;
    Pairs   : TArray<TEnumPair>;
    Fallback: string           ;
    Todo    : string           ;
  end;

  /// <summary>Everything one .castlib file declares.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.Apply.pas) ?, DRagLint.CLI.ConvertApply.DoConvertApply (DRagLint.CLI.ConvertApply.pas) ?, DRagLint.Convert.Apply.LinkPasStatus (DRagLint.Convert.Apply.pas) ?, DRagLint.Convert.CastLib.ParseCastLib (DRagLint.Convert.CastLib.pas), DRagLint.Convert.CastLib.ParseCastLibText (DRagLint.Convert.CastLib.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApply, DRagLint.Convert.Apply, DRagLint.Convert.CastLib, DRagLint.Convert.DfmReemit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCastLib = record
    Casts : TArray<TCastDef>;
    Enums : TArray<TEnumDef>;
    /// <summary>1.27.0: load errors, 'line N: ...' -- an unknown `value`
    /// keyword. A consumer that executes casts must refuse a library with any.</summary>
    Errors: TArray<string>;
  end;

  /// <summary>What ApplyValueCast did with one value (1.27.0).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Convert.CastLib.pas), DRagLint.Convert.CastLib.ApplyValueCast (DRagLint.Convert.CastLib.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TValueCastOutcome = (
    vcoChanged,     { the transform changed the value }
    vcoUnchanged,   { a single literal the transform leaves as it is }
    vcoNotLiteral); { not ONE string literal -- nothing can be said }

/// <summary>PURE: parse .castlib text into cast definitions. Tolerant -- skips blank
/// lines, '#' comments, and unknown keys; a malformed block (missing name or 'end')
/// is dropped without aborting the rest of the file.</summary>
/// <param name="AText"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;TCastDef&gt; -- Observed:
/// ParseCastLibText(AText).Casts.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.Convert.CastLib.ParseCastLibText</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Convert.CastLib.ParseCastLibText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadCastLibText(const AText: string): TArray<TCastDef>;  // dl:ok unused-public-symbol@be11 -- used by the conversion rules editor, a program of its own

/// <summary>Read + parse a .castlib file. Returns [] when APath is empty or missing
/// (class casts simply unavailable -- never raises).</summary>
/// <param name="APath">Absolute path to the .castlib, or '' for none.</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;TCastDef&gt; -- Observed:
/// ParseCastLib(APath).Casts.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.Convert.CastLib.ParseCastLib</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Convert.CastLib.ParseCastLib"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadCastLib(const APath: string): TArray<TCastDef>;  // dl:ok unused-public-symbol@cab0 -- used by the conversion rules editor, a program of its own

/// <summary>Read + parse a .castlib file into both block kinds. Returns an empty
/// record when APath is empty or missing -- never raises.</summary>
/// <param name="APath"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TCastLib -- Observed: Default(TCastLib);
/// ParseCastLibText(TFile.ReadAllText(APath)).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas), DRagLint.CLI.ConvertApply.DoConvertApply (DRagLint.CLI.ConvertApply.pas), DRagLint.Convert.CastLib.LoadCastLib (DRagLint.Convert.CastLib.pas)</para>
/// <para>Calls: Default, DRagLint.Convert.CastLib.ParseCastLibText, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Convert.CastLib.ParseCastLibText"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseCastLib(const APath: string): TCastLib;

/// <summary>The name of the class cast whose Accepts contains AFrom AND Yields
/// contains ATo (case-insensitive), or '' when no cast bridges the pair.</summary>
/// <param name="ADefs"><!-- drag-lint:auto type -->const TArray&lt;TCastDef&gt;</param>
/// <param name="AFrom"><!-- drag-lint:auto type -->const string</param>
/// <param name="ATo"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.Convert.CastLib.Has</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Convert.CastLib.Has"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ClassCastFor(const ADefs: TArray<TCastDef>; const AFrom, ATo: string): string;  // dl:ok unused-public-symbol@c54b -- used by the conversion rules editor, a program of its own

/// <summary>Find the CLASS cast named AName (case-insensitive).</summary>
/// <param name="ALib">The parsed cast library.</param>
/// <param name="AName">The name off a <c>#link To &lt;- From : Name</c> suffix.</param>
/// <param name="ADef">Filled with the matching definition when found.</param>
/// <returns>True and fills ADef when found; False and a zeroed ADef otherwise.</returns>
/// <remarks>
/// <para>THE INVERSE OF <see cref="ClassCastFor"/>, and the pair is easy to
/// confuse. ClassCastFor takes two TYPE names and returns a cast NAME -- the
/// EDITOR's question, "given TPicture and TdxSmartGlyph, is there a cast and
/// what is it called?", asked while authoring a rule. This takes the NAME the
/// rule already carries and returns the whole definition, so a CONSUMER can
/// read PasTemplate / Dfm / Compat / Todo. A caller that reaches for
/// ClassCastFor here gets a signature mismatch rather than a wrong answer,
/// which is the one mercy in the confusion.</para>
/// <para>Deliberately mirrors <see cref="FindEnumCast"/> -- same shape, same
/// case-insensitive match, same zeroed-out on miss -- so the class and enum
/// lookups cannot drift apart. It lives here rather than in a consumer for the
/// reason this unit exists: one parser, two consumers, no drift.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.BuildApplyPlan.PlanAccessSites (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.LinkPasStatus (DRagLint.Convert.Apply.pas), DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock.ClassCastUnderPath (DRagLint.Convert.DfmReemit.pas), DRagLint.Convert.DfmReemit.ReemitBlock.GlyphTargetFraming (DRagLint.Convert.DfmReemit.pas)</para>
/// <para>Calls: Default, System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: ADef (out)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindClassCast(const ALib: TCastLib; const AName: string; out ADef: TCastDef): Boolean;

/// <summary>Find the enum cast named AName (case-insensitive).</summary>
/// <param name="ALib"><!-- drag-lint:auto type -->const TCastLib</param>
/// <param name="AName"><!-- drag-lint:auto type -->const string</param>
/// <param name="ADef"><!-- drag-lint:auto type -->out TEnumDef</param>
/// <returns>True and fills ADef when found.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas)</para>
/// <para>Calls: Default, System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: ADef (out)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindEnumCast(const ALib: TCastLib; const AName: string; out ADef: TEnumDef): Boolean;

/// <summary>Translate one source enum member through an enum cast.</summary>
/// <param name="ADef">The cast to apply.</param>
/// <param name="AValue">The source member name, as it appears in the .dfm.</param>
/// <param name="AResult">The translated member name.</param>
/// <returns>True when a `map` pair matched, or the block declared an `else`.
/// False means the value is unmapped AND there is no fallback -- the caller must
/// REPORT that rather than emit anything, because inventing a member of the
/// target enum is how a form acquires a value nobody chose.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: AResult (out)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnumCastValue(const ADef: TEnumDef; const AValue: string; out AResult: string): Boolean;

const
  /// <summary>The castlib `value` keyword of the StripDB value cast (1.27.0):
  /// removes ONE trailing '.db', case-insensitively; any other value is left
  /// as it is. The only built-in value transform -- an unknown keyword is a
  /// load error (TCastLib.Errors).</summary>
  VALUE_CAST_STRIP_DB = 'strip-db';

/// <summary>PURE (1.27.0): apply a VALUE cast to one string-literal text as
/// it is written in a .dfm or .pas ('MET1.db' with its quotes).</summary>
/// <param name="ADef">A cast whose Value names a built-in transform.</param>
/// <param name="ALiteral">The value text: exactly one Pascal string literal,
/// '' doubling a quote, surrounding blanks allowed.</param>
/// <param name="ANewLiteral">The rewritten literal, quotes re-escaped; set
/// only for vcoChanged, else ''.</param>
/// <returns>vcoChanged, vcoUnchanged, or vcoNotLiteral when ALiteral is not one
/// plain literal (a concatenation, #nn codes, an identifier) or ADef is not a
/// value cast.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.Apply.PlanValueCastSites (DRagLint.Convert.Apply.pas), DRagLint.Convert.DfmReemit.ReemitBlock.ApplyEnumCast (DRagLint.Convert.DfmReemit.pas)</para>
/// <para>Calls: Copy, DRagLint.Convert.CastLib.TryLiteralValue, System.StrUtils.EndsText, System.SysUtils.StringReplace</para>
/// <para>Returns: vcoChanged</para>
/// <para>Mutates: ANewLiteral (out)</para>
/// <seealso cref="DRagLint.Convert.CastLib.TryLiteralValue"/>
/// <seealso cref="System.StrUtils.EndsText"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyValueCast(const ADef: TCastDef; const ALiteral: string; out ANewLiteral: string): TValueCastOutcome;

implementation

uses
  System.Classes,
  System.SysUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils
  , System.StrUtils
  ;

{ Split 'a, b ,c' -> ['a','b','c'], trimmed, empties dropped. }
function SplitList(const AValue: string): TArray<string>;
var
  Parts: TArray<string>;
  p    : string        ;
  List : TList<string> ;
begin
  List:= TList<string>.Create;
  try
    Parts:= AValue.Split([',']);
    for p in Parts do if Trim(p) <> '' then List.Add(Trim(p));
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

{ Strip one layer of surrounding single quotes from a value ('x' -> x). }
function Unquote(const AValue: string): string;
begin
  Result:= Trim(AValue);
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
    Result:= Copy(Result, 2, Length(Result) - 2);
end;

{ Case-insensitive membership over a bare-name array. }
function Has(const AArr: TArray<string>; const AName: string): Boolean;
var
  s: string;
begin
  for s in AArr do if SameText(s, AName) then Exit(True);
  Result:= False;
end;

{ Split 'a -> b' into its two sides. False when the arrow or either side is
  missing -- a half-written pair is dropped rather than stored as a rule that
  maps something to nothing. }
function SplitArrow(const AValue: string; out ALeft, ARight: string): Boolean;
var
  p: Integer;
begin
  ALeft := '';
  ARight:= '';
  p:= Pos('->', AValue);
  if p <= 0 then
    Exit(False);
  ALeft:= Trim(Copy(AValue, 1, p - 1));
  ARight:= Trim(Copy(AValue, p + 2, MaxInt));
  Result:= (ALeft <> '') and (ARight <> '');
end;

/// <summary>PURE: parse .castlib text into BOTH block kinds.</summary>
/// <param name="AText"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TCastLib -- Observed: Default(TCastLib).</returns>
/// <remarks>
/// Same tolerance as LoadCastLibText, which is now a thin wrapper over
/// this so the two can never disagree about the block grammar.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.CastLib.LoadCastLibText (DRagLint.Convert.CastLib.pas), DRagLint.Convert.CastLib.ParseCastLib (DRagLint.Convert.CastLib.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Convert.CastLib.SplitArrow, DRagLint.Convert.CastLib.SplitList, DRagLint.Convert.CastLib.Unquote, Pos, System.Classes.TStringList.Create/0, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Classes.TStrings.SetTextStr (+8 more)</para>
/// <para>Complexity: 29 (cyclomatic, outer body), 129 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Convert.CastLib.SplitArrow"/>
/// <seealso cref="DRagLint.Convert.CastLib.SplitList"/>
/// <seealso cref="DRagLint.Convert.CastLib.Unquote"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseCastLibText(const AText: string): TCastLib;
var
  SL    : TStringList    ;
  i     : Integer        ;
  Sp    : Integer        ;
  Line  : string         ;
  Key   : string         ;
  Val   : string         ;
  L     : string         ;
  R     : string         ;
  Cur   : TCastDef       ;
  CurE  : TEnumDef       ;
  Pair  : TEnumPair      ;
  InCast: Boolean        ;
  InEnum: Boolean        ;
  Casts : TList<TCastDef>;
  Enums : TList<TEnumDef>;
  Errors: TList<string>  ;
begin
  Result:= Default(TCastLib);
  Casts:= TList<TCastDef>.Create;
  Enums:= TList<TEnumDef>.Create;
  Errors:= TList<string>.Create;
  SL:= TStringList.Create;
  try
    SL.Text:= AText;
    InCast:= False;
    InEnum:= False;
    Cur := Default(TCastDef);
    CurE:= Default(TEnumDef);
    for i:= 0 to SL.Count - 1 do
    begin
      Line:= Trim(SL[i]);
      if (Line = '') or Line.StartsWith('#') then Continue; // blank / comment
      Sp:= Pos(' ', Line);
      if Sp > 0 then
      begin
        Key:= LowerCase(Copy(Line, 1, Sp - 1));
        Val:= Trim(Copy(Line, Sp + 1, MaxInt));
      end
      else
      begin
        Key:= LowerCase(Line);
        Val:= '';
      end;

      if Key = 'cast' then
      begin
        // a new block; a prior unclosed block (no 'end') is discarded
        InCast:= True;
        InEnum:= False;
        Cur:= Default(TCastDef);
        Cur.Name:= Val;
      end
      else if Key = 'enum' then
      begin
        InEnum:= True;
        InCast:= False;
        CurE:= Default(TEnumDef);
        CurE.Name:= Val;
      end
      else if Key = 'end' then
      begin
        if InCast and (Cur .Name <> '') then
          Casts.Add(Cur );
        if InEnum and (CurE.Name <> '') then
          Enums.Add(CurE);
        InCast:= False;
        InEnum:= False;
        Cur := Default(TCastDef);
        CurE:= Default(TEnumDef);
      end
      else if InCast then
      begin
        if Key = 'accepts' then
          Cur.Accepts:= SplitList(Val)
        else if Key = 'yields' then
          Cur.Yields:= SplitList(Val)
        else if Key = 'dfm' then
          Cur.Dfm:= Val
        else if Key = 'compat' then
          Cur.Compat:= Val
        else if Key = 'dfmdata' then
          Cur.DfmData:= Val
        else if Key = 'pas' then
          Cur.PasTemplate:= Unquote(Val)
        else if Key = 'todo' then
          Cur.Todo:= Unquote(Val)
        else if Key = 'value' then
        begin
          { 1.27.0: a built-in value transform; an unknown one is a load error,
            never a silent pass-through }
          if SameText(Val, VALUE_CAST_STRIP_DB) then Cur.Value:= VALUE_CAST_STRIP_DB
          else Errors.Add(Format('line %d: cast %s: unknown value transform "%s" (known: %s)', [i + 1, Cur.Name, Val, VALUE_CAST_STRIP_DB]));
        end;
        // unknown keys tolerated (skipped)
      end // if
      else if InEnum then
      begin
        if Key = 'from' then
          CurE.FromType:= Val
        else if Key = 'to' then
          CurE.ToType:= Val
        else if Key = 'else' then
          CurE.Fallback:= Val
        else if Key = 'todo' then
          CurE.Todo:= Unquote(Val)
        else if Key = 'map' then
        begin
          if SplitArrow(Val, L, R) then
          begin
            Pair:= Default(TEnumPair);
            Pair.FromMember:= L;
            Pair.ToMember  := R;
            CurE.Pairs:= CurE.Pairs + [Pair];
          end;
        end;
        // unknown keys tolerated (skipped)
      end; // if
    end; // for
    Result.Casts:= Casts.ToArray;
    Result.Enums:= Enums.ToArray;
    Result.Errors:= Errors.ToArray;
  finally
    SL.Free;
    Casts.Free;
    Enums.Free;
    Errors.Free;
  end; // try
end; // function

{ The value of ALiteral when it is exactly ONE Pascal string literal ('' a
  doubled quote), blanks around it allowed; False for anything else. }
function TryLiteralValue(const ALiteral: string; out AValue: string): Boolean;
const
  Q = '''';
var
  S: string;
  I: Integer;
begin
  AValue:= '';
  S:= Trim(ALiteral);
  if (Length(S) < 2) or (S[1] <> Q) or (S[Length(S)] <> Q) then Exit(False);
  I:= 2;
  while I < Length(S) do
  begin
    if S[I] = Q then
    begin
      if S[I + 1] <> Q then Exit(False); { a lone quote closes the literal early }
      Inc(I);
    end;
    Inc(I);
  end;
  Result:= I = Length(S);
  if Result then AValue:= StringReplace(Copy(S, 2, Length(S) - 2), Q + Q, Q, [rfReplaceAll]);
end;

function ApplyValueCast(const ADef: TCastDef; const ALiteral: string; out ANewLiteral: string): TValueCastOutcome;
const
  DB_EXT = '.db';
var
  V: string;
begin
  ANewLiteral:= '';
  if (ADef.Value <> VALUE_CAST_STRIP_DB) or not TryLiteralValue(ALiteral, V) then Exit(vcoNotLiteral);
  if not EndsText(DB_EXT, V) then Exit(vcoUnchanged);
  V:= Copy(V, 1, Length(V) - Length(DB_EXT));
  ANewLiteral:= '''' + StringReplace(V, '''', '''''', [rfReplaceAll]) + '''';
  Result:= vcoChanged;
end;

function LoadCastLibText(const AText: string): TArray<TCastDef>;
begin
  Result:= ParseCastLibText(AText).Casts;
end;

function ParseCastLib(const APath: string): TCastLib;
begin
  Result:= Default(TCastLib);
  if (APath = '') or not TFile.Exists(APath) then
    Exit;
  Result:= ParseCastLibText(TSourceFile.ReadAllText(APath));
end;

function LoadCastLib(const APath: string): TArray<TCastDef>;
begin
  Result:= ParseCastLib(APath).Casts;
end;

function ClassCastFor(const ADefs: TArray<TCastDef>; const AFrom, ATo: string): string;
var
  d: TCastDef;
begin
  Result:= '';
  for d in ADefs do if Has(d.Accepts, AFrom) and Has(d.Yields, ATo) then Exit(d.Name);
end;

function FindClassCast(const ALib: TCastLib; const AName: string; out ADef: TCastDef): Boolean;
var
  c: TCastDef;
begin
  ADef:= Default(TCastDef);
  if AName = '' then
    Exit(False);
  for c in ALib.Casts do if SameText(c.Name, AName) then
  begin
    ADef:= c;
    Exit(True);
  end;
  Result:= False;
end; // function

function FindEnumCast(const ALib: TCastLib; const AName: string; out ADef: TEnumDef): Boolean;
var
  e: TEnumDef;
begin
  ADef:= Default(TEnumDef);
  if AName = '' then
    Exit(False);
  for e in ALib.Enums do if SameText(e.Name, AName) then
  begin
    ADef:= e;
    Exit(True);
  end;
  Result:= False;
end; // function

function EnumCastValue(const ADef: TEnumDef; const AValue: string; out AResult: string): Boolean;
var
  p : TEnumPair;
  V : string   ;
begin
  AResult:= '';
  V:= Trim(AValue);
  for p in ADef.Pairs do if SameText(p.FromMember, V) then
  begin
    AResult:= p.ToMember;
    Exit(True);
  end;
  { No pair matched. An `else` is the author saying "anything else becomes
    this"; without one there is nothing honest to emit. }
  if ADef.Fallback <> '' then
  begin
    AResult:= ADef.Fallback;
    Exit(True);
  end;
  Result:= False;
end; // function

end.
