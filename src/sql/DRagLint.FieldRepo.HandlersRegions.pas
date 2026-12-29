unit DRagLint.FieldRepo.HandlersRegions;

(* drag-lint 1.54 -- lane TT-HANDLERS: DLFR region text (design 2026-11-22-field-repository-v2-design.md section 9).

   A generated region is
     {$REGION 'DLFR <id> hash=<16 hex digits>'}
     ...content...
     {$ENDREGION 'DLFR <id>'}
   The hash is taken over the content, so a region whose content does not match its own header was edited by hand and
   is never written. Markers are found by a Pascal scanner, not by text search: a copy inside a comment or a string is
   not a marker. Anything the scanner is not sure of (a comment that never ends, regions that do not nest, a marker
   inside a conditional) makes the region unusable with a reason; nothing is guessed.

   A VOLATILE region (1.61 FR2-CALC, owner A3) carries the word volatile instead of a hash:
     {$REGION 'DLFR <Dataset>.OnCalcFields volatile'}
   DL owns it and rewrites it on every `repo gen-calc` run; edits inside are lost (the file backup keeps them).
   1.69 (owner 2026-12-15): the region of a generated grid event handler (`<Column>.<Event>`) is volatile too; `repo
   gen-events` and `repo write-grid` rewrite it.
   Exception: when the repository has no calculated field left for the dataset, the region is REPORTED (refused,
   exit 1) and left as it is, never emptied or deleted (CalcGenTests V11; REVFIX-161 wording).

   The numbered ORM regions carry no hash: RenumberRegions only renames their markers (DB-RAD n -> DLFR n).
   Units are 7-bit ASCII: a file with another byte is refused, never converted. *)

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when a generated unit cannot be read or written as 7-bit ASCII, or changed on disk meanwhile.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.EventSync.TEventSync.AddRegions (DRagLint.FieldRepo.EventSync.pas) ?, DRagLint.FieldRepo.HandlersRegions.LoadAsciiUnit (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.ReplaceDlfrContent (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.ReplaceFile (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.SaveAsciiUnit (DRagLint.FieldRepo.HandlersRegions.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.HandlersRegions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EDlfrError = class(Exception);

  /// <summary>One compiler directive of a source text.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.BlankRegions (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.FieldRepo.Handlers.HandlerHasRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HasConditional (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.IsHandWritten (DRagLint.FieldRepo.Handlers.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadCalc, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.HandlersRegions, DRagLint.FieldRepo.OrmAdopt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPasDirective = record
    /// <summary>1-based offset of the opening brace.</summary>
    Start: Integer;
    /// <summary>Length including the braces.</summary>
    Len: Integer;
    /// <summary>Text between the braces without the dollar sign.</summary>
    Text: string;
    /// <summary>Number of open conditionals before the directive.</summary>
    IfDepth: Integer;
    /// <summary>First word, upper case: REGION, IFDEF, ...</summary>
    /// <returns>The word; '' for a directive that starts with no letter.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Handlers.HandlerHasRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HasConditional (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.HandlersRegions.HoldsWholeConditionals (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.ReadRegions (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.RenumberRegions (DRagLint.FieldRepo.HandlersRegions.pas) (+5 more)</para>
    /// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.TStringHelper.GetChars, System.SysUtils.TStringHelper.GetLength, System.SysUtils.TStringHelper.Substring/2, System.SysUtils.TStringHelper.ToUpper/0</para>
    /// <para>Returns: Text.Substring(0, VLen).ToUpper</para>
    /// <para>Reads: Text</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.TStringHelper.GetChars"/>
    /// <seealso cref="System.SysUtils.TStringHelper.GetLength"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
    /// <seealso cref="System.SysUtils.TStringHelper.ToUpper"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Keyword: string;
    /// <summary>The region name of a REGION / ENDREGION directive.</summary>
    /// <returns>The text behind the keyword without its quotes; '' when there is none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.BlankRegions (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.FieldRepo.Handlers.HandlerHasRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.HandlersRegions.FindOrmRegion (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.InnerProblem (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.IsOldMarker (DRagLint.FieldRepo.HandlersRegions.pas) (+11 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.HandlersRegions.TPasDirective.Keyword, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.GetLength, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.Substring/2, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Reads: Text</para>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.Keyword"/>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <seealso cref="System.SysUtils.TStringHelper.GetLength"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RegionName: string;
    /// <summary>Offset right behind the closing brace.</summary>
    /// <returns>Start + Len.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.BlankRegions (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.FieldRepo.Handlers.HandlerHoldsCode (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HandNotes (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.IsInMethod (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.MaxLenSpot (DRagLint.FieldRepo.Handlers.pas) (+10 more)</para>
    /// <para>Returns: Start + Len</para>
    /// <para>Reads: Start, Len</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.Keyword"/>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.RegionName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Finish: Integer;
  end;

  /// <summary>Offsets First (inclusive) to Last (exclusive).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.Handlers.CanonicalCode (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.HandlersRegions.BodySpan (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.TPasScan.IsInside (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.TPasScanner.Blank (DRagLint.FieldRepo.HandlersRegions.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.HandlersRegions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPasSpan = record
    /// <summary>First offset, 1-based.</summary>
    First: Integer;
    /// <summary>Offset behind the last one.</summary>
    Last: Integer;
  end;

  /// <summary>What ScanPascal found.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.EventRegions.TFevUnit.MatchPos (DRagLint.FieldRepo.EventRegions.pas) ?, DRagLint.FieldRepo.Handlers.CodeProblem (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.Handlers.FindMethodSpot (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.Handlers.ReadSpot (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.HandlersRegions.TPasScanner.Run (DRagLint.FieldRepo.HandlersRegions.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EventRegions, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.HandlersRegions, DRagLint.FieldRepo.OrmAdopt, DRagLint.FieldRepo.OrmLegacyForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPasScan = record
    /// <summary>The text with comments, strings and directives blanked: same length, line ends kept.</summary>
    Code: string;
    /// <summary>Every directive in order.</summary>
    Directives: TArray<TPasDirective>;
    /// <summary>Comments, strings and directives in order.</summary>
    Spans: TArray<TPasSpan>;
    /// <summary>'' or why the text cannot be trusted (a comment without end).</summary>
    Problem: string;
    /// <summary>Strings that reach the end of their line without a closing quote.</summary>
    OpenStrings: Integer;
    /// <summary>True when text inserted at pPos would be inside a comment, string or directive.</summary>
    /// <param name="pPos">1-based offset; the insertion goes before it.</param>
    /// <returns>False at the first character of a span and behind its last.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Handlers.MaxLenSpot (DRagLint.FieldRepo.Handlers.pas)</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: Spans</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasScan.IfDepthAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsInside(pPos: Integer): Boolean;
    /// <summary>Number of conditionals open at an offset.</summary>
    /// <param name="pPos">1-based offset.</param>
    /// <returns>0 outside every $IF...</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EventRegions.TFevUnit.MatchPos (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.Handlers.BlockHolds (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.CollectConsts (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.InConditional (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.MaxLenSpot (DRagLint.FieldRepo.Handlers.pas) (+2 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.HandlersRegions.TPasDirective.Keyword, System.StrUtils.MatchStr</para>
    /// <para>Reads: Directives</para>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.Keyword"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasScan.IsInside"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IfDepthAt(pPos: Integer): Integer;
  end;

  /// <summary>One {$REGION} ... {$ENDREGION} pair.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Handlers.ApplyHandlerJob (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HasVolatileRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.ResultProblem (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.HandlersRegions.FindDlfrRegion (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.FindOrmRegion (DRagLint.FieldRepo.HandlersRegions.pas) (+47 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadCalc, DRagLint.FieldRepo.EventRegions, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.HandlersRegions, DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmUnitSet</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDlfrRegion = record
    /// <summary>The start marker.</summary>
    Start: TPasDirective;
    /// <summary>The end marker.</summary>
    Finish: TPasDirective;
    /// <summary>Region id; '' for a region that is not DLFR.</summary>
    Id: string;
    /// <summary>Hash of the header; '' = none.</summary>
    Hash: string;
    /// <summary>Content: whole lines between the marker lines.</summary>
    Body: TPasSpan;
    /// <summary>True when the start marker reads `DLFR &lt;id&gt; volatile` (1.61): no hash, DL rewrites it.</summary>
    Volatile: Boolean;
    /// <summary>The content text.</summary>
    /// <param name="pText">The text the region was found in.</param>
    /// <returns>The lines between the markers, line ends included.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EventRegions.TFevUnit.Apply.PutShared (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Contents (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Declarations (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.Handlers.EditMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.UpdateRegion (DRagLint.FieldRepo.Handlers.pas) (+6 more)</para>
    /// <para>Calls: Copy</para>
    /// <para>Returns: Copy(pText, Body.First, Body.Last - Body.First)</para>
    /// <para>Reads: Body</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Content(const pText: string): string;
  end;

  /// <summary>State of a region in a unit.</summary>
  /// <remarks>
  /// drsEdited = the content does not match the hash of the header; drsUnusable = the markers cannot be trusted.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Handlers.ApplyHandlerJob (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.EditHandler (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.FillNotes (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HandlerHoldsCode (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.ResultProblem (DRagLint.FieldRepo.Handlers.pas) (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDlfrRegionState = (drsAbsent, drsIntact, drsEdited, drsUnusable);

  /// <summary>Result of renumbering one unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.HandlersRegions.pas) ?, DRagLint.CLI.RepoHandlers.PlanRenumber (DRagLint.CLI.RepoHandlers.pas) ?, DRagLint.FieldRepo.HandlersRegions.RenumberRegions (DRagLint.FieldRepo.HandlersRegions.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoHandlers, DRagLint.FieldRepo.HandlersRegions</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDlfrRenumber = record
    /// <summary>The new text; the old one when nothing changes or the unit is refused.</summary>
    NewText: string;
    /// <summary>Renamed regions.</summary>
    Count: Integer;
    /// <summary>'' or why the unit was left unchanged.</summary>
    Refused: string;
    /// <summary>Regions named DB-RAD that are not numbered regions (left as they are).</summary>
    Notes: TArray<string>;
  end;

const
  /// <summary>Line end of generated text when the unit has none of its own.</summary>
  DLFR_CRLF = #13#10;

/// <summary>Splits source text into code, comments, strings and directives.</summary>
/// <param name="pText">Pascal source.</param>
/// <returns>The scan; conditionals are counted, not evaluated.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.BlankRegions (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.FieldRepo.DfmReadInherit.AncestorClassOf (DRagLint.FieldRepo.DfmReadInherit.pas), DRagLint.FieldRepo.DfmReadInherit.UsedUnitsOf (DRagLint.FieldRepo.DfmReadInherit.pas), DRagLint.FieldRepo.DfmReadLinks.ReadCodeLinks (DRagLint.FieldRepo.DfmReadLinks.pas), DRagLint.FieldRepo.DfmReadLinks.ReadFieldWrites (DRagLint.FieldRepo.DfmReadLinks.pas) (+31 more)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.TPasScanner.Create, DRagLint.FieldRepo.HandlersRegions.TPasScanner.Run</para>
/// <para>Returns: VScanner.Run</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasScanner.Create"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasScanner.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ScanPascal(const pText: string): TPasScan;

/// <summary>Finds a DLFR region by id and checks its content against the hash of its header.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pId">Region id, e.g. tblOrders.OnCalcFields (case-insensitive).</param>
/// <param name="pRegion">Receives the region when the result is drsIntact or drsEdited.</param>
/// <param name="pReason">Receives why a region is edited or unusable.</param>
/// <returns>The state. drsUnusable also for a text whose regions do not nest, whatever the id.</returns>
/// <remarks>
/// A volatile region (1.61) is drsEdited with pRegion.Volatile True and a reason that starts `volatile:`: every
/// writer of hashed regions keeps its hands off it; `repo gen-calc`, and for a grid event `repo gen-events` / `repo write-grid`
/// (DlfrRegionUsable), rewrite it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.BlankRegions (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Apply.PutShared (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Carry (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Contents (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Declarations (DRagLint.FieldRepo.EventRegions.pas) (+11 more)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.HandlersRegions.ContentHash, DRagLint.FieldRepo.HandlersRegions.MarkerProblem, DRagLint.FieldRepo.HandlersRegions.ReadRegions, DRagLint.FieldRepo.HandlersRegions.ScanPascal, DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content, System.StrUtils.EndsText, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
/// <para>Returns: drsUnusable; drsAbsent; drsIntact; drsEdited</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 31 lines (full implementation)</para>
/// <para>Mutates: pRegion (out), pReason (out)</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ContentHash"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.MarkerProblem"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ReadRegions"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ScanPascal"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindDlfrRegion(const pText, pId: string; out pRegion: TDlfrRegion; out pReason: string): TDlfrRegionState;

/// <summary>The ids of the DLFR regions of a text.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pPrefix">Only ids that start with it (case-insensitive).</param>
/// <param name="pReason">Receives why the regions cannot be read (they do not nest, an open string); '' = they can.</param>
/// <returns>The ids in the order of the text, one twice when the region is there twice.</returns>
function DlfrRegionIds(const pText, pPrefix: string; out pReason: string): TArray<string>;

/// <summary>Text of a new region.</summary>
/// <param name="pId">Region id; no blanks.</param>
/// <param name="pContent">Whole lines, already indented.</param>
/// <param name="pIndent">Blanks before the marker lines.</param>
/// <param name="pEol">Line end of the marker lines.</param>
/// <returns>The region with a line end behind the end marker.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventRegions.TFevUnit.Apply (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.EventRegions.TFevUnit.Apply.PutShared (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.Handlers.EditMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.InsertRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.NewCalcRegion (DRagLint.FieldRepo.Handlers.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.EndMarker, DRagLint.FieldRepo.HandlersRegions.StartMarker</para>
/// <para>Returns: pIndent + StartMarker(pId, pContent) + pEol + pContent + pIndent + EndMarker(pId) + pEol</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.EndMarker"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.StartMarker"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderDlfrRegion(const pId, pContent, pIndent, pEol: string): string;

/// <summary>Text of a new volatile region (1.61 FR2-CALC).</summary>
/// <param name="pId">Region id; no blanks.</param>
/// <param name="pContent">Whole lines, already indented.</param>
/// <param name="pIndent">Blanks before the marker lines.</param>
/// <param name="pEol">Line end of the marker lines.</param>
/// <returns>The start marker `DLFR pId volatile`, the content, the end marker `DLFR pId`, each line ending in
/// pEol.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.InsertRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.NewHandlerRegion (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.EndMarker, DRagLint.FieldRepo.HandlersRegions.VolatileStartMarker</para>
/// <para>Returns: pIndent + VolatileStartMarker(pId) + pEol + pContent + pIndent + EndMarker(pId) + pEol</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.EndMarker"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.VolatileStartMarker"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderVolatileRegion(const pId, pContent, pIndent, pEol: string): string;

/// <summary>Replaces the content of a region and makes its start marker volatile (1.61 FR2-CALC).</summary>
/// <param name="pText">The text FindDlfrRegion read.</param>
/// <param name="pRegion">A volatile region, or a hashed one that is converted to volatile.</param>
/// <param name="pContent">New content, whole lines.</param>
/// <returns>The text; every character outside the start marker and the content is kept, and nothing changes when the
/// region is volatile and holds pContent already.</returns>
/// <remarks>
/// Unlike ReplaceDlfrContent this never refuses an edited content: DL owns a volatile region.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.UpdateRegion (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content, DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish, DRagLint.FieldRepo.HandlersRegions.VolatileStartMarker</para>
/// <para>Returns: pText</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.VolatileStartMarker"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReplaceVolatileContent(const pText: string; const pRegion: TDlfrRegion; const pContent: string): string;

/// <summary>True when a region found by FindDlfrRegion may be rewritten by its own kind of writer.</summary>
/// <param name="pState">What FindDlfrRegion returned.</param>
/// <param name="pRegion">The region it returned.</param>
/// <param name="pVolatile">True for a volatile writer (repo gen-calc, gen-events, write-grid), False for the hashed one.</param>
/// <returns>Volatile writer: a volatile region with sound markers. Hashed writer: an intact hashed region.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.ApplyHandlerJob (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.FillNotes (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HandlerHoldsCode (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.HasVolatileRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.ResultProblem (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Returns: if pVolatile then (pState = drsEdited) and pRegion.Volatile</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DlfrRegionUsable(pState: TDlfrRegionState; const pRegion: TDlfrRegion; pVolatile: Boolean): Boolean;

/// <summary>How many lines of a region's old content its new content no longer holds (1.61 FR2-CALC).</summary>
/// <param name="pOld">Old content.</param>
/// <param name="pNew">New content.</param>
/// <returns>Non-blank old lines, compared without leading and trailing blanks, that no line of pNew matches one for
/// one: hand edits and the code of an older repository body alike.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.VolatileNote (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.OrmAdopt.DifferenceOf (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.Delete, System.Classes.TStringList.IndexOf, System.Classes.TStringList.SetCaseSensitive, System.SysUtils.Trim, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1</para>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStringList.Delete"/>
/// <seealso cref="System.Classes.TStringList.IndexOf"/>
/// <seealso cref="System.Classes.TStringList.SetCaseSensitive"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReplacedLineCount(const pOld, pNew: string): Integer;

/// <summary>Replaces the content of an intact region and renews its hash.</summary>
/// <param name="pText">The text FindDlfrRegion read.</param>
/// <param name="pRegion">A region it called drsIntact.</param>
/// <param name="pContent">New content, whole lines.</param>
/// <returns>The text; every character outside the start marker and the content is kept, and nothing changes
/// when the content is the same.</returns>
/// <exception cref="EDlfrError">The region is not intact in pText (the caller skipped the check).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.EditMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.UpdateRegion (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.HandlersRegions.ContentHash, DRagLint.FieldRepo.HandlersRegions.StartMarker, DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content, DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish, System.SysUtils.Exception.Create/1</para>
/// <para>Returns: pText</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ContentHash"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.StartMarker"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReplaceDlfrContent(const pText: string; const pRegion: TDlfrRegion; const pContent: string): string;

/// <summary>Reads the id of a numbered ORM region, in the old and the new spelling.</summary>
/// <param name="pName">Region name: DB-RAD 1A, DB-RADa 2, DLFR 1A, DLFR CL-KEY.</param>
/// <returns>The upper-case id of the ORM generator; '' for any other name, a hashed DLFR region included.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.HandlersRegions.FindOrmRegion (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.IsOldMarker (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.OrmPairProblem (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.ReadOrmRegions (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.RenumberProblem (DRagLint.FieldRepo.HandlersRegions.pas) (+5 more)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.Rx, System.SysUtils.Trim, System.SysUtils.TStringHelper.ToUpper/0</para>
/// <para>Returns: if VMatch.Success then VMatch.Groups[1].Value.ToUpper; ''</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.Rx"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToUpper"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRegionId(const pName: string): string;

/// <summary>Finds a numbered ORM region of a unit.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pOrmId">Id, e.g. 2.</param>
/// <param name="pRegion">Receives the first region of that id.</param>
/// <returns>False when there is none or the regions of the text cannot be trusted.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventRegions.TFevUnit.PlaceOf (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.Handlers.MaxLenSpot (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.HandlersRegions.OrmRegionId, DRagLint.FieldRepo.HandlersRegions.ReadRegions, DRagLint.FieldRepo.HandlersRegions.ScanPascal, DRagLint.FieldRepo.HandlersRegions.TPasDirective.RegionName, System.SysUtils.SameText/2</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pRegion (out)</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmRegionId"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ReadRegions"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ScanPascal"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TPasDirective.RegionName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindOrmRegion(const pText, pOrmId: string; out pRegion: TDlfrRegion): Boolean;

/// <summary>Reads the numbered ORM regions of a unit that is to be rewritten.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pKnown">Upper-case ids the caller generates.</param>
/// <param name="pRegions">Receives the regions whose id is in pKnown, in the order of the text, Id = the id; empty when
/// the unit is refused.</param>
/// <returns>'' or why the unit must not be rewritten: the text cannot be scanned (a comment or string left open); regions
/// that do not nest (an end without a start, a start without an end, whatever the id); a start and an end of different ids
/// when either id is in pKnown; a marker of a known region that shares its line with other code; a known region that holds
/// another DB-RAD or DLFR region (known or not) or a part of a conditional.</returns>
/// <remarks>
/// DLFR n (a bare ORM id) is the same region as DB-RAD n; every other DLFR region is hand code here. A region named
/// DB-RAD or DLFR n whose id is not in pKnown (DB-RAD 99, DB-RAD notes) is hand code too: it is not returned, so the caller
/// keeps it byte for byte, and it never refuses the unit by itself (1.55, owner ruling 2026-11-26; 1.53.1-1.54 refused it,
/// TableTools emptied it).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.OldRoutinesNote (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TrustedRegions (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmUnitSet.DeclaredFields (DRagLint.FieldRepo.OrmUnitSet.pas), DRagLint.FieldRepo.OrmUnitSet.TOrmHandCodeScan.HandText (DRagLint.FieldRepo.OrmUnitSet.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.HoldsWholeConditionals, DRagLint.FieldRepo.HandlersRegions.InnerProblem, DRagLint.FieldRepo.HandlersRegions.OrmNameHash, DRagLint.FieldRepo.HandlersRegions.OrmPairProblem, DRagLint.FieldRepo.HandlersRegions.OrmRegionId, DRagLint.FieldRepo.HandlersRegions.ReadRegions, DRagLint.FieldRepo.HandlersRegions.ScanPascal, DRagLint.FieldRepo.HandlersRegions.TPasDirective.RegionName, System.StrUtils.MatchText</para>
/// <para>Returns: OrmPairProblem(pText, VRegion, pKnown); InnerProblem(VRegion, VAll); 'the region holds a part of a conditional: ' + VRegion.Start.RegionName</para>
/// <para>Mutates: pRegions (out)</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.HoldsWholeConditionals"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.InnerProblem"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmNameHash"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmPairProblem"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmRegionId"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadOrmRegions(const pText: string; const pKnown: TArray<string>; out pRegions: TArray<TDlfrRegion>): string;

/// <summary>The hash a numbered ORM region carries: of its body with ALL whitespace removed (spaces, tabs, line breaks).</summary>
/// <param name="pContent">The body.</param>
/// <returns>16 lower-case hex digits; two bodies that differ only in whitespace give the same one.</returns>
/// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.Create</exception>
/// <remarks>
/// 1.55 R-155-ORMWS (owner 2026-11-26): any YADF or hand formatting keeps the hash valid. Handler (DLFR) regions
/// keep their own, whitespace-sensitive hash.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.HandlersRegions.OrmRegionEdited (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.HandlersRegions.OrmStartMarker (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.ParamArray.FindPlace (DRagLint.FieldRepo.ParamArray.pas)</para>
/// <para>Calls: System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Substring/2, System.SysUtils.TStringHelper.ToLower/0</para>
/// <para>Returns: THashSHA2.GetHashString(VBuilder.ToString).Substring(0, HASH_LEN).ToLower</para>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmContentHash(const pContent: string): string;

/// <summary>The start marker of a numbered ORM region with the hash of its body.</summary>
/// <param name="pName">The region name as the unit spells it (DB-RAD 4, DB-RADa 4, DLFR 4), an old hash or none.</param>
/// <param name="pContent">The body: whole lines.</param>
/// <returns>{$REGION '&lt;name&gt; hash=&lt;16 hex&gt;'}: the spelling of pName kept, its old hash replaced.</returns>
/// <remarks>
/// 1.55 UPDORM (owner Q2 = A, 2026-11-26): every numbered region carries the hash of what was generated into
/// it, so a later update-orm can tell a hand-edited body.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmGen.StampOrmRegions (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.OrmContentHash, DRagLint.FieldRepo.HandlersRegions.Rx, System.SysUtils.Format/2, System.SysUtils.Trim</para>
/// <para>Returns: Format('{$REGION ''%s hash=%s''}', [Rx(PAT_ORM_HASH).Replace(Trim(pName), ''), OrmContentHash(pContent)])</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmContentHash"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.Rx"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmStartMarker(const pName, pContent: string): string;

/// <summary>True when a numbered ORM region carries a hash and its body no longer matches it.</summary>
/// <param name="pText">The text ReadOrmRegions read.</param>
/// <param name="pRegion">One of the regions it returned.</param>
/// <returns>False for a region without a hash (a legacy marker: treated as unchanged) and for an intact one.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.OrmContentHash, DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content</para>
/// <para>Returns: (pRegion.Hash &lt;&gt; '') and (pRegion.Hash &lt;&gt; OrmContentHash(pRegion.Content(pText)))</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmContentHash"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.TDlfrRegion.Content"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRegionEdited(const pText: string; const pRegion: TDlfrRegion): Boolean;

/// <summary>Renames the numbered markers of a whole unit: DB-RAD n becomes DLFR n.</summary>
/// <param name="pText">Unit text.</param>
/// <returns>The new text. The unit is refused as a whole when a marker has no partner of the same id, the regions do
/// not nest, or an id exists in both spellings.</returns>
/// <remarks>
/// Only the word DB-RAD inside real markers changes; a second run changes nothing.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.PlanRenumber (DRagLint.CLI.RepoHandlers.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.HandlersRegions.IsDbRad, DRagLint.FieldRepo.HandlersRegions.OrmRegionId, DRagLint.FieldRepo.HandlersRegions.ReadRegions, DRagLint.FieldRepo.HandlersRegions.RenameMarker, DRagLint.FieldRepo.HandlersRegions.RenumberProblem, DRagLint.FieldRepo.HandlersRegions.ScanPascal, DRagLint.FieldRepo.HandlersRegions.TPasDirective.Keyword, DRagLint.FieldRepo.HandlersRegions.TPasDirective.RegionName, System.Classes.TStringList.Create/0, System.StrUtils.MatchStr</para>
/// <para>Returns: Default(TDlfrRenumber)</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.IsDbRad"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.OrmRegionId"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ReadRegions"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.RenameMarker"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.RenumberProblem"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenumberRegions(const pText: string): TDlfrRenumber;

/// <summary>The line end a text uses.</summary>
/// <param name="pText">Any text.</param>
/// <returns>LF when its first line ends with LF only, else CRLF.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventRegions.TFevUnit.Create (DRagLint.FieldRepo.EventRegions.pas), DRagLint.FieldRepo.Handlers.EditMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.InsertRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.MaxLenContent (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.UpdateRegion (DRagLint.FieldRepo.Handlers.pas) (+1 more)</para>
/// <para>Calls: Pos</para>
/// <para>Returns: if (VPos = 1) or ((VPos &gt; 1) and (pText[VPos - 1] &lt;&gt; CR)) then LF</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EolOf(const pText: string): string;

/// <summary>Position of the first byte above 127.</summary>
/// <param name="pBytes">File bytes.</param>
/// <returns>0-based index; -1 when all are ASCII.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.HandlersRegions.LoadAsciiUnit (DRagLint.FieldRepo.HandlersRegions.pas)</para>
/// <para>Returns: -1; VI</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FirstNonAscii(const pBytes: TBytes): Integer;

/// <summary>True when a text is 7-bit ASCII.</summary>
/// <param name="pText">Any text.</param>
/// <returns>False for one character above 127.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.ApplyHandlerJob (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.ApplyMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.CodeProblem (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.HandlersRegions.SaveAsciiUnit (DRagLint.FieldRepo.HandlersRegions.pas), DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas) (+6 more)</para>
/// <para>Returns: True; False</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsAsciiText(const pText: string): Boolean;

/// <summary>Reads a unit as ASCII.</summary>
/// <param name="pFile">Path.</param>
/// <returns>The text, every byte one character.</returns>
/// <exception cref="EDlfrError">The file does not exist or holds a byte above 127 (a BOM included).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.PlanRenumber (DRagLint.CLI.RepoHandlers.pas), DRagLint.FieldRepo.Handlers.PlanMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.Create (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.HandlersRegions.SaveAsciiUnit (DRagLint.FieldRepo.HandlersRegions.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.FieldRepo.HandlersRegions.FirstNonAscii, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExtractFileName, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetString/1</para>
/// <para>Returns: TEncoding.ASCII.GetString(VBytes)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.FirstNonAscii"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadAsciiUnit(const pFile: string): string;

/// <summary>Writes a changed unit.</summary>
/// <param name="pFile">Path.</param>
/// <param name="pOldText">What LoadAsciiUnit read.</param>
/// <param name="pNewText">New text. Equal to pOldText: the file is not touched.</param>
/// <returns>True when the file was written.</returns>
/// <exception cref="EDlfrError">The new text is not ASCII, the file is not what was read, or it cannot be written.</exception>
/// <remarks>
/// Written beside the file first and then moved over it, so a failed write leaves the unit as it was and no
/// temporary file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.RunPlans (DRagLint.CLI.RepoHandlers.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.HandlersRegions.IsAsciiText, DRagLint.FieldRepo.HandlersRegions.LoadAsciiUnit, DRagLint.FieldRepo.HandlersRegions.ReplaceFile, System.SysUtils.Exception.Create/1</para>
/// <para>Returns: pOldText &lt;&gt; pNewText</para>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.IsAsciiText"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.LoadAsciiUnit"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.ReplaceFile"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SaveAsciiUnit(const pFile, pOldText, pNewText: string): Boolean;

implementation

uses
  DRagLint.Core.Encoding,
  Winapi.Windows,
  System.Classes,
  System.StrUtils,
  System.Hash,
  System.Character,
  System.IOUtils,
  System.RegularExpressions;

const
  LF = #10;
  CR = #13;
  QUOTE = '''';
  KW_REGION = 'REGION';
  KW_ENDREGION = 'ENDREGION';
  NAME_DLFR = 'DLFR';
  NAME_DBRAD = 'DB-RAD';
  HASH_LEN = 16;
  MAX_ASCII = 127;
  BRACE_OPEN_LEN = 1;
  PAREN_OPEN_LEN = 2;
  TRIPLE_QUOTE = 3;
  TEMP_EXT = '.dlfr-tmp';
  IF_KEYWORDS: array[0..4] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT', 'IFNOPT');
  END_KEYWORDS: array[0..1] of string = ('ENDIF', 'IFEND');
  ELSE_KEYWORDS: array[0..1] of string = ('ELSE', 'ELSEIF');
  PAT_DLFR_NAME = '^DLFR\s+(\S+)(?:\s+hash=([0-9a-f]{16}))?\s*$';
  PAT_ANY_DLFR = '^DLFR\s+(\S+)';
  PAT_VOLATILE_NAME = '^DLFR\s+\S+\s+volatile\s*$';
  WORD_VOLATILE = 'volatile';
  VOLATILE_REASON = 'volatile: repo %s owns this region and rewrites it';
  CALC_EVENT = '.OnCalcFields';
  CALC_WRITER = 'gen-calc';
  GRID_WRITER = 'gen-events / write-grid';
  PAT_ORM_NAME = '^(?:DB-RADa?|DLFR)\s+(\d+[A-Z]?|CL-[A-Z]+)(?:\s+hash=[0-9a-f]{16})?$';
  PAT_ORM_HASH = '\s+hash=([0-9a-f]{16})$';
  PAT_DBRAD_WORD = 'DB-RADa?';
  PAT_DBRAD_NAME = '^DB-RADa?\s+\S';
  MAXLEN_ID = '2A'; // the one DLFR id that looks like an ORM id but is a hashed region of its own

type
  { One pass over the text; every Read... leaves FPos behind what it read. }
  TPasScanner = class
  strict private
    FText: string;
    FCode: TArray<Char>;
    FPos: Integer;
    FIfDepth: Integer;
    FScan: TPasScan;
    function At(pPos: Integer): Char;
    procedure Blank(pFirst, pLast: Integer);
    procedure ReadLineComment;
    procedure ReadBraced(pOpenLen: Integer; const pClose: string);
    procedure AddDirective(pFirst, pOpenLen, pCloseLen: Integer);
    procedure ReadString;
    function QuotesAt(pPos: Integer): Integer;
    function LineBlankFrom(pPos: Integer): Boolean;
    function ReadBlockString(pQuotes: Integer): Boolean;
    procedure ReadPlainString;
  public
    constructor Create(const pText: string);
    function Run: TPasScan;
  end;

{ TPasDirective }

function TPasDirective.Keyword: string;
var
  VLen: Integer;
begin
  VLen := 0;
  while (VLen < Text.Length) and CharInSet(Text.Chars[VLen], ['A'..'Z', 'a'..'z']) do
    Inc(VLen);
  Result := Text.Substring(0, VLen).ToUpper;
end;

function TPasDirective.RegionName: string;
begin
  Result := Text.Substring(Keyword.Length).Trim;
  if Result.StartsWith(QUOTE) then
    Result := Result.Substring(1);
  if Result.EndsWith(QUOTE) then
    Result := Result.Substring(0, Result.Length - 1);
  Result := Result.Trim;
end;

function TPasDirective.Finish: Integer;
begin
  Result := Start + Len;
end;

{ TPasScan }

function TPasScan.IsInside(pPos: Integer): Boolean;
var
  VSpan: TPasSpan;
begin
  Result := False;
  for VSpan in Spans do
    if (VSpan.First < pPos) and (pPos < VSpan.Last) then
      Exit(True);
end;

function TPasScan.IfDepthAt(pPos: Integer): Integer;
var
  VDirective: TPasDirective;
begin
  Result := 0;
  for VDirective in Directives do
    if VDirective.Start >= pPos then
      Break
    else if MatchStr(VDirective.Keyword, IF_KEYWORDS) then
      Inc(Result)
    else if MatchStr(VDirective.Keyword, END_KEYWORDS) and (Result > 0) then
      Dec(Result);
end;

{ TDlfrRegion }

function TDlfrRegion.Content(const pText: string): string;
begin
  Result := Copy(pText, Body.First, Body.Last - Body.First);
end;

{ TPasScanner }

constructor TPasScanner.Create(const pText: string);
begin
  inherited Create;
  FText := pText;
  FCode := pText.ToCharArray;
  FPos := 1;
end;

function TPasScanner.At(pPos: Integer): Char;
begin
  Result := if pPos <= Length(FText) then FText[pPos] else #0;
end;

{ Marks pFirst .. pLast (exclusive) as no code. }
procedure TPasScanner.Blank(pFirst, pLast: Integer);
var
  VI: Integer;
  VSpan: TPasSpan;
begin
  VSpan.First := pFirst;
  VSpan.Last := pLast;
  FScan.Spans := FScan.Spans + [VSpan];
  for VI := pFirst to pLast - 1 do
    if not CharInSet(FText[VI], [CR, LF]) then
      FCode[VI - 1] := ' ';
end;

procedure TPasScanner.ReadLineComment;
var
  VFirst: Integer;
begin
  VFirst := FPos;
  while (FPos <= Length(FText)) and not CharInSet(FText[FPos], [CR, LF]) do
    Inc(FPos);
  Blank(VFirst, FPos);
end;

procedure TPasScanner.AddDirective(pFirst, pOpenLen, pCloseLen: Integer);
var
  VDirective: TPasDirective;
  VKeyword: string;
begin
  VDirective.Start := pFirst;
  VDirective.Len := FPos - pFirst;
  VDirective.Text := Copy(FText, pFirst + pOpenLen + 1, VDirective.Len - pOpenLen - pCloseLen - 1);
  VDirective.IfDepth := FIfDepth;
  FScan.Directives := FScan.Directives + [VDirective];
  VKeyword := VDirective.Keyword;
  if MatchStr(VKeyword, IF_KEYWORDS) then
    Inc(FIfDepth)
  else if MatchStr(VKeyword, END_KEYWORDS) and (FIfDepth > 0) then
    Dec(FIfDepth);
end;

procedure TPasScanner.ReadBraced(pOpenLen: Integer; const pClose: string);
var
  VFirst, VClose: Integer;
begin
  VFirst := FPos;
  VClose := Pos(pClose, FText, FPos + pOpenLen);
  if VClose = 0 then
  begin
    FScan.Problem := Format('the comment at offset %d has no end', [VFirst]);
    FPos := Length(FText) + 1;
  end
  else
  begin
    FPos := VClose + Length(pClose);
    if At(VFirst + pOpenLen) = '$' then
      AddDirective(VFirst, pOpenLen, Length(pClose));
  end;
  Blank(VFirst, FPos);
end;

function TPasScanner.QuotesAt(pPos: Integer): Integer;
begin
  Result := 0;
  while At(pPos + Result) = QUOTE do
    Inc(Result);
end;

function TPasScanner.LineBlankFrom(pPos: Integer): Boolean;
begin
  while CharInSet(At(pPos), [' ', #9]) do
    Inc(pPos);
  Result := CharInSet(At(pPos), [CR, LF, #0]);
end;

{ A string over several lines: it ends at the first line that starts with the same run of quotes. }
function TPasScanner.ReadBlockString(pQuotes: Integer): Boolean;
var
  VPos, VFirst: Integer;
begin
  VFirst := FPos;
  VPos := FPos + pQuotes;
  Result := False;
  while not Result do
  begin
    VPos := Pos(LF, FText, VPos);
    if VPos = 0 then
      Exit;
    Inc(VPos);
    while CharInSet(At(VPos), [' ', #9]) do
      Inc(VPos);
    Result := QuotesAt(VPos) = pQuotes;
  end;
  FPos := VPos + pQuotes;
  Blank(VFirst, FPos);
end;

procedure TPasScanner.ReadPlainString;
var
  VFirst: Integer;
begin
  VFirst := FPos;
  Inc(FPos);
  while not CharInSet(At(FPos), [CR, LF, #0]) do
  begin
    if (At(FPos) = QUOTE) and (At(FPos + 1) <> QUOTE) then
    begin
      Inc(FPos);
      Blank(VFirst, FPos);
      Exit;
    end;
    Inc(FPos, if At(FPos) = QUOTE then 2 else 1);
  end;
  Inc(FScan.OpenStrings);
  Blank(VFirst, FPos);
end;

procedure TPasScanner.ReadString;
var
  VQuotes: Integer;
begin
  VQuotes := QuotesAt(FPos);
  if (VQuotes >= TRIPLE_QUOTE) and Odd(VQuotes) and LineBlankFrom(FPos + VQuotes) and ReadBlockString(VQuotes) then
    Exit;
  ReadPlainString;
end;

function TPasScanner.Run: TPasScan;
begin
  FScan := Default(TPasScan);
  while FPos <= Length(FText) do
    if FText[FPos] = QUOTE then
      ReadString
    else if FText[FPos] = '{' then
      ReadBraced(BRACE_OPEN_LEN, '}')
    else if (FText[FPos] = '(') and (At(FPos + 1) = '*') then
      ReadBraced(PAREN_OPEN_LEN, '*)')
    else if (FText[FPos] = '/') and (At(FPos + 1) = '/') then
      ReadLineComment
    else
      Inc(FPos);
  SetString(FScan.Code, PChar(FCode), Length(FCode));
  Result := FScan;
end;

function ScanPascal(const pText: string): TPasScan;
var
  VScanner: TPasScanner;
begin
  VScanner := TPasScanner.Create(pText);
  try
    Result := VScanner.Run;
  finally
    VScanner.Free;
  end;
end;

{ ---- regions ---- }

function Rx(const pPattern: string): TRegEx;
begin
  Result := TRegEx.Create(pPattern, [roIgnoreCase]);
end;

function ContentHash(const pContent: string): string;
begin
  Result := THashSHA2.GetHashString(pContent.Replace(DLFR_CRLF, LF)).Substring(0, HASH_LEN).ToLower;
end;

function StartMarker(const pId, pContent: string): string;
begin
  Result := Format('{$REGION ''%s %s hash=%s''}', [NAME_DLFR, pId, ContentHash(pContent)]);
end;

function EndMarker(const pId: string): string;
begin
  Result := Format('{$ENDREGION ''%s %s''}', [NAME_DLFR, pId]);
end;

{ Whole lines between the two marker lines. A marker that shares its line with something else gives an empty span with
  Last < First. }
function BodySpan(const pText: string; const pStart, pFinish: TPasDirective): TPasSpan;
var
  VPos: Integer;
begin
  Result.First := pFinish.Start + 1;
  Result.Last := pFinish.Start;
  VPos := Pos(LF, pText, pStart.Finish);
  if (VPos = 0) or (VPos > pFinish.Start) or (Trim(Copy(pText, pStart.Finish, VPos - pStart.Finish)) <> '') then
    Exit;
  Result.First := VPos + 1;
  VPos := pFinish.Start;
  while (VPos > 1) and (pText[VPos - 1] <> LF) do
    Dec(VPos);
  if Trim(Copy(pText, VPos, pFinish.Start - VPos)) = '' then
    Result.Last := VPos
  else
    Result.First := Result.Last + 1;
end;

{ Every region of a text; False with a reason when they do not nest or the text cannot be scanned. }
function ReadRegions(const pText: string; const pScan: TPasScan; out pRegions: TArray<TDlfrRegion>; out pReason: string): Boolean;
var
  VDirective: TPasDirective;
  VOpen: TArray<TPasDirective>;
  VRegion: TDlfrRegion;
  VMatch: TMatch;
begin
  pRegions := nil;
  VOpen := nil;
  pReason := pScan.Problem;
  if (pReason = '') and (pScan.OpenStrings > 0) then
    pReason := 'a string has no closing quote';
  for VDirective in pScan.Directives do
    if pReason <> '' then
      Break
    else if VDirective.Keyword = KW_REGION then
      VOpen := VOpen + [VDirective]
    else if VDirective.Keyword <> KW_ENDREGION then
      Continue
    else if Length(VOpen) = 0 then
      pReason := 'an end marker without a region: ' + VDirective.RegionName
    else
    begin
      VRegion := Default(TDlfrRegion);
      VRegion.Start := VOpen[High(VOpen)];
      VRegion.Finish := VDirective;
      VRegion.Body := BodySpan(pText, VRegion.Start, VDirective);
      VMatch := Rx(PAT_DLFR_NAME).Match(VRegion.Start.RegionName);
      if VMatch.Success and (VMatch.Groups.Count > 2) then
        VRegion.Hash := VMatch.Groups[2].Value.ToLower;
      VRegion.Volatile := Rx(PAT_VOLATILE_NAME).IsMatch(VRegion.Start.RegionName);
      VMatch := Rx(PAT_ANY_DLFR).Match(VRegion.Start.RegionName);
      if VMatch.Success then
        VRegion.Id := VMatch.Groups[1].Value;
      pRegions := pRegions + [VRegion];
      SetLength(VOpen, Length(VOpen) - 1);
    end;
  if (pReason = '') and (Length(VOpen) > 0) then
    pReason := 'a region without an end marker: ' + VOpen[High(VOpen)].RegionName;
  Result := pReason = '';
end;

function MarkerProblem(const pRegion: TDlfrRegion): string;
begin
  Result := '';
  if (pRegion.Finish.RegionName <> '') and not SameText(pRegion.Finish.RegionName, NAME_DLFR + ' ' + pRegion.Id) then
    Result := 'the end marker names another region: ' + pRegion.Finish.RegionName
  else if (pRegion.Start.IfDepth > 0) or (pRegion.Finish.IfDepth > 0) then
    Result := 'the region is inside a conditional'
  else if pRegion.Body.Last < pRegion.Body.First then
    Result := 'a marker is not alone on its line';
end;

function FindDlfrRegion(const pText, pId: string; out pRegion: TDlfrRegion; out pReason: string): TDlfrRegionState;
var
  VRegions: TArray<TDlfrRegion>;
  VRegion: TDlfrRegion;
  VFound: Integer;
begin
  Result := drsUnusable;
  pRegion := Default(TDlfrRegion);
  if not ReadRegions(pText, ScanPascal(pText), VRegions, pReason) then
    Exit;
  VFound := 0;
  for VRegion in VRegions do
    if SameText(VRegion.Id, pId) then
    begin
      Inc(VFound);
      pRegion := VRegion;
    end;
  if VFound = 0 then
    Exit(drsAbsent);
  pReason := if VFound > 1 then 'the region is in the unit more than once' else MarkerProblem(pRegion);
  if pReason <> '' then
    Exit;
  Result := drsIntact;
  if pRegion.Volatile then
    pReason := Format(VOLATILE_REASON, [if EndsText(CALC_EVENT, pRegion.Id) then CALC_WRITER else GRID_WRITER])
  else if pRegion.Hash = '' then
    pReason := 'hand-edited: the region header has no hash'
  else if pRegion.Hash <> ContentHash(pRegion.Content(pText)) then
    pReason := 'hand-edited: the content does not match the hash of the region header';
  if pReason <> '' then
    Result := drsEdited;
end;

function DlfrRegionIds(const pText, pPrefix: string; out pReason: string): TArray<string>;
var
  VRegions: TArray<TDlfrRegion>;
  VRegion: TDlfrRegion;
begin
  Result := nil;
  if ReadRegions(pText, ScanPascal(pText), VRegions, pReason) then
    for VRegion in VRegions do
      if (VRegion.Id <> '') and StartsText(pPrefix, VRegion.Id) then
        Result := Result + [VRegion.Id];
end;

function RenderDlfrRegion(const pId, pContent, pIndent, pEol: string): string;
begin
  Result := pIndent + StartMarker(pId, pContent) + pEol + pContent + pIndent + EndMarker(pId) + pEol;
end;

function ReplaceDlfrContent(const pText: string; const pRegion: TDlfrRegion; const pContent: string): string;
var
  VOld: string;
begin
  VOld := pRegion.Content(pText);
  if (pRegion.Hash = '') or (pRegion.Hash <> ContentHash(VOld)) then
    raise EDlfrError.Create('region ' + pRegion.Id + ' is hand-edited and must not be replaced');
  if VOld = pContent then
    Exit(pText);
  Result := Copy(pText, 1, pRegion.Start.Start - 1) + StartMarker(pRegion.Id, pContent) +
    Copy(pText, pRegion.Start.Finish, pRegion.Body.First - pRegion.Start.Finish) + pContent + Copy(pText, pRegion.Body.Last);
end;

{ ---- volatile regions (1.61 FR2-CALC) ---- }

function VolatileStartMarker(const pId: string): string;
begin
  Result := Format('{$REGION ''%s %s %s''}', [NAME_DLFR, pId, WORD_VOLATILE]);
end;

function RenderVolatileRegion(const pId, pContent, pIndent, pEol: string): string;
begin
  Result := pIndent + VolatileStartMarker(pId) + pEol + pContent + pIndent + EndMarker(pId) + pEol;
end;

function ReplaceVolatileContent(const pText: string; const pRegion: TDlfrRegion; const pContent: string): string;
begin
  if pRegion.Volatile and (pRegion.Content(pText) = pContent) then
    Exit(pText);
  Result := Copy(pText, 1, pRegion.Start.Start - 1) + VolatileStartMarker(pRegion.Id) +
    Copy(pText, pRegion.Start.Finish, pRegion.Body.First - pRegion.Start.Finish) + pContent + Copy(pText, pRegion.Body.Last);
end;

function DlfrRegionUsable(pState: TDlfrRegionState; const pRegion: TDlfrRegion; pVolatile: Boolean): Boolean;
begin
  Result := if pVolatile then (pState = drsEdited) and pRegion.Volatile else pState = drsIntact;
end;

function ReplacedLineCount(const pOld, pNew: string): Integer;
var
  VLeft: TStringList;
  VLine: string;
  VIndex: Integer;
begin
  Result := 0;
  VLeft := TStringList.Create;
  try
    VLeft.CaseSensitive := True;
    for VLine in pNew.Replace(CR, '').Split([LF]) do
      VLeft.Add(Trim(VLine));
    for VLine in pOld.Replace(CR, '').Split([LF]) do
      if Trim(VLine) <> '' then
      begin
        VIndex := VLeft.IndexOf(Trim(VLine));
        if VIndex < 0 then
          Inc(Result)
        else
          VLeft.Delete(VIndex);
      end;
  finally
    VLeft.Free;
  end;
end;

{ ---- numbered ORM regions ---- }

function OrmRegionId(const pName: string): string;
var
  VMatch: TMatch;
begin
  VMatch := Rx(PAT_ORM_NAME).Match(Trim(pName));
  Result := if VMatch.Success then VMatch.Groups[1].Value.ToUpper else '';
  if Result = MAXLEN_ID then
    Result := '';
end;

function FindOrmRegion(const pText, pOrmId: string; out pRegion: TDlfrRegion): Boolean;
var
  VRegions: TArray<TDlfrRegion>;
  VRegion: TDlfrRegion;
  VReason: string;
begin
  pRegion := Default(TDlfrRegion);
  if ReadRegions(pText, ScanPascal(pText), VRegions, VReason) then
    for VRegion in VRegions do
      if SameText(OrmRegionId(VRegion.Start.RegionName), pOrmId) then
      begin
        pRegion := VRegion;
        Exit(True);
      end;
  Result := False;
end;

{ '' or why the pair of one region cannot be trusted. Only a pair with a KNOWN id at either end is checked: a pair
  that names no ORM region, or only ids the caller does not generate, is hand code (1.55 UPDORM, owner 2026-11-26). }
function OrmPairProblem(const pText: string; const pRegion: TDlfrRegion; const pKnown: TArray<string>): string;
var
  VStart, VFinish, VId, VFinishId: string;
  VFirst: Integer;
begin
  VStart := pRegion.Start.RegionName;
  VFinish := pRegion.Finish.RegionName;
  VId := OrmRegionId(VStart);
  VFinishId := OrmRegionId(VFinish);
  VFirst := pRegion.Start.Start;
  while (VFirst > 1) and (pText[VFirst - 1] <> LF) do
    Dec(VFirst);
  if not MatchText(VId, pKnown) and not MatchText(VFinishId, pKnown) then
    Result := ''
  else if VFinishId <> VId then
    Result := Format('the end marker of "%s" is "%s"', [VStart, VFinish])
  else if (pRegion.Body.Last < pRegion.Body.First) or (Trim(Copy(pText, VFirst, pRegion.Start.Start - VFirst)) <> '') then
    Result := 'a marker is not alone on its line: ' + VStart
  else
    Result := '';
end;

{ True when every conditional that starts in the region ends in it and no other one does. }
function HoldsWholeConditionals(const pRegion: TDlfrRegion; const pScan: TPasScan): Boolean;
var
  VDirective: TPasDirective;
  VDepth: Integer;
begin
  VDepth := 0;
  Result := True;
  for VDirective in pScan.Directives do
    if (VDirective.Start > pRegion.Start.Start) and (VDirective.Start < pRegion.Finish.Start) then
    begin
      if MatchStr(VDirective.Keyword, IF_KEYWORDS) then
        Inc(VDepth)
      else if MatchStr(VDirective.Keyword, END_KEYWORDS) then
        Dec(VDepth);
      Result := Result and (VDepth >= 0) and ((VDepth > 0) or not MatchStr(VDirective.Keyword, ELSE_KEYWORDS));
    end;
  Result := Result and (VDepth = 0);
end;

{ The hash a numbered region name carries; '' = none. }
function OrmNameHash(const pName: string): string;
var
  VMatch: TMatch;
begin
  VMatch := Rx(PAT_ORM_HASH).Match(Trim(pName));
  Result := if VMatch.Success then VMatch.Groups[1].Value.ToLower else '';
end;

function OrmContentHash(const pContent: string): string;
var
  VBuilder: TStringBuilder;
  VChar: Char;
begin
  VBuilder := TStringBuilder.Create(Length(pContent));
  try
    for VChar in pContent do
      if not VChar.IsWhiteSpace then
        VBuilder.Append(VChar);
    Result := THashSHA2.GetHashString(VBuilder.ToString).Substring(0, HASH_LEN).ToLower;
  finally
    VBuilder.Free;
  end;
end;

function OrmStartMarker(const pName, pContent: string): string;
begin
  Result := Format('{$REGION ''%s hash=%s''}', [Rx(PAT_ORM_HASH).Replace(Trim(pName), ''), OrmContentHash(pContent)]);
end;

function OrmRegionEdited(const pText: string; const pRegion: TDlfrRegion): Boolean;
begin
  Result := (pRegion.Hash <> '') and (pRegion.Hash <> OrmContentHash(pRegion.Content(pText)));
end;

{ '' or the generated region inside pRegion. }
function InnerProblem(const pRegion: TDlfrRegion; const pAll: TArray<TDlfrRegion>): string;
var
  VInner: TDlfrRegion;
begin
  Result := '';
  for VInner in pAll do
    if (VInner.Start.Start > pRegion.Start.Start) and (VInner.Start.Start < pRegion.Finish.Start)
      and ((VInner.Id <> '') or Rx(PAT_DBRAD_NAME).IsMatch(VInner.Start.RegionName)) then
      Result := Format('the region %s holds the region %s', [pRegion.Start.RegionName, VInner.Start.RegionName]);
end;

function ReadOrmRegions(const pText: string; const pKnown: TArray<string>; out pRegions: TArray<TDlfrRegion>): string;
var
  VAll: TArray<TDlfrRegion>;
  VRegion: TDlfrRegion;
  VScan: TPasScan;
begin
  pRegions := nil;
  VScan := ScanPascal(pText);
  if not ReadRegions(pText, VScan, VAll, Result) then
    Exit;
  for VRegion in VAll do
  begin
    Result := OrmPairProblem(pText, VRegion, pKnown);
    if (Result = '') and MatchText(OrmRegionId(VRegion.Start.RegionName), pKnown) then
    begin
      Result := InnerProblem(VRegion, VAll);
      if (Result = '') and not HoldsWholeConditionals(VRegion, VScan) then
        Result := 'the region holds a part of a conditional: ' + VRegion.Start.RegionName;
      pRegions := pRegions + [VRegion];
      pRegions[High(pRegions)].Id := OrmRegionId(VRegion.Start.RegionName);
      pRegions[High(pRegions)].Hash := OrmNameHash(VRegion.Start.RegionName);
    end;
    if Result <> '' then
    begin
      pRegions := nil;
      Exit;
    end;
  end;
end;

function IsDbRad(const pName: string): Boolean;
begin
  Result := StartsText(NAME_DBRAD, pName);
end;

{ The marker with DB-RAD renamed. }
function RenameMarker(const pText: string; const pDirective: TPasDirective): string;
begin
  Result := Copy(pText, 1, pDirective.Start - 1) +
    Rx(PAT_DBRAD_WORD).Replace(Copy(pText, pDirective.Start, pDirective.Len), NAME_DLFR, 1) + Copy(pText, pDirective.Finish);
end;

function IsOldMarker(const pDirective: TPasDirective): Boolean;
begin
  Result := IsDbRad(pDirective.RegionName) and (OrmRegionId(pDirective.RegionName) <> '');
end;

{ Why the numbered regions of a unit cannot be renamed; fills the ids of the old spelling. }
function RenumberProblem(const pRegions: TArray<TDlfrRegion>; pOld: TStrings): string;
var
  VRegion: TDlfrRegion;
  VId: string;
begin
  Result := '';
  for VRegion in pRegions do
    if IsOldMarker(VRegion.Start) or IsOldMarker(VRegion.Finish) then
    begin
      VId := OrmRegionId(VRegion.Start.RegionName);
      pOld.Add(VId);
      if (OrmRegionId(VRegion.Finish.RegionName) <> VId) or (IsOldMarker(VRegion.Start) <> IsOldMarker(VRegion.Finish)) then
        Exit(Format('the end marker of "%s" is "%s"', [VRegion.Start.RegionName, VRegion.Finish.RegionName]));
    end;
  for VRegion in pRegions do
    if StartsText(NAME_DLFR, VRegion.Start.RegionName) and (pOld.IndexOf(OrmRegionId(VRegion.Start.RegionName)) >= 0) then
      Exit('the unit has the region in both spellings: ' + VRegion.Start.RegionName);
end;

function RenumberRegions(const pText: string): TDlfrRenumber;
var
  VRegions: TArray<TDlfrRegion>;
  VScan: TPasScan;
  VOld: TStringList;
  VI: Integer;
  VDirective: TPasDirective;
  VName: string;
begin
  Result := Default(TDlfrRenumber);
  Result.NewText := pText;
  VScan := ScanPascal(pText);
  if not ReadRegions(pText, VScan, VRegions, Result.Refused) then
    Exit;
  VOld := TStringList.Create;
  try
    Result.Refused := RenumberProblem(VRegions, VOld);
  finally
    VOld.Free;
  end;
  if Result.Refused <> '' then
    Exit;
  for VI := High(VScan.Directives) downto 0 do
  begin
    VDirective := VScan.Directives[VI];
    if not MatchStr(VDirective.Keyword, [KW_REGION, KW_ENDREGION]) then
      Continue;
    VName := VDirective.RegionName;
    if not IsDbRad(VName) then
      Continue;
    if OrmRegionId(VName) <> '' then
      Result.NewText := RenameMarker(Result.NewText, VDirective);
    if VDirective.Keyword <> KW_REGION then
      Continue;
    if OrmRegionId(VName) <> '' then
      Inc(Result.Count)
    else
      Result.Notes := ['left as it is, not a numbered region: ' + VName] + Result.Notes;
  end;
end;

{ ---- files ---- }

function EolOf(const pText: string): string;
var
  VPos: Integer;
begin
  VPos := Pos(LF, pText);
  Result := if (VPos = 1) or ((VPos > 1) and (pText[VPos - 1] <> CR)) then LF else DLFR_CRLF;
end;

function FirstNonAscii(const pBytes: TBytes): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pBytes) do
    if pBytes[VI] > MAX_ASCII then
      Exit(VI);
end;

function IsAsciiText(const pText: string): Boolean;
var
  VC: Char;
begin
  Result := True;
  for VC in pText do
    if Ord(VC) > MAX_ASCII then
      Exit(False);
end;

function LoadAsciiUnit(const pFile: string): string;
var
  VBytes: TBytes;
  VBad: Integer;
begin
  if not TFile.Exists(pFile) then
    raise EDlfrError.Create('the unit does not exist: ' + pFile);
  VBytes := TSourceFile.ReadAllBytes(pFile);
  VBad := FirstNonAscii(VBytes);
  if VBad >= 0 then
    raise EDlfrError.CreateFmt('%s is not 7-bit ASCII (byte $%.2x at offset %d): left unchanged', [ExtractFileName(pFile), VBytes[VBad], VBad]);
  Result := TEncoding.ASCII.GetString(VBytes);
end;

{ pFile with the letter case the folder has: a move onto another case would rename the file. }
function NameOnDisk(const pFile: string): string;
var
  VFound: TSearchRec;
begin
  Result := pFile;
  if System.SysUtils.FindFirst(pFile, faAnyFile, VFound) = 0 then
  begin
    Result := ExtractFilePath(pFile) + VFound.Name;
    System.SysUtils.FindClose(VFound);
  end;
end;

{ Writes pText beside pFile and moves it over pFile; no temporary file stays behind. }
procedure ReplaceFile(const pFile, pText: string);
var
  VTemp: string;
begin
  VTemp := pFile + TEMP_EXT;
  try
    try
      TFile.WriteAllBytes(VTemp, TEncoding.ASCII.GetBytes(pText));
    except
      on E: Exception do
        Exception.RaiseOuterException(EDlfrError.Create('cannot write ' + VTemp + ': ' + E.Message));
    end;
    if not MoveFileEx(PChar(VTemp), PChar(NameOnDisk(pFile)), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      raise EDlfrError.Create('cannot replace ' + pFile + ': ' + SysErrorMessage(GetLastError));
  finally
    Winapi.Windows.DeleteFile(PChar(VTemp)); // after the move there is none
  end;
end;

function SaveAsciiUnit(const pFile, pOldText, pNewText: string): Boolean;
begin
  Result := pOldText <> pNewText;
  if not Result then
    Exit;
  if not IsAsciiText(pNewText) then
    raise EDlfrError.Create('the new text is not 7-bit ASCII: ' + pFile);
  if LoadAsciiUnit(pFile) <> pOldText then
    raise EDlfrError.Create('the file changed since it was read: ' + pFile);
  ReplaceFile(pFile, pNewText);
end;

end.
