unit DRagLint.V166.RCE.Support;

{ Wave v166 (1.66) lane RC-E -- text helpers shared by the two rule units DRagLint.V166.RCE1 and DRagLint.V166.RCE2.
  Every helper works on ONE routine at a time: the routine's body text, and the same text with comments and
  string-literal contents blanked (DRagLint.V165.RCA.MaskCode, length-preserving, so an offset in the masked text
  is an offset in the raw text). No index is read here. }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Core.Model
  ;

type
  /// <summary>A 1-based inclusive character range of a text.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V166.RCE.Support.pas), declaration (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE.Support.RceArgs (DRagLint.V166.RCE.Support.pas), DRagLint.V166.RCE.Support.RceCopy (DRagLint.V166.RCE.Support.pas), DRagLint.V166.RCE1.TRce1Run.CheckKeyArg (DRagLint.V166.RCE1.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.V166.RCE.Support, DRagLint.V166.RCE1, DRagLint.V166.RCE2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRceSpan = record
    /// <summary>First character (1-based).</summary>
    First: Integer;
    /// <summary>Last character (1-based, inclusive); First - 1 for an empty range.</summary>
    Last: Integer;
  end;

  /// <summary>One routine of a unit: its header, its declarations and its body, raw and masked.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V166.RCE.Support.pas) ?, declaration (DRagLint.V166.RCE1.pas) ?, DRagLint.V166.RCE.Support.RceLine (DRagLint.V166.RCE.Support.pas) ?, DRagLint.V166.RCE.Support.RceRoutines (DRagLint.V166.RCE.Support.pas), DRagLint.V166.RCE1.TRce1Run.Report (DRagLint.V166.RCE1.pas) ? (+26 more)</para>
  /// <para>Used in units: DRagLint.V166.RCE.Support, DRagLint.V166.RCE1, DRagLint.V166.RCE2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRceRoutine = record
    /// <summary>Header text (the routine's name and parameters).</summary>
    Header: string;
    /// <summary>Everything of the routine before its body (header, local var / const sections).</summary>
    Decl: string;
    /// <summary>The body (begin .. end), raw.</summary>
    Body: string;
    /// <summary>The body with comments and string-literal contents blanked; same length as Body.</summary>
    Masked: string;
    /// <summary>1-based source line of the first character of Body.</summary>
    BodyLine: Integer;
  end;

  /// <summary>One object of a .dfm: name, class, parent and the properties written directly on it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V166.RCE.Support.pas) ?, DRagLint.V166.RCE.Support.TRceDfm.Create (DRagLint.V166.RCE.Support.pas) ?, DRagLint.V166.RCE.Support.TRceDfm.LoadBeside (DRagLint.V166.RCE.Support.pas), DRagLint.V166.RCE2.FieldKindOf (DRagLint.V166.RCE2.pas) ?, DRagLint.V166.RCE2.TRce2Run.CheckCalcRoutine (DRagLint.V166.RCE2.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.V166.RCE.Support, DRagLint.V166.RCE2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRceDfmObj = class
  public
    /// <summary>Component name.</summary>
    Name: string;  // dl:ok public-field@bc8e -- REVIEWED 2026-12-03 v166 RC-E: passive parse-result holder, no invariant to protect
    /// <summary>Class name of the object.</summary>
    Cls: string;  // dl:ok public-field@a3d2 -- REVIEWED 2026-12-03 v166 RC-E: passive parse-result holder, no invariant to protect
    /// <summary>Index of the parent object in TRceDfm.Objs, -1 for the root.</summary>
    Parent: Integer;  // dl:ok public-field@15d3 -- REVIEWED 2026-12-03 v166 RC-E: passive parse-result holder, no invariant to protect
    /// <summary>Property values by lower-case dotted name (Properties.OnChange); strings keep their quotes.</summary>
    Props: TDictionary<string, string>;  // dl:ok public-field@a9f1 -- REVIEWED 2026-12-03 v166 RC-E: passive parse-result holder, no invariant to protect
    /// <summary>Constructor: an empty object description.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.RCE.Support.TRceDfm.LoadBeside (DRagLint.V166.RCE.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: Props</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfmObj.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>Frees the property table.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: Props</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfmObj.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
  end;

  /// <summary>A text-format .dfm read as a flat object list (no binary .dfm, no inherited-form merge).</summary>
  /// <remarks>
  /// Owns its objects. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V166.RCE.Support.pas) ?, declaration (DRagLint.V166.RCE2.pas) ?, DRagLint.V166.RCE.Support.TRceDfm.LoadBeside (DRagLint.V166.RCE.Support.pas), DRagLint.V166.RCE2.TRce2Checks.EarlyCalcReads (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.Run (DRagLint.V166.RCE2.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.V166.RCE.Support, DRagLint.V166.RCE2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRceDfm = class
  private
    FHandlerRx: TRegEx;  // compiled once per form: Handler is asked several times per object (1.69 BUDGET2)
  public
    /// <summary>Every object in file order, the root first.</summary>
    Objs: TObjectList<TRceDfmObj>;  // dl:ok public-field@dfbe -- REVIEWED 2026-12-03 v166 RC-E: passive parse-result holder, no invariant to protect
    /// <summary>Constructor: an empty list.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.RCE.Support.TRceDfm.LoadBeside (DRagLint.V166.RCE.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Create, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: Objs, FHandlerRx</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Destroy"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Handler"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.LoadBeside"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>Frees the objects.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: Objs</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Create"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Handler"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.LoadBeside"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Reads the .dfm that sits next to a unit.</summary>
    /// <param name="AUnitPath">Path of the .pas.</param>
    /// <returns>The parsed form, or nil when there is no text-format .dfm beside the unit. The caller frees it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.RCE2.TRce2Checks.EarlyCalcReads (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.Run (DRagLint.V166.RCE2.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Create, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.DelphiName.TNameRegEx.Match/1, DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1, DRagLint.V166.RCE.Support.TRceDfm.Create, DRagLint.V166.RCE.Support.TRceDfmObj.Create, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Delete (+7 more)</para>
    /// <para>Returns: nil; LDfm</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 79 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Create"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LoadBeside(const AUnitPath: string): TRceDfm; static;
    /// <summary>Finds a handler name bound to an event of an object.</summary>
    /// <param name="AIndex">Object index.</param>
    /// <param name="AEvent">Lower-case dotted property name, e.g. oncalcfields.</param>
    /// <returns>The handler name, '' when the event is not bound.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.RCE2.TRce2Run.CheckCalc (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.CheckChange (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.EarlyCalcReads (DRagLint.V166.RCE2.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/1, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.GetItem</para>
    /// <para>Returns: ''; LValue</para>
    /// <para>Reads: Objs, FHandlerRx</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Create"/>
    /// <seealso cref="DRagLint.V166.RCE.Support.TRceDfm.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Handler(AIndex: Integer; const AEvent: string): string;
  end;

/// <summary>Every routine of a unit that has a body, in source order.</summary>
/// <param name="ASrc">The bytes the tree was parsed from.</param>
/// <param name="ARoot">Root of the parse tree.</param>
/// <returns>The routines; empty when none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Checks.Check (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE2.TRce2Checks.Check (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Checks.EarlyCalcReads (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.V151.CMP.Support.CmpCollect, DRagLint.V151.CMP.Support.CmpText, DRagLint.V165.RCA.MaskCode, Integer, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent (+6 more)</para>
/// <para>Returns: LOut.ToArray</para>
/// <seealso cref="DRagLint.V151.CMP.Support.CmpCollect"/>
/// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
/// <seealso cref="DRagLint.V165.RCA.MaskCode"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceRoutines(const ASrc: TBytes; const ARoot: TTSNode): TArray<TRceRoutine>;

/// <summary>Source line of an offset in a routine's body.</summary>
/// <param name="ARoutine">The routine.</param>
/// <param name="AOffset">1-based offset into ARoutine.Body.</param>
/// <returns>The 1-based source line.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.Report (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE2.TRce2Run.CheckCapture (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.EarlyReadsOf (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.Report (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: System.Math.Min/2</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.Math.Min"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceLine(const ARoutine: TRceRoutine; AOffset: Integer): Integer;

/// <summary>Builds a finding on one line.</summary>
/// <param name="AFile">File path.</param>
/// <param name="ARule">Rule id.</param>
/// <param name="ASeverity">Severity text.</param>
/// <param name="AMsg">Message.</param>
/// <param name="ALine">1-based line.</param>
/// <returns>The finding (column 1).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.Report (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE2.TRce2Run.CheckCalcOrder (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.Report (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TLintFinding)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceFinding(const AFile, ARule, ASeverity, AMsg: string; ALine: Integer): TLintFinding;

/// <summary>Index of the bracket that closes the one at AOpen.</summary>
/// <param name="AMasked">Masked text.</param>
/// <param name="AOpen">1-based index of a ( or [.</param>
/// <returns>The closing index; 0 when unbalanced.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.CheckCrypto (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE1.TRce1Run.CheckRegex (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE2.TRce2Run.CheckCaptures (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: System.SysUtils.CharInSet/2</para>
/// <para>Returns: 0</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceClose(const AMasked: string; AOpen: Integer): Integer;

/// <summary>Splits the text between two brackets at the top-level commas.</summary>
/// <param name="AMasked">Masked text.</param>
/// <param name="AOpen">Index of the opening bracket.</param>
/// <param name="AClose">Index of the closing bracket.</param>
/// <returns>One trimmed span per argument.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.CheckCrypto (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE1.TRce1Run.CheckRegex (DRagLint.V166.RCE1.pas)</para>
/// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.CharInSet/2</para>
/// <para>Returns: LOut.ToArray</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 26 lines (full implementation)</para>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceArgs(const AMasked: string; AOpen, AClose: Integer): TArray<TRceSpan>;

/// <summary>Last character of the statement that starts at AStart.</summary>
/// <param name="AMasked">Masked text.</param>
/// <param name="AStart">1-based index of the statement's first character.</param>
/// <returns>Index of the last character of the statement (the one before its ; or closing end).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.CheckCrypto (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE1.TRce1Run.CheckRaise (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE1.TRce1Run.CheckRegex (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE2.TRce2Run.LoopSpans (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.DelphiName.TNameRegEx.Create, DRagLint.Core.DelphiName.TNameRegEx.Match/2, DRagLint.Core.DelphiName.TNameRegEx.Match/3, DRagLint.V166.RCE.Support.IsOpener, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
/// <para>Returns: Length(AMasked); M.Index - 1</para>
/// <para>Complexity: 23 (cyclomatic, outer body), 43 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Create"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="DRagLint.V166.RCE.Support.IsOpener"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceStmtEnd(const AMasked: string; AStart: Integer): Integer;

/// <summary>The chain of statement lists that encloses an offset.</summary>
/// <param name="AMasked">Masked text.</param>
/// <param name="AOffset">1-based offset.</param>
/// <returns>Ids joined as "0/3/7/"; a text whose path starts with another's is in the same list or nested below it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE2.TRce2Run.CheckStream (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Match/3, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.Last, System.Generics.Collections.TList.SetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 39 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Delete"/>
/// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcePath(const AMasked: string; AOffset: Integer): string;

/// <summary>The type text a name is declared with in a piece of declaration text.</summary>
/// <param name="ADecl">Declaration text (a routine's Decl, or a whole masked unit).</param>
/// <param name="AName">The identifier.</param>
/// <returns>The type name; '' when not declared there.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.TypeOf (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE2.TRce2Run.CheckCapture (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.CheckDcl (DRagLint.V166.RCE2.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.Match/3</para>
/// <para>Returns: ''; M.Groups[1].Value</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceDeclType(const ADecl, AName: string): string;

/// <summary>Text of a capture group that may not have taken part in the match.</summary>
/// <param name="AMatch">The match.</param>
/// <param name="AIndex">Group number (1-based).</param>
/// <returns>The group's text; '' when the group did not match (Delphi's group list stops at the last matched group).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE2.TRce2Run.CheckChangeRoutine (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.CheckDcl (DRagLint.V166.RCE2.pas), DRagLint.V166.RCE2.TRce2Run.EarlyReadsOf (DRagLint.V166.RCE2.pas)</para>
/// <para>Returns: ''; AMatch.Groups[AIndex].Value</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceGroup(const AMatch: TMatch; AIndex: Integer): string;

/// <summary>Copies a span out of a text.</summary>
/// <param name="AText">The text.</param>
/// <param name="ASpan">The 1-based inclusive span.</param>
/// <returns>The characters of the span.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V166.RCE1.TRce1Run.CheckKeyArg (DRagLint.V166.RCE1.pas), DRagLint.V166.RCE1.TRce1Run.CheckRegexArg (DRagLint.V166.RCE1.pas)</para>
/// <para>Calls: Copy</para>
/// <para>Returns: Copy(AText, ASpan.First, ASpan.Last - ASpan.First + 1)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RceCopy(const AText: string; const ASpan: TRceSpan): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes
  , System.Math
  , System.StrUtils
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  ;

const
  N_ROUTINE = 'defProc';
  F_BODY = 'body';
  F_HEADER = 'header';
  RX_OPTS = [roIgnoreCase];
  TOKEN_BLOCK = '\b(begin|try|case|asm|record|repeat|end|until|else|except|finally)\b';
  TOKEN_STMT = '\b(begin|try|case|asm|record|repeat|end|until|else|except|finally)\b|[;()]';

function RceRoutines(const ASrc: TBytes; const ARoot: TTSNode): TArray<TRceRoutine>;
begin
  var LOut: TList<TRceRoutine> := TList<TRceRoutine>.Create;
  var LDefs: TList<TTSNode> := TList<TTSNode>.Create;
  try
    CmpCollect(ARoot, N_ROUTINE, LDefs);
    for var D: TTSNode in LDefs do
    begin
      var LBody: TTSNode := D.ChildByField(F_BODY);
      if LBody.IsNull then Continue;
      var R: TRceRoutine := Default(TRceRoutine);
      R.Body := CmpText(ASrc, LBody);
      R.Masked := MaskCode(R.Body);
      R.BodyLine := Integer(LBody.StartPoint.Row) + 1;
      var LHeader: TTSNode := D.ChildByField(F_HEADER);
      if not LHeader.IsNull then R.Header := CmpText(ASrc, LHeader);
      var LAll: string := CmpText(ASrc, D);
      var LAt: Integer := LAll.LastIndexOf(R.Body);
      R.Decl := if LAt >= 0 then Copy(LAll, 1, LAt) else R.Header;
      LOut.Add(R);
    end;
    Result := LOut.ToArray;
  finally
    LDefs.Free;
    LOut.Free;
  end;
end;

function RceLine(const ARoutine: TRceRoutine; AOffset: Integer): Integer;
begin
  Result := ARoutine.BodyLine;
  for var I: Integer := 1 to Min(AOffset - 1, Length(ARoutine.Masked)) do
    if ARoutine.Masked[I] = #10 then Inc(Result);
end;

function RceFinding(const AFile, ARule, ASeverity, AMsg: string; ALine: Integer): TLintFinding;
begin
  Result := Default(TLintFinding);
  Result.RuleId := ARule;
  Result.Severity := ASeverity;
  Result.Message := AMsg;
  Result.FilePath := AFile;
  Result.StartLine := ALine;
  Result.StartCol := 1;
  Result.EndLine := ALine;
  Result.EndCol := 2;
end;

function RceClose(const AMasked: string; AOpen: Integer): Integer;
begin
  Result := 0;
  var LDepth: Integer := 0;
  for var I: Integer := AOpen to Length(AMasked) do
    if CharInSet(AMasked[I], ['(', '[']) then
      Inc(LDepth)
    else if CharInSet(AMasked[I], [')', ']']) then
    begin
      Dec(LDepth);
      if LDepth = 0 then Exit(I);
    end;
end;

function RceArgs(const AMasked: string; AOpen, AClose: Integer): TArray<TRceSpan>;
begin
  var LOut: TList<TRceSpan> := TList<TRceSpan>.Create;
  try
    var LDepth: Integer := 0;
    var LFrom: Integer := AOpen + 1;
    for var I: Integer := AOpen + 1 to AClose do
    begin
      var C: Char := AMasked[I];
      if CharInSet(C, ['(', '[']) then Inc(LDepth)
      else if CharInSet(C, [')', ']']) and (I < AClose) then Dec(LDepth);
      if ((C = ',') and (LDepth = 0)) or (I = AClose) then
      begin
        var S: TRceSpan;
        S.First := LFrom;
        S.Last := I - 1;
        while (S.First <= S.Last) and (AMasked[S.First] <= ' ') do Inc(S.First);
        while (S.Last >= S.First) and (AMasked[S.Last] <= ' ') do Dec(S.Last);
        LOut.Add(S);
        LFrom := I + 1;
      end;
    end;
    Result := LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

function IsOpener(const ATok: string): Boolean;
begin
  Result := MatchStr(ATok, ['begin', 'try', 'case', 'asm', 'record', 'repeat']);
end;

function RceStmtEnd(const AMasked: string; AStart: Integer): Integer;
begin
  Result := Length(AMasked);
  var LFirst: TMatch := TRegEx.Match(Copy(AMasked, AStart, MaxInt), '^\s*(\w+)', RX_OPTS);
  var LIsIf: Boolean := LFirst.Success and SameText(LFirst.Groups[1].Value, 'if');
  var LDepth: Integer := 0;
  var LParen: Integer := 0;
  var LRx: TRegEx := TRegEx.Create(TOKEN_STMT, RX_OPTS);
  var M: TMatch := LRx.Match(AMasked, AStart);
  while M.Success do
  begin
    var LTok: string := LowerCase(M.Value);
    if LTok = '(' then Inc(LParen)
    else if LTok = ')' then Dec(LParen)
    else if IsOpener(LTok) then Inc(LDepth)
    else if LParen > 0 then
    begin
      // inside an argument list only block words count (an anonymous method body)
      if (LTok = 'end') or (LTok = 'until') then Dec(LDepth);
    end
    else if LTok = ';' then
    begin
      if LDepth <= 0 then Exit(M.Index - 1);
    end
    else if (LTok = 'end') or (LTok = 'until') then
    begin
      if LDepth <= 0 then Exit(M.Index - 1);
      Dec(LDepth);
      if LDepth = 0 then
      begin
        // the statement was a block: it ends with this end
        var LRest: TMatch := TRegEx.Match(Copy(AMasked, M.Index + M.Length, MaxInt), '^\s*else\b', RX_OPTS);
        if not (LIsIf and LRest.Success) then Exit(M.Index + M.Length - 1);
      end;
    end
    else if (LTok = 'except') or (LTok = 'finally') then
    begin
      if LDepth <= 0 then Exit(M.Index - 1);
    end
    else if (LTok = 'else') and (LDepth <= 0) and not LIsIf then
      Exit(M.Index - 1);
    M := M.NextMatch;
  end;
end;

function RcePath(const AMasked: string; AOffset: Integer): string;
begin
  var LStack: TList<Integer> := TList<Integer>.Create;
  var LKinds: TList<string> := TList<string>.Create;
  try
    var LNext: Integer := 1;
    LStack.Add(0);
    LKinds.Add('root');
    var M: TMatch := TRegEx.Match(AMasked, TOKEN_BLOCK, RX_OPTS);
    while M.Success and (M.Index < AOffset) do
    begin
      var LTok: string := LowerCase(M.Value);
      if (LTok = 'end') or (LTok = 'until') then
      begin
        if LStack.Count > 1 then
        begin
          LStack.Delete(LStack.Count - 1);
          LKinds.Delete(LKinds.Count - 1);
        end;
      end
      else if (LTok = 'except') or (LTok = 'finally') or ((LTok = 'else') and (LKinds.Last = 'case')) then
      begin
        LStack[LStack.Count - 1] := LNext;
        Inc(LNext);
      end
      else if LTok <> 'else' then
      begin
        LStack.Add(LNext);
        LKinds.Add(LTok);
        Inc(LNext);
      end;
      M := M.NextMatch;
    end;
    Result := '';
    for var Id: Integer in LStack do Result := Result + IntToStr(Id) + '/';
  finally
    LKinds.Free;
    LStack.Free;
  end;
end;

function RceDeclType(const ADecl, AName: string): string;
begin
  Result := '';
  var M: TMatch := TRegEx.Match(ADecl, '(?<![\w.])' + TRegEx.Escape(AName) + '\b\s*(?:,\s*\w+\s*)*:\s*(\w[\w.]*)', RX_OPTS);
  if M.Success then Result := M.Groups[1].Value;
end;

function RceGroup(const AMatch: TMatch; AIndex: Integer): string;
begin
  Result := '';
  if AIndex < AMatch.Groups.Count then Result := AMatch.Groups[AIndex].Value;
end;

function RceCopy(const AText: string; const ASpan: TRceSpan): string;
begin
  Result := Copy(AText, ASpan.First, ASpan.Last - ASpan.First + 1);
end;

constructor TRceDfmObj.Create;
begin
  inherited Create;
  Props := TDictionary<string, string>.Create;
end;

destructor TRceDfmObj.Destroy;
begin
  Props.Free;
  inherited Destroy;
end;

constructor TRceDfm.Create;
begin
  inherited Create;
  Objs := TObjectList<TRceDfmObj>.Create(True);
  FHandlerRx := TRegEx.Create('^[A-Za-z_]\w*$', [roCompiled]);
end;

destructor TRceDfm.Destroy;
begin
  Objs.Free;
  inherited Destroy;
end;

function TRceDfm.Handler(AIndex: Integer; const AEvent: string): string;
begin
  Result := '';
  var LValue: string;
  if (AIndex >= 0) and (AIndex < Objs.Count) and Objs[AIndex].Props.TryGetValue(AEvent, LValue) and FHandlerRx.IsMatch(LValue) then
    Result := LValue;
end;

class function TRceDfm.LoadBeside(const AUnitPath: string): TRceDfm;
const
  RX_OBJECT = '^(?:object|inherited|inline)\s+(\w+)\s*:\s*(\w+)';
  RX_PROP = '^([\w.]+)\s*=\s*(.*)$';
begin
  Result := nil;
  var LPath: string := ChangeFileExt(AUnitPath, '.dfm');
  if not FileExists(LPath) then Exit;
  var LLines: TArray<string> := TSourceFile.ReadAllLines(LPath);
  if (Length(LLines) = 0) or not TRegEx.IsMatch(LLines[0], '^\s*(object|inherited|inline)\s', RX_OPTS) then Exit;
  var LDfm: TRceDfm := TRceDfm.Create;
  { compiled once per form, not once per line: a 940 KB form made the rule cost 1.4 s on regex compiles alone (1.69 BUDGET2) }
  var LObjRx: TRegEx := TRegEx.Create(RX_OBJECT, RX_OPTS + [roCompiled]);
  var LPropRx: TRegEx := TRegEx.Create(RX_PROP, [roCompiled]);
  try
    var LStack: TList<Integer> := TList<Integer>.Create;
    try
      var I: Integer := 0;
      while I < Length(LLines) do
      begin
        var L: string := Trim(LLines[I]);
        Inc(I);
        var MO: TMatch := LObjRx.Match(L);
        if MO.Success then
        begin
          var LObj: TRceDfmObj := TRceDfmObj.Create;
          LObj.Name := MO.Groups[1].Value;
          LObj.Cls := MO.Groups[2].Value;
          LObj.Parent := -1;
          for var K: Integer := LStack.Count - 1 downto 0 do
            if LStack[K] >= 0 then
            begin
              LObj.Parent := LStack[K];
              Break;
            end;
          LDfm.Objs.Add(LObj);
          LStack.Add(LDfm.Objs.Count - 1);
        end
        else if SameText(L, 'item') then
          LStack.Add(-1)
        else if (L = 'end') or (L = 'end>') then
        begin
          if LStack.Count > 0 then LStack.Delete(LStack.Count - 1);
        end
        else
        begin
          var MP: TMatch := LPropRx.Match(L);
          if MP.Success then
          begin
            var LVal: string := Trim(MP.Groups[2].Value);
            var LKey: string := LowerCase(MP.Groups[1].Value);
            if (LStack.Count > 0) and (LStack.Last >= 0) then
              LDfm.Objs[LStack.Last].Props.AddOrSetValue(LKey, LVal);
            var LCloser: Char := #0;
            if (LVal <> '') and (LVal[1] = '(') then LCloser := ')'
            else if (LVal <> '') and (LVal[1] = '{') then LCloser := '}';
            var LLast: Char := #0;
            if LVal <> '' then LLast := LVal[Length(LVal)];
            // a multi-line value: a ( list or a { binary block runs to the line that ends with the closer;
            // a string continued with + runs while the line ends with +
            var LOpen: Boolean := ((LCloser <> #0) and (LLast <> LCloser)) or (LLast = '+');
            while LOpen and (I < Length(LLines)) do
            begin
              var LNextLine: string := Trim(LLines[I]);
              Inc(I);
              LLast := if LNextLine <> '' then LNextLine[Length(LNextLine)] else #0;
              LOpen := if LCloser <> #0 then LLast <> LCloser else LLast = '+';
            end;
          end;
        end;
      end;
    finally
      LStack.Free;
    end;
    Result := LDfm;
    LDfm := nil;
  finally
    LDfm.Free;
  end;
end;

end.
