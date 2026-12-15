unit DRagLint.FieldRepo.EnumAlter;

{ drag-lint 1.65 lane ORMT-C -- ORM3 enum tool E3: plans the move of CHAR(1) / SMALLINT enum columns to the byte
  domain D_BYTETAG (BINARY(1)) and writes it as reviewable isql scripts (forward + rollback) and a report.
  Pure: no database, no FireDAC, no file access. The verb is `repo alter-table --to-bytetag`
  (DRagLint.CLI.RepoAlter). drag-lint NEVER runs the scripts.

  Input: the JSON of `repo enum-candidates` (format enum-candidates/1): the column's SQL type and the database's
  distinct values. The default code -> byte map is the one `repo enum-gen` (DRagLint.FieldRepo.EnumGen) gives the
  generated enum: ordinal = stored code ('A' = 65, -1 = 255), so the bytes the scripts write are the ordinals of
  the generated enum. `--map` names the columns to move and may override or add codes (owner PLAN-163 E3: a
  remap only where the owner asks for one).

  Convention of repo regen-plan: change ids, data-losing changes BLOCKED until their own id is in --select, `all`
  (the default) never selects a BLOCKED change. }

interface

uses
  System.SysUtils
  ;

const
  /// <summary>The target domain (ORM3 MS1.SQL: CREATE DOMAIN D_BYTETAG AS BINARY(1)).</summary>
  ENUM_ALTER_DOMAIN = 'D_BYTETAG';
  /// <summary>Suffix of the new byte column while the copy runs (renamed to the old name by drop-old-column).</summary>
  ENUM_ALTER_TEMP_SUFFIX = '_BT';
  /// <summary>Suffix of the text column the rollback script rebuilds.</summary>
  ENUM_ALTER_BACK_SUFFIX = '_CH';
  /// <summary>Change id prefix: add the byte column and copy the bytes.</summary>
  ENUM_ALTER_ID_CONVERT = 'bytetag-column:';
  /// <summary>Change id prefix: drop the old column and give the byte column its name (always BLOCKED).</summary>
  ENUM_ALTER_ID_DROP = 'drop-old-column:';

type
  /// <summary>What a change does.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.IsSelected (DRagLint.FieldRepo.EnumAlter.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlterChangeKind = (
    /// <summary>ADD the byte column, UPDATE it from the old one by the code map.</summary>
    eakConvert,
    /// <summary>DROP the old column, rename the byte column to the old name.</summary>
    eakDropOld
  );

  /// <summary>One stored code and the byte it becomes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.CodesText (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.CopyBlock (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.PutCode (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlterColumn.ByteOf (DRagLint.FieldRepo.EnumAlter.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlterCode = record
    /// <summary>The stored code as text: 'A' for a text column, '-1' for an integer one.</summary>
    Code: string;
    /// <summary>The byte 0..255.</summary>
    Value: Integer;
    /// <summary>True when --map gave it, False when it is the enum-gen ordinal.</summary>
    FromMap: Boolean;
  end;

  /// <summary>One column the plan moves to D_BYTETAG.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.BuildColumn (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.ColumnName (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.PutCode (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.SqlCode (DRagLint.FieldRepo.EnumAlter.pas) ? (+9 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlterColumn = record
    /// <summary>Table name as the input spells it.</summary>
    Table: string;
    /// <summary>Column name as the input spells it.</summary>
    Column: string;
    /// <summary>The SQL type now (CHAR(1), SMALLINT ...); the rollback rebuilds this type.</summary>
    SqlType: string;
    /// <summary>The Delphi enum type of the column ('' when none is known).</summary>
    EnumType: string;
    /// <summary>The enum-candidates identity (FIELD:STATUS).</summary>
    Identity: string;
    /// <summary>True for a text column, False for an integer one.</summary>
    IsText: Boolean;
    /// <summary>The code map, enum-gen ordinals first, --map entries after (an override replaces in place).</summary>
    Codes: TArray<TEnumAlterCode>;
    /// <summary>Database distinct values, 'value=count', as the input lists them.</summary>
    DbValues: TArray<string>;
    /// <summary>Rows holding NULL (they stay NULL).</summary>
    DbNulls: Integer;
    /// <summary>False when the input carries no database values for the column.</summary>
    DbChecked: Boolean;
    /// <summary>'' or why the map loses data (two codes, one byte).</summary>
    Lossy: string;
    /// <summary>The byte of a code.</summary>
    /// <param name="pCode">The stored code as text.</param>
    /// <param name="pByte">The byte, when found.</param>
    /// <returns>True when the map has the code.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumAlter.BuildColumn (DRagLint.FieldRepo.EnumAlter.pas)</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: Codes</para>
    /// <para>Mutates: pByte (out)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ByteOf(const pCode: string; out pByte: Integer): Boolean;
  end;

  /// <summary>One change of the plan.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.AddChanges (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.StateText (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.IsSelected (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.UnselectedBlocked (DRagLint.FieldRepo.EnumAlter.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlterChange = record
    /// <summary>bytetag-column:T.C or drop-old-column:T.C.</summary>
    Id: string;
    /// <summary>What it does.</summary>
    Kind: TEnumAlterChangeKind;
    /// <summary>Index into TEnumAlterPlan.Columns.</summary>
    ColumnIndex: Integer;
    /// <summary>'' or why it is BLOCKED (it loses data; only its own id in --select selects it).</summary>
    Blocked: string;
    /// <summary>True when the scripts carry it.</summary>
    Selected: Boolean;
  end;

  /// <summary>The plan: columns, changes, refusals.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.AddChanges (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.ApplySelect (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (DRagLint.FieldRepo.EnumAlter.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoAlter, DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlterPlan = record
    /// <summary>The columns that can move.</summary>
    Columns: TArray<TEnumAlterColumn>;
    /// <summary>Two changes per column, convert then drop-old.</summary>
    Changes: TArray<TEnumAlterChange>;
    /// <summary>Columns or --select ids left out, one line each.</summary>
    Refusals: TArray<string>;
    /// <summary>The number of BLOCKED changes not selected.</summary>
    /// <returns>How many entries of Changes are BLOCKED and not selected (0 = the plan can be written as is).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumAlter.TEnumAlter.Report (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.ResultCode (DRagLint.FieldRepo.EnumAlter.pas)</para>
    /// <para>Reads: Changes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.IsSelected"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.ResultCode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnselectedBlocked: Integer;
    /// <summary>True when the change of that kind for that column is selected.</summary>
    /// <param name="pColumnIndex">Index into Columns.</param>
    /// <param name="pKind">The change kind.</param>
    /// <returns>True when selected.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumAlter.ApplySelect (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.AlterScript (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.RollbackScript (DRagLint.FieldRepo.EnumAlter.pas)</para>
    /// <para>Returns: False</para>
    /// <para>Reads: Changes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.ResultCode"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.UnselectedBlocked"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsSelected(pColumnIndex: Integer; pKind: TEnumAlterChangeKind): Boolean;
    /// <summary>The verb's exit code: 2 refusals, 1 BLOCKED changes not selected, 0 otherwise.</summary>
    /// <returns>0, 1 or 2.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.UnselectedBlocked</para>
    /// <para>Returns: if UnselectedBlocked &gt; 0 then EXIT_BLOCKED</para>
    /// <para>Reads: Refusals</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.UnselectedBlocked"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.IsSelected"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResultCode: Integer;
  end;

  /// <summary>One --map entry: TABLE.COLUMN[=TEnumType][:CODE=BYTE[,CODE=BYTE...]].</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.BuildColumn (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.ParseCodes (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.TEnumAlter.ParseMap (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (DRagLint.FieldRepo.EnumAlter.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlterMapEntry = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Column name.</summary>
    Column: string;
    /// <summary>Enum type name, '' when not given.</summary>
    EnumType: string;
    /// <summary>Explicit codes (a '#nn' code is the character nn).</summary>
    Codes: TArray<string>;
    /// <summary>Their bytes, same index as Codes.</summary>
    Bytes: TArray<Integer>;
  end;

  /// <summary>E3: plans a CHAR(1) / SMALLINT -> D_BYTETAG move and prints the scripts and the report.</summary>
  /// <remarks>
  /// Stateless; class methods only; thread-safe. Output is 7-bit ASCII with CRLF line ends and the same
  /// bytes for the same inputs.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumAlter = class
  public
    /// <summary>Parses --map: entries separated by ';', each TABLE.COLUMN[=TEnumType][:CODE=BYTE[,CODE=BYTE...]].</summary>
    /// <param name="pMap">The --map value.</param>
    /// <returns>The entries in the given order.</returns>
    /// <exception cref="EEnumAlterError">Raised for an entry without TABLE.COLUMN, a code without '=', a byte
    /// outside 0..255, or a column named twice.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (DRagLint.FieldRepo.EnumAlter.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.FieldRepo.EnumAlter.ParseCodes, Pos, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Split/2, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 27 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.ParseCodes"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ParseMap(const pMap: string): TArray<TEnumAlterMapEntry>; static;
    /// <summary>Builds the plan for the --map columns.</summary>
    /// <param name="pJson">An enum-candidates/1 document.</param>
    /// <param name="pMap">--map (ParseMap); names the columns to move.</param>
    /// <param name="pSelect">--select: comma-separated change ids and/or 'all'; '' = all. 'all' never selects a
    /// BLOCKED change.</param>
    /// <returns>The plan. A column that cannot move (not in the input, a type other than CHAR(1) / VARCHAR(1) /
    /// SMALLINT / INTEGER, no code map, a database value without a byte) is a refusal, never a guess.</returns>
    /// <exception cref="EEnumAlterError">Raised when pJson is not enum-candidates/1 or pMap is empty or bad.</exception>
    /// <exception cref="EEnumGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.EnumGen.TEnumGen.Plan: input is not an</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas)</para>
    /// <para>Calls: Default, DRagLint.FieldRepo.EnumAlter.AddChanges, DRagLint.FieldRepo.EnumAlter.ApplySelect, DRagLint.FieldRepo.EnumAlter.BuildColumn, DRagLint.FieldRepo.EnumAlter.FindColumn, DRagLint.FieldRepo.EnumAlter.IsAsciiName, DRagLint.FieldRepo.EnumAlter.JsonArr, DRagLint.FieldRepo.EnumAlter.JsonStr, DRagLint.FieldRepo.EnumAlter.TEnumAlter.ParseMap, DRagLint.FieldRepo.EnumGen.TEnumGen.Plan, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.Create/1, System.SysUtils.Format/2, TJSONObject</para>
    /// <para>Returns: Default(TEnumAlterPlan)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.AddChanges"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.ApplySelect"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.BuildColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.FindColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.IsAsciiName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Plan(const pJson, pMap, pSelect: string): TEnumAlterPlan; static;
    /// <summary>The forward isql script: domain check, then per selected change the guard, ADD, UPDATE CASE, the
    /// copy check, and (drop-old-column) DROP + rename.</summary>
    /// <param name="pPlan">From Plan.</param>
    /// <returns>SQL text, CRLF.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumAlter.Add, DRagLint.FieldRepo.EnumAlter.ColumnName, DRagLint.FieldRepo.EnumAlter.CopyBlock, DRagLint.FieldRepo.EnumAlter.Joined, DRagLint.FieldRepo.EnumAlter.QuoteIdent, DRagLint.FieldRepo.EnumAlter.ScriptHeader, DRagLint.FieldRepo.EnumAlter.SwapBlock, DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.IsSelected, System.Classes.TStringList.Create/0, System.SysUtils.Format/2</para>
    /// <para>Returns: Joined(VLines)</para>
    /// <para>SQL: reads RDB$DATABASE</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.Add"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.ColumnName"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.CopyBlock"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.Joined"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.QuoteIdent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function AlterScript(const pPlan: TEnumAlterPlan): string; static;
    /// <summary>The rollback isql script: undoes every selected change, last column first.</summary>
    /// <param name="pPlan">From Plan.</param>
    /// <returns>SQL text, CRLF.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumAlter.Add, DRagLint.FieldRepo.EnumAlter.ColumnName, DRagLint.FieldRepo.EnumAlter.CopyBlock, DRagLint.FieldRepo.EnumAlter.Joined, DRagLint.FieldRepo.EnumAlter.QuoteIdent, DRagLint.FieldRepo.EnumAlter.ScriptHeader, DRagLint.FieldRepo.EnumAlter.SwapBlock, DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.IsSelected, System.Classes.TStringList.Create/0, System.SysUtils.Format/2</para>
    /// <para>Returns: Joined(VLines)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.Add"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.ColumnName"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.CopyBlock"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.Joined"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.QuoteIdent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RollbackScript(const pPlan: TEnumAlterPlan): string; static;
    /// <summary>The report: per column the map, the database values, each change with its state; refusals; what the
    /// input does not say; a summary line.</summary>
    /// <param name="pPlan">From Plan.</param>
    /// <returns>Lines ending in CRLF.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoExceptionsSync (DRagLint.CLI.pas) ?, DRagLint.CLI.RepoAlter.RunRepoAlterToBytetag (DRagLint.CLI.RepoAlter.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumAlter.Add, DRagLint.FieldRepo.EnumAlter.CodesText, DRagLint.FieldRepo.EnumAlter.ColumnName, DRagLint.FieldRepo.EnumAlter.Joined, DRagLint.FieldRepo.EnumAlter.StateText, DRagLint.FieldRepo.EnumAlter.TEnumAlterPlan.UnselectedBlocked, System.Classes.TStringList.Create/0, System.SysUtils.Format/2, System.SysUtils.IntToStr/1</para>
    /// <para>Returns: Joined(VLines)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.Add"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.CodesText"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.ColumnName"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.Joined"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumAlter.StateText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Report(const pPlan: TEnumAlterPlan): string; static;
  end;

  /// <summary>Raised for an input that is not enum-candidates/1 or a bad --map / --select.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.EnumAlter.ParseCodes (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.ParseMap (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (DRagLint.FieldRepo.EnumAlter.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EEnumAlterError = class(Exception);

implementation

uses
  System.Classes
  , System.JSON
  , System.RegularExpressions
  , DRagLint.FieldRepo.EnumGen  // dl:ok uses-global-census@4b98 -- REVIEWED 2026-12-03 INT-165: reads EnumGen's kind constants on purpose: the default map must agree with enum-gen
  ;

const
  CRLF = #13#10;
  BYTE_MAX = 255;
  TEXT_MIN = 32;
  TEXT_MAX = 126;
  EXIT_OK = 0;
  EXIT_BLOCKED = 1;
  EXIT_REFUSED = 2;
  HEX_DIGITS = 2;
  SELECT_ALL = 'all';
  ARROW = ' -> ';

{ ---- records ---- }

function TEnumAlterColumn.ByteOf(const pCode: string; out pByte: Integer): Boolean;
begin
  for var VCode: TEnumAlterCode in Codes do
    if VCode.Code = pCode then
    begin
      pByte:= VCode.Value;
      Exit(True);
    end;
  pByte:= -1;
  Result:= False;
end;

function TEnumAlterPlan.UnselectedBlocked: Integer;
begin
  Result:= 0;
  for var VChange: TEnumAlterChange in Changes do
    if (VChange.Blocked <> '') and not VChange.Selected then Inc(Result);
end;

function TEnumAlterPlan.IsSelected(pColumnIndex: Integer; pKind: TEnumAlterChangeKind): Boolean;
begin
  for var VChange: TEnumAlterChange in Changes do
    if (VChange.ColumnIndex = pColumnIndex) and (VChange.Kind = pKind) then Exit(VChange.Selected);
  Result:= False;
end;

function TEnumAlterPlan.ResultCode: Integer;
begin
  if Refusals <> nil then Exit(EXIT_REFUSED);
  Result:= if UnselectedBlocked > 0 then EXIT_BLOCKED else EXIT_OK;
end;

{ ---- small helpers ---- }

function JsonStr(pObj: TJSONObject; const pKey: string): string;
var
  VValue: TJSONValue;
begin
  VValue:= pObj.GetValue(pKey);
  Result:= if VValue = nil then '' else VValue.Value;
end;

function JsonArr(pObj: TJSONObject; const pKey: string): TJSONArray;
var
  VValue: TJSONValue;
begin
  VValue:= pObj.GetValue(pKey);
  Result:= if VValue is TJSONArray then TJSONArray(VValue) else nil;
end;

{ A '#nn' code (more than one character) is the character nn; anything else is itself. }
function DecodeCode(const pCode: string): string;
var
  VOrd: Integer;
begin
  Result:= pCode;
  if (Length(pCode) > 1) and (pCode[1] = '#') and TryStrToInt(Copy(pCode, 2, MaxInt), VOrd) and (VOrd >= 0) and (VOrd <= BYTE_MAX) then
    Result:= Char(VOrd);
end;

{ The code as the report shows it: printable text as is, other characters as #nn. }
function ShowCode(const pCode: string): string;
begin
  Result:= pCode;
  if (Length(pCode) = 1) and ((Ord(pCode[1]) < TEXT_MIN) or (Ord(pCode[1]) > TEXT_MAX)) then
    Result:= '#' + IntToStr(Ord(pCode[1]));
end;

{ An identifier as SQL: plain when it is an upper-case regular name, else double-quoted. }
function QuoteIdent(const pName: string): string;
begin
  Result:= if TRegEx.IsMatch(pName, '^[A-Z][A-Z0-9_$]*$') then pName else '"' + pName.Replace('"', '""') + '"';
end;

function HexByte(pByte: Integer): string;
begin
  Result:= 'X''' + IntToHex(pByte, HEX_DIGITS) + '''';
end;

{ A code as an SQL literal of the old column's type. }
function SqlCode(const pColumn: TEnumAlterColumn; const pCode: string): string;
begin
  if not pColumn.IsText then Exit(pCode);
  if (Ord(pCode[1]) < TEXT_MIN) or (Ord(pCode[1]) > TEXT_MAX) then Exit('ASCII_CHAR(' + IntToStr(Ord(pCode[1])) + ')');
  Result:= '''' + pCode.Replace('''', '''''') + '''';
end;

function NormType(const pSqlType: string): string;
begin
  Result:= UpperCase(pSqlType).Replace(' ', '');
end;

function IsTextType(const pSqlType: string): Boolean;
var
  VType: string;
begin
  VType:= NormType(pSqlType);
  Result:= VType.StartsWith('CHAR(1)') or VType.StartsWith('VARCHAR(1)');
end;

function IsIntegerType(const pSqlType: string): Boolean;
var
  VType: string;
begin
  VType:= NormType(pSqlType);
  Result:= (VType = 'SMALLINT') or (VType = 'INTEGER');
end;

{ The canonical form of a code for its column kind: an integer as decimal; '' when it is not a valid code. }
function CanonCode(pIsText: Boolean; const pCode: string): string;
var
  VInt: Integer;
begin
  if pIsText then Exit(if Length(pCode) = 1 then pCode else '');
  Result:= if TryStrToInt(pCode, VInt) then IntToStr(VInt) else '';
end;

function ColumnName(const pColumn: TEnumAlterColumn): string;
begin
  Result:= pColumn.Table + '.' + pColumn.Column;
end;

{ ---- ParseMap ---- }

procedure ParseCodes(const pText, pHead: string; var pEntry: TEnumAlterMapEntry);
var
  VEq, VByte: Integer;
  VCode: string;
begin
  for var VPair: string in pText.Split([','], TStringSplitOptions.ExcludeEmpty) do
  begin
    VEq:= VPair.Trim.LastDelimiter('=');
    if VEq < 1 then
      raise EEnumAlterError.CreateFmt('--map %s: "%s" is not CODE=BYTE', [pHead, VPair.Trim]);
    VCode:= DecodeCode(Copy(VPair.Trim, 1, VEq));
    if not TryStrToInt(Copy(VPair.Trim, VEq + 2, MaxInt).Trim, VByte) or (VByte < 0) or (VByte > BYTE_MAX) then
      raise EEnumAlterError.CreateFmt('--map %s: the byte of "%s" is not 0..255', [pHead, VPair.Trim]);
    pEntry.Codes:= pEntry.Codes + [VCode];
    pEntry.Bytes:= pEntry.Bytes + [VByte];
  end;
end;

class function TEnumAlter.ParseMap(const pMap: string): TArray<TEnumAlterMapEntry>;
var
  VEntry: TEnumAlterMapEntry;
  VHead, VName: string;
  VColon, VDot, VEq: Integer;
begin
  Result:= nil;
  for var VText: string in pMap.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    if VText.Trim = '' then Continue;
    VEntry:= Default(TEnumAlterMapEntry);
    VColon:= Pos(':', VText);
    VHead:= (if VColon > 0 then Copy(VText, 1, VColon - 1) else VText).Trim;
    VEq:= Pos('=', VHead);
    VName:= if VEq > 0 then Copy(VHead, 1, VEq - 1).Trim else VHead;
    if VEq > 0 then VEntry.EnumType:= Copy(VHead, VEq + 1, MaxInt).Trim;
    VDot:= Pos('.', VName);
    if (VDot < 2) or (VDot = Length(VName)) then
      raise EEnumAlterError.CreateFmt('--map: "%s" does not start with TABLE.COLUMN', [VText.Trim]);
    VEntry.Table:= Copy(VName, 1, VDot - 1).Trim;
    VEntry.Column:= Copy(VName, VDot + 1, MaxInt).Trim;
    if VColon > 0 then ParseCodes(Copy(VText, VColon + 1, MaxInt), VName, VEntry);
    for var VSeen: TEnumAlterMapEntry in Result do
      if SameText(VSeen.Table, VEntry.Table) and SameText(VSeen.Column, VEntry.Column) then
        raise EEnumAlterError.CreateFmt('--map names %s twice', [VName]);
    Result:= Result + [VEntry];
  end;
end;

{ ---- Plan ---- }

type
  { One candidate column found in the input. }
  TFoundColumn = record
    Identity: string;
    Table: string;
    Column: string;
    Obj: TJSONObject;
  end;

function FindColumn(pCandidates: TJSONArray; const pTable, pColumn: string; out pFound: TFoundColumn): Boolean;
var
  VCand: TJSONObject;
  VCols: TJSONArray;
begin
  pFound:= Default(TFoundColumn);
  if pCandidates = nil then Exit(False);
  for var VItem: TJSONValue in pCandidates do
  begin
    if VItem is not TJSONObject then Continue;
    VCand:= TJSONObject(VItem);
    if not SameText(JsonStr(VCand, 'field'), pColumn) then Continue;
    VCols:= JsonArr(VCand, 'columns');
    if VCols = nil then Continue;
    for var VCol: TJSONValue in VCols do
      if (VCol is TJSONObject) and SameText(JsonStr(TJSONObject(VCol), 'table'), pTable) then
      begin
        pFound.Identity:= JsonStr(VCand, 'identity');
        pFound.Table:= JsonStr(TJSONObject(VCol), 'table');
        pFound.Column:= JsonStr(VCand, 'field');
        pFound.Obj:= TJSONObject(VCol);
        Exit(True);
      end;
  end;
  Result:= False;
end;

function FindSpec(const pGen: TEnumGenPlan; const pIdentity: string; out pSpec: TEnumGenSpec): Boolean;
begin
  for var VSpec: TEnumGenSpec in pGen.Specs do
    if SameText(VSpec.Identity, pIdentity) then
    begin
      pSpec:= VSpec;
      Exit(True);
    end;
  pSpec:= Default(TEnumGenSpec);
  Result:= False;
end;

function SkipReason(const pGen: TEnumGenPlan; const pIdentity: string): string;
begin
  for var VSkip: TEnumGenSkip in pGen.Skips do
    if SameText(VSkip.Identity, pIdentity) then Exit(VSkip.Reason);
  Result:= 'no enum-gen enum';
end;

procedure PutCode(var pColumn: TEnumAlterColumn; const pCode: string; pByte: Integer; pFromMap: Boolean);
var
  VCode: TEnumAlterCode;
begin
  VCode.Code:= pCode;
  VCode.Value:= pByte;
  VCode.FromMap:= pFromMap;
  for var VI: Integer:= 0 to High(pColumn.Codes) do
    if pColumn.Codes[VI].Code = pCode then
    begin
      pColumn.Codes[VI]:= VCode;
      Exit;
    end;
  pColumn.Codes:= pColumn.Codes + [VCode];
end;

{ '' when every code has its own byte; else 'A,Z -> 65; ...'. }
function LossyText(const pColumn: TEnumAlterColumn): string;
var
  VSame: string;
begin
  Result:= '';
  for var VI: Integer:= 0 to High(pColumn.Codes) do
  begin
    VSame:= '';
    for var VJ: Integer:= 0 to High(pColumn.Codes) do
      if (pColumn.Codes[VJ].Value = pColumn.Codes[VI].Value) and (VJ <> VI) then
      begin
        if VJ < VI then
        begin
          VSame:= '';
          Break;
        end;
        VSame:= VSame + ',' + ShowCode(pColumn.Codes[VJ].Code);
      end;
    if VSame <> '' then
      Result:= Result + (if Result = '' then '' else '; ') + ShowCode(pColumn.Codes[VI].Code) + VSame + ARROW +
        IntToStr(pColumn.Codes[VI].Value);
  end;
end;

{ Fills pColumn from the input column and the map; '' = usable, else the refusal. }
function BuildColumn(const pFound: TFoundColumn; const pEntry: TEnumAlterMapEntry; const pGen: TEnumGenPlan;
  out pColumn: TEnumAlterColumn): string;
var
  VSpec: TEnumGenSpec;
  VHasSpec: Boolean;
  VCode, VUnmapped: string;
  VByte: Integer;
  VValues: TJSONArray;
begin
  pColumn:= Default(TEnumAlterColumn);
  pColumn.Table:= pFound.Table;
  pColumn.Column:= pFound.Column;
  pColumn.Identity:= pFound.Identity;
  pColumn.SqlType:= JsonStr(pFound.Obj, 'sqlType');
  if NormType(pColumn.SqlType).Contains('BINARY') or SameText(pColumn.SqlType, ENUM_ALTER_DOMAIN) then
    Exit(Format('%s is already a byte column (%s)', [ColumnName(pColumn), pColumn.SqlType]));
  if not IsTextType(pColumn.SqlType) and not IsIntegerType(pColumn.SqlType) then
    Exit(Format('%s is %s: only CHAR(1), VARCHAR(1), SMALLINT or INTEGER columns move to %s',
      [ColumnName(pColumn), if pColumn.SqlType = '' then '(no SQL type in the input)' else pColumn.SqlType, ENUM_ALTER_DOMAIN]));
  pColumn.IsText:= IsTextType(pColumn.SqlType);
  VHasSpec:= FindSpec(pGen, pFound.Identity, VSpec);
  pColumn.EnumType:= pEntry.EnumType;
  if pColumn.EnumType = '' then pColumn.EnumType:= JsonStr(pFound.Obj, 'enumType');
  if (pColumn.EnumType = '') and VHasSpec then pColumn.EnumType:= VSpec.TypeName;
  { enum-gen's map only when the kinds agree: a text enum on an integer column (or the reverse) is not its code set }
  if VHasSpec and ((VSpec.Kind = egText) = pColumn.IsText) then
    for var VMember: TEnumGenMember in VSpec.Members do
      if VMember.Kind = gmCode then PutCode(pColumn, CanonCode(pColumn.IsText, VMember.Code), VMember.Ordinal, False);
  for var VI: Integer:= 0 to High(pEntry.Codes) do
  begin
    VCode:= CanonCode(pColumn.IsText, pEntry.Codes[VI]);
    if VCode = '' then
      Exit(Format('--map %s: "%s" is not a %s code', [ColumnName(pColumn), pEntry.Codes[VI],
        if pColumn.IsText then 'one-character' else 'integer']));
    PutCode(pColumn, VCode, pEntry.Bytes[VI], True);
  end;
  if pColumn.Codes = nil then
    Exit(Format('%s has no code map: enum-gen made no enum for %s (%s) and --map names no codes',
      [ColumnName(pColumn), pFound.Identity, SkipReason(pGen, pFound.Identity)]));
  pColumn.DbChecked:= JsonStr(pFound.Obj, 'dbChecked') = 'true';
  pColumn.DbNulls:= StrToIntDef(JsonStr(pFound.Obj, 'dbNulls'), 0);
  VUnmapped:= '';
  VValues:= JsonArr(pFound.Obj, 'dbValues');
  if VValues <> nil then
    for var VItem: TJSONValue in VValues do
      if VItem is TJSONObject then
      begin
        VCode:= JsonStr(TJSONObject(VItem), 'value');
        pColumn.DbValues:= pColumn.DbValues + [ShowCode(VCode) + '=' + JsonStr(TJSONObject(VItem), 'count')];
        if not pColumn.ByteOf(CanonCode(pColumn.IsText, VCode), VByte) then
          VUnmapped:= VUnmapped + ' ' + ShowCode(VCode) + '=' + JsonStr(TJSONObject(VItem), 'count');
      end;
  if VUnmapped <> '' then
    Exit(Format('%s: database values without a byte (value=rows):%s -- fix the data or add them to --map (%s:CODE=BYTE)',
      [ColumnName(pColumn), VUnmapped, ColumnName(pColumn)]));
  pColumn.Lossy:= LossyText(pColumn);
  Result:= '';
end;

procedure AddChanges(var pPlan: TEnumAlterPlan; pIndex: Integer);
var
  VChange: TEnumAlterChange;
  VColumn: TEnumAlterColumn;
begin
  VColumn:= pPlan.Columns[pIndex];
  VChange:= Default(TEnumAlterChange);
  VChange.ColumnIndex:= pIndex;
  VChange.Kind:= eakConvert;
  VChange.Id:= ENUM_ALTER_ID_CONVERT + ColumnName(VColumn);
  if VColumn.Lossy <> '' then
    VChange.Blocked:= 'two codes become one byte (' + VColumn.Lossy + '): the old value cannot be told apart afterwards';
  pPlan.Changes:= pPlan.Changes + [VChange];
  VChange.Kind:= eakDropOld;
  VChange.Id:= ENUM_ALTER_ID_DROP + ColumnName(VColumn);
  VChange.Blocked:= Format('drops %s %s after the copy; only the rollback script rebuilds it from the bytes',
    [VColumn.SqlType, ColumnName(VColumn)]);
  pPlan.Changes:= pPlan.Changes + [VChange];
end;

procedure ApplySelect(var pPlan: TEnumAlterPlan; const pSelect: string);
var
  VTokens: TArray<string>;
  VFound: Boolean;
begin
  VTokens:= (if pSelect.Trim = '' then SELECT_ALL else pSelect).Split([','], TStringSplitOptions.ExcludeEmpty);
  for var VToken: string in VTokens do
  begin
    if SameText(VToken.Trim, SELECT_ALL) then
    begin
      for var VI: Integer:= 0 to High(pPlan.Changes) do
        if pPlan.Changes[VI].Blocked = '' then pPlan.Changes[VI].Selected:= True;
      Continue;
    end;
    VFound:= False;
    for var VI: Integer:= 0 to High(pPlan.Changes) do
      if SameText(pPlan.Changes[VI].Id, VToken.Trim) then
      begin
        pPlan.Changes[VI].Selected:= True;
        VFound:= True;
      end;
    if not VFound then
      pPlan.Refusals:= pPlan.Refusals + [Format('--select: no change "%s" in this plan', [VToken.Trim])];
  end;
  { a drop without its copy would lose the column: refused, and both stay out }
  for var VI: Integer:= 0 to High(pPlan.Changes) do
    if (pPlan.Changes[VI].Kind = eakDropOld) and pPlan.Changes[VI].Selected and
      not pPlan.IsSelected(pPlan.Changes[VI].ColumnIndex, eakConvert) then
    begin
      pPlan.Changes[VI].Selected:= False;
      pPlan.Refusals:= pPlan.Refusals + [Format('--select: %s needs %s%s', [pPlan.Changes[VI].Id, ENUM_ALTER_ID_CONVERT,
        ColumnName(pPlan.Columns[pPlan.Changes[VI].ColumnIndex])])];
    end;
end;

function IsAsciiName(const pText: string): Boolean;
begin
  Result:= True;
  for var VC: Char in pText do
    if Ord(VC) > High(ShortInt) then Exit(False);
end;

class function TEnumAlter.Plan(const pJson, pMap, pSelect: string): TEnumAlterPlan;
var
  VDoc: TJSONValue;
  VCandidates: TJSONArray;
  VEntries: TArray<TEnumAlterMapEntry>;
  VGen: TEnumGenPlan;
  VFound: TFoundColumn;
  VColumn: TEnumAlterColumn;
  VProblem: string;
begin
  Result:= Default(TEnumAlterPlan);
  VEntries:= ParseMap(pMap);
  if VEntries = nil then
    raise EEnumAlterError.Create('give --map "TABLE.COLUMN[=TEnumType][:CODE=BYTE,...][;...]": it names the columns to move');
  VDoc:= TJSONObject.ParseJSONValue(pJson);
  try
    if (VDoc is not TJSONObject) or (JsonStr(TJSONObject(VDoc), 'format') <> ENUMGEN_INPUT_FORMAT) then
      raise EEnumAlterError.Create('the input is not a ' + ENUMGEN_INPUT_FORMAT + ' document (save one with repo enum-candidates --json)');
    VCandidates:= JsonArr(TJSONObject(VDoc), 'candidates');
    VGen:= TEnumGen.Plan(pJson, nil);
    for var VEntry: TEnumAlterMapEntry in VEntries do
    begin
      { REVFIX-165: the scripts are 7-bit ASCII; a name above 127 would be written as '?' and name the wrong identifier }
      if not IsAsciiName(VEntry.Table + VEntry.Column + VEntry.EnumType) then
      begin
        Result.Refusals:= Result.Refusals + [Format('%s.%s has a non-ASCII character: the scripts are 7-bit ASCII', [VEntry.Table, VEntry.Column])];
        Continue;
      end;
      if not FindColumn(VCandidates, VEntry.Table, VEntry.Column, VFound) then
      begin
        Result.Refusals:= Result.Refusals + [Format('%s.%s is not a column of any candidate in the input', [VEntry.Table, VEntry.Column])];
        Continue;
      end;
      VProblem:= BuildColumn(VFound, VEntry, VGen, VColumn);
      if VProblem <> '' then
        Result.Refusals:= Result.Refusals + [VProblem]
      else
      begin
        Result.Columns:= Result.Columns + [VColumn];
        AddChanges(Result, High(Result.Columns));
      end;
    end;
  finally
    VDoc.Free;
  end;
  ApplySelect(Result, pSelect);
end;

{ ---- scripts ---- }

function IntIn(const pValues: TArray<Integer>; pValue: Integer): Boolean;
begin
  for var VValue: Integer in pValues do
    if VValue = pValue then Exit(True);
  Result:= False;
end;

procedure Add(pLines: TStringList; const pLine: string);
begin
  pLines.Add(pLine);
end;

function Joined(pLines: TStringList): string;
var
  VBuf: TStringBuilder;
begin
  VBuf:= TStringBuilder.Create;
  try
    for var VLine: string in pLines do VBuf.Append(VLine).Append(CRLF);
    Result:= VBuf.ToString;
  finally
    VBuf.Free;
  end;
end;

procedure ScriptHeader(pLines: TStringList; const pTitle: string);
begin
  Add(pLines, '/* drag-lint repo alter-table --to-bytetag: ' + pTitle + '.');
  Add(pLines, '   Review before running; drag-lint never runs it. Run with isql against a BACKED-UP database:');
  Add(pLines, '   SET BAIL ON stops at the first error; every "E3 STOP" SELECT fails on purpose when its check fails. */');
  Add(pLines, 'SET BAIL ON;');
  Add(pLines, 'SET AUTODDL ON;');
  Add(pLines, '');
end;

{ Statements that copy pFrom into the new column pTo by the CASE map, with the guards around them. }
procedure CopyBlock(pLines: TStringList; const pColumn: TEnumAlterColumn; const pTo, pToType: string; pForward: Boolean);
var
  VTable, VFrom, VInList: string;
  VSeen: TArray<Integer>;
begin
  VTable:= QuoteIdent(pColumn.Table);
  VFrom:= QuoteIdent(pColumn.Column);
  if pForward then
  begin
    VInList:= '';
    for var VCode: TEnumAlterCode in pColumn.Codes do
      VInList:= VInList + (if VInList = '' then '' else ', ') + SqlCode(pColumn, VCode.Code);
    Add(pLines, '/* stop when a stored value has no byte (the data may have changed since the input was read) */');
    Add(pLines, Format('SELECT CAST(''E3 STOP: %s holds a value without a byte: '' || %s AS INTEGER) FROM %s',
      [ColumnName(pColumn), VFrom, VTable]));
    Add(pLines, Format('  WHERE %s IS NOT NULL AND %s NOT IN (%s);', [VFrom, VFrom, VInList]));
  end;
  Add(pLines, Format('ALTER TABLE %s ADD %s %s;', [VTable, pTo, pToType]));
  Add(pLines, 'COMMIT;');
  Add(pLines, Format('UPDATE %s SET %s = CASE %s', [VTable, pTo, VFrom]));
  VSeen:= nil;
  for var VCode: TEnumAlterCode in pColumn.Codes do
    if pForward then
      Add(pLines, Format('    WHEN %s THEN %s', [SqlCode(pColumn, VCode.Code), HexByte(VCode.Value)]))
    else if not IntIn(VSeen, VCode.Value) then
    begin
      { a lossy map restores the FIRST code of a byte }
      VSeen:= VSeen + [VCode.Value];
      Add(pLines, Format('    WHEN %s THEN %s', [HexByte(VCode.Value), SqlCode(pColumn, VCode.Code)]));
    end;
  Add(pLines, '  END');
  Add(pLines, Format('  WHERE %s IS NOT NULL;', [VFrom]));
  Add(pLines, 'COMMIT;');
  Add(pLines, '/* stop when a non-NULL value did not get its copy (NULL stays NULL) */');
  Add(pLines, Format('SELECT CAST(''E3 STOP: copy into %s.%s incomplete'' AS INTEGER) FROM RDB$DATABASE', [pColumn.Table, pTo]));
  Add(pLines, Format('  WHERE EXISTS (SELECT 1 FROM %s WHERE %s IS NOT NULL AND %s IS NULL);', [VTable, VFrom, pTo]));
end;

procedure SwapBlock(pLines: TStringList; const pColumn: TEnumAlterColumn; const pNew: string);
begin
  Add(pLines, Format('ALTER TABLE %s DROP %s;', [QuoteIdent(pColumn.Table), QuoteIdent(pColumn.Column)]));
  Add(pLines, Format('ALTER TABLE %s ALTER COLUMN %s TO %s;', [QuoteIdent(pColumn.Table), pNew, QuoteIdent(pColumn.Column)]));
  Add(pLines, 'COMMIT;');
end;

class function TEnumAlter.AlterScript(const pPlan: TEnumAlterPlan): string;
var
  VLines: TStringList;
  VColumn: TEnumAlterColumn;
  VTemp: string;
begin
  VLines:= TStringList.Create;
  try
    ScriptHeader(VLines, 'move enum columns to ' + ENUM_ALTER_DOMAIN + ' (BINARY(1))');
    Add(VLines, '/* the domain must exist (ORM3 MS1.SQL: CREATE DOMAIN D_BYTETAG AS BINARY(1)) */');
    Add(VLines, Format('SELECT CAST(''E3 STOP: domain %s does not exist'' AS INTEGER) FROM RDB$DATABASE', [ENUM_ALTER_DOMAIN]));
    Add(VLines, Format('  WHERE NOT EXISTS (SELECT 1 FROM RDB$FIELDS WHERE RDB$FIELD_NAME = ''%s'');', [ENUM_ALTER_DOMAIN]));
    for var VI: Integer:= 0 to High(pPlan.Columns) do
    begin
      VColumn:= pPlan.Columns[VI];
      VTemp:= QuoteIdent(VColumn.Column + ENUM_ALTER_TEMP_SUFFIX);
      Add(VLines, '');
      if not pPlan.IsSelected(VI, eakConvert) then
      begin
        Add(VLines, Format('/* ==== %s%s: not selected, nothing for this column ==== */', [ENUM_ALTER_ID_CONVERT, ColumnName(VColumn)]));
        Continue;
      end;
      Add(VLines, Format('/* ==== %s%s: %s -> %s%s ==== */', [ENUM_ALTER_ID_CONVERT, ColumnName(VColumn), VColumn.SqlType,
        ENUM_ALTER_DOMAIN, if VColumn.EnumType = '' then '' else ', enum ' + VColumn.EnumType]));
      CopyBlock(VLines, VColumn, VTemp, ENUM_ALTER_DOMAIN, True);
      if pPlan.IsSelected(VI, eakDropOld) then
      begin
        Add(VLines, Format('/* ---- %s%s: selected ---- */', [ENUM_ALTER_ID_DROP, ColumnName(VColumn)]));
        SwapBlock(VLines, VColumn, VTemp);
      end
      else
        Add(VLines, Format('/* ---- %s%s: BLOCKED, not selected -- %s stays, the bytes are in %s.%s ---- */',
          [ENUM_ALTER_ID_DROP, ColumnName(VColumn), ColumnName(VColumn), VColumn.Table, VTemp]));
    end;
    Result:= Joined(VLines);
  finally
    VLines.Free;
  end;
end;

class function TEnumAlter.RollbackScript(const pPlan: TEnumAlterPlan): string;
var
  VLines: TStringList;
  VColumn: TEnumAlterColumn;
  VTemp, VSaved: string;
begin
  VLines:= TStringList.Create;
  try
    ScriptHeader(VLines, 'ROLLBACK of the matching alter.sql (undoes its selected changes, last column first)');
    for var VI: Integer:= High(pPlan.Columns) downto 0 do
    begin
      VColumn:= pPlan.Columns[VI];
      if not pPlan.IsSelected(VI, eakConvert) then Continue;
      VTemp:= QuoteIdent(VColumn.Column + ENUM_ALTER_TEMP_SUFFIX);
      Add(VLines, '');
      if not pPlan.IsSelected(VI, eakDropOld) then
      begin
        Add(VLines, Format('/* ==== undo %s%s: the old column was kept, drop the byte copy ==== */', [ENUM_ALTER_ID_CONVERT, ColumnName(VColumn)]));
        Add(VLines, Format('ALTER TABLE %s DROP %s;', [QuoteIdent(VColumn.Table), VTemp]));
        Add(VLines, 'COMMIT;');
        Continue;
      end;
      Add(VLines, Format('/* ==== undo %s%s + %s%s: rebuild %s %s from the bytes ==== */', [ENUM_ALTER_ID_CONVERT,
        ColumnName(VColumn), ENUM_ALTER_ID_DROP, ColumnName(VColumn), VColumn.SqlType, ColumnName(VColumn)]));
      if VColumn.Lossy <> '' then
        Add(VLines, '/* LOSSY map (' + VColumn.Lossy + '): each byte comes back as its FIRST code */');
      { the byte column now carries the old name; the copy goes the other way }
      VSaved:= QuoteIdent(VColumn.Column + ENUM_ALTER_BACK_SUFFIX);
      CopyBlock(VLines, VColumn, VSaved, VColumn.SqlType, False);
      SwapBlock(VLines, VColumn, VSaved);
    end;
    Result:= Joined(VLines);
  finally
    VLines.Free;
  end;
end;

{ ---- report ---- }

function CodesText(const pColumn: TEnumAlterColumn): string;
begin
  Result:= '';
  for var VCode: TEnumAlterCode in pColumn.Codes do
    Result:= Result + ' ' + ShowCode(VCode.Code) + '=' + IntToStr(VCode.Value) + (if VCode.FromMap then '(map)' else '');
end;

function StateText(const pChange: TEnumAlterChange): string;
begin
  if pChange.Blocked <> '' then
    Exit(if pChange.Selected then 'BLOCKED, SELECTED' else 'BLOCKED');
  Result:= if pChange.Selected then 'SELECTED' else 'not selected';
end;

class function TEnumAlter.Report(const pPlan: TEnumAlterPlan): string;
var
  VLines: TStringList;
  VColumn: TEnumAlterColumn;
  VSelected: Integer;
begin
  VLines:= TStringList.Create;
  try
    Add(VLines, Format('repo alter-table --to-bytetag: %d column(s) to %s (BINARY(1)); drag-lint ran nothing, the scripts are for review',
      [Length(pPlan.Columns), ENUM_ALTER_DOMAIN]));
    Add(VLines, 'byte = the repo enum-gen ordinal of the code (''A'' = 65, -1 = 255) unless marked (map)');
    for var VI: Integer:= 0 to High(pPlan.Columns) do
    begin
      VColumn:= pPlan.Columns[VI];
      Add(VLines, '');
      Add(VLines, Format('column %s  %s -> %s  enum %s  (candidate %s)', [ColumnName(VColumn), VColumn.SqlType,
        ENUM_ALTER_DOMAIN, if VColumn.EnumType = '' then '(none)' else VColumn.EnumType, VColumn.Identity]));
      Add(VLines, '  codes:' + CodesText(VColumn));
      if VColumn.DbChecked then
        Add(VLines, '  database: ' + string.Join(' ', VColumn.DbValues) + (if VColumn.DbValues = nil then '' else ' ') +
          'NULL=' + IntToStr(VColumn.DbNulls) + ' (NULL stays NULL)')
      else
        Add(VLines, '  database: values not read -- the script''s first E3 STOP check finds an unmapped row');
      if VColumn.Lossy <> '' then
        Add(VLines, '  LOSSY: ' + VColumn.Lossy);
      for var VChange: TEnumAlterChange in pPlan.Changes do
        if VChange.ColumnIndex = VI then
          Add(VLines, Format('  [%s] %s%s', [StateText(VChange), VChange.Id,
            if VChange.Blocked = '' then '' else ' -- ' + VChange.Blocked + '; name its id in --select']));
    end;
    for var VRefusal: string in pPlan.Refusals do
      Add(VLines, 'REFUSED ' + VRefusal);
    Add(VLines, '');
    Add(VLines, 'not in the input, check before running: NOT NULL, DEFAULT, CHECK constraints, column position and character set;');
    Add(VLines, 'Firebird refuses to DROP a column that a key, index, view, procedure or trigger uses (RDB$DEPENDENCIES);');
    Add(VLines, 'the ORM units still read the old type until repo update-orm / enum-gen follow (E2b).');
    VSelected:= 0;
    for var VChange: TEnumAlterChange in pPlan.Changes do
      if VChange.Selected then Inc(VSelected);
    Add(VLines, Format('summary: columns=%d changes=%d selected=%d blocked-unselected=%d refused=%d',
      [Length(pPlan.Columns), Length(pPlan.Changes), VSelected, pPlan.UnselectedBlocked, Length(pPlan.Refusals)]));
    Result:= Joined(VLines);
  finally
    VLines.Free;
  end;
end;

end.
