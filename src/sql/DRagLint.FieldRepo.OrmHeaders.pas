unit DRagLint.FieldRepo.OrmHeaders;

{ drag-lint 1.54 lane TT-GENFIX: one-time upgrade of the code TableTools wrote AROUND the DB-RAD
  regions of an ORM unit (repo update-orm only rewrites the lines inside them):
  * Assign / AssignTo: 'if not (Source is T) then inherited else with Source as T do begin'
    becomes 'if Source is not T then inherited else begin';
  * Reader: the 'var StreamSize: integer; ByteTemp: Byte;' block goes when nothing uses it
    (region 11 declares its own locals since 1.54).
  * AssignI -> Assign (1.54, owner ruling 2026-11-23): the i unit declares 'procedure Assign(const IValue: Imc<T>);',
    the u unit 'procedure Assign(Source: TPersistent); overload; override;' (published) and 'procedure Assign(const
    Value: Imc<T>); reintroduce; overload;' in a public section (only one overload can be published). The i and u
    unit are converted as a PAIR or not at all (half of it does not compile). Calls of AssignI in hand code are only listed (FindAssignICalls),
    unless the verb runs with --fix-callers (1.66 ORMT2-D, T5): then the calls the project index resolves onto a converted
    table's class or interface (TOrmCallerSite, find-callers --receiver-type) are rewritten by FixAssignICallSites.
  * 2.3 ORMN15: the i unit's Assign takes 'const pValue: Imc<T>' (param-name-prefix), also in a pair an earlier run
    converted with IValue; the generated 'RegisterComponents('Micronite', [Tmc<T>]);' of a pre-1.70 u unit gets the
    generator's component-palette-icon review (the icon is the registering package's asset).
  Only the exact generated token sequence is recognised, in any layout and letter case; a comment or
  any other token in it marks the header as hand-edited and it stays as it is. }

interface

uses
  System.Classes;

const
  /// <summary>The REVIEWED stamp of every dl:ok marker the ORM generator and the header upgrader write (v240 ORMGEN24).</summary>
  /// <remarks>The date the marker texts were last reviewed, NOT the run date: the generated text must be the same on
  /// every run (region hashes, goldens). Move it when the marker texts are re-reviewed.</remarks>
  ORM_REVIEW_DATE = '2026-12-22';

/// <summary>Returns a u&lt;T&gt;.PAS text with the generated Assign / AssignTo / Reader headers in
/// their 1.54 form, and the generated self-registering RegisterComponents line with the generator's
/// component-palette-icon review (2.3). Everything else is kept byte for byte.</summary>
/// <param name="pText">Text of the unit.</param>
/// <param name="pIdent">Table identifier ('$' replaced by '_'); the class is Tmc&lt;pIdent&gt;.</param>
/// <param name="pNotes">Receives one line per header that is neither the generated old form nor the
/// new one, i.e. left alone for a person to look at; not cleared.</param>
/// <returns>The upgraded text; pText itself when there is nothing to upgrade.</returns>
/// <remarks>
/// Pure text function. A second call on its own result changes nothing.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.ConvertedAssignTables (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmHeaders.ReviewRegisterLine, DRagLint.FieldRepo.OrmHeaders.UpgradeAssign, DRagLint.FieldRepo.OrmHeaders.UpgradeReader</para>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.ReviewRegisterLine"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.UpgradeAssign"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.UpgradeReader"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UpgradeOrmHeaderText(const pText, pIdent: string; pNotes: TStrings): string;

/// <summary>Converts the generated AssignI of an i/u unit pair to the overloaded Assign.</summary>
/// <param name="pIntfText">Text of i&lt;T&gt;.PAS; ignored when pHasIntf is False.</param>
/// <param name="pUnitText">Text of u&lt;T&gt;.PAS.</param>
/// <param name="pIdent">Table identifier; the interface is Imc&lt;pIdent&gt;, the class Tmc&lt;pIdent&gt;.</param>
/// <param name="pHasIntf">False when the i unit does not exist.</param>
/// <param name="pNotes">Receives one line when the pair is left as it is because a side is not in the
/// generated form (hand-edited?) or does not match the other side; not cleared.</param>
/// <param name="pNewIntf">The i text after the conversion (pIntfText when nothing changed).</param>
/// <param name="pNewUnit">The u text after the conversion (pUnitText when nothing changed).</param>
/// <remarks>
/// Both sides change or neither does. A pair already converted, or one with no AssignI at all, is
/// not an error and adds no note. A second call on the result changes nothing. The i unit's declaration takes
/// 'const pValue' (2.3); a converted pair whose i unit still reads 'const IValue' gets pValue, the u unit unchanged.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.ConvertedAssignTables (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmHeaders.IntfState, DRagLint.FieldRepo.OrmHeaders.RenameIntfParam, DRagLint.FieldRepo.OrmHeaders.Rx, DRagLint.FieldRepo.OrmHeaders.Splice, DRagLint.FieldRepo.OrmHeaders.UnitState, System.Classes.TStrings.Add, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Replace/3</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 49 lines (full implementation)</para>
/// <para>Mutates: pNewIntf (out), pNewUnit (out)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.IntfState"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.RenameIntfParam"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.Rx"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.Splice"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.UnitState"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure UpgradeOrmAssignPair(const pIntfText, pUnitText, pIdent: string; pHasIntf: Boolean; pNotes: TStrings;
  out pNewIntf, pNewUnit: string);

/// <summary>Line numbers (1-based) of the calls of AssignI in a hand-written unit.</summary>
/// <param name="pText">Text of any unit.</param>
/// <returns>One entry per line that calls AssignI; a declaration, an implementation header and a
/// comment line are not calls.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmHeaders.IntfState (DRagLint.FieldRepo.OrmHeaders.pas), DRagLint.FieldRepo.OrmHeaders.UnitState (DRagLint.FieldRepo.OrmHeaders.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmHeaders.Rx, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Trim/0</para>
/// <para>Returns: Hits.ToArray</para>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.Rx"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindAssignICalls(const pText: string): TArray<Integer>;

type
  /// <summary>1.66 ORMT2-D (T5): one resolved call site of AssignI, as the project index stores it
  /// (find-callers --receiver-type, T14).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DataServiceGen.pas), declaration (DRagLint.FieldRepo.OrmGen.pas), DRagLint.CLI.Repo.LoadAssignICallerSites (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.OrmGen.PlanCallerFixes (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.PlanUpgradeOrmHeaders (DRagLint.FieldRepo.OrmGen.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.CLI.Repo, DRagLint.FieldRepo.DataServiceGen, DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmHeaders</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmCallerSite = record
    /// <summary>Full path of the file that holds the call.</summary>
    FileName: string;
    /// <summary>1-based line of the call.</summary>
    Line: Integer;
    /// <summary>1-based column of the name AssignI on that line.</summary>
    Col: Integer;
    /// <summary>Static type name of the receiver (TmcORDERS, ImcORDERS); '' when the index does not know it.</summary>
    ReceiverType: string;
    /// <summary>Qualified name of the routine the call resolved to (uORDERS.TmcORDERS.AssignI).</summary>
    TargetQName: string;
  end;

/// <summary>True when an i / u unit pair carries the overloaded Assign in place of the generated AssignI (the form
/// UpgradeOrmAssignPair writes, or a pair generated that way).</summary>
/// <param name="pIntfText">Text of i&lt;T&gt;.PAS.</param>
/// <param name="pUnitText">Text of u&lt;T&gt;.PAS.</param>
/// <param name="pIdent">Table identifier; the interface is Imc&lt;pIdent&gt;, the class Tmc&lt;pIdent&gt;.</param>
/// <returns>True only when both sides are in the converted form.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.ConvertedAssignTables (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmHeaders.IntfState, DRagLint.FieldRepo.OrmHeaders.UnitState</para>
/// <para>Returns: (IntfState(pIntfText, pIdent) = aiNew) and (UnitState(pUnitText, pIdent, CLASS_PREFIX + pIdent) = aiNew)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.IntfState"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.UnitState"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsAssignOverloadPair(const pIntfText, pUnitText, pIdent: string): Boolean;

/// <summary>True when a call site of AssignI calls the AssignI of the table pIdent: its receiver's static type is
/// Tmc&lt;pIdent&gt; or Imc&lt;pIdent&gt;, or the call resolved to the AssignI that one of them declares (a descendant
/// receiver).</summary>
/// <param name="pSite">The call site.</param>
/// <param name="pIdent">Table identifier.</param>
/// <returns>False for any other receiver (another class's AssignI, another table).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanCallerFixes (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/2</para>
/// <para>Returns: True; False</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CallerSiteIsOfTable(const pSite: TOrmCallerSite; const pIdent: string): Boolean;

/// <summary>Rewrites the calls of AssignI at the given sites of one file to Assign (--fix-callers).</summary>
/// <param name="pText">Text of the file.</param>
/// <param name="pSites">The sites of this file; their order does not matter.</param>
/// <param name="pFixed">Receives one 'L:C AssignI -&gt; Assign (receiver)' line per rewritten call; not cleared.</param>
/// <param name="pStale">Receives the line number of each site where the file does not read AssignI followed by '('
/// (the file changed after the index was built); not cleared.</param>
/// <returns>The rewritten text; pText itself when a site is stale (the whole file is left alone then) or there is
/// nothing to rewrite.</returns>
/// <exception cref="EArgumentOutOfRangeException"><!-- drag-lint:auto exc -->via System.Classes.TStrings.AddStrings</exception>
/// <remarks>
/// Pure text function; only the letter I of each name is removed, every other byte is kept. A site that
/// already reads Assign( is done and neither rewritten nor stale, so a second run changes nothing.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanCallerFixes (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: Copy, Delete, DRagLint.FieldRepo.OrmHeaders.CallAt, DRagLint.FieldRepo.OrmHeaders.LineStarts, System.Classes.TStringList.Create/0, System.Classes.TStringList.Insert, System.Classes.TStrings.Add, System.Classes.TStrings.AddStrings/1, System.Generics.Collections.TArray.Sort/1, System.Math.InRange/3, System.SysUtils.Format/2, System.SysUtils.IntToStr/1</para>
/// <para>Returns: pText</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 43 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.CallAt"/>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.LineStarts"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStringList.Insert"/>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FixAssignICallSites(const pText: string; const pSites: TArray<TOrmCallerSite>; pFixed, pStale: TStrings): string;

/// <summary>True when the Assign (or AssignTo) of a unit still runs inside 'with pParam as Tmc...'.</summary>
/// <param name="pText">Text of the unit.</param>
/// <param name="pIdent">Table identifier; the class is Tmc&lt;pIdent&gt;.</param>
/// <param name="pParam">'Source' (Assign) or 'Dest' (AssignTo).</param>
/// <returns>True for a unit with that 'with' statement.</returns>
/// <remarks>
/// Inside it a column named like the parameter hides the parameter.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.EarlyRefusal (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmHeaders.Rx, System.SysUtils.Format/2</para>
/// <para>Returns: Rx(Format('\bwith\s+%s\s+as\s+%s%s\s+do\b', [pParam, CLASS_PREFIX, pIdent])).IsMatch(pText)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmHeaders.Rx"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HasOrmWithHeader(const pText, pIdent, pParam: string): Boolean;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  DRagLint.Lint.ReviewMarker;

const
  { %0 = class name, %1 = method, %2 = parameter, %3 = region id; a start marker may carry the hash of its body (1.55 UPDORM) }
  PAT_METHOD = '\bprocedure\s+%0:s\.%1:s\s*\(\s*%2:s\s*:\s*TPersistent\s*\)\s*;\s*begin\s+';
  PAT_OLD = 'if\s+not\s*\(\s*%2:s\s+is\s+%0:s\s*\)\s*then\s+inherited\s+else\s+with\s+%2:s\s+as\s+%0:s\s+do\s+begin' +
    '(?=\s*\{\$REGION\s+''(?:DB-RAD|DLFR) %3:s(?: hash=[0-9a-f]{16})?''\s*\})';
  PAT_NEW = 'if\s+%2:s\s+is\s+not\s+%0:s\s+then\s+inherited\s+else\s+begin(?=\s*\{\$REGION\s+''(?:DB-RAD|DLFR) %3:s(?: hash=[0-9a-f]{16})?''\s*\})';
  PAT_TAIL = '\{\$ENDREGION\s+''(?:DB-RAD|DLFR) %3:s''\s*\}';
  { '// else' is what the YADF formatter writes behind the generated 'end;' of a long block }
  PAT_TAIL_END = '\G\s*end\s*;([ \t]*//[ \t]*else[ \t]*(?=[\r\n]))?\s*end\s*;';
  { v240 ORMGEN24: the region behind a header: 1 = start marker up to its id, 2 = its hash, 3 = the marker's close, 4 = body }
  PAT_REGION_BODY = '(?s)\G(\s*\{\$REGION\s+''(?:DB-RAD|DLFR) %3:s)( hash=[0-9a-f]{16})?(''\s*\})(.*?)' +
    '(?=\{\$ENDREGION\s+''(?:DB-RAD|DLFR) %3:s''\s*\})';
  { the local the generator declares first in region 4 / 6 (GenerateSection4 / 6) }
  PAT_QUALIFIED_LOCAL = '^\s*var\s+(LSource|LDest)\s*(?::\s*\w+\s*)?:=';
  { 1 = indent, 2 = target, 3 = source of a TableTools region 4 / 6 line }
  PAT_PLAIN_ASSIGN = '^(\s*)(\w+)\s*:=\s*(\w+)\s*;\s*$';
  REGION_ASSIGN_TO = '6';
  { field types of an owned object (the generator's CreatableTypes and their bases): never copied by reference }
  OBJECT_FIELD_TYPES: array [0 .. 6] of string = ('TStringList', 'TStrings', 'TPicture', 'TABZMemoryStream',
    'TMemoryStream', 'TStream', 'TBitmap');
  PAT_READER = '\bfunction\s+%0:s\.Reader\s*\(\s*AStream\s*:\s*TABZMemoryStream\s*\)\s*:\s*boolean\s*;\s*';
  PAT_READER_VARS = '\Gvar\s+StreamSize\s*:\s*integer\s*;\s*ByteTemp\s*:\s*Byte\s*;\s*(?=begin\b)';
  PAT_NEXT_METHOD = '^[ \t]*(procedure|function|constructor|destructor)\s+%0:s\.';
  PAT_READER_LOCALS = '\b(StreamSize|ByteTemp)\b';
  CLASS_PREFIX = 'Tmc';
  { 1.66 ORMT2-D: the generated interface, the method --fix-callers renames and its new name }
  INTF_PREFIX = 'Imc';
  ASSIGNI_NAME = 'AssignI';
  ASSIGN_NAME = 'Assign';
  { %0 = table identifier, %1 = class name }
  PAT_I_OLD = '\bprocedure\s+AssignI\s*\(\s*const\s+IValue\s*:\s*Imc%0:s\s*\)\s*;';
  PAT_I_NEW = '\bprocedure\s+Assign\s*\(\s*const\s+(?:IValue|pValue)\s*:\s*Imc%0:s\s*\)\s*;';
  { 2.3 ORMN15: the i unit's parameter is pValue (param-name-prefix); the 1.54 .. 2.2 upgrader wrote IValue }
  PAT_I_IVALUE = '(\bprocedure\s+Assign\s*\(\s*const\s+)IValue(\s*:\s*Imc%0:s\s*\)\s*;)';
  I_PARAM_NAME = 'pValue';
  { 2.3 ORMN15: the self-registration a pre-1.70 u unit carries, exactly as generated (nothing else on the line) }
  PAT_REGISTER_LINE = '^([ \t]*RegisterComponents\s*\(\s*''Micronite''\s*,\s*\[\s*%0:s\s*\]\s*\)\s*;)[ \t]*(?=\r?$)';
  { v240 ORMGEN24: the same line with the 2.3 upgrader's undated generator marker }
  PAT_REGISTER_LINE_UNDATED = '^([ \t]*RegisterComponents\s*\(\s*''Micronite''\s*,\s*\[\s*%0:s\s*\]\s*\)\s*;)[ \t]*' +
    '//[ \t]*dl:ok component-palette-icon@[0-9a-f]+ -- REVIEWED by the drag-lint ORM generator [^\r\n]*(?=\r?$)';
  PALETTE_RULE = 'component-palette-icon';
  PALETTE_WHY = 'the palette icon (.dcr) belongs to the package that registers the unit, not to a generated unit ' +
    '(repo gen-orm moves Register into uMicOrmRegister / dclMicOrm)';
  PAT_U_DECL_OLD = '^[ \t]*procedure\s+AssignI\s*\(\s*const\s+Value\s*:\s*Imc%0:s\s*\)\s*;';
  PAT_U_DECL_NEW = '^[ \t]*public\s+procedure\s+Assign\s*\(\s*const\s+Value\s*:\s*Imc%0:s\s*\)\s*;\s*reintroduce\s*;\s*overload\s*;\s*published\b';
  PAT_U_IMPL_REGION = '\s*\(\s*const\s+Value\s*:\s*Imc%0:s\s*\)\s*;\s*begin\s*\{\$REGION\s+''(?:DB-RAD|DLFR) 5(?: hash=[0-9a-f]{16})?''\s*\}';
  PAT_U_IMPL_OLD = '(\bprocedure\s+%1:s\.)AssignI(' + PAT_U_IMPL_REGION + ')';
  PAT_U_IMPL_NEW = '\bprocedure\s+%1:s\.Assign' + PAT_U_IMPL_REGION;
  PAT_SRC_OLD = '(\bprocedure\s+Assign\s*\(\s*Source\s*:\s*TPersistent\s*\)\s*;\s*)(override\s*;)';
  PAT_SRC_NEW = '\bprocedure\s+Assign\s*\(\s*Source\s*:\s*TPersistent\s*\)\s*;\s*overload\s*;\s*override\s*;';
  PAT_ASSIGNI = '\bAssignI\b';
  PAT_LINE_COMMENT = '//[^\r\n]*';
  PAT_ASSIGNI_CALL = '\bAssignI\s*\(';
  PAT_DECL_LINE = '\b(procedure|function)\b';

type
  TAssignIState = (aiNone, aiOld, aiNew, aiOther);

function Rx(const pPattern: string): TRegEx;
begin
  Result:= TRegEx.Create(pPattern, [roIgnoreCase, roMultiLine]);
end;

function Splice(const pText: string; const pM: TMatch; const pNew: string): string;
begin
  Result:= Copy(pText, 1, pM.Index - 1) + pNew + Copy(pText, pM.Index + pM.Length, MaxInt);
end;

{ the text without its // and /// comments: autodoc blocks name AssignI in cref / seealso lines }
function CodeOf(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, PAT_LINE_COMMENT, '');
end;

function CountOf(const pText, pPattern: string): Integer;
begin
  Result:= Rx(pPattern).Matches(pText).Count;
end;

function IntfState(const pText, pIdent: string): TAssignIState;
var
  Total: Integer;
  Code: string;
begin
  Code:= CodeOf(pText);
  { calls in the unit itself are hand code: listed by the verb, not part of the generated shape }
  Total:= CountOf(Code, PAT_ASSIGNI) - Length(FindAssignICalls(Code));
  if (Total = 0) and (CountOf(Code, Format(PAT_I_NEW, [pIdent])) = 0) then
    Exit(aiNone);
  if (Total = 1) and (CountOf(Code, Format(PAT_I_OLD, [pIdent])) = 1) then
    Exit(aiOld);
  if (Total = 0) and (CountOf(Code, Format(PAT_I_NEW, [pIdent])) = 1) then
    Exit(aiNew);
  Result:= aiOther;
end;

function UnitState(const pText, pIdent, pClass: string): TAssignIState;
var
  Total, Sources: Integer;
  Code: string;
begin
  Code:= CodeOf(pText);
  { calls in the unit itself are hand code: listed by the verb, not part of the generated shape }
  Total:= CountOf(Code, PAT_ASSIGNI) - Length(FindAssignICalls(Code));
  Sources:= CountOf(Code, Format(PAT_SRC_NEW, [pIdent])) + CountOf(Code, Format(PAT_SRC_OLD, [pIdent]));
  if (Total = 0) and (CountOf(Code, Format(PAT_U_DECL_NEW, [pIdent])) = 0) then
    Exit(aiNone);
  if (Total = 2) and (Sources = 1) and (CountOf(Code, Format(PAT_U_DECL_OLD, [pIdent])) = 1) and
    (CountOf(Code, Format(PAT_U_IMPL_OLD, [pIdent, pClass])) = 1) then
    Exit(aiOld);
  if (Total = 0) and (CountOf(Code, Format(PAT_SRC_NEW, [pIdent])) = 1) and
    (CountOf(Code, Format(PAT_U_DECL_NEW, [pIdent])) = 1) and (CountOf(Code, Format(PAT_U_IMPL_NEW, [pIdent, pClass])) = 1) then
    Exit(aiNew);
  Result:= aiOther;
end;

{ the rest of the method after the header: the region, then 'end; end;' and nothing else }
function TailIsGenerated(const pText, pTailPattern: string; pFrom: Integer): Boolean;
var
  M: TMatch;
begin
  M:= Rx(pTailPattern).Match(pText, pFrom);
  Result:= M.Success and Rx(PAT_TAIL_END).Match(pText, M.Index + M.Length).Success;
end;

{ the declared type of field pField in the unit text; '' when no declaration is found }
function FieldTypeOf(const pText, pField: string): string;
var
  M: TMatch;
begin
  M:= TRegEx.Match(pText, '^\s*' + pField + '\s*:\s*([\w.]+)\s*;', [roIgnoreCase, roMultiLine]);
  Result:= if M.Success then M.Groups[1].Value else '';
end;

function IsObjectFieldType(const pType: string): Boolean;
begin
  Result:= MatchText(pType, OBJECT_FIELD_TYPES);
end;

{ v240 ORMGEN24: the body of region 4 (Assign) or 6 (AssignTo) once the 'with pParam as T do' header is gone. Inside the
  with, 'fX:= X;' named Source.fX and Source.X (a non-strict private field of T): the legacy copy copied nothing, and
  without the with both names are Self's (a self-assignment). Region 4 copies Source -> Self, region 6 Self -> Dest, in
  the form the generator writes (GenerateSection4 / 6): a local of the class first, then 'Self.fX:= LSource.X;' /
  'LDest.X:= Self.fX;'. False (pWhy says why) when a line is not '<ident> := <ident>;' or names an object field (a
  plain copy would share the object): the method then keeps its with header. A body already in the generator form is
  returned unchanged. }
function QualifyAssignBody(const pText, pBody, pClass: string; pAssignTo: Boolean; out pNew, pWhy: string): Boolean;  // dl:ok primitive-obsession@4a21 -- REVIEWED 2026-12-22 v240 ORMGEN24: a private text helper of the header upgrader; the unit text, the region body and the class name are three different strings, and pNew / pWhy are its two results
var
  Eol: string;
  Indent: string;
  Lines: TArray<string>;
  M: TMatch;
  Plain: TRegEx;
begin
  pNew:= pBody;
  pWhy:= '';
  if TRegEx.IsMatch(pBody, PAT_QUALIFIED_LOCAL, [roIgnoreCase, roMultiLine]) then
    Exit(True);
  Eol:= if pBody.Contains(#13#10) then #13#10 else #10;
  Lines:= pBody.Split([Eol]);
  Indent:= '';
  Plain:= TRegEx.Create(PAT_PLAIN_ASSIGN);
  { Lines[0] is the rest of the REGION line, the last item the indent of the ENDREGION line }
  for var I: Integer:= 1 to High(Lines) - 1 do
  begin
    if Lines[I].Trim.IsEmpty then
      Continue;
    M:= Plain.Match(Lines[I]);
    if not M.Success then
    begin
      pWhy:= Format('line ''%s'' is not <ident> := <ident>;', [Lines[I].Trim]);
      Exit(False);
    end;
    var Field: string:= if pAssignTo then M.Groups[3].Value else M.Groups[2].Value;
    var FieldType: string:= FieldTypeOf(pText, Field);
    if FieldType.IsEmpty or IsObjectFieldType(FieldType) then
    begin
      pWhy:= Format('field %s is %s: a plain copy would share the object', [Field,
        if FieldType.IsEmpty then 'not declared in the unit' else 'of type ' + FieldType]);
      Exit(False);
    end;
    if Indent.IsEmpty then
      Indent:= M.Groups[1].Value;
    Lines[I]:= if pAssignTo then
      Format('%sLDest.%s:= Self.%s;', [M.Groups[1].Value, M.Groups[2].Value, M.Groups[3].Value])
    else
      Format('%sSelf.%s:= LSource.%s;', [M.Groups[1].Value, M.Groups[2].Value, M.Groups[3].Value]);
  end;
  if Indent.IsEmpty then
    Exit(True);
  Lines[0]:= Lines[0] + Eol + Indent + (if pAssignTo then 'var LDest: ' + pClass + ':= ' + pClass + '(Dest);' else
    'var LSource: ' + pClass + ':= ' + pClass + '(Source);');
  pNew:= string.Join(Eol, Lines);
  Result:= True;
end;

function UpgradeAssign(const pText, pClass, pMethod, pParam, pRegion: string; pNotes: TStrings): string;
var
  M: TMatch;
  R: TMatch;
  Eol: string;
  NewBody: string;
  Why: string;
  IsNew: Boolean;

  function Pat(const pTemplate: string): string;
  begin
    Result:= Format(pTemplate, [pClass, pMethod, pParam, pRegion]);
  end;

begin
  Result:= pText;
  { the current header (2.3 left the region body as it was): only the body may still need qualifying }
  M:= Rx(Pat(PAT_METHOD + PAT_NEW)).Match(pText);
  IsNew:= M.Success;
  if IsNew then
  begin
    if not TailIsGenerated(pText, Pat(PAT_TAIL), M.Index + M.Length) then
      Exit;
  end
  else
  begin
    M:= Rx('(' + Pat(PAT_METHOD) + ')' + Pat(PAT_OLD)).Match(pText);
    if not (M.Success and TailIsGenerated(pText, Pat(PAT_TAIL), M.Index + M.Length)) then
    begin
      pNotes.Add(pMethod + ' is not in the generated form (hand-edited?): left unchanged');
      Exit;
    end;
  end;
  R:= Rx(Pat(PAT_REGION_BODY)).Match(pText, M.Index + M.Length);
  if not R.Success then
    Exit;
  if not QualifyAssignBody(pText, R.Groups[4].Value, pClass, pRegion = REGION_ASSIGN_TO, NewBody, Why) then
  begin
    pNotes.Add(Format('%s: region %s %s: header kept', [pMethod, pRegion, Why]));
    Exit;
  end;
  { a changed body no longer matches a hash on its marker: the region becomes an unhashed one (update-orm checks its
    lines against the generator forms) }
  if NewBody <> R.Groups[4].Value then
  begin
    Result:= Copy(pText, 1, R.Index - 1) + R.Groups[1].Value + R.Groups[3].Value + NewBody +
      Copy(pText, R.Index + R.Length, MaxInt);
  end;
  if IsNew then
    Exit;
  { the old with header: replaced; R lies behind M, so M's offsets still hold in Result }
  Eol:= if pText.Contains(#13#10) then #13#10 else #10;
  Result:= Copy(Result, 1, M.Index - 1) + M.Groups[1].Value +
    'if ' + pParam + ' is not ' + pClass + ' then' + Eol + '    inherited' + Eol + '  else' + Eol + '  begin' +
    Copy(Result, M.Index + M.Length, MaxInt);
end;

function UpgradeReader(const pText, pClass: string; pNotes: TStrings): string;
var
  H, V, N: TMatch;
  First, Last: Integer;
  Body: string;
begin
  Result:= pText;
  H:= Rx(Format(PAT_READER, [pClass])).Match(pText);
  if not H.Success then
    Exit;
  First:= H.Index + H.Length;
  N:= Rx(Format(PAT_NEXT_METHOD, [pClass])).Match(pText, First);
  Last:= if N.Success then N.Index else Length(pText) + 1;
  Body:= Copy(pText, First, Last - First);
  if not TRegEx.IsMatch(Body, PAT_READER_LOCALS, [roIgnoreCase]) then
    Exit;
  V:= Rx(PAT_READER_VARS).Match(pText, First);
  if V.Success and not TRegEx.IsMatch(Copy(Body, V.Length + 1, MaxInt), PAT_READER_LOCALS, [roIgnoreCase]) then
    Result:= Copy(pText, 1, First - 1) + Copy(pText, First + V.Length, MaxInt)
  else
    pNotes.Add('Reader uses StreamSize / ByteTemp, or its var block is hand-edited: left unchanged (run repo update-orm first)');
end;

{ 2.3 ORMN15: the generated RegisterComponents line of a pre-1.70 u unit with the generator's component-palette-icon
  review (the hash is the lint checker's own, so the marker goes stale when the line is edited); any other line is kept }
function ReviewRegisterLine(const pText, pClass: string): string;
var
  M: TMatch;
begin
  M:= Rx(Format(PAT_REGISTER_LINE, [pClass])).Match(pText);
  { v240 ORMGEN24: the undated marker the 2.3 upgrader wrote is the generator's own text: re-stamped (a hand marker
    never matches, it is not this text) }
  if not M.Success then
    M:= Rx(Format(PAT_REGISTER_LINE_UNDATED, [pClass])).Match(pText);
  if not M.Success then
    Exit(pText);
  Result:= Splice(pText, M, M.Groups[1].Value + '  // dl:ok ' + PALETTE_RULE + '@' + TReviewMarkers.HashLine(M.Groups[1].Value) +
    ' -- REVIEWED ' + ORM_REVIEW_DATE + ' by the drag-lint ORM generator (a machine rule, v170 ORMGENLINT; regenerate ' +
    'to re-check): ' + PALETTE_WHY);
end;

function UpgradeOrmHeaderText(const pText, pIdent: string; pNotes: TStrings): string;
var
  Cls: string;
begin
  Cls:= CLASS_PREFIX + pIdent;
  Result:= UpgradeAssign(pText, Cls, 'Assign', 'Source', '4', pNotes);
  Result:= UpgradeAssign(Result, Cls, 'AssignTo', 'Dest', '6', pNotes);
  Result:= UpgradeReader(Result, Cls, pNotes);
  Result:= ReviewRegisterLine(Result, Cls);
end;

{ 2.3 ORMN15: 'Assign(const IValue: Imc<T>)' of a converted i unit becomes 'Assign(const pValue: Imc<T>)'; only when the
  generated declaration is the one match, in the code and in the text (a commented-out copy keeps the unit as it is) }
function RenameIntfParam(const pText, pIdent: string): string;
var
  Pattern: string;
  M: TMatch;
begin
  Result:= pText;
  Pattern:= Format(PAT_I_IVALUE, [pIdent]);
  if (CountOf(CodeOf(pText), Pattern) <> 1) or (CountOf(pText, Pattern) <> 1) then
    Exit;
  M:= Rx(Pattern).Match(pText);
  Result:= Splice(pText, M, M.Groups[1].Value + I_PARAM_NAME + M.Groups[2].Value);
end;

procedure UpgradeOrmAssignPair(const pIntfText, pUnitText, pIdent: string; pHasIntf: Boolean; pNotes: TStrings;
  out pNewIntf, pNewUnit: string);
var
  Cls, Work, Eol: string;
  M: TMatch;
  IntfS, UnitS: TAssignIState;
begin
  pNewIntf:= pIntfText;
  pNewUnit:= pUnitText;
  Cls:= CLASS_PREFIX + pIdent;
  UnitS:= UnitState(pUnitText, pIdent, Cls);
  IntfS:= if pHasIntf then IntfState(pIntfText, pIdent) else aiNone;
  if (UnitS = aiNone) and (IntfS = aiNone) then
    Exit;
  if (UnitS = aiNew) and (IntfS = aiNew) then
  begin
    pNewIntf:= RenameIntfParam(pIntfText, pIdent);
    Exit;
  end;
  if (UnitS not in [aiOld, aiNew]) or (IntfS not in [aiOld, aiNew]) then
  begin
    pNotes.Add('AssignI is not in the generated form on both sides (i and u unit; hand-edited, missing or half converted?): ' +
      'i and u left unchanged');
    Exit;
  end;
  if IntfS = aiOld then
  begin
    M:= Rx(Format(PAT_I_OLD, [pIdent])).Match(pIntfText);
    pNewIntf:= Splice(pIntfText, M, M.Value.Replace('AssignI', 'Assign', [rfIgnoreCase]));
  end;
  pNewIntf:= RenameIntfParam(pNewIntf, pIdent);
  if UnitS = aiOld then
  begin
    M:= Rx(Format(PAT_U_DECL_OLD, [pIdent])).Match(pUnitText);
    Eol:= if pUnitText.Contains(#13#10) then #13#10 else #10;
    { only one of a set of overloaded methods can be published (E2266): Assign(Imc) goes into a public section }
    Work:= Splice(pUnitText, M, '  public' + Eol + '     procedure Assign(const Value: Imc' + pIdent + '); reintroduce; overload;' + Eol + '  published');
    M:= Rx(Format(PAT_U_IMPL_OLD, [pIdent, Cls])).Match(Work);
    Work:= Splice(Work, M, M.Groups[1].Value + 'Assign' + M.Groups[2].Value);
    M:= Rx(Format(PAT_SRC_OLD, [pIdent])).Match(Work);
    pNewUnit:= if M.Success then Splice(Work, M, M.Groups[1].Value + 'overload; ' + M.Groups[2].Value) else Work;
  end;
  { the states ignore // comments, the edits do not: a commented-out copy above the real declaration takes the edit }
  if (IntfState(pNewIntf, pIdent) <> aiNew) or (UnitState(pNewUnit, pIdent, Cls) <> aiNew) then
  begin
    pNewIntf:= pIntfText;
    pNewUnit:= pUnitText;
    pNotes.Add('AssignI: a commented-out copy of a generated declaration is in the way: i and u left unchanged');
  end;
end;

function FindAssignICalls(const pText: string): TArray<Integer>;
var
  Lines: TArray<string>;
  Hits: TList<Integer>;
  I: Integer;
  Line: string;
begin
  Hits:= TList<Integer>.Create;
  try
    Lines:= pText.Replace(#13#10, #10).Split([#10]);
    for I:= 0 to High(Lines) do
    begin
      Line:= Lines[I].Trim;
      if Rx(PAT_ASSIGNI_CALL).IsMatch(Line) and not Line.StartsWith('//') and not Rx(PAT_DECL_LINE).IsMatch(Line) then
        Hits.Add(I + 1);
    end;
    Result:= Hits.ToArray;
  finally
    Hits.Free;
  end;
end;

function IsAssignOverloadPair(const pIntfText, pUnitText, pIdent: string): Boolean;
begin
  Result:= (IntfState(pIntfText, pIdent) = aiNew) and (UnitState(pUnitText, pIdent, CLASS_PREFIX + pIdent) = aiNew);
end;

function CallerSiteIsOfTable(const pSite: TOrmCallerSite; const pIdent: string): Boolean;
var
  Owner: string;
begin
  for Owner in [CLASS_PREFIX + pIdent, INTF_PREFIX + pIdent] do
    if SameText(pSite.ReceiverType, Owner) or pSite.TargetQName.EndsWith('.' + Owner + '.' + ASSIGNI_NAME, True) then
      Exit(True);
  Result:= False;
end;

{ the offset (1-based) of the first character of each line }
function LineStarts(const pText: string): TArray<Integer>;
var
  I: Integer;
begin
  Result:= [1];
  for I:= 1 to Length(pText) do
    if pText[I] = #10 then
      Result:= Result + [I + 1];
end;

function IsIdentChar(const pText: string; pPos: Integer): Boolean;
begin
  Result:= InRange(pPos, 1, Length(pText)) and CharInSet(pText[pPos], ['A' .. 'Z', 'a' .. 'z', '0' .. '9', '_']);
end;

{ True when the word pWord starts at pPos, stands alone and is followed by '(' (blanks allowed) }
function CallAt(const pText: string; pPos: Integer; const pWord: string): Boolean;
var
  After: Integer;
begin
  Result:= SameText(Copy(pText, pPos, Length(pWord)), pWord) and not IsIdentChar(pText, pPos - 1) and
    not IsIdentChar(pText, pPos + Length(pWord));
  if not Result then
    Exit;
  After:= pPos + Length(pWord);
  while (After <= Length(pText)) and CharInSet(pText[After], [' ', #9]) do
    Inc(After);
  Result:= (After <= Length(pText)) and (pText[After] = '(');
end;

function FixAssignICallSites(const pText: string; const pSites: TArray<TOrmCallerSite>; pFixed, pStale: TStrings): string;
var
  Starts: TArray<Integer>;
  Sites: TArray<TOrmCallerSite>;
  Site: TOrmCallerSite;
  Fixed: TStringList;
  Pos: Integer;
  AnyStale: Boolean;
begin
  Result:= pText;
  Starts:= LineStarts(pText);
  Sites:= Copy(pSites);
  { back to front: a rewrite never moves a site that is still to come }
  TArray.Sort<TOrmCallerSite>(Sites, TComparer<TOrmCallerSite>.Construct(
    function(const pLeft, pRight: TOrmCallerSite): Integer
    begin
      Result:= if pLeft.Line <> pRight.Line then pRight.Line - pLeft.Line else pRight.Col - pLeft.Col;
    end));
  AnyStale:= False;
  Fixed:= TStringList.Create;
  try
    for var LItem in Sites do
    begin
      Site:= LItem;
      Pos:= if InRange(Site.Line, 1, Length(Starts)) and (Site.Col >= 1) then Starts[Site.Line - 1] + Site.Col - 1 else 0;
      if (Pos > 0) and CallAt(Result, Pos, ASSIGNI_NAME) then
      begin
        Delete(Result, Pos + Length(ASSIGNI_NAME) - 1, 1);
        Fixed.Insert(0, Format('%d:%d %s -> %s (%s)', [Site.Line, Site.Col, ASSIGNI_NAME, ASSIGN_NAME,
          if Site.ReceiverType <> '' then Site.ReceiverType else Site.TargetQName]));
      end
      else if not ((Pos > 0) and CallAt(Result, Pos, ASSIGN_NAME)) then
      begin
        AnyStale:= True;
        pStale.Add(IntToStr(Site.Line));
      end;
    end;
    if AnyStale then
      Exit(pText);
    pFixed.AddStrings(Fixed);
  finally
    Fixed.Free;
  end;
end;

function HasOrmWithHeader(const pText, pIdent, pParam: string): Boolean;
begin
  Result:= Rx(Format('\bwith\s+%s\s+as\s+%s%s\s+do\b', [pParam, CLASS_PREFIX, pIdent])).IsMatch(pText);
end;

end.
