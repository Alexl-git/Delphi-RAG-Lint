unit DRagLint.FieldRepo.EnumGen;

{ drag-lint 1.64 lane ENUMGEN -- E4 the enum helper generator (ORM3 enum tools). Input: the JSON of
  `repo enum-candidates` (format enum-candidates/1, DRagLint.FieldRepo.EnumCandReport.ToJson). Output: one
  Delphi unit with, per accepted candidate, an enum type plus a `record helper for` (ToByte / FromByte,
  ToInteger / FromInteger, ToString / FromString, ToCaption, IsValid) and an optional DUnitX unit with a
  round-trip test per enum (bytes, text, fillers, out of range, TComponent stream).
  Pure: no database, no FireDAC, no file access except the legacy-source scan; the verb is
  DRagLint.CLI.RepoEnumGen.

  Owner rules (PLAN-163 addendum, orm3-02 2026-11-30 .. 12-01) the generator keeps:
  * ordinal = stored code. A CHAR(1) code 'A' is ordinal Ord('A') = 65; integers are decimal, a negative
    code is its two's-complement byte (-1 = 255). The enum is declared WITHOUT explicit values (explicit
    values lose RTTI): ordinal 0 not used by a code is `<Name>_Undefined`, every other gap is a named
    filler `<Name>_Filler<n>`. Fillers are never valid.
  * a value outside the set is a bug: FromByte / FromInteger / FromString RAISE the unit's own E<Unit>EnumRange (RangeExcName), TryFrom*
    returns False. Nothing falls back to Low(T). Database values outside the set are reported by the verb,
    never added.
  * an enum that already exists in the legacy sources (a type or a `record helper for` of that name,
    e.g. TTktVerd in MSCTYPES.PAS) is SKIPPED, never regenerated.
  * more than 256 members is refused (cannot happen with byte codes; kept as a guard). }

interface

uses
  System.SysUtils
  ;

const
  /// <summary>The JSON format tag this unit reads (DRagLint.FieldRepo.EnumCandReport.ENUM_CAND_FORMAT).</summary>
  ENUMGEN_INPUT_FORMAT = 'enum-candidates/1';
  /// <summary>Most members one generated enum may have (a byte code).</summary>
  ENUMGEN_MAX_MEMBERS = 256;

type
  /// <summary>Kind of the stored codes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.CodeIdent (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.OrdinalOf (DRagLint.FieldRepo.EnumGen.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGenKind = (
    /// <summary>One-character text codes; ordinal = Ord(char).</summary>
    egText,
    /// <summary>Integer codes -128..255; ordinal = the byte.</summary>
    egInteger
  );

  /// <summary>Why a member exists.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumGen.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGenMemberKind = (
    /// <summary>A stored code of the candidate.</summary>
    gmCode,
    /// <summary>Ordinal 0 when no code uses it.</summary>
    gmUndefined,
    /// <summary>A gap between codes (never valid).</summary>
    gmFiller
  );

  /// <summary>One member of a planned enum.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumGen.pas) ?, DRagLint.FieldRepo.EnumAlter.BuildColumn (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumGen.BuildMembers (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.SetOfValid (DRagLint.FieldRepo.EnumGen.pas) ?, DRagLint.FieldRepo.EnumGen.TEnumGenSpec.CodeCount (DRagLint.FieldRepo.EnumGen.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter, DRagLint.FieldRepo.EnumGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGenMember = record
    /// <summary>Delphi identifier, unique case-insensitively within the unit.</summary>
    Name: string;
    /// <summary>Ordinal = stored byte.</summary>
    Ordinal: Integer;
    /// <summary>Why it exists.</summary>
    Kind: TEnumGenMemberKind;
    /// <summary>The legacy code as text ('A', '3', '-1'); '' for a non-code member.</summary>
    Code: string;
    /// <summary>The caption (DFM, aligned by value); '' when none.</summary>
    Caption: string;
  end;

  /// <summary>One enum the generator will emit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumGen.pas) ?, DRagLint.FieldRepo.EnumAlter.BuildColumn (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.FindSpec (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumGen.BuildMembers (DRagLint.FieldRepo.EnumGen.pas) ?, DRagLint.FieldRepo.EnumGen.TEnumGen.Plan (DRagLint.FieldRepo.EnumGen.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter, DRagLint.FieldRepo.EnumGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGenSpec = record
    /// <summary>The candidate identity (FIELD:STATUS ...).</summary>
    Identity: string;
    /// <summary>The Delphi type name (TStatus).</summary>
    TypeName: string;
    /// <summary>Kind of the codes.</summary>
    Kind: TEnumGenKind;
    /// <summary>Every member by ordinal 0..max, contiguous.</summary>
    Members: TArray<TEnumGenMember>;
    /// <summary>True when a code is negative (ToInteger decodes ordinals above 127).</summary>
    HasNegative: Boolean;
    /// <summary>Columns the candidate maps to, as TABLE.COLUMN-less table names, for the doc comment.</summary>
    Tables: TArray<string>;
    /// <summary>Database values outside the code set, 'value=count' (reported, never added).</summary>
    OutOfSet: TArray<string>;
    /// <summary>The name prefix of the members (the type name without its leading T).</summary>
    Prefix: string;
    /// <summary>The number of members with Kind gmCode.</summary>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumGen.EmitEnumDecl (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.EmitTestsFor (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.TEnumGen.Summary (DRagLint.FieldRepo.EnumGen.pas)</para>
    /// <para>Reads: Members</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGenSpec.MaxOrdinal"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CodeCount: Integer;
    /// <summary>The highest ordinal.</summary>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: Length(Members) - 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumGen.EmitEnumDecl (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.EmitTestsFor (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.TEnumGen.Summary (DRagLint.FieldRepo.EnumGen.pas)</para>
    /// <para>Reads: Members</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGenSpec.CodeCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MaxOrdinal: Integer;
  end;

  /// <summary>A candidate the generator did not turn into an enum, and why.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumAlter.SkipReason (DRagLint.FieldRepo.EnumAlter.pas), DRagLint.FieldRepo.EnumGen.TEnumGen.Plan.Skip (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.TEnumGen.Summary (DRagLint.FieldRepo.EnumGen.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumAlter, DRagLint.FieldRepo.EnumGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGenSkip = record
    /// <summary>The candidate identity.</summary>
    Identity: string;
    /// <summary>The reason, one line.</summary>
    Reason: string;
  end;

  /// <summary>The result of planning a JSON.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoEnumGen.RunRepoEnumGenVerb (DRagLint.CLI.RepoEnumGen.pas) ?, DRagLint.FieldRepo.EnumAlter.BuildColumn (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.FindSpec (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumAlter.SkipReason (DRagLint.FieldRepo.EnumAlter.pas) ?, DRagLint.FieldRepo.EnumGen.TEnumGen.Plan (DRagLint.FieldRepo.EnumGen.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumGen, DRagLint.FieldRepo.EnumAlter, DRagLint.FieldRepo.EnumGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGenPlan = record
    /// <summary>Enums to generate.</summary>
    Specs: TArray<TEnumGenSpec>;
    /// <summary>Candidates left out.</summary>
    Skips: TArray<TEnumGenSkip>;
  end;

  /// <summary>E4: plans and prints generated enum units.</summary>
  /// <remarks>
  /// Stateless; class methods only; thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoEnumGen.LegacyTypeNames.Add (DRagLint.CLI.RepoEnumGen.pas), DRagLint.CLI.RepoEnumGen.RunRepoEnumGenVerb (DRagLint.CLI.RepoEnumGen.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (DRagLint.FieldRepo.EnumAlter.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumGen, DRagLint.FieldRepo.EnumAlter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumGen = class
  public
    /// <summary>The type names a legacy source declares as an enum or extends with a record helper.</summary>
    /// <param name="pSource">Delphi source text.</param>
    /// <returns>Type names (T..., original case), first-seen order, no duplicates.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumGen.LegacyTypeNames.Add (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: Contains, DRagLint.FieldRepo.EnumGen.TEnumGen.ScanTypeNames.AddName</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.ScanTypeNames.AddName"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateTests"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.Plan"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.RangeExcName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ScanTypeNames(const pSource: string): TArray<string>; static;
    /// <summary>Turns the candidates of an enum-candidates/1 JSON into enum specs.</summary>
    /// <param name="pJson">The JSON text (the ToJson output).</param>
    /// <param name="pExistingTypes">Type names that already exist in legacy code (ScanTypeNames); those are skipped.</param>
    /// <returns>The specs to generate and the candidates skipped with a reason. Low-confidence candidates are
    /// skipped; a candidate whose codes cannot be a byte enum is skipped with the reason.</returns>
    /// <exception cref="EEnumGenError">Raised when pJson is not an enum-candidates/1 document.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumGen.RunRepoEnumGenVerb (DRagLint.CLI.RepoEnumGen.pas), DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (DRagLint.FieldRepo.EnumAlter.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.FieldRepo.EnumGen.BuildMembers, DRagLint.FieldRepo.EnumGen.CaptionOf, DRagLint.FieldRepo.EnumGen.Contains, DRagLint.FieldRepo.EnumGen.DeriveTypeName, DRagLint.FieldRepo.EnumGen.JsonStr, DRagLint.FieldRepo.EnumGen.JsonStrings, DRagLint.FieldRepo.EnumGen.OrdinalOf, DRagLint.FieldRepo.EnumGen.TEnumGen.Plan.Skip (+9 more)</para>
    /// <para>Returns: Default(TEnumGenPlan)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 101 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.BuildMembers"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.CaptionOf"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.Contains"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.DeriveTypeName"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.JsonStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Plan(const pJson: string; const pExistingTypes: TArray<string>): TEnumGenPlan; static;
    /// <summary>The name of the range exception a generated unit declares: E + the unit name (dots dropped) + EnumRange.</summary>
    /// <param name="pUnitName">The unit name of the generated enum unit.</param>
    /// <returns>The class name; unique per generated unit, so two generated units in one uses list never share or hide each other's exception.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateTests (DRagLint.FieldRepo.EnumGen.pas), DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateUnit (DRagLint.FieldRepo.EnumGen.pas)</para>
    /// <para>Calls: System.SysUtils.TStringHelper.Replace/2</para>
    /// <para>Returns: 'E' + pUnitName.Replace('.', '') + 'EnumRange'</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateTests"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.GenerateUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.Plan"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.ScanTypeNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RangeExcName(const pUnitName: string): string; static;
    /// <summary>The generated unit: the exception class (RangeExcName), then per spec the enum and its record helper.</summary>
    /// <param name="pUnitName">The unit name (its file name without .pas).</param>
    /// <param name="pSpecs">The enums, from Plan.</param>
    /// <returns>Delphi source, 7-bit ASCII, CRLF line ends.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumGen.RunRepoEnumGenVerb (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumGen.EmitEnumDecl, DRagLint.FieldRepo.EnumGen.EmitHelperDecl, DRagLint.FieldRepo.EnumGen.EmitHelperImpl, DRagLint.FieldRepo.EnumGen.Line, DRagLint.FieldRepo.EnumGen.TEnumGen.RangeExcName, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Returns: LBuf.ToString</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.EmitEnumDecl"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.EmitHelperDecl"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.EmitHelperImpl"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.Line"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.RangeExcName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function GenerateUnit(const pUnitName: string; const pSpecs: TArray<TEnumGenSpec>): string; static;
    /// <summary>The DUnitX unit: per enum a fixture with byte, text, filler, range and TComponent stream tests.</summary>
    /// <param name="pUnitName">The unit name of the generated enum unit (the tests unit is pUnitName + 'Tests').</param>
    /// <param name="pSpecs">The enums, from Plan.</param>
    /// <returns>Delphi source, 7-bit ASCII, CRLF line ends.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumGen.RunRepoEnumGenVerb (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumGen.EmitTestsFor, DRagLint.FieldRepo.EnumGen.Line, DRagLint.FieldRepo.EnumGen.TEnumGen.RangeExcName, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Returns: LBuf.ToString</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.EmitTestsFor"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.Line"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGen.RangeExcName"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function GenerateTests(const pUnitName: string; const pSpecs: TArray<TEnumGenSpec>): string; static;
    /// <summary>A text summary of a plan: one line per enum and per skip, then the out-of-set database values.</summary>
    /// <param name="pPlan">From Plan.</param>
    /// <returns>Lines ending in CRLF.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumGen.RunRepoEnumGenVerb (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumGen.Line, DRagLint.FieldRepo.EnumGen.TEnumGenSpec.CodeCount, DRagLint.FieldRepo.EnumGen.TEnumGenSpec.MaxOrdinal, System.SysUtils.IntToStr/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Returns: LBuf.ToString</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.Line"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGenSpec.CodeCount"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumGen.TEnumGenSpec.MaxOrdinal"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Summary(const pPlan: TEnumGenPlan): string; static;
  end;

  /// <summary>Raised by Plan for an input that is not an enum-candidates/1 document.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.EnumGen.TEnumGen.Plan (DRagLint.FieldRepo.EnumGen.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EEnumGenError = class(Exception);

implementation

uses
  System.Classes
  , System.Generics.Collections
  , System.JSON
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  ;

const
  CRLF = #13#10;
  CONF_LOW = 'low';
  CODE_TEXT_MIN = 32;
  CODE_TEXT_MAX = 126;
  CODE_INT_MIN = -128;
  CODE_INT_MAX = 255;
  BYTE_SPAN = 256;
  SIGN_BIT_LIMIT = 127;
  PER_LINE = 4;
  MAX_BYTE = 255;

{ ---- small helpers ---- }

function TEnumGenSpec.CodeCount: Integer;
begin
  Result:= 0;
  for var LMember: TEnumGenMember in Members do
    if LMember.Kind = gmCode then Inc(Result);
end;

function TEnumGenSpec.MaxOrdinal: Integer;
begin
  Result:= Length(Members) - 1;
end;

{ The Delphi literal of a text, 7-bit ASCII only: quotes doubled, other characters as #nn. }
function StrLit(const pText: string): string;
var
  LBuf: TStringBuilder;
  LOpen: Boolean;
begin
  LBuf:= TStringBuilder.Create;
  try
    LOpen:= False;
    for var LChar: Char in pText do
      if InRange(Ord(LChar), CODE_TEXT_MIN, CODE_TEXT_MAX) then
      begin
        if not LOpen then
        begin
          LBuf.Append('''');
          LOpen:= True;
        end;
        LBuf.Append(if LChar = '''' then '''''' else string(LChar));
      end
      else
      begin
        if LOpen then
        begin
          LBuf.Append('''');
          LOpen:= False;
        end;
        LBuf.Append('#').Append(Ord(LChar));
      end;
    if LOpen then LBuf.Append('''');
    Result:= if LBuf.Length = 0 then '''''' else LBuf.ToString;
  finally
    LBuf.Free;
  end;
end;
function IsIdentChar(pChar: Char): Boolean;
begin
  Result:= CharInSet(pChar, ['A'..'Z', 'a'..'z', '0'..'9']);
end;

{ STATUS -> Status, ORDER_STATUS -> OrderStatus, FMode -> FMode (mixed case keeps its tail). }
function PascalCase(const pText: string): string;
var
  LPart: string;
  LBuf: TStringBuilder;
  LStart: Integer;
begin
  LBuf:= TStringBuilder.Create;
  try
    LStart:= 1;
    for var LIdx: Integer:= 1 to Length(pText) + 1 do
      if (LIdx > Length(pText)) or not IsIdentChar(pText[LIdx]) then
      begin
        LPart:= Copy(pText, LStart, LIdx - LStart);
        LStart:= LIdx + 1;
        if LPart = '' then Continue;
        if (LPart = UpperCase(LPart)) or (LPart = LowerCase(LPart)) then LPart:= LowerCase(LPart);
        LBuf.Append(UpperCase(Copy(LPart, 1, 1))).Append(Copy(LPart, 2, MaxInt));
      end;
    Result:= LBuf.ToString;
  finally
    LBuf.Free;
  end;
end;

{ The Delphi type name for an identity (FIELD:STATUS -> TStatus, SYM:U.TC.FMode -> TMode). }
function DeriveTypeName(const pIdentity: string): string;
var
  LName: string;
begin
  LName:= pIdentity;
  if LName.StartsWith('TEXT:') then LName:= Copy(LName, LName.LastDelimiter(':') + 2, MaxInt)
  else
  begin
    LName:= Copy(LName, Pos(':', LName) + 1, MaxInt);
    var LDot: Integer:= LName.LastDelimiter('.');
    if LDot >= 0 then LName:= Copy(LName, LDot + 2, MaxInt);
  end;
  if (Length(LName) > 2) and (LName[1] = 'F') and CharInSet(LName[2], ['A'..'Z']) then Delete(LName, 1, 1);
  LName:= PascalCase(LName);
  if (LName = '') or CharInSet(LName[1], ['0'..'9']) then LName:= 'Enum' + LName;
  Result:= 'T' + LName;
end;

function SafeName(const pText: string): string;
begin
  Result:= PascalCase(pText);
  if (Result <> '') and CharInSet(Result[1], ['0'..'9']) then Result:= '';
end;

function JsonStr(pObj: TJSONObject; const pKey: string): string;
begin
  if not pObj.TryGetValue<string>(pKey, Result) then Result:= '';
end;

function JsonStrings(pObj: TJSONObject; const pKey: string): TArray<string>;
var
  LArr: TJSONArray;
begin
  Result:= nil;
  if not pObj.TryGetValue<TJSONArray>(pKey, LArr) then Exit;
  for var LItem: TJSONValue in LArr do Result:= Result + [LItem.Value];
end;

function Contains(const pList: TArray<string>; const pValue: string): Boolean;
begin
  Result:= False;
  for var LItem: string in pList do
    if SameText(LItem, pValue) then Exit(True);
end;

{ ---- legacy scan ---- }

class function TEnumGen.ScanTypeNames(const pSource: string): TArray<string>;
var
  LMatch: TMatch;
  procedure AddName(const pName: string);
  begin
    if not Contains(Result, pName) then Result:= Result + [pName];
  end;
begin
  Result:= nil;
  LMatch:= TRegEx.Match(pSource, '\b(T[A-Za-z0-9_]*)\s*=\s*\(', [roIgnoreCase]);
  while LMatch.Success do
  begin
    AddName(LMatch.Groups[1].Value);
    LMatch:= LMatch.NextMatch;
  end;
  LMatch:= TRegEx.Match(pSource, 'record\s+helper\s+for\s+([A-Za-z0-9_]+)', [roIgnoreCase]);
  while LMatch.Success do
  begin
    AddName(LMatch.Groups[1].Value);
    LMatch:= LMatch.NextMatch;
  end;
end;

{ ---- planning ---- }

type
  TCodeItem = record
    Ordinal: Integer;
    Code: string;
    Caption: string;
  end;

{ The caption the DFM lists give a value; '' when none. }
function CaptionOf(pCand: TJSONObject; const pValue: string): string;
var
  LLists: TJSONArray;
begin
  Result:= '';
  if not pCand.TryGetValue<TJSONArray>('dfm', LLists) then Exit;
  for var LItem: TJSONValue in LLists do
  begin
    var LList: TJSONObject:= LItem as TJSONObject;
    var LValues: TArray<string>:= JsonStrings(LList, 'values');
    var LCaps: TArray<string>:= JsonStrings(LList, 'captions');
    for var LIdx: Integer:= 0 to High(LValues) do
      if (LValues[LIdx] = pValue) and (LIdx <= High(LCaps)) and (Trim(LCaps[LIdx]) <> '') then Exit(Trim(LCaps[LIdx]));
  end;
end;

{ The ordinal of a code, or -1 with pWhy set. }
function OrdinalOf(pKind: TEnumGenKind; const pValue: string; out pWhy: string; out pNegative: Boolean): Integer;
var
  LInt: Integer;
begin
  Result:= -1;
  pWhy:= '';
  pNegative:= False;
  if pKind = egText then
  begin
    if Length(pValue) <> 1 then pWhy:= 'code ' + StrLit(pValue) + ' is not one character: a multi-character code needs an owner map to a byte'
    else if (Ord(pValue[1]) < CODE_TEXT_MIN) or (Ord(pValue[1]) > CODE_TEXT_MAX) then
      pWhy:= 'code ' + StrLit(pValue) + ' is not a printable 7-bit character'
    else Result:= Ord(pValue[1]);
    Exit;
  end;
  if not TryStrToInt(pValue, LInt) then pWhy:= 'code ' + pValue + ' is not an integer'
  else if (LInt < CODE_INT_MIN) or (LInt > CODE_INT_MAX) then pWhy:= 'code ' + pValue + ' does not fit a byte (-128..255): owner map needed'
  else
  begin
    pNegative:= LInt < 0;
    Result:= if LInt < 0 then LInt + BYTE_SPAN else LInt;
  end;
end;

function CodeIdent(pKind: TEnumGenKind; const pCode: string; pOrdinal: Integer): string;
var
  LInt: Integer;
begin
  if pKind = egText then
  begin
    Result:= if CharInSet(pCode[1], ['A'..'Z', 'a'..'z', '0'..'9']) then pCode else 'C' + IntToStr(pOrdinal);
  end
  else
  begin
    LInt:= StrToInt(pCode);
    Result:= if LInt < 0 then 'M' + IntToStr(-LInt) else 'N' + IntToStr(LInt);
  end;
end;

function UniqueName(const pBase: string; pUsed: TStrings; pOrdinal: Integer): string;
begin
  Result:= pBase;
  if pUsed.IndexOf(UpperCase(Result)) >= 0 then Result:= pBase + '_' + IntToStr(pOrdinal);
  pUsed.Add(UpperCase(Result));
end;

{ Builds the members 0..max of a code list; '' = ok, else the reason. }
function BuildMembers(var pSpec: TEnumGenSpec; const pCodes: TArray<TCodeItem>): string;
var
  LByOrd: TDictionary<Integer, TCodeItem>;
  LUsed: TStringList;
  LMax: Integer;
  LMember: TEnumGenMember;
begin
  Result:= '';
  LByOrd:= TDictionary<Integer, TCodeItem>.Create;
  LUsed:= TStringList.Create;
  try
    LMax:= 0;
    for var LItem: TCodeItem in pCodes do
    begin
      var LOther: TCodeItem;
      if LByOrd.TryGetValue(LItem.Ordinal, LOther) then Exit('codes ' + LOther.Code + ' and ' + LItem.Code + ' share the byte ' + IntToStr(LItem.Ordinal));
      LByOrd.Add(LItem.Ordinal, LItem);
      if LItem.Ordinal > LMax then LMax:= LItem.Ordinal;
    end;
    if LMax + 1 > ENUMGEN_MAX_MEMBERS then Exit('more than 256 members');
    SetLength(pSpec.Members, LMax + 1);
    for var LOrd: Integer:= 0 to LMax do
    begin
      LMember:= Default(TEnumGenMember);
      LMember.Ordinal:= LOrd;
      var LItem: TCodeItem;
      if LByOrd.TryGetValue(LOrd, LItem) then
      begin
        LMember.Kind:= gmCode;
        LMember.Code:= LItem.Code;
        LMember.Caption:= LItem.Caption;
        var LPart: string:= SafeName(LItem.Caption);
        if LPart = '' then LPart:= CodeIdent(pSpec.Kind, LItem.Code, LOrd);
        LMember.Name:= UniqueName(pSpec.Prefix + '_' + LPart, LUsed, LOrd);
      end
      else if LOrd = 0 then
      begin
        LMember.Kind:= gmUndefined;
        LMember.Name:= UniqueName(pSpec.Prefix + '_Undefined', LUsed, LOrd);
      end
      else
      begin
        LMember.Kind:= gmFiller;
        LMember.Name:= UniqueName(pSpec.Prefix + '_Filler' + IntToStr(LOrd), LUsed, LOrd);
      end;
      pSpec.Members[LOrd]:= LMember;
    end;
  finally
    LUsed.Free;
    LByOrd.Free;
  end;
end;

class function TEnumGen.Plan(const pJson: string; const pExistingTypes: TArray<string>): TEnumGenPlan;
var
  LRoot: TJSONValue;
  LCands: TJSONArray;
  procedure Skip(const pIdentity, pReason: string);
  var
    LSkip: TEnumGenSkip;
  begin
    LSkip.Identity:= pIdentity;
    LSkip.Reason:= pReason;
    Result.Skips:= Result.Skips + [LSkip];
  end;
var
  LCand: TJSONObject;
  LSpec: TEnumGenSpec;
  LCodes: TArray<TCodeItem>;
  LItem: TCodeItem;
  LValues: TArray<string>;
  LIdentity, LWhy, LKind, LEnumType: string;
  LNegative: Boolean;
  LOrd: Integer;
begin
  Result:= Default(TEnumGenPlan);
  LRoot:= TJSONObject.ParseJSONValue(pJson);
  try
    if (LRoot is not TJSONObject) or (JsonStr(TJSONObject(LRoot), 'format') <> ENUMGEN_INPUT_FORMAT) then
      raise EEnumGenError.Create('input is not an ' + ENUMGEN_INPUT_FORMAT + ' document');
    if not TJSONObject(LRoot).TryGetValue<TJSONArray>('candidates', LCands) then Exit;
    for var LValue: TJSONValue in LCands do
    begin
      LCand:= LValue as TJSONObject;
      LIdentity:= JsonStr(LCand, 'identity');
      if JsonStr(LCand, 'confidence') = CONF_LOW then
      begin
        Skip(LIdentity, 'low confidence');
        Continue;
      end;
      LSpec:= Default(TEnumGenSpec);
      LSpec.Identity:= LIdentity;
      LEnumType:= '';
      LSpec.Tables:= nil;
      var LColumns: TJSONArray;
      if LCand.TryGetValue<TJSONArray>('columns', LColumns) then
        for var LColValue: TJSONValue in LColumns do
        begin
          var LCol: TJSONObject:= LColValue as TJSONObject;
          if JsonStr(LCol, 'table') <> '' then LSpec.Tables:= LSpec.Tables + [JsonStr(LCol, 'table')];
          if (LEnumType = '') and (JsonStr(LCol, 'enumType') <> '') then LEnumType:= JsonStr(LCol, 'enumType');
        end;
      LSpec.TypeName:= if LEnumType <> '' then LEnumType else DeriveTypeName(LIdentity);
      if Contains(pExistingTypes, LSpec.TypeName) then
      begin
        Skip(LIdentity, 'type ' + LSpec.TypeName + ' already exists in the legacy sources: its helper is kept, nothing generated');
        Continue;
      end;
      LSpec.Prefix:= Copy(LSpec.TypeName, 2, MaxInt);
      LKind:= JsonStr(LCand, 'literalKind');
      if LKind = 'text' then LSpec.Kind:= egText
      else if LKind = 'integer' then LSpec.Kind:= egInteger
      else
      begin
        Skip(LIdentity, 'literal kind ' + LKind + ' is not text or integer');
        Continue;
      end;
      LValues:= JsonStrings(LCand, 'values');
      if Length(LValues) < 2 then
      begin
        Skip(LIdentity, 'fewer than two values');
        Continue;
      end;
      LCodes:= nil;
      LWhy:= '';
      for var LText: string in LValues do
      begin
        LItem.Code:= LText;
        LOrd:= OrdinalOf(LSpec.Kind, LText, LWhy, LNegative);
        if LOrd < 0 then Break;
        if LNegative then LSpec.HasNegative:= True;
        LItem.Ordinal:= LOrd;
        LItem.Caption:= CaptionOf(LCand, LText);
        LCodes:= LCodes + [LItem];
      end;
      if LWhy = '' then LWhy:= BuildMembers(LSpec, LCodes);
      if LWhy <> '' then
      begin
        Skip(LIdentity, LWhy);
        Continue;
      end;
      if LColumns <> nil then
        for var LColValue: TJSONValue in LColumns do
        begin
          var LOos: TJSONArray;
          if (LColValue as TJSONObject).TryGetValue<TJSONArray>('outOfSet', LOos) then
            for var LOne: TJSONValue in LOos do
              LSpec.OutOfSet:= LSpec.OutOfSet + [JsonStr(LOne as TJSONObject, 'value') + '=' + (LOne as TJSONObject).GetValue('count').Value];
        end;
      Result.Specs:= Result.Specs + [LSpec];
    end;
  finally
    LRoot.Free;
  end;
end;

{ ---- generation ---- }

procedure Line(pBuf: TStringBuilder; const pText: string = '');
begin
  pBuf.Append(pText).Append(CRLF);
end;

function LegacyOf(const pSpec: TEnumGenSpec; pOrdinal: Integer): string;
begin
  Result:= pSpec.Members[pOrdinal].Code;
end;

function SetOfValid(const pSpec: TEnumGenSpec): string;
var
  LNames: TArray<string>;
begin
  LNames:= nil;
  for var LMember: TEnumGenMember in pSpec.Members do
    if LMember.Kind = gmCode then LNames:= LNames + [LMember.Name];
  Result:= string.Join(', ', LNames);
end;
procedure EmitEnumDecl(pBuf: TStringBuilder; const pSpec: TEnumGenSpec);
var
  LCol: Integer;
begin
  Line(pBuf, '  /// <summary>Closed code set of ' + pSpec.Identity + ' (' + IntToStr(pSpec.CodeCount) + ' codes, ordinals 0..' +
    IntToStr(pSpec.MaxOrdinal) + ').</summary>');
  Line(pBuf, '  /// <remarks>Generated by drag-lint repo enum-gen. The ordinal IS the stored code (' +
    IfThen(pSpec.Kind = egText, 'Ord of the one-character code', 'the integer code as a byte') +
    '); never renumber. Members named _Undefined / _Filler<n> only keep the ordinals contiguous (RTTI) and are never valid.</remarks>');
  Line(pBuf, '  ' + pSpec.TypeName + ' = (');
  LCol:= 0;
  for var LIdx: Integer:= 0 to High(pSpec.Members) do
  begin
    if LCol = 0 then pBuf.Append('    ');
    pBuf.Append(pSpec.Members[LIdx].Name);
    if LIdx < High(pSpec.Members) then pBuf.Append(',');
    Inc(LCol);
    if (LCol = PER_LINE) or (LIdx = High(pSpec.Members)) then
    begin
      Line(pBuf);
      LCol:= 0;
    end
    else pBuf.Append(' ');
  end;
  Line(pBuf, '  );');
  Line(pBuf);
end;

procedure EmitHelperDecl(pBuf: TStringBuilder; const pSpec: TEnumGenSpec; const pExc: string);
var
  LName: string;
begin
  LName:= pSpec.TypeName;
  Line(pBuf, '  /// <summary>Conversions of ' + LName + ' to and from its stored code, text and caption.</summary>');
  Line(pBuf, '  /// <remarks>Stateless. A value that is not a member (a filler, past the last ordinal) raises ' + pExc + ' in FromByte / FromInteger / FromString; TryFromByte / TryFromString report False instead. Nothing maps to Low(' + LName + ').</remarks>');
  Line(pBuf, '  ' + LName + 'Helper = record helper for ' + LName);
  Line(pBuf, '    /// <summary>The member whose ordinal is the stored byte.</summary>');
  Line(pBuf, '    /// <param name="pValue">The stored byte.</param>');
  Line(pBuf, '    /// <returns>The member.</returns>');
  Line(pBuf, '    /// <exception cref="' + pExc + '">Raised when pValue is not a member.</exception>');
  Line(pBuf, '    class function FromByte(const pValue: Byte): ' + LName + '; static;');
  Line(pBuf, '    /// <summary>Like FromByte, without raising.</summary>');
  Line(pBuf, '    /// <param name="pValue">The stored byte.</param>');
  Line(pBuf, '    /// <param name="pResult">Out: the member, Low(' + LName + ') when False.</param>');
  Line(pBuf, '    /// <returns>True when pValue is a member.</returns>');
  Line(pBuf, '    class function TryFromByte(const pValue: Byte; out pResult: ' + LName + '): Boolean; static;');
  Line(pBuf, '    /// <summary>The member of a stored integer code' + IfThen(pSpec.HasNegative, ' (a negative code maps to its two''s-complement byte)', '') + '.</summary>');
  Line(pBuf, '    /// <param name="pValue">The stored code, ' + IfThen(pSpec.HasNegative, '-128', '0') + '..255.</param>');
  Line(pBuf, '    /// <returns>The member.</returns>');
  Line(pBuf, '    /// <exception cref="' + pExc + '">Raised when pValue is outside the range or not a member.</exception>');
  Line(pBuf, '    class function FromInteger(const pValue: Integer): ' + LName + '; static;');
  Line(pBuf, '    /// <summary>The member of a stored text code (' + IfThen(pSpec.Kind = egText, 'one character', 'decimal digits') + ').</summary>');
  Line(pBuf, '    /// <param name="pValue">The stored code as text.</param>');
  Line(pBuf, '    /// <returns>The member.</returns>');
  Line(pBuf, '    /// <exception cref="' + pExc + '">Raised when pValue is not the code of a member.</exception>');
  Line(pBuf, '    class function FromString(const pValue: string): ' + LName + '; static;');
  Line(pBuf, '    /// <summary>Like FromString, without raising.</summary>');
  Line(pBuf, '    /// <param name="pValue">The stored code as text.</param>');
  Line(pBuf, '    /// <param name="pResult">Out: the member, Low(' + LName + ') when False.</param>');
  Line(pBuf, '    /// <returns>True when pValue is the code of a member.</returns>');
  Line(pBuf, '    class function TryFromString(const pValue: string; out pResult: ' + LName + '): Boolean; static;');
  Line(pBuf, '    /// <summary>The stored byte (the ordinal).</summary>');
  Line(pBuf, '    /// <returns>The byte.</returns>');
  Line(pBuf, '    function ToByte: Byte;');
  Line(pBuf, '    /// <summary>The stored code as an integer' + IfThen(pSpec.HasNegative, ' (a byte above 127 is the negative code)', '') + '.</summary>');
  Line(pBuf, '    /// <returns>The code.</returns>');
  Line(pBuf, '    function ToInteger: Integer;');
  Line(pBuf, '    /// <summary>The stored code as text (' + IfThen(pSpec.Kind = egText, 'the one character', 'decimal') + ').</summary>');
  Line(pBuf, '    /// <returns>The code text.</returns>');
  Line(pBuf, '    /// <exception cref="' + pExc + '">Raised when Self is not a member.</exception>');
  Line(pBuf, '    function ToString: string;');
  Line(pBuf, '    /// <summary>The caption (the DFM caption of the code, else the code text).</summary>');
  Line(pBuf, '    /// <returns>The caption; empty for a non-member.</returns>');
  Line(pBuf, '    function ToCaption: string;');
  Line(pBuf, '    /// <summary>True for a code member; False for _Undefined and the fillers.</summary>');
  Line(pBuf, '    /// <returns>Membership.</returns>');
  Line(pBuf, '    function IsValid: Boolean;');
  Line(pBuf, '  end;');
  Line(pBuf);
end;

procedure EmitHelperImpl(pBuf: TStringBuilder; const pSpec: TEnumGenSpec; const pExc: string);
var
  LName, LHelper, LCaption: string;
  LLow: Integer;
begin
  LName:= pSpec.TypeName;
  LHelper:= LName + 'Helper';
  LLow:= if pSpec.HasNegative then CODE_INT_MIN else 0;
  Line(pBuf, '{ ' + LName + ' }');
  Line(pBuf);
  Line(pBuf, 'class function ' + LHelper + '.TryFromByte(const pValue: Byte; out pResult: ' + LName + '): Boolean;');
  Line(pBuf, 'begin');
  Line(pBuf, '  pResult:= Low(' + LName + ');');
  Line(pBuf, '  Result:= Integer(pValue) <= Ord(High(' + LName + '));'); // Integer(): Byte vs Ord() is W1023 under dcc64
  Line(pBuf, '  if Result then');
  Line(pBuf, '  begin');
  Line(pBuf, '    pResult:= ' + LName + '(pValue);');
  Line(pBuf, '    Result:= pResult.IsValid;');
  Line(pBuf, '  end;');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'class function ' + LHelper + '.FromByte(const pValue: Byte): ' + LName + ';');
  Line(pBuf, 'begin');
  Line(pBuf, '  if not TryFromByte(pValue, Result) then');
  Line(pBuf, '    raise ' + pExc + '.CreateFmt(''' + LName + ': %d is not a member'', [pValue]);');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'class function ' + LHelper + '.FromInteger(const pValue: Integer): ' + LName + ';');
  Line(pBuf, 'begin');
  Line(pBuf, '  if (pValue < ' + IntToStr(LLow) + ') or (pValue > 255) then');
  Line(pBuf, '    raise ' + pExc + '.CreateFmt(''' + LName + ': %d is outside ' + IntToStr(LLow) + '..255'', [pValue]);');
  Line(pBuf, '  Result:= FromByte(Byte(pValue and $FF));');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'class function ' + LHelper + '.TryFromString(const pValue: string; out pResult: ' + LName + '): Boolean;');
  if pSpec.Kind = egText then
  begin
    Line(pBuf, 'begin');
    Line(pBuf, '  pResult:= Low(' + LName + ');');
    Line(pBuf, '  Result:= (Length(pValue) = 1) and (Ord(pValue[1]) <= 255) and TryFromByte(Byte(Ord(pValue[1])), pResult);');
    Line(pBuf, 'end;');
  end
  else
  begin
    Line(pBuf, 'var');
    Line(pBuf, '  LCode: Integer;');
    Line(pBuf, 'begin');
    Line(pBuf, '  pResult:= Low(' + LName + ');');
    Line(pBuf, '  Result:= TryStrToInt(pValue, LCode) and (LCode >= ' + IntToStr(LLow) + ') and (LCode <= 255) and TryFromByte(Byte(LCode and $FF), pResult);');
    Line(pBuf, 'end;');
  end;
  Line(pBuf);
  Line(pBuf, 'class function ' + LHelper + '.FromString(const pValue: string): ' + LName + ';');
  Line(pBuf, 'begin');
  Line(pBuf, '  if not TryFromString(pValue, Result) then');
  Line(pBuf, '    raise ' + pExc + '.CreateFmt(''' + LName + ': %s is not a member'', [pValue]);');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'function ' + LHelper + '.ToByte: Byte;');
  Line(pBuf, 'begin');
  Line(pBuf, '  Result:= Byte(Ord(Self));');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'function ' + LHelper + '.ToInteger: Integer;');
  Line(pBuf, 'begin');
  Line(pBuf, '  Result:= Ord(Self);');
  if pSpec.HasNegative then Line(pBuf, '  if Result > 127 then Dec(Result, 256);');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'function ' + LHelper + '.ToString: string;');
  Line(pBuf, 'begin');
  Line(pBuf, '  if not IsValid then');
  Line(pBuf, '    raise ' + pExc + '.CreateFmt(''' + LName + ': ordinal %d is not a member'', [Ord(Self)]);');
  if pSpec.Kind = egText then Line(pBuf, '  Result:= Char(Ord(Self));')
  else Line(pBuf, '  Result:= IntToStr(ToInteger);');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'function ' + LHelper + '.ToCaption: string;');
  Line(pBuf, 'begin');
  Line(pBuf, '  case Self of');
  for var LMember: TEnumGenMember in pSpec.Members do
    if LMember.Kind = gmCode then
    begin
      LCaption:= LMember.Caption;
      if LCaption = '' then LCaption:= LMember.Code;
      Line(pBuf, '    ' + LMember.Name + ': Result:= ' + StrLit(LCaption) + ';');
    end;
  Line(pBuf, '  else');
  Line(pBuf, '    Result:= '''';');
  Line(pBuf, '  end;');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'function ' + LHelper + '.IsValid: Boolean;');
  Line(pBuf, 'begin');
  Line(pBuf, '  Result:= Self in [' + SetOfValid(pSpec) + '];');
  Line(pBuf, 'end;');
  Line(pBuf);
end;

class function TEnumGen.RangeExcName(const pUnitName: string): string;
begin
  Result:= 'E' + pUnitName.Replace('.', '') + 'EnumRange';
end;

class function TEnumGen.GenerateUnit(const pUnitName: string; const pSpecs: TArray<TEnumGenSpec>): string;
var
  LBuf: TStringBuilder;
  LExc: string;
begin
  LExc:= RangeExcName(pUnitName);
  LBuf:= TStringBuilder.Create;
  try
    Line(LBuf, 'unit ' + pUnitName + ';');
    Line(LBuf);
    Line(LBuf, '{ Generated by drag-lint repo enum-gen (1.64, ORM3 enum tool E4) -- do not edit by hand; regenerate. Ordinals are');
    Line(LBuf, '  the stored codes (data contract): never renumber, never remove a filler. }');
    Line(LBuf);
    Line(LBuf, 'interface');
    Line(LBuf);
    Line(LBuf, 'uses');
    Line(LBuf, '  System.SysUtils');
    Line(LBuf, '  ;');
    Line(LBuf);
    Line(LBuf, 'type');
    Line(LBuf, '  /// <summary>Raised when a stored code is not a member of the enum asked for.</summary>');
    Line(LBuf, '  /// <remarks>Owner rule: a value outside the enum is a bug, reported, never mapped to a default.</remarks>');
    Line(LBuf, '  ' + LExc + ' = class(Exception);');
    Line(LBuf);
    for var LSpec: TEnumGenSpec in pSpecs do
    begin
      EmitEnumDecl(LBuf, LSpec);
      EmitHelperDecl(LBuf, LSpec, LExc);
    end;
    Line(LBuf, 'implementation');
    Line(LBuf);
    for var LSpec: TEnumGenSpec in pSpecs do EmitHelperImpl(LBuf, LSpec, LExc);
    Line(LBuf, 'end.');
    Result:= LBuf.ToString;
  finally
    LBuf.Free;
  end;
end;

procedure EmitTestsFor(pBuf: TStringBuilder; const pSpec: TEnumGenSpec; pDecl: Boolean; const pExc: string);
var
  LName, LFix, LHolder: string;
begin
  LName:= pSpec.TypeName;
  LFix:= LName + 'HelperTests';
  LHolder:= LName + 'Holder';
  if pDecl then
  begin
    Line(pBuf, '  /// <summary>A component with one published ' + LName + ' property, for the stream round trip.</summary>');
    Line(pBuf, '  ' + LHolder + ' = class(TComponent)');
    Line(pBuf, '  private');
    Line(pBuf, '    FValue: ' + LName + ';');
    Line(pBuf, '  published');
    Line(pBuf, '    /// <summary>The enum under test.</summary>');
    Line(pBuf, '    property Value: ' + LName + ' read FValue write FValue;');
    Line(pBuf, '  end;');
    Line(pBuf);
    Line(pBuf, '  /// <summary>Round-trip tests of the ' + LName + ' helper (generated).</summary>');
    Line(pBuf, '  [TestFixture]');
    Line(pBuf, '  ' + LFix + ' = class');
    Line(pBuf, '  public');
    Line(pBuf, '    /// <summary>Every member survives ToByte / FromByte and ToInteger / FromInteger.</summary>');
    Line(pBuf, '    [Test] procedure ByteAndIntegerRoundTrip;');
    Line(pBuf, '    /// <summary>Every member survives ToString / FromString; ToCaption is not empty.</summary>');
    Line(pBuf, '    [Test] procedure TextRoundTrip;');
    Line(pBuf, '    /// <summary>_Undefined and the fillers are not valid and raise in FromByte.</summary>');
    Line(pBuf, '    [Test] procedure FillersAreInvalid;');
    Line(pBuf, '    /// <summary>A code past the last member raises ' + pExc + ' and TryFromByte reports False.</summary>');
    Line(pBuf, '    [Test] procedure OutOfRangeRaises;');
    Line(pBuf, '    /// <summary>Every member survives WriteComponent / ReadComponent of a published property.</summary>');
    Line(pBuf, '    [Test] procedure ComponentStreamRoundTrip;');
    Line(pBuf, '  end;');
    Line(pBuf);
    Exit;
  end;
  Line(pBuf, 'procedure ' + LFix + '.ByteAndIntegerRoundTrip;');
  Line(pBuf, 'begin');
  Line(pBuf, '  var LCount: Integer:= 0;');
  Line(pBuf, '  for var LOrd: Integer:= 0 to Ord(High(' + LName + ')) do');
  Line(pBuf, '  begin');
  Line(pBuf, '    var LValue: ' + LName + ':= ' + LName + '(LOrd);');
  Line(pBuf, '    if not LValue.IsValid then Continue;');
  Line(pBuf, '    Inc(LCount);');
  Line(pBuf, '    Assert.IsTrue(' + LName + '.FromByte(LValue.ToByte) = LValue, ''byte round trip'');');
  Line(pBuf, '    Assert.IsTrue(' + LName + '.FromInteger(LValue.ToInteger) = LValue, ''integer round trip'');');
  Line(pBuf, '  end;');
  Line(pBuf, '  Assert.AreEqual(' + IntToStr(pSpec.CodeCount) + ', LCount, ''member count'');');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'procedure ' + LFix + '.TextRoundTrip;');
  Line(pBuf, 'begin');
  Line(pBuf, '  for var LOrd: Integer:= 0 to Ord(High(' + LName + ')) do');
  Line(pBuf, '  begin');
  Line(pBuf, '    var LValue: ' + LName + ':= ' + LName + '(LOrd);');
  Line(pBuf, '    if not LValue.IsValid then Continue;');
  Line(pBuf, '    Assert.IsTrue(' + LName + '.FromString(LValue.ToString) = LValue, ''text round trip'');');
  Line(pBuf, '    Assert.IsTrue(LValue.ToCaption <> '''', ''caption'');');
  Line(pBuf, '  end;');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'procedure ' + LFix + '.FillersAreInvalid;');
  Line(pBuf, 'begin');
  Line(pBuf, '  for var LOrd: Integer:= 0 to Ord(High(' + LName + ')) do');
  Line(pBuf, '  begin');
  Line(pBuf, '    var LValue: ' + LName + ':= ' + LName + '(LOrd);');
  Line(pBuf, '    if LValue.IsValid then Continue;');
  Line(pBuf, '    var LByte: Byte:= Byte(LOrd);');
  Line(pBuf, '    Assert.WillRaise(procedure begin ' + LName + '.FromByte(LByte); end, ' + pExc + ', ''filler'');');
  Line(pBuf, '    Assert.WillRaise(procedure begin LValue.ToString; end, ' + pExc + ', ''filler text'');');
  Line(pBuf, '  end;');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'procedure ' + LFix + '.OutOfRangeRaises;');
  Line(pBuf, 'begin');
  if pSpec.MaxOrdinal < MAX_BYTE then
  begin
    Line(pBuf, '  var LResult: ' + LName + ';');
    Line(pBuf, '  Assert.IsFalse(' + LName + '.TryFromByte(255, LResult), ''255 is past the last member'');');
    Line(pBuf, '  Assert.WillRaise(procedure begin ' + LName + '.FromByte(255); end, ' + pExc + ', ''255'');');
  end;
  Line(pBuf, '  Assert.WillRaise(procedure begin ' + LName + '.FromInteger(256); end, ' + pExc + ', ''256'');');
  Line(pBuf, '  Assert.WillRaise(procedure begin ' + LName + '.FromString(''''); end, ' + pExc + ', ''empty text'');');
  Line(pBuf, 'end;');
  Line(pBuf);
  Line(pBuf, 'procedure ' + LFix + '.ComponentStreamRoundTrip;');
  Line(pBuf, 'begin');
  Line(pBuf, '  for var LOrd: Integer:= 0 to Ord(High(' + LName + ')) do');
  Line(pBuf, '  begin');
  Line(pBuf, '    var LValue: ' + LName + ':= ' + LName + '(LOrd);');
  Line(pBuf, '    if not LValue.IsValid then Continue;');
  Line(pBuf, '    var LStream: TMemoryStream:= TMemoryStream.Create;');
  Line(pBuf, '    var LSource: ' + LHolder + ':= ' + LHolder + '.Create(nil);');
  Line(pBuf, '    var LTarget: ' + LHolder + ':= ' + LHolder + '.Create(nil);');
  Line(pBuf, '    try');
  Line(pBuf, '      LSource.Value:= LValue;');
  Line(pBuf, '      LStream.WriteComponent(LSource);');
  Line(pBuf, '      LStream.Position:= 0;');
  Line(pBuf, '      LStream.ReadComponent(LTarget);');
  Line(pBuf, '      Assert.IsTrue(LTarget.Value = LValue, ''component stream round trip'');');
  Line(pBuf, '    finally');
  Line(pBuf, '      LTarget.Free;');
  Line(pBuf, '      LSource.Free;');
  Line(pBuf, '      LStream.Free;');
  Line(pBuf, '    end;');
  Line(pBuf, '  end;');
  Line(pBuf, 'end;');
  Line(pBuf);
end;

class function TEnumGen.GenerateTests(const pUnitName: string; const pSpecs: TArray<TEnumGenSpec>): string;
var
  LBuf: TStringBuilder;
  LExc: string;
begin
  LExc:= RangeExcName(pUnitName);
  LBuf:= TStringBuilder.Create;
  try
    Line(LBuf, 'unit ' + pUnitName + 'Tests;');
    Line(LBuf);
    Line(LBuf, '{ Generated by drag-lint repo enum-gen (1.64, ORM3 enum tool E4): DUnitX round-trip tests of ' + pUnitName + '. }');
    Line(LBuf);
    Line(LBuf, 'interface');
    Line(LBuf);
    Line(LBuf, 'uses');
    Line(LBuf, '  System.SysUtils');
    Line(LBuf, '  , System.Classes');
    Line(LBuf, '  , DUnitX.TestFramework');
    Line(LBuf, '  , ' + pUnitName);
    Line(LBuf, '  ;');
    Line(LBuf);
    Line(LBuf, 'type');
    for var LSpec: TEnumGenSpec in pSpecs do EmitTestsFor(LBuf, LSpec, True, LExc);
    Line(LBuf, 'implementation');
    Line(LBuf);
    for var LSpec: TEnumGenSpec in pSpecs do EmitTestsFor(LBuf, LSpec, False, LExc);
    Line(LBuf, 'initialization');
    for var LSpec: TEnumGenSpec in pSpecs do
      Line(LBuf, '  TDUnitX.RegisterTestFixture(' + LSpec.TypeName + 'HelperTests);');
    Line(LBuf);
    Line(LBuf, 'end.');
    Result:= LBuf.ToString;
  finally
    LBuf.Free;
  end;
end;

class function TEnumGen.Summary(const pPlan: TEnumGenPlan): string;
var
  LBuf: TStringBuilder;
begin
  LBuf:= TStringBuilder.Create;
  try
    for var LSpec: TEnumGenSpec in pPlan.Specs do
    begin
      Line(LBuf, 'enum ' + LSpec.TypeName + ' <- ' + LSpec.Identity + ': ' + IntToStr(LSpec.CodeCount) + ' codes, ordinals 0..' +
        IntToStr(LSpec.MaxOrdinal) + ', ' + IntToStr(Length(LSpec.Members) - LSpec.CodeCount) + ' fillers/undefined');
      for var LOne: string in LSpec.OutOfSet do
        Line(LBuf, '  OUT OF SET in the database (a bug, not added): ' + LOne);
    end;
    for var LSkip: TEnumGenSkip in pPlan.Skips do
      Line(LBuf, 'skipped ' + LSkip.Identity + ': ' + LSkip.Reason);
    Result:= LBuf.ToString;
  finally
    LBuf.Free;
  end;
end;

end.
