unit DRagLint.FieldRepo.RegenProc;

{ drag-lint 1.63 -- lane RG-PROC (PLAN-163 G3 + N2; SPEC-db-regeneration sections 3 (files 70 / 80 / 90), 6.2
  and 12 Q-RG1): the pure half of procedural-object regeneration. A TRgExtract is what the catalog reader
  (DRagLint.FieldRepo.RegenProcFb) found in a source database. This unit orders it, writes the statements that
  recreate it -- the empty-body pass first, as isql -x does, so mutual references compile -- and compares two
  extracts fact by fact. No database is touched here. }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when an extract cannot be turned into statements.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenProc.TriggerStatement (DRagLint.FieldRepo.RegenProc.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgProcError = class(Exception);

  /// <summary>The kinds of procedural object the regeneration recreates.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProcFb.NewObject (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgKind = (rgkException, rgkProcedure, rgkFunction, rgkPackage, rgkView, rgkTrigger);

  /// <summary>One parameter of a procedure or function.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.ParamFact (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.ParamList (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProcFb.AddParams (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgParam = record
    /// <summary>Name as stored in the catalog (no quotes).</summary>
    Name: string;
    /// <summary>Everything after the name: type, domain or TYPE OF ..., NOT NULL, COLLATE, default.</summary>
    Declaration: string;
    /// <summary>True for a procedure output (RETURNS) parameter.</summary>
    IsOutput: Boolean;
  end;

  /// <summary>One procedural object as read from the catalog.</summary>
  /// <remarks>
  /// Source holds the catalog text as stored: the body after AS for a procedure or function, the
  /// SELECT for a view, the text from AS on for a trigger, the header after AS for a package, the message
  /// for an exception. SkipReason non-empty = no statement is written for it, but its facts still take part
  /// in CompareExtracts, so a skipped object shows up as a MISS of the rebuilt database.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas) ?, DRagLint.FieldRepo.RegenProc.CompareByName (DRagLint.FieldRepo.RegenProc.pas) ?, DRagLint.FieldRepo.RegenProc.CompareTriggers (DRagLint.FieldRepo.RegenProc.pas) ?, DRagLint.FieldRepo.RegenProc.ObjectKey (DRagLint.FieldRepo.RegenProc.pas) ?, DRagLint.FieldRepo.RegenProcFb.NewObject (DRagLint.FieldRepo.RegenProcFb.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgObject = record
    /// <summary>The kind.</summary>
    Kind: TRgKind;
    /// <summary>Name as stored (no quotes).</summary>
    Name: string;
    /// <summary>Procedure inputs then outputs, function inputs; in catalog order.</summary>
    Params: TArray<TRgParam>;
    /// <summary>Function return declaration (type, NOT NULL, COLLATE).</summary>
    Returns: string;
    /// <summary>Function DETERMINISTIC flag.</summary>
    Deterministic: Boolean;
    /// <summary>Catalog source text (see remarks of the type).</summary>
    Source: string;
    /// <summary>Package body text after AS; '' = header only.</summary>
    BodySource: string;
    /// <summary>View column names in position order.</summary>
    ViewColumns: TArray<string>;
    /// <summary>Trigger table; '' = database trigger.</summary>
    Relation: string;
    /// <summary>RDB$TRIGGER_TYPE.</summary>
    TriggerType: Int64;
    /// <summary>RDB$TRIGGER_SEQUENCE.</summary>
    Position: Integer;
    /// <summary>RDB$TRIGGER_INACTIVE = 1.</summary>
    Inactive: Boolean;
    /// <summary>Names of objects of the same kind this one must follow (views on views, packages on packages).</summary>
    DependsOn: TArray<string>;
    /// <summary>Non-empty = not recreated, with the reason (told to skip, external engine, DDL trigger ...).</summary>
    SkipReason: string;
    /// <summary>A legacy external function (UDF): its whole DECLARE EXTERNAL FUNCTION statement (UdfDeclaration);
    /// '' for every other object. Written first in 70-procedural.sql and compared as the fact 'external'.</summary>
    Declaration: string;
  end;

  /// <summary>One argument of a legacy external function as RDB$FUNCTION_ARGUMENTS holds it (lane v166 RG-C).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.UdfDeclaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.UdfIntegerText (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.UdfTypeText (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProcFb.UdfArgsFor (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgUdfArg = record
    /// <summary>RDB$ARGUMENT_POSITION: 0 = the return value, 1.. = the inputs.</summary>
    Position: Integer;
    /// <summary>RDB$MECHANISM: 0 by value, 1 by reference, 2 by descriptor, 3 BLOB, 4 scalar array, 5 by reference
    /// with NULL; negative on the return value = FREE_IT.</summary>
    Mechanism: Integer;
    /// <summary>RDB$FIELD_TYPE.</summary>
    FieldType: Integer;
    /// <summary>RDB$FIELD_SUB_TYPE (0 when NULL).</summary>
    SubType: Integer;
    /// <summary>RDB$FIELD_LENGTH in bytes.</summary>
    Length: Integer;
    /// <summary>RDB$FIELD_SCALE (0 or negative).</summary>
    Scale: Integer;
    /// <summary>RDB$FIELD_PRECISION (0 when NULL).</summary>
    Precision: Integer;
    /// <summary>Character set name; '' when the catalog has none.</summary>
    Charset: string;
    /// <summary>Bytes per character of that set (1 when unknown).</summary>
    BytesPerChar: Integer;
  end;

  /// <summary>One privilege row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.ExtractFacts (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.GrantStatements (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProcFb.GrantFromRow (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgGrant = record
    /// <summary>Canonical fact text, grantor left out: privilege, object, column, grantee, option.</summary>
    Key: string;
    /// <summary>The GRANT statement; '' = a privilege or object kind this lane does not write.</summary>
    Statement: string;
  end;

  /// <summary>One description (COMMENT ON).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.CommentStatements (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.ExtractFacts (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProcFb.AddComments (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgComment = record
    /// <summary>What it is on, as written after COMMENT ON, e.g. PROCEDURE "P1" or COLUMN "T"."C".</summary>
    Target: string;
    /// <summary>The description text.</summary>
    Text: string;
  end;

  /// <summary>Everything procedural one database holds, as the regeneration sees it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas) ?, declaration (DRagLint.FieldRepo.RegenProc.pas) ?, DRagLint.FieldRepo.RegenBuildFb.TBuild.ReadSource (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenProc.ProceduralStatements (DRagLint.FieldRepo.RegenProc.pas) ?, DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects (DRagLint.FieldRepo.RegenProcFb.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb, DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgExtract = record
    /// <summary>Exceptions, procedures, functions, packages, views, triggers.</summary>
    Objects: TArray<TRgObject>;
    /// <summary>Non-system role names.</summary>
    Roles: TArray<string>;
    /// <summary>Explicit grants (implicit owner rights excluded).</summary>
    Grants: TArray<TRgGrant>;
    /// <summary>Descriptions of tables, columns and procedural objects.</summary>
    Comments: TArray<TRgComment>;
    /// <summary>RDB$DEPENDENCIES rows of procedural dependents, one canonical line each.</summary>
    Dependencies: TArray<string>;
    /// <summary>What the reader left out and why, one line each (grants onto or to objects that no longer exist);
    /// listed under "left out" in the plan report, not compared as facts.</summary>
    LeftOut: TArray<string>;
  end;

  /// <summary>One comparable fact of an extract.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.AddFact (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.AddObjectFacts (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.CompareFacts (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.ExtractFacts (DRagLint.FieldRepo.RegenProc.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgFact = record
    /// <summary>What it is about, e.g. PROCEDURE P1, GRANT ..., COMMENT ON ..., ROLE R.</summary>
    Key: string;
    /// <summary>Which property (source, position, active, text ...).</summary>
    Field: string;
    /// <summary>The value (sources whitespace-normalised).</summary>
    Value: string;
  end;

  /// <summary>How a fact differs between source and rebuilt.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.AddDifference (DRagLint.FieldRepo.RegenProc.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgDiffKind = (rdkMiss, rdkExtra, rdkChanged);

  /// <summary>One difference found by CompareExtracts.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.AddDifference (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.CompareDifferences (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.CompareExtracts (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.DifferenceText (DRagLint.FieldRepo.RegenProc.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProc, DRagLint.FieldRepo.RegenProcFb, DRagLint.FieldRepo.RegenVerify</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgDifference = record
    /// <summary>MISS = in the source only (a miss of the regeneration); EXTRA = rebuilt only; CHANGED = both, a field differs.</summary>
    Kind: TRgDiffKind;
    /// <summary>The fact key.</summary>
    Key: string;
    /// <summary>For CHANGED: field, source value, rebuilt value.</summary>
    Detail: string;
  end;

/// <summary>Quotes a catalog name for DDL ("NAME", inner quotes doubled).</summary>
/// <param name="pName">The stored name.</param>
/// <returns>The quoted identifier.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.SetIdentities (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.SetSequences (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.SetStatistics (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.WriteDropped (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TFbRowSink.InsertFor (DRagLint.FieldRepo.RegenBuildFb.pas) (+30 more)</para>
/// <para>Calls: System.SysUtils.StringReplace</para>
/// <para>Returns: '"' + StringReplace(pName, '"', '""', [rfReplaceAll]) + '"'</para>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QuoteName(const pName: string): string;

/// <summary>Quotes a string literal for DDL ('text', inner quotes doubled).</summary>
/// <param name="pText">The text.</param>
/// <returns>The literal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProc.CommentStatements (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.ProceduralStatements (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProc.UdfDeclaration (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenSql.CommentOn (DRagLint.FieldRepo.RegenSql.pas)</para>
/// <para>Calls: System.SysUtils.StringReplace</para>
/// <para>Returns: '''' + StringReplace(pText, '''', '''''', [rfReplaceAll]) + ''''</para>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QuoteText(const pText: string): string;

/// <summary>Whitespace normalisation used by the equality check: CR, LF and TAB become spaces, runs of spaces
/// become one, ends are trimmed.</summary>
/// <param name="pText">Catalog text.</param>
/// <returns>The normalised text.</returns>
/// <remarks>
/// Spaces inside string literals are collapsed too (spec 6.2 "whitespace-normalised").
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.ColumnValue (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.ConstraintFactName (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.ConstraintValue (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.FactMap (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.IndexValue (DRagLint.FieldRepo.RegenPlan.pas) (+3 more)</para>
/// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.GetLength, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: VBuilder.ToString</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.GetLength"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormaliseSource(const pText: string): string;

/// <summary>Decodes RDB$TRIGGER_TYPE into the DDL words after ACTIVE / INACTIVE.</summary>
/// <param name="pType">The stored type: DML (1..114, multi-action included) or database (8192..8196).</param>
/// <param name="pText">BEFORE INSERT OR UPDATE, AFTER DELETE, ON CONNECT, ON TRANSACTION COMMIT ...</param>
/// <returns>False for a DDL trigger or a value that is no valid encoding; pText is then ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProc.TriggerStatement (DRagLint.FieldRepo.RegenProc.pas), DRagLint.FieldRepo.RegenProcFb.ReadOthers (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: Include, Integer, System.Math.InRange/3</para>
/// <para>Returns: True; False; VSeen &lt;&gt; []</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 37 lines (full implementation)</para>
/// <para>Mutates: pText (out)</para>
/// <seealso cref="System.Math.InRange"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TriggerTypeText(pType: Int64; out pText: string): Boolean;

/// <summary>The fact key of an object, e.g. PROCEDURE P1 or TRIGGER T_BIU.</summary>
/// <param name="pObject">The object.</param>
/// <returns>Kind word, a space, the stored name.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.ReportText (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenProc.AddObjectFacts (DRagLint.FieldRepo.RegenProc.pas)</para>
/// <para>Returns: KIND_WORDS[pObject.Kind] + ' ' + pObject.Name</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ObjectKey(const pObject: TRgObject): string;

/// <summary>Creation order: exceptions, procedures + functions (stub pass), package headers, views, then the
/// bodies, triggers last.</summary>
/// <param name="pObjects">Objects in any order.</param>
/// <returns>The same objects ordered by kind rank; views and packages topologically by DependsOn, ties and the
/// other kinds by name; triggers by relation, type, position, name.</returns>
/// <remarks>
/// A dependency cycle does not hang: the rest of the cycle follows in name order. DependsOn names that
/// are not in the list are ignored.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProc.ProceduralStatements (DRagLint.FieldRepo.RegenProc.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.Topological, System.Generics.Collections.TArray.Sort/1</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.Topological"/>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrderObjects(const pObjects: TArray<TRgObject>): TArray<TRgObject>;  // dl:ok unused-public-symbol@620d -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

/// <summary>The statements of file 70-procedural.sql (spec section 3), one string per statement, no terminator.</summary>
/// <param name="pExtract">The source extract.</param>
/// <returns>DECLARE EXTERNAL FUNCTION of every legacy UDF (TRgObject.Declaration); CREATE OR ALTER EXCEPTION; CREATE OR ALTER PROCEDURE / FUNCTION with an empty body (SUSPEND when the
/// procedure has outputs, else EXIT / RETURN NULL); CREATE OR ALTER PACKAGE; CREATE OR ALTER VIEW; the procedures and functions again with their bodies;
/// RECREATE PACKAGE BODY; CREATE OR ALTER TRIGGER -- in that order. Objects with a SkipReason get none.</returns>
/// <exception cref="ERgProcError">A trigger that is not skipped has a type TriggerTypeText cannot decode.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.BuildRegenPlan (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.OrderObjects, DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenProc.QuoteText, DRagLint.FieldRepo.RegenProc.RoutineHead, DRagLint.FieldRepo.RegenProc.StubStatement, DRagLint.FieldRepo.RegenProc.TriggerStatement, DRagLint.FieldRepo.RegenProc.ViewStatement</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.OrderObjects"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteText"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.RoutineHead"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.StubStatement"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProceduralStatements(const pExtract: TRgExtract): TArray<string>;

/// <summary>The statements of file 80-grants.sql: CREATE ROLE for every role, then every grant that has a
/// statement, in extract order.</summary>
/// <param name="pExtract">The source extract.</param>
/// <returns>One statement per string.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.BuildRegenPlan (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GrantStatements(const pExtract: TRgExtract): TArray<string>;

/// <summary>The statements of file 90-comments.sql: COMMENT ON target IS 'text', in extract order.</summary>
/// <param name="pExtract">The source extract.</param>
/// <returns>One statement per string.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.CommentStatementsOf (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteText</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CommentStatements(const pExtract: TRgExtract): TArray<string>;

/// <summary>An isql-style script of statements: SET TERM ^ ;, each statement followed by a line with ^, SET
/// TERM ; ^.</summary>
/// <param name="pStatements">Statements without terminators.</param>
/// <returns>The script; every line break is CRLF; same input = same text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.ProceduralFile (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: System.SysUtils.AdjustLineBreaks, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: VBuilder.ToString</para>
/// <seealso cref="System.SysUtils.AdjustLineBreaks"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ScriptText(const pStatements: TArray<string>): string;  // dl:ok unused-public-symbol@8803 -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

/// <summary>The comparable facts of an extract (spec 6.2): per object its declaration and normalised source,
/// trigger relation / type / position / active flag; roles; grants; comments; dependency lines.</summary>
/// <param name="pExtract">An extract.</param>
/// <returns>Facts sorted by key then field. Skipped objects are included.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProc.CompareExtracts (DRagLint.FieldRepo.RegenProc.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.AddFact, DRagLint.FieldRepo.RegenProc.AddObjectFacts, System.Generics.Collections.TArray.Sort/1</para>
/// <para>Returns: nil</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.AddFact"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.AddObjectFacts"/>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExtractFacts(const pExtract: TRgExtract): TArray<TRgFact>;  // dl:ok unused-public-symbol@a607 -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

/// <summary>The equality check: every fact of the source that the rebuilt extract lacks is a MISS, every fact
/// only the rebuilt one has is an EXTRA, a field with another value is CHANGED.</summary>
/// <param name="pSource">The source extract.</param>
/// <param name="pRebuilt">The extract read back from the rebuilt database.</param>
/// <returns>Differences sorted by key, then kind; empty = equal.</returns>
/// <remarks>
/// A key missing as a whole gives one MISS / EXTRA line, not one per field.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas), DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan (DRagLint.FieldRepo.RegenVerify.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.AddDifference, DRagLint.FieldRepo.RegenProc.ExtractFacts, DRagLint.FieldRepo.RegenProc.FactMap, DRagLint.FieldRepo.RegenProc.KeySet, DRagLint.FieldRepo.RegenProc.Shorten, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TryGetValue</para>
/// <para>Returns: nil</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.AddDifference"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.ExtractFacts"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.FactMap"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.KeySet"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.Shorten"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompareExtracts(const pSource, pRebuilt: TRgExtract): TArray<TRgDifference>;

/// <summary>One report line: MISS key, EXTRA key, or CHANGED key: detail.</summary>
/// <param name="pDifference">The difference.</param>
/// <returns>The line.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan (DRagLint.FieldRepo.RegenVerify.pas)</para>
/// <para>Returns: 'MISS ' + pDifference.Key; 'EXTRA ' + pDifference.Key; 'CHANGED ' + pDifference.Key + ': ' + pDifference.Detail</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DifferenceText(const pDifference: TRgDifference): string;  // dl:ok unused-public-symbol@6223 -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

/// <summary>Writes the DECLARE EXTERNAL FUNCTION statement of a legacy UDF from its catalog rows (lane v166 RG-C:
/// the ORM3 rehearsal found 36 fbudf / ib_udf declarations the 1.65 build skipped).</summary>
/// <param name="pName">RDB$FUNCTION_NAME.</param>
/// <param name="pModule">RDB$MODULE_NAME.</param>
/// <param name="pEntry">RDB$ENTRYPOINT.</param>
/// <param name="pReturnArg">RDB$RETURN_ARGUMENT: 0 = RETURNS the position 0 argument, n = RETURNS PARAMETER n.</param>
/// <param name="pArgs">The RDB$FUNCTION_ARGUMENTS rows of the function, any order.</param>
/// <param name="pStatement">The statement, no terminator, e.g. DECLARE EXTERNAL FUNCTION "SUBSTR" CSTRING(255)
/// CHARACTER SET UTF8 NULL, SMALLINT, SMALLINT RETURNS CSTRING(255) CHARACTER SET UTF8 FREE_IT ENTRY_POINT
/// 'IB_UDF_substr' MODULE_NAME 'ib_udf'; '' when the result is False.</param>
/// <param name="pReason">Why it cannot be written (a type or mechanism the declaration syntax has no word for);
/// '' when the result is True.</param>
/// <returns>True when the statement was written.</returns>
/// <remarks>
/// Pure. Character types take their length in characters (bytes / BytesPerChar) and their character set
/// (NONE included), so the declaration rebuilds the same RDB$FUNCTION_ARGUMENTS rows on Firebird 4.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProcFb.ReadRoutines (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenProc.QuoteText, DRagLint.FieldRepo.RegenProc.UdfTypeText, System.Generics.Collections.TArray.Sort/1, System.SysUtils.Format/2, System.SysUtils.IntToStr/1</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 61 lines (full implementation)</para>
/// <para>Mutates: pStatement (out), pReason (out)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteText"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.UdfTypeText"/>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UdfDeclaration(const pName, pModule, pEntry: string; pReturnArg: Integer; const pArgs: TArray<TRgUdfArg>;
  out pStatement, pReason: string): Boolean;

/// <summary>Why a privilege row cannot be granted again: its grantee or its object no longer exists (lane v166
/// RG-C: the ORM3 copy holds a grant TO PROCEDURE SP_GET_HEATBOOK_ID, a procedure dropped long ago; Firebird 4
/// refuses such a GRANT).</summary>
/// <param name="pUserType">RDB$USER_TYPE of the grantee.</param>
/// <param name="pUser">RDB$USER.</param>
/// <param name="pObjectType">RDB$OBJECT_TYPE of the object.</param>
/// <param name="pObject">RDB$RELATION_NAME (the object name).</param>
/// <param name="pKnown">The objects that exist, as kind letter + name (R relation or view, T trigger, P procedure,
/// F function, K package, X exception, G sequence, D domain, O role), SORTED ordinally.</param>
/// <returns>'' when both ends exist or are of a kind this check does not judge (users, PUBLIC); otherwise one line
/// naming the grant and the missing end.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProcFb.ReadGrants (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.KnownLetter, System.Generics.Collections.TArray.BinarySearch/6, System.SysUtils.Format/2</para>
/// <para>Returns: ''; Format('grant on %s to %s: the grantee (object type %d) no longer exists', [pObject, pUser, pUserType]); Format('grant on %s to %s: the object (object type %d) no longer exists', [pObject, pUser, pObjectType])</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.KnownLetter"/>
/// <seealso cref="System.Generics.Collections.TArray.BinarySearch"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrphanGrantReason(pUserType: Integer; const pUser: string; pObjectType: Integer; const pObject: string;
  const pKnown: TArray<string>): string;

/// <summary>Why a privilege row has no GRANT statement on Firebird 4 although its ends exist (lane v166 RG-C: an ORM3
/// copy restored from a 2017 backup holds 216 USAGE rows on domains, granted to PUBLIC by the engine of that time;
/// Firebird 4 has no GRANT USAGE ON DOMAIN and stops the build with 'Token unknown ... DOMAIN').</summary>
/// <param name="pPrivilege">RDB$PRIVILEGE (G = USAGE).</param>
/// <param name="pObjectType">RDB$OBJECT_TYPE (9 = domain).</param>
/// <returns>'' when the row can be granted again; otherwise the reason, without the object name.</returns>
/// <remarks>
/// Pure. Such rows are left out on both sides of regen-verify, so they are not compared.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProcFb.ReadGrants (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Returns: if (pPrivilege = PRIV_USAGE) and (pObjectType = OBJ_DOMAIN) then</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UngrantableReason(const pPrivilege: string; pObjectType: Integer): string;

implementation

uses
  System.Classes,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults;

const
  TT_DATABASE = 8192;
  TT_DATABASE_LAST = 8196;
  TT_DML_MAX = 114;
  SLOT_COUNT = 3;
  SLOT_MASK = 3;
  DB_TRIGGER_WORDS: array[0..4] of string = ('ON CONNECT', 'ON DISCONNECT', 'ON TRANSACTION START',
    'ON TRANSACTION COMMIT', 'ON TRANSACTION ROLLBACK');
  ACTION_WORDS: array[1..3] of string = ('INSERT', 'UPDATE', 'DELETE');
  KIND_WORDS: array[TRgKind] of string = ('EXCEPTION', 'PROCEDURE', 'FUNCTION', 'PACKAGE', 'VIEW', 'TRIGGER');
  { creation phases of ProceduralStatements; OrderObjects sorts by them }
  KIND_RANK: array[TRgKind] of Integer = (0, 1, 1, 2, 3, 4);
  DETAIL_MAX = 160;

function QuoteName(const pName: string): string;
begin
  Result := '"' + StringReplace(pName, '"', '""', [rfReplaceAll]) + '"';
end;

function QuoteText(const pText: string): string;
begin
  Result := '''' + StringReplace(pText, '''', '''''', [rfReplaceAll]) + '''';
end;

function NormaliseSource(const pText: string): string;
var
  VBuilder: TStringBuilder;
  VChar: Char;
  VSpace: Boolean;
begin
  VBuilder := TStringBuilder.Create;
  try
    VSpace := False;
    for VChar in pText do
      if CharInSet(VChar, [#9, #10, #13, ' ']) then
        VSpace := True
      else
      begin
        if VSpace and (VBuilder.Length > 0) then
          VBuilder.Append(' ');
        VSpace := False;
        VBuilder.Append(VChar);
      end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

{ FB multi-action encoding: type = prefix + (a1 shl 1) + (a2 shl 3) + (a3 shl 5) - 1; prefix 0 = BEFORE, 1 = AFTER;
  action 1 = INSERT, 2 = UPDATE, 3 = DELETE; slots fill from the first, no action twice }
function TriggerTypeText(pType: Int64; out pText: string): Boolean;
var
  VValue, VAction, VSlot: Integer;
  VSeen: set of 1..3;
  VEnded: Boolean;
begin
  pText := '';
  if InRange(pType, TT_DATABASE, TT_DATABASE_LAST) then
  begin
    pText := DB_TRIGGER_WORDS[pType - TT_DATABASE];
    Exit(True);
  end;
  if (pType < 1) or (pType > TT_DML_MAX) then
    Exit(False);
  VValue := Integer(pType) + 1;
  pText := if (VValue and 1) = 0 then 'BEFORE' else 'AFTER';
  VSeen := [];
  VEnded := False;
  for VSlot := 1 to SLOT_COUNT do
  begin
    VAction := (VValue shr (VSlot * 2 - 1)) and SLOT_MASK;  // dl:ok index-possibly-out-of-range@00a4 -- REVIEWED 2026-12-01: REVIEWED 2026-12-01 RG-PROC: VAction is masked with 3 and 0 is handled above, so it is 1..3 = ACTION_WORDS range
    if VAction = 0 then
      VEnded := True
    else if VEnded or (VAction in VSeen) then
    begin
      pText := '';
      Exit(False);
    end
    else
    begin
      Include(VSeen, VAction);
      pText := pText + (if VSlot = 1 then ' ' else ' OR ') + ACTION_WORDS[VAction];
    end;
  end;
  Result := VSeen <> [];
  if not Result then
    pText := '';
end;

function ObjectKey(const pObject: TRgObject): string;
begin
  Result := KIND_WORDS[pObject.Kind] + ' ' + pObject.Name;
end;

function CompareByName(const pLeft, pRight: TRgObject): Integer;
begin
  Result := CompareStr(pLeft.Name, pRight.Name);
end;

function CompareTriggers(const pLeft, pRight: TRgObject): Integer;
begin
  Result := CompareStr(pLeft.Relation, pRight.Relation);
  if Result = 0 then
    Result := if pLeft.TriggerType < pRight.TriggerType then -1 else (if pLeft.TriggerType > pRight.TriggerType then 1 else 0);
  if Result = 0 then
    Result := pLeft.Position - pRight.Position;
  if Result = 0 then
    Result := CompareByName(pLeft, pRight);
end;

{ Kahn's algorithm over one name-sorted group; the ready object with the smallest name goes first; a cycle
  releases its smallest remaining member }
function Topological(const pGroup: TArray<TRgObject>): TArray<TRgObject>;
var
  VNames: TDictionary<string, Integer>;
  VDone: TArray<Boolean>;
  VI, VPick, VCount: Integer;
  VDep: string;
  VReady: Boolean;
begin
  Result := nil;
  VNames := TDictionary<string, Integer>.Create;
  try
    for VI := 0 to High(pGroup) do
      VNames.AddOrSetValue(pGroup[VI].Name, VI);
    SetLength(VDone, Length(pGroup));
    for VCount := 1 to Length(pGroup) do
    begin
      VPick := -1;
      for VI := 0 to High(pGroup) do
        if not VDone[VI] then
        begin
          VReady := True;
          for VDep in pGroup[VI].DependsOn do
            if VNames.ContainsKey(VDep) and (VDep <> pGroup[VI].Name) and not VDone[VNames[VDep]] then
              VReady := False;
          if VReady then
          begin
            VPick := VI;
            Break;
          end;
        end;
      if VPick < 0 then
        for VI := 0 to High(pGroup) do
          if not VDone[VI] then
          begin
            VPick := VI;  // dl:ok index-possibly-out-of-range@4fa7 -- REVIEWED 2026-12-01: REVIEWED 2026-12-01 RG-PROC: the fallback loop runs while an undone item exists (VCount <= Length), so VPick >= 0 here
            Break;
          end;
      VDone[VPick] := True;
      Result := Result + [pGroup[VPick]];
    end;
  finally
    VNames.Free;
  end;
end;

function OrderObjects(const pObjects: TArray<TRgObject>): TArray<TRgObject>;
var
  VRank: Integer;
  VGroup: TArray<TRgObject>;
  VObject: TRgObject;
begin
  Result := nil;
  for VRank := KIND_RANK[rgkException] to KIND_RANK[rgkTrigger] do
  begin
    VGroup := nil;
    for VObject in pObjects do
      if KIND_RANK[VObject.Kind] = VRank then
        VGroup := VGroup + [VObject];
    if VRank = KIND_RANK[rgkTrigger] then
      TArray.Sort<TRgObject>(VGroup, TComparer<TRgObject>.Construct(CompareTriggers))
    else
    begin
      TArray.Sort<TRgObject>(VGroup, TComparer<TRgObject>.Construct(CompareByName));
      if VRank in [KIND_RANK[rgkPackage], KIND_RANK[rgkView]] then
        VGroup := Topological(VGroup);
    end;
    Result := Result + VGroup;
  end;
end;

function ParamList(const pObject: TRgObject; pOutput: Boolean): string;
var
  VParam: TRgParam;
begin
  Result := '';
  for VParam in pObject.Params do
    if VParam.IsOutput = pOutput then
      Result := Result + (if Result = '' then '' else ', ') + QuoteName(VParam.Name) + ' ' + VParam.Declaration;
end;

{ CREATE OR ALTER PROCEDURE / FUNCTION up to and including AS }
function RoutineHead(const pObject: TRgObject): string;
var
  VInputs, VOutputs: string;
begin
  VInputs := ParamList(pObject, False);
  Result := 'CREATE OR ALTER ' + KIND_WORDS[pObject.Kind] + ' ' + QuoteName(pObject.Name) + (if VInputs = '' then '' else ' (' + VInputs + ')');
  if pObject.Kind = rgkFunction then
    Result := Result + ' RETURNS ' + pObject.Returns + (if pObject.Deterministic then ' DETERMINISTIC' else '')
  else
  begin
    VOutputs := ParamList(pObject, True);
    if VOutputs <> '' then
      Result := Result + sLineBreak + 'RETURNS (' + VOutputs + ')';
  end;
  Result := Result + sLineBreak + 'AS' + sLineBreak;
end;

function StubStatement(const pObject: TRgObject): string;
begin
  { SUSPEND keeps a procedure stub with outputs selectable, so a view on it compiles; EXECUTE PROCEDURE accepts it too }
  Result := RoutineHead(pObject) + (if pObject.Kind = rgkFunction then 'BEGIN RETURN NULL; END'
    else if ParamList(pObject, True) <> '' then 'BEGIN SUSPEND; END' else 'BEGIN EXIT; END');
end;

function ViewStatement(const pObject: TRgObject): string;
var
  VColumns, VName: string;
begin
  VColumns := '';
  for VName in pObject.ViewColumns do
    VColumns := VColumns + (if VColumns = '' then '' else ', ') + QuoteName(VName);
  Result := 'CREATE OR ALTER VIEW ' + QuoteName(pObject.Name) + (if VColumns = '' then '' else ' (' + VColumns + ')') + ' AS' + sLineBreak + pObject.Source;
end;

function TriggerStatement(const pObject: TRgObject): string;
var
  VTypeText: string;
begin
  if not TriggerTypeText(pObject.TriggerType, VTypeText) then
    raise ERgProcError.CreateFmt('trigger %s: type %d cannot be written', [pObject.Name, pObject.TriggerType]);
  Result := 'CREATE OR ALTER TRIGGER ' + QuoteName(pObject.Name) + (if pObject.Relation = '' then '' else ' FOR ' + QuoteName(pObject.Relation)) +
    (if pObject.Inactive then ' INACTIVE ' else ' ACTIVE ') + VTypeText + ' POSITION ' + IntToStr(pObject.Position) + sLineBreak + pObject.Source;
end;

function ProceduralStatements(const pExtract: TRgExtract): TArray<string>;
var
  VOrdered: TArray<TRgObject>;
  VObject: TRgObject;
  VUdfs, VStubs, VHeads, VViews, VBodies, VPackageBodies, VTriggers: TArray<string>;
begin
  Result := nil;
  VUdfs := nil;
  VStubs := nil;
  VHeads := nil;
  VViews := nil;
  VBodies := nil;
  VPackageBodies := nil;
  VTriggers := nil;
  VOrdered := OrderObjects(pExtract.Objects);
  for VObject in VOrdered do
  begin
    if VObject.SkipReason <> '' then
      Continue;
    if VObject.Declaration <> '' then
    begin
      VUdfs := VUdfs + [VObject.Declaration]; { a legacy UDF: declared first, before anything can call it }
      Continue;
    end;
    case VObject.Kind of
      rgkException: Result := Result + ['CREATE OR ALTER EXCEPTION ' + QuoteName(VObject.Name) + ' ' + QuoteText(VObject.Source)];
      rgkProcedure, rgkFunction:
        begin
          VStubs := VStubs + [StubStatement(VObject)];
          VBodies := VBodies + [RoutineHead(VObject) + VObject.Source];
        end;
      rgkPackage:
        begin
          VHeads := VHeads + ['CREATE OR ALTER PACKAGE ' + QuoteName(VObject.Name) + ' AS' + sLineBreak + VObject.Source];
          if VObject.BodySource <> '' then
            VPackageBodies := VPackageBodies + ['RECREATE PACKAGE BODY ' + QuoteName(VObject.Name) + ' AS' + sLineBreak + VObject.BodySource];
        end;
      rgkView: VViews := VViews + [ViewStatement(VObject)];
      rgkTrigger: VTriggers := VTriggers + [TriggerStatement(VObject)];
    end;
  end;
  Result := VUdfs + Result + VStubs + VHeads + VViews + VBodies + VPackageBodies + VTriggers;
end;

function GrantStatements(const pExtract: TRgExtract): TArray<string>;
var
  VRole: string;
  VGrant: TRgGrant;
begin
  Result := nil;
  for VRole in pExtract.Roles do
    Result := Result + ['CREATE ROLE ' + QuoteName(VRole)];
  for VGrant in pExtract.Grants do
    if VGrant.Statement <> '' then
      Result := Result + [VGrant.Statement];
end;

function CommentStatements(const pExtract: TRgExtract): TArray<string>;
var
  VComment: TRgComment;
begin
  Result := nil;
  for VComment in pExtract.Comments do
    Result := Result + ['COMMENT ON ' + VComment.Target + ' IS ' + QuoteText(VComment.Text)];
end;

function ScriptText(const pStatements: TArray<string>): string;
const
  CRLF = #13#10;
var
  VBuilder: TStringBuilder;
  VStatement: string;
begin
  VBuilder := TStringBuilder.Create;
  try
    VBuilder.Append('SET TERM ^ ;' + CRLF + CRLF);
    for VStatement in pStatements do
      VBuilder.Append(AdjustLineBreaks(VStatement, tlbsCRLF) + CRLF + '^' + CRLF + CRLF);
    VBuilder.Append('SET TERM ; ^' + CRLF);
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

procedure AddFact(var pFacts: TArray<TRgFact>; const pKey, pField, pValue: string);
var
  VFact: TRgFact;
begin
  VFact.Key := pKey;
  VFact.Field := pField;
  VFact.Value := pValue;
  pFacts := pFacts + [VFact];
end;

function ParamFact(const pObject: TRgObject): string;
var
  VParam: TRgParam;
begin
  Result := '';
  for VParam in pObject.Params do
    Result := Result + (if Result = '' then '' else ', ') + (if VParam.IsOutput then 'OUT ' else '') + VParam.Name + ' ' + NormaliseSource(VParam.Declaration);
end;

procedure AddObjectFacts(var pFacts: TArray<TRgFact>; const pObject: TRgObject);
var
  VKey: string;
begin
  VKey := ObjectKey(pObject);
  AddFact(pFacts, VKey, 'source', NormaliseSource(pObject.Source));
  if pObject.Declaration <> '' then
    AddFact(pFacts, VKey, 'external', pObject.Declaration);
  case pObject.Kind of
    rgkProcedure, rgkFunction:
      begin
        AddFact(pFacts, VKey, 'params', ParamFact(pObject));
        if pObject.Kind = rgkFunction then
          AddFact(pFacts, VKey, 'returns', NormaliseSource(pObject.Returns) + (if pObject.Deterministic then ' DETERMINISTIC' else ''));
      end;
    rgkPackage: AddFact(pFacts, VKey, 'body', NormaliseSource(pObject.BodySource));
    rgkView: AddFact(pFacts, VKey, 'columns', string.Join(', ', pObject.ViewColumns));
    rgkTrigger:
      begin
        AddFact(pFacts, VKey, 'relation', pObject.Relation);
        AddFact(pFacts, VKey, 'type', IntToStr(pObject.TriggerType));
        AddFact(pFacts, VKey, 'position', IntToStr(pObject.Position));
        AddFact(pFacts, VKey, 'active', if pObject.Inactive then '0' else '1');
      end;
  end;
end;

function CompareFacts(const pLeft, pRight: TRgFact): Integer;
begin
  Result := CompareStr(pLeft.Key, pRight.Key);
  if Result = 0 then
    Result := CompareStr(pLeft.Field, pRight.Field);
end;

function ExtractFacts(const pExtract: TRgExtract): TArray<TRgFact>;
var
  VObject: TRgObject;
  VRole, VLine: string;
  VGrant: TRgGrant;
  VComment: TRgComment;
begin
  Result := nil;
  for VObject in pExtract.Objects do
    AddObjectFacts(Result, VObject);
  for VRole in pExtract.Roles do
    AddFact(Result, 'ROLE ' + VRole, 'exists', '1');
  for VGrant in pExtract.Grants do
    AddFact(Result, 'GRANT ' + VGrant.Key, 'exists', '1');
  for VComment in pExtract.Comments do
    AddFact(Result, 'COMMENT ON ' + VComment.Target, 'text', VComment.Text);
  for VLine in pExtract.Dependencies do
    AddFact(Result, 'DEPENDENCY ' + VLine, 'exists', '1');
  TArray.Sort<TRgFact>(Result, TComparer<TRgFact>.Construct(CompareFacts));
end;

function Shorten(const pText: string): string;
begin
  Result := if Length(pText) > DETAIL_MAX then Copy(pText, 1, DETAIL_MAX) + '...' else pText;
end;

function CompareDifferences(const pLeft, pRight: TRgDifference): Integer;
begin
  Result := CompareStr(pLeft.Key, pRight.Key);
  if Result = 0 then
    Result := Ord(pLeft.Kind) - Ord(pRight.Kind);
  if Result = 0 then
    Result := CompareStr(pLeft.Detail, pRight.Detail);
end;

procedure AddDifference(var pList: TArray<TRgDifference>; pKind: TRgDiffKind; const pKey, pDetail: string);
var
  VDiff: TRgDifference;
begin
  VDiff.Kind := pKind;
  VDiff.Key := pKey;
  VDiff.Detail := pDetail;
  pList := pList + [VDiff];
end;

function FactMap(const pFacts: TArray<TRgFact>): TDictionary<string, string>;
var
  VFact: TRgFact;
begin
  Result := TDictionary<string, string>.Create;
  for VFact in pFacts do
    Result.AddOrSetValue(VFact.Key + #0 + VFact.Field, VFact.Value);
end;

function KeySet(const pFacts: TArray<TRgFact>): TDictionary<string, Boolean>;
var
  VFact: TRgFact;
begin
  Result := TDictionary<string, Boolean>.Create;
  for VFact in pFacts do
    Result.AddOrSetValue(VFact.Key, True);
end;

function CompareExtracts(const pSource, pRebuilt: TRgExtract): TArray<TRgDifference>;
var
  VSourceFacts, VRebuiltFacts: TArray<TRgFact>;
  VSourceKeys, VRebuiltKeys: TDictionary<string, Boolean>;
  VRebuiltValues: TDictionary<string, string>;
  VFact: TRgFact;
  VKey, VValue: string;
begin
  Result := nil;
  VSourceFacts := ExtractFacts(pSource);
  VRebuiltFacts := ExtractFacts(pRebuilt);
  VSourceKeys := KeySet(VSourceFacts);
  VRebuiltKeys := KeySet(VRebuiltFacts);
  VRebuiltValues := FactMap(VRebuiltFacts);
  try
    for VKey in VSourceKeys.Keys do
      if not VRebuiltKeys.ContainsKey(VKey) then
        AddDifference(Result, rdkMiss, VKey, '');
    for VKey in VRebuiltKeys.Keys do
      if not VSourceKeys.ContainsKey(VKey) then
        AddDifference(Result, rdkExtra, VKey, '');
    for VFact in VSourceFacts do
      if VRebuiltKeys.ContainsKey(VFact.Key) then
      begin
        if not VRebuiltValues.TryGetValue(VFact.Key + #0 + VFact.Field, VValue) then
          AddDifference(Result, rdkChanged, VFact.Key, VFact.Field + ': ' + Shorten(VFact.Value) + ' -> (none)')
        else if VValue <> VFact.Value then
          AddDifference(Result, rdkChanged, VFact.Key, VFact.Field + ': ' + Shorten(VFact.Value) + ' -> ' + Shorten(VValue));
      end;
  finally
    VRebuiltValues.Free;
    VRebuiltKeys.Free;
    VSourceKeys.Free;
  end;
  TArray.Sort<TRgDifference>(Result, TComparer<TRgDifference>.Construct(CompareDifferences));
end;

function DifferenceText(const pDifference: TRgDifference): string;
begin
  case pDifference.Kind of
    rdkMiss: Result := 'MISS ' + pDifference.Key;
    rdkExtra: Result := 'EXTRA ' + pDifference.Key;
  else
    Result := 'CHANGED ' + pDifference.Key + ': ' + pDifference.Detail;
  end;
end;

{ ---- legacy UDF declarations and orphaned grants (lane v166 RG-C) ---- }

const
  FT_SMALLINT = 7;
  FT_INTEGER = 8;
  FT_FLOAT = 10;
  FT_DATE = 12;
  FT_TIME = 13;
  FT_CHAR = 14;
  FT_BIGINT = 16;
  FT_BOOLEAN = 23;
  FT_DOUBLE = 27;
  FT_TIMESTAMP = 35;
  FT_VARCHAR = 37;
  FT_CSTRING = 40;
  FT_BLOB = 261;
  SUB_NUMERIC = 1;
  SUB_DECIMAL = 2;
  MECH_VALUE = 0;
  MECH_REFERENCE = 1;
  MECH_DESCRIPTOR = 2;
  MECH_BLOB = 3;
  MECH_SCALAR_ARRAY = 4;
  MECH_REFERENCE_NULL = 5;
  OBJ_RELATION = 0;
  OBJ_VIEW = 1;
  OBJ_TRIGGER = 2;
  OBJ_PROCEDURE = 5;
  OBJ_EXCEPTION = 7;
  OBJ_DOMAIN = 9;
  OBJ_ROLE = 13;
  OBJ_SEQUENCE = 14;
  OBJ_FUNCTION = 15;
  OBJ_PACKAGE = 18;

function UdfIntegerText(const pArg: TRgUdfArg): string;
begin
  if pArg.SubType in [SUB_NUMERIC, SUB_DECIMAL] then
    Exit((if pArg.SubType = SUB_NUMERIC then 'NUMERIC(' else 'DECIMAL(') + IntToStr(pArg.Precision) + ',' +
      IntToStr(-pArg.Scale) + ')');
  Result := if pArg.FieldType = FT_SMALLINT then 'SMALLINT' else if pArg.FieldType = FT_INTEGER then 'INTEGER' else 'BIGINT';
end;

function UdfTypeText(const pArg: TRgUdfArg; out pText: string): Boolean;
var
  VChars: Integer;
  VBase: string;
begin
  pText := '';
  VChars := pArg.Length div Max(pArg.BytesPerChar, 1);
  case pArg.FieldType of
    FT_SMALLINT, FT_INTEGER, FT_BIGINT: pText := UdfIntegerText(pArg);
    FT_FLOAT: pText := 'FLOAT';
    FT_DOUBLE: pText := 'DOUBLE PRECISION';
    FT_DATE: pText := 'DATE';
    FT_TIME: pText := 'TIME';
    FT_TIMESTAMP: pText := 'TIMESTAMP';
    FT_BOOLEAN: pText := 'BOOLEAN';
    FT_BLOB: pText := 'BLOB' + (if pArg.SubType = 0 then '' else ' SUB_TYPE ' + IntToStr(pArg.SubType));
    FT_CHAR, FT_VARCHAR, FT_CSTRING:
      begin
        VBase := if pArg.FieldType = FT_CHAR then 'CHAR' else if pArg.FieldType = FT_VARCHAR then 'VARCHAR' else 'CSTRING';
        pText := VBase + '(' + IntToStr(VChars) + ')' + (if pArg.Charset = '' then '' else ' CHARACTER SET ' + pArg.Charset);
      end;
  end;
  Result := pText <> '';
end;

function UdfDeclaration(const pName, pModule, pEntry: string; pReturnArg: Integer; const pArgs: TArray<TRgUdfArg>;
  out pStatement, pReason: string): Boolean;
var
  VArgs: TArray<TRgUdfArg>;
  VInputs: TArray<string>;
  VText, VReturns, VFree: string;
  VHasReturn: Boolean;
begin
  pStatement := '';
  pReason := '';
  VArgs := Copy(pArgs);
  TArray.Sort<TRgUdfArg>(VArgs, TComparer<TRgUdfArg>.Construct(
    function(const pLeft, pRight: TRgUdfArg): Integer
    begin
      Result := pLeft.Position - pRight.Position;
    end));
  VInputs := nil;
  VReturns := '';
  VHasReturn := False;
  for var VArg in VArgs do
  begin
    if not UdfTypeText(VArg, VText) then
    begin
      pReason := Format('legacy UDF %s: argument %d has type %d, which DECLARE EXTERNAL FUNCTION has no word for',
        [pName, VArg.Position, VArg.FieldType]);
      Exit(False);
    end;
    if VArg.Position = 0 then
    begin
      VHasReturn := True;
      VFree := if VArg.Mechanism < 0 then ' FREE_IT' else '';
      case Abs(VArg.Mechanism) of
        MECH_VALUE: VReturns := VText + ' BY VALUE' + VFree;
        MECH_DESCRIPTOR: VReturns := VText + ' BY DESCRIPTOR' + VFree;
        MECH_REFERENCE, MECH_BLOB: VReturns := VText + VFree;
      else
        pReason := Format('legacy UDF %s: return mechanism %d cannot be declared', [pName, VArg.Mechanism]);
        Exit(False);
      end;
      Continue;
    end;
    case VArg.Mechanism of
      MECH_REFERENCE, MECH_BLOB: VInputs := VInputs + [VText];
      MECH_DESCRIPTOR: VInputs := VInputs + [VText + ' BY DESCRIPTOR'];
      MECH_SCALAR_ARRAY: VInputs := VInputs + [VText + ' BY SCALAR_ARRAY'];
      MECH_REFERENCE_NULL: VInputs := VInputs + [VText + ' NULL'];
    else
      pReason := Format('legacy UDF %s: argument %d mechanism %d cannot be declared', [pName, VArg.Position, VArg.Mechanism]);
      Exit(False);
    end;
  end;
  if pReturnArg > 0 then
    VReturns := 'PARAMETER ' + IntToStr(pReturnArg)
  else if not VHasReturn then
  begin
    pReason := Format('legacy UDF %s: no return argument in the catalog', [pName]);
    Exit(False);
  end;
  pStatement := 'DECLARE EXTERNAL FUNCTION ' + QuoteName(pName) + (if VInputs = nil then '' else ' ' + string.Join(', ', VInputs)) +
    ' RETURNS ' + VReturns + ' ENTRY_POINT ' + QuoteText(pEntry) + ' MODULE_NAME ' + QuoteText(pModule);
  Result := True;
end;

function KnownLetter(pType: Integer): string;
begin
  case pType of
    OBJ_RELATION, OBJ_VIEW: Result := 'R';
    OBJ_TRIGGER: Result := 'T';
    OBJ_PROCEDURE: Result := 'P';
    OBJ_FUNCTION: Result := 'F';
    OBJ_PACKAGE: Result := 'K';
    OBJ_EXCEPTION: Result := 'X';
    OBJ_SEQUENCE: Result := 'G';
    OBJ_DOMAIN: Result := 'D';
    OBJ_ROLE: Result := 'O';
  else
    Result := ''; { users, PUBLIC and the rest: not judged }
  end;
end;

function OrphanGrantReason(pUserType: Integer; const pUser: string; pObjectType: Integer; const pObject: string;
  const pKnown: TArray<string>): string;
var
  VFound: Integer;
begin
  Result := '';
  if (KnownLetter(pUserType) <> '') and not TArray.BinarySearch<string>(pKnown, KnownLetter(pUserType) + pUser, VFound,
    TStringComparer.Ordinal) then
    Exit(Format('grant on %s to %s: the grantee (object type %d) no longer exists', [pObject, pUser, pUserType]));
  if (KnownLetter(pObjectType) <> '') and not TArray.BinarySearch<string>(pKnown, KnownLetter(pObjectType) + pObject, VFound,
    TStringComparer.Ordinal) then
    Exit(Format('grant on %s to %s: the object (object type %d) no longer exists', [pObject, pUser, pObjectType]));
end;

function UngrantableReason(const pPrivilege: string; pObjectType: Integer): string;
const
  PRIV_USAGE = 'G';
begin
  Result := if (pPrivilege = PRIV_USAGE) and (pObjectType = OBJ_DOMAIN) then
    'USAGE on a domain: Firebird 4 has no GRANT USAGE ON DOMAIN (a privilege row of an older engine)' else '';
end;

end.
