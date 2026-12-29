unit DRagLint.FieldRepo.EnumCand;

{ drag-lint 1.64 lane ENUMCAND -- the shared engine of the ORM3 enum tools E1 (`repo enum-candidates`)
  and E5 (lint rule used-as-enum): which values of ONE unit are only ever compared with, tested
  against, case'd over or assigned a small closed set of literals. Pure: one parse tree in, records
  out; no index, no database.

  A SUBJECT is a storage place written by name: a variable, a parameter, a field, a property, a
  dotted chain of them, or a dataset field (`Q.FieldByName('STATUS')`, `Q['STATUS']`,
  `Q.FieldValues['STATUS']`, a persistent field `QSTATUS`), with the value accessor (`.AsString`,
  `.AsInteger`, `.Value` ...), a wrapper (`Trim`, `UpperCase` ...) and a first-character index
  (`[1]`) stripped. A call with arguments other than FieldByName / FindField is never a subject.

  A SITE is one place where a literal meets the subject:
    compare  `S = 'A'`, `S <> 'A'` (either side)
    in       `S in ['A', 'R']` (every element a literal)
    case     `case S of 'A': ...; 'R', 'X': ... end` (every label a literal)
    assign   `S := 'A'`
  A CODE literal is a string of 1..ENUM_MAX_CODE_LEN letters, digits or '_' (`#65` counts as 'A'),
  or an integer in ENUM_INT_MIN..ENUM_INT_MAX. The empty string is neutral (a blank check).

  A TAINT is a use that shows the subject is NOT a closed set: compared with a non-literal or with a
  literal that is no code (a blank, a long text, a real, True / nil), an ordering compare (< > <= >=),
  an `in` over a set that holds a non-literal or a range, a case with a non-literal or range label,
  a compound assignment (+= ...). Arithmetic is counted apart (Arith) and taints an integer subject
  only. An assignment from a non-literal is counted as an opaque write and taints nothing. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  ;

const
  /// <summary>Rule id of E5: a value used only against a small closed literal set.</summary>
  RULE_USED_AS_ENUM = 'used-as-enum';
  /// <summary>Most distinct values a closed set may hold to be called an enum candidate.</summary>
  ENUM_MAX_VALUES = 10;
  /// <summary>Longest string literal that still counts as a code ('A', 'AC', 'NEW').</summary>
  ENUM_MAX_CODE_LEN = 8;
  /// <summary>Lowest integer literal that still counts as a code (a signed byte).</summary>
  ENUM_INT_MIN = -128;
  /// <summary>Highest integer literal that still counts as a code (an unsigned byte).</summary>
  ENUM_INT_MAX = 255;

type
  /// <summary>The kind of the literals a subject meets.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TScanRun.AddSite (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TScanRun.ClassifyLiteral (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TScanRun.FieldShape (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TScanRun.IsLiteralNode (DRagLint.FieldRepo.EnumCand.pas) (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumLitKind = (
    /// <summary>No code literal seen yet.</summary>
    elkNone,
    /// <summary>String / character codes ('A', #65, 'AC').</summary>
    elkText,
    /// <summary>Integer codes (1, -1, $10).</summary>
    elkInteger,
    /// <summary>Both kinds met the same subject; never an enum candidate.</summary>
    elkMixed);

  /// <summary>How a literal meets the subject at one site.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCand.pas), declaration (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCand.TScanRun.AddSite (DRagLint.FieldRepo.EnumCand.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumSiteKind = (
    /// <summary>`S = lit` or `S &lt;&gt; lit`.</summary>
    eskCompare,
    /// <summary>`S in [lit, lit]`.</summary>
    eskIn,
    /// <summary>`case S of lit: ...`.</summary>
    eskCase,
    /// <summary>`S := lit`.</summary>
    eskAssign);

  /// <summary>One place where code literals meet a subject.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TEnumSubject.HasCase (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TEnumSubject.ReadSites (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TScanRun.AddSite (DRagLint.FieldRepo.EnumCand.pas), DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCand, DRagLint.FieldRepo.EnumCandReport, DRagLint.V164.EnumCand</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumSite = record
    /// <summary>How the literals meet the subject.</summary>
    Kind: TEnumSiteKind;
    /// <summary>Start of the SUBJECT node (tree-sitter point: 0-based row, 0-based byte column).</summary>
    StartPoint: TTSPoint;
    /// <summary>End of the subject node (tree-sitter point).</summary>
    EndPoint: TTSPoint;
    /// <summary>Start of the operand as written, accessor / wrapper / [1] included (tree-sitter point).</summary>
    OperandStart: TTSPoint;
    /// <summary>End of the operand as written (tree-sitter point).</summary>
    OperandEnd: TTSPoint;
    /// <summary>The code values of this site, canonical (a string as written without quotes, an integer in decimal).</summary>
    Values: TArray<string>;
  end;

  /// <summary>Everything one unit does with one subject that matters for the enum decision.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TEnumCandScan.ScanUnit (DRagLint.FieldRepo.EnumCand.pas), DRagLint.FieldRepo.EnumCand.TScanRun.Run (DRagLint.FieldRepo.EnumCand.pas), DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCand, DRagLint.FieldRepo.EnumCandReport, DRagLint.V164.EnumCand</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumSubject = record
    /// <summary>Identity inside the unit: normalised text, lower case; a local or parameter is prefixed with its routine.</summary>
    Key: string;
    /// <summary>The subject as written at its first site, blanks folded, cut to 60 characters.</summary>
    Shown: string;
    /// <summary>Upper-case dataset field name of a FieldByName / FindField / ['X'] / FieldValues['X'] subject, else ''.</summary>
    FieldName: string;
    /// <summary>Lower-case root name of the chain ('q' of Q.FieldByName('X'), 'fstatus', 'self' dropped).</summary>
    RootName: string;
    /// <summary>True when the root of the chain is a local variable or a parameter of the enclosing routine.</summary>
    IsLocal: Boolean;
    /// <summary>The literal sites, in source order.</summary>
    Sites: TArray<TEnumSite>;
    /// <summary>The distinct code values of all sites, in first-seen order.</summary>
    Values: TArray<string>;
    /// <summary>The kind of the code values.</summary>
    LitKind: TEnumLitKind;
    /// <summary>Uses that show the subject is not a closed set (see the unit comment).</summary>
    Taints: Integer;
    /// <summary>Arithmetic uses (+ - * / div mod); taint an integer subject only.</summary>
    Arith: Integer;
    /// <summary>Assignments from a non-literal.</summary>
    OpaqueWrites: Integer;
    /// <summary>Assignments of the blank string (neutral: a cleared value).</summary>
    BlankWrites: Integer;
    /// <summary>Sites that read the subject (compare, in, case).</summary>
    /// <returns>Count of eskCompare, eskIn and eskCase sites.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike (DRagLint.FieldRepo.EnumCand.pas), DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas)</para>
    /// <para>Reads: Sites</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumSubject.HasCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadSites: Integer;
    /// <summary>True when one of the sites is a case statement.</summary>
    /// <returns>True for at least one eskCase site.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike (DRagLint.FieldRepo.EnumCand.pas)</para>
    /// <para>Returns: False</para>
    /// <para>Reads: Sites</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumSubject.ReadSites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasCase: Boolean;
  end;

  /// <summary>The E1/E5 scanner over one parsed unit, and the E5 decision.</summary>
  /// <remarks>
  /// Stateless; class methods only; thread-safe for distinct trees. Never touches an index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.EnumCandReport.TCollectRun.ScanDb (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCandReport, DRagLint.V164.EnumCand</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandScan = class
  public
    /// <summary>Every subject of one unit that met at least one code literal or a taint after one.</summary>
    /// <param name="ASrc">The UTF-8 bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>Subjects with at least one site, in the order of their first site; nil when none.</returns>
    /// <remarks>
    /// Subjects that never met a code literal are dropped, whatever their taints.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumCandReport.TCollectRun.ScanDb (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCand.TScanRun.Create, DRagLint.FieldRepo.EnumCand.TScanRun.Run, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Returns: LRun.Run(ARoot)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TScanRun.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TScanRun.Run"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ValuesText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ScanUnit(const ASrc: TBytes; const ARoot: TTSNode): TArray<TEnumSubject>; static;
    /// <summary>The E5 decision: is this subject used as an enum?</summary>
    /// <param name="ASubject">A subject of ScanUnit.</param>
    /// <returns>True when it has no taint, 2..ENUM_MAX_VALUES distinct values of one kind, at least two sites of
    /// which at least one reads it; an integer subject must also have no arithmetic and a case site or three or
    /// more values (a 0 / 1 pair is a flag or a count, not an enum).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCand.TEnumSubject.HasCase, DRagLint.FieldRepo.EnumCand.TEnumSubject.ReadSites, System.Math.InRange/3</para>
    /// <para>Returns: LClean and LSmallSet and LUsed and LIntOk</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumSubject.HasCase"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumSubject.ReadSites"/>
    /// <seealso cref="System.Math.InRange"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ScanUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ValuesText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsEnumLike(const ASubject: TEnumSubject): Boolean; static;
    /// <summary>The values as Delphi literals for a message: 'A', 'R' or 1, 2, 3.</summary>
    /// <param name="AValues">Canonical values.</param>
    /// <param name="AKind">Their kind; elkText quotes them.</param>
    /// <returns>The values joined with ', '.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas)</para>
    /// <para>Calls: System.SysUtils.QuotedStr, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: string.Join(', ', LParts)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.QuotedStr"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ScanUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ValuesText(const AValues: TArray<string>; AKind: TEnumLitKind): string; static;
  end;

implementation

uses
  System.StrUtils
  , System.Math
  , System.Generics.Defaults
  , DRagLint.V151.CMP.Support
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_SUBSCRIPT = 'exprSubscript';
  N_PARENS = 'exprParens';
  N_ARGS = 'exprArgs';
  N_BINARY = 'exprBinary';
  N_UNARY = 'exprUnary';
  N_BRACKETS = 'exprBrackets';
  N_ASSIGN = 'assignment';
  N_CASE = 'case';
  N_CASE_CASE = 'caseCase';
  N_CASE_LABEL = 'caseLabel';
  N_RANGE = 'range';
  N_LIT_STRING = 'literalString';
  N_LIT_NUMBER = 'literalNumber';
  N_ROUTINE = 'defProc';
  N_VARS = 'declVars';
  N_VAR = 'declVar';
  N_PARAM = 'declArg';
  N_INLINE_VAR = 'varAssignDef';
  N_INLINE_VAR_NOINIT = 'varDef';
  K_CASE = 'kCase';
  K_EQ = 'kEq';
  K_NEQ = 'kNeq';
  K_IN = 'kIn';
  K_NOT = 'kNot';
  K_ASSIGN = 'kAssign';
  K_SUB = 'kSub';
  K_TRUE = 'kTrue';
  K_FALSE = 'kFalse';
  K_NIL = 'kNil';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_OPERATOR = 'operator';
  F_OPERAND = 'operand';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_LABEL = 'label';
  F_HEADER = 'header';
  F_BODY = 'body';
  ORDER_OPS: array[0..3] of string = ('kLt', 'kGt', 'kLte', 'kGte');
  ARITH_OPS: array[0..5] of string = ('kAdd', 'kSub', 'kMul', 'kFdiv', 'kDiv', 'kMod');
  WRAPPERS: array[0..6] of string = ('trim', 'trimleft', 'trimright', 'uppercase', 'ansiuppercase', 'lowercase',
    'ansilowercase');
  ACCESSORS: array[0..9] of string = ('asstring', 'asinteger', 'assmallint', 'aslargeint', 'asansistring',
    'aswidestring', 'asvariant', 'asbyte', 'asshortint', 'value');
  FIELD_CALLS: array[0..1] of string = ('fieldbyname', 'findfield');
  NAME_FIELD_VALUES = 'fieldvalues';
  NAME_SELF = 'self';
  MAX_SHOWN = 60;
  FIRST_CHAR_INDEX = '1';
  BLANKS: array[0..3] of string = (' ', #9, #13, #10);
  QUOTE = '''';
  MAX_CHAR_CODE = High(Word);

type
  { What a literal node holds. }
  TLitClass = (lcNone, lcCode, lcBlank, lcOther);

  { One subject under construction. }
  TSubjectAcc = class
  public
    S: TEnumSubject;
    Order: Integer;
  end;

  { The parts of a subject that identify it. }
  TSubjectId = record
    Node: TTSNode;
    Operand: TTSNode;
    Key: string;
    FieldName: string;
    RootName: string;
    IsLocal: Boolean;
  end;

  { One scan over one unit; owns its accumulators. }
  TScanRun = class  // dl:ok high-response@94a7 -- REVIEWED 2026-12-02 v164 ENUMCAND: one private walk object; the literal, subject and site helpers share its state
  private
    FSrc: TBytes;
    FSubjects: TObjectDictionary<string, TSubjectAcc>;
    FLocals: TList<TDictionary<string, Boolean>>;
    FRoutineIds: TList<string>;
    FCount: Integer;
    function Low(const N: TTSNode): string;
    function Squeezed(const N: TTSNode): string;
    class function Unparen(const N: TTSNode): TTSNode; static;
    class function OneArg(const AArgs: TTSNode): TTSNode; static;
    function LiteralText(const N: TTSNode; out AValue: string): Boolean;
    function ClassifyString(const N: TTSNode; out AValue: string): TLitClass;
    function ClassifyNumber(const N: TTSNode; out AValue: string): TLitClass;
    function ClassifyLiteral(const N: TTSNode; out AValue: string; out AKind: TEnumLitKind): TLitClass;
    function IsLiteralNode(const N: TTSNode): Boolean;
    function FieldShape(const N: TTSNode; out ADataset: TTSNode; out AField: string): Boolean;
    function Named(const N: TTSNode): Boolean;
    function RootOf(const N: TTSNode): string;
    function IsLocalName(const AName: string): Boolean;
    function SubjectOf(const N: TTSNode; out AId: TSubjectId): Boolean;
    function Acc(const AId: TSubjectId): TSubjectAcc;
    procedure AddSite(const AId: TSubjectId; AKind: TEnumSiteKind; const AValues: TArray<string>;
      const AKinds: TArray<TEnumLitKind>);
    procedure Taint(const AId: TSubjectId);
    procedure TaintNode(const N: TTSNode);
    procedure CompareSide(const ASubjectNode, ALiteralNode: TTSNode);
    procedure OnBinary(const N: TTSNode);
    procedure OnIn(const ASubjectNode, ASetNode: TTSNode);
    procedure OnAssign(const N: TTSNode);
    procedure OnCase(const N: TTSNode);
    procedure AddIdents(const N: TTSNode; ASet: TDictionary<string, Boolean>);
    procedure EnterRoutine(const N: TTSNode);
    procedure Walk(const N: TTSNode);
  public
    constructor Create(const ASrc: TBytes);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TEnumSubject>;
  end;

{ TEnumSubject }

function TEnumSubject.ReadSites: Integer;
begin
  Result:= 0;
  for var LSite: TEnumSite in Sites do
    if LSite.Kind <> eskAssign then Inc(Result);
end;

function TEnumSubject.HasCase: Boolean;
begin
  for var LSite: TEnumSite in Sites do
    if LSite.Kind = eskCase then Exit(True);
  Result:= False;
end;

{ TScanRun }

constructor TScanRun.Create(const ASrc: TBytes);
begin
  inherited Create;
  FSrc:= ASrc;
  FSubjects:= TObjectDictionary<string, TSubjectAcc>.Create([doOwnsValues]);
  FLocals:= TList<TDictionary<string, Boolean>>.Create;
  FRoutineIds:= TList<string>.Create;
end;

destructor TScanRun.Destroy;
begin
  for var LSet: TDictionary<string, Boolean> in FLocals do LSet.Free;
  FLocals.Free;
  FRoutineIds.Free;
  FSubjects.Free;
  inherited Destroy;
end;

function TScanRun.Low(const N: TTSNode): string;
begin
  Result:= CmpLow(FSrc, N);
end;

{ Source text with every blank removed. }
function TScanRun.Squeezed(const N: TTSNode): string;
begin
  Result:= CmpText(FSrc, N);
  for var LBlank: string in BLANKS do
    Result:= StringReplace(Result, LBlank, '', [rfReplaceAll]);
end;

class function TScanRun.Unparen(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

{ The only argument of an exprArgs node; a null node when there is not exactly one. }
class function TScanRun.OneArg(const AArgs: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if AArgs.IsNull or (AArgs.NodeType <> N_ARGS) or (AArgs.NamedChildCount <> 1) then Exit;
  Result:= AArgs.NamedChild(0);
end;

{ The value of a string literal: quoted runs with '' as one quote, #NN / #$NN character codes. False for
  anything else (a ^X control character, a multi-line literal). }
function TScanRun.LiteralText(const N: TTSNode; out AValue: string): Boolean;
var
  LText: string;
  LPos, LCode: Integer;
  LOut: TStringBuilder;
begin
  LText:= Trim(CmpText(FSrc, N));
  LPos:= 1;
  Result:= True;
  LOut:= TStringBuilder.Create;
  try
    while Result and (LPos <= Length(LText)) do
      case LText[LPos] of
        QUOTE:
          begin
            Inc(LPos);
            while (LPos <= Length(LText)) and not ((LText[LPos] = QUOTE) and
              ((LPos = Length(LText)) or (LText[LPos + 1] <> QUOTE))) do
            begin
              LOut.Append(LText[LPos]);
              Inc(LPos, if LText[LPos] = QUOTE then 2 else 1);
            end;
            Result:= LPos <= Length(LText);
            Inc(LPos);
          end;
        '#':
          begin
            var LStart: Integer:= LPos + 1;
            Inc(LPos);
            while (LPos <= Length(LText)) and CharInSet(LText[LPos], ['0'..'9', '$', 'a'..'f', 'A'..'F']) do Inc(LPos);
            Result:= TryStrToInt(Copy(LText, LStart, LPos - LStart), LCode) and InRange(LCode, 0, MAX_CHAR_CODE);
            if Result then LOut.Append(Char(LCode));
          end;
        ' ', #9, #13, #10: Inc(LPos);
      else
        Result:= False;
      end;
    AValue:= if Result then LOut.ToString else '';
  finally
    LOut.Free;
  end;
end;

function TScanRun.IsLiteralNode(const N: TTSNode): Boolean;
var
  LValue: string;
  LKind: TEnumLitKind;
begin
  Result:= ClassifyLiteral(N, LValue, LKind) <> lcNone;
end;

{ A string literal: a code of letters, digits and '_' up to ENUM_MAX_CODE_LEN, a blank, or any other text. }
function TScanRun.ClassifyString(const N: TTSNode; out AValue: string): TLitClass;
begin
  if not LiteralText(N, AValue) then Result:= lcOther
  else if AValue = '' then Result:= lcBlank
  else if Length(AValue) > ENUM_MAX_CODE_LEN then Result:= lcOther
  else
  begin
    Result:= lcCode;
    for var LCh: Char in AValue do
      if not CharInSet(LCh, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Result:= lcOther;
  end;
end;

{ An integer literal (or `-literal`) in the byte range is a code; a real or a larger integer is another literal. }
function TScanRun.ClassifyNumber(const N: TTSNode; out AValue: string): TLitClass;
var
  LNode: TTSNode;
  LInt: Int64;
  LSign: string;
begin
  LNode:= N;
  LSign:= '';
  if LNode.NodeType = N_UNARY then
  begin
    LNode:= Unparen(LNode.ChildByField(F_OPERAND));
    LSign:= '-';
  end;
  AValue:= '';
  if LNode.IsNull or (LNode.NodeType <> N_LIT_NUMBER) then Result:= lcNone
  else if not CmpIntLiteral(LSign + StringReplace(Trim(CmpText(FSrc, LNode)), '_', '', [rfReplaceAll]), LInt) or
    not InRange(LInt, ENUM_INT_MIN, ENUM_INT_MAX) then Result:= lcOther
  else
  begin
    AValue:= IntToStr(LInt);
    Result:= lcCode;
  end;
end;

{ lcCode = a code (AValue canonical, AKind its kind); lcBlank = ''; lcOther = any other literal (long text,
  real, True / False / nil, an integer outside the byte range); lcNone = not a literal at all. }
function TScanRun.ClassifyLiteral(const N: TTSNode; out AValue: string; out AKind: TEnumLitKind): TLitClass;
begin
  AValue:= '';
  AKind:= elkNone;
  var LNode: TTSNode:= Unparen(N);
  var LType: string:= if LNode.IsNull then '' else LNode.NodeType;
  if MatchStr(LType, [K_TRUE, K_FALSE, K_NIL]) then Result:= lcOther
  else if LType = N_LIT_STRING then
  begin
    Result:= ClassifyString(LNode, AValue);
    if Result = lcCode then AKind:= elkText;
  end
  else if (LType = N_LIT_NUMBER) or ((LType = N_UNARY) and (LNode.ChildByField(F_OPERATOR).NodeType = K_SUB)) then
  begin
    Result:= ClassifyNumber(LNode, AValue);
    if Result = lcCode then AKind:= elkInteger;
  end
  else
    Result:= lcNone;
end;

{ Q.FieldByName('X') / Q.FindField('X') / Q['X'] / Q.FieldValues['X']: True with the dataset node and the
  upper-case field name. }
function TScanRun.FieldShape(const N: TTSNode; out ADataset: TTSNode; out AField: string): Boolean;
var
  LEntity, LArg: TTSNode;
  LKind: TEnumLitKind;
begin
  Result:= False;
  ADataset:= Default(TTSNode);
  AField:= '';
  if N.IsNull or ((N.NodeType <> N_CALL) and (N.NodeType <> N_SUBSCRIPT)) then Exit;
  LEntity:= N.ChildByField(F_ENTITY);
  LArg:= OneArg(N.ChildByField(F_ARGS));
  if LEntity.IsNull or LArg.IsNull or (Unparen(LArg).NodeType <> N_LIT_STRING) then Exit;
  if (ClassifyLiteral(LArg, AField, LKind) <> lcCode) or (LKind <> elkText) then Exit;
  if N.NodeType = N_CALL then
  begin
    if (LEntity.NodeType <> N_DOT) or not MatchStr(Low(LEntity.ChildByField(F_RHS)), FIELD_CALLS) then Exit;
    ADataset:= LEntity.ChildByField(F_LHS);
  end
  else if (LEntity.NodeType = N_DOT) and (Low(LEntity.ChildByField(F_RHS)) = NAME_FIELD_VALUES) then
    ADataset:= LEntity.ChildByField(F_LHS)
  else
    ADataset:= LEntity;
  AField:= UpperCase(AField);
  Result:= (not ADataset.IsNull) and Named(ADataset);
end;

{ A storage place written by name: identifier, dotted chain, field shape, or a subscript by a string literal. }
function TScanRun.Named(const N: TTSNode): Boolean;
var
  LDataset: TTSNode;
  LField: string;
begin
  if N.IsNull then Exit(False);
  var LType: string:= N.NodeType;
  if LType = N_IDENT then Exit(True);
  if LType = N_PARENS then
  begin
    var LInner: TTSNode:= Unparen(N);
    Exit((LInner.NodeType <> N_PARENS) and Named(LInner));
  end;
  if LType = N_DOT then
    Exit(Named(N.ChildByField(F_LHS)) and (N.ChildByField(F_RHS).NodeType = N_IDENT));
  Result:= FieldShape(N, LDataset, LField);
end;

{ Lower-case name of the leftmost identifier of a chain; 'self' is skipped. }
function TScanRun.RootOf(const N: TTSNode): string;
var
  LNode: TTSNode;
begin
  LNode:= Unparen(N);
  while not LNode.IsNull do
  begin
    var LType: string:= LNode.NodeType;
    if LType = N_IDENT then Exit(Low(LNode));
    if LType = N_DOT then
    begin
      var LLeft: TTSNode:= Unparen(LNode.ChildByField(F_LHS));
      if (LLeft.NodeType = N_IDENT) and (Low(LLeft) = NAME_SELF) then Exit(Low(LNode.ChildByField(F_RHS)));
      LNode:= LLeft;
    end
    else if (LType = N_CALL) or (LType = N_SUBSCRIPT) then
      LNode:= Unparen(LNode.ChildByField(F_ENTITY))
    else
      Exit('');
  end;
  Result:= '';
end;

function TScanRun.IsLocalName(const AName: string): Boolean;
begin
  for var LSet: TDictionary<string, Boolean> in FLocals do
    if LSet.ContainsKey(AName) then Exit(True);
  Result:= False;
end;

{ The subject behind N (wrappers, accessors and a [1] index stripped); False when N is no subject. }
function TScanRun.SubjectOf(const N: TTSNode; out AId: TSubjectId): Boolean;
var
  LNode, LDataset: TTSNode;
  LField: string;
begin
  AId:= Default(TSubjectId);
  LNode:= Unparen(N);
  while not LNode.IsNull do
  begin
    var LType: string:= LNode.NodeType;
    var LEntity: TTSNode:= LNode.ChildByField(F_ENTITY);
    var LArg: TTSNode:= OneArg(LNode.ChildByField(F_ARGS));
    if (LType = N_CALL) and (not LEntity.IsNull) and (LEntity.NodeType = N_IDENT) and MatchStr(Low(LEntity), WRAPPERS)
      and not LArg.IsNull then
      LNode:= Unparen(LArg)
    else if (LType = N_SUBSCRIPT) and (not LArg.IsNull) and (Unparen(LArg).NodeType = N_LIT_NUMBER) and
      (Trim(CmpText(FSrc, Unparen(LArg))) = FIRST_CHAR_INDEX) then
      LNode:= Unparen(LEntity)
    else if (LType = N_DOT) and MatchStr(Low(LNode.ChildByField(F_RHS)), ACCESSORS) then
      LNode:= Unparen(LNode.ChildByField(F_LHS))
    else
      Break;
  end;
  if not Named(LNode) then Exit(False);
  { The tree-sitter NodeType tag comes from an external grammar: it can never become a project enum. }
  if (LNode.NodeType = N_DOT) and (Low(LNode.ChildByField(F_RHS)) = 'nodetype') then Exit(False);
  AId.Node:= LNode;
  AId.Operand:= N;
  AId.RootName:= RootOf(LNode);
  AId.IsLocal:= (AId.RootName <> '') and IsLocalName(AId.RootName);
  if FieldShape(LNode, LDataset, LField) then
  begin
    AId.FieldName:= LField;
    AId.Key:= LowerCase(Squeezed(LDataset)) + '.[' + LowerCase(LField) + ']';
  end
  else
    AId.Key:= LowerCase(Squeezed(LNode));
  if AId.Key.StartsWith(NAME_SELF + '.') then AId.Key:= Copy(AId.Key, Length(NAME_SELF) + 2, MaxInt);
  if AId.IsLocal and (FRoutineIds.Count > 0) then AId.Key:= FRoutineIds.Last + ':' + AId.Key;
  Result:= True;
end;

function TScanRun.Acc(const AId: TSubjectId): TSubjectAcc;
begin
  if FSubjects.TryGetValue(AId.Key, Result) then Exit;
  Result:= TSubjectAcc.Create;
  Result.S.Key:= AId.Key;
  Result.S.FieldName:= AId.FieldName;
  Result.S.RootName:= AId.RootName;
  Result.S.IsLocal:= AId.IsLocal;
  Result.S.LitKind:= elkNone;
  Result.Order:= MaxInt;
  FSubjects.Add(AId.Key, Result);
end;

procedure TScanRun.AddSite(const AId: TSubjectId; AKind: TEnumSiteKind; const AValues: TArray<string>;
  const AKinds: TArray<TEnumLitKind>);
var
  LSite: TEnumSite;
begin
  var LAcc: TSubjectAcc:= Acc(AId);
  LSite.Kind:= AKind;
  LSite.StartPoint:= AId.Node.StartPoint;
  LSite.EndPoint:= AId.Node.EndPoint;
  LSite.OperandStart:= AId.Operand.StartPoint;
  LSite.OperandEnd:= AId.Operand.EndPoint;
  LSite.Values:= AValues;
  if Length(LAcc.S.Sites) = 0 then
  begin
    Inc(FCount);
    LAcc.Order:= FCount;
    var LShown: string:= Trim(CmpText(FSrc, AId.Node));
    while LShown.Contains('  ') do LShown:= StringReplace(LShown, '  ', ' ', [rfReplaceAll]);
    LShown:= StringReplace(StringReplace(LShown, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
    if Length(LShown) > MAX_SHOWN then LShown:= Copy(LShown, 1, MAX_SHOWN) + '...';
    LAcc.S.Shown:= LShown;
  end;
  LAcc.S.Sites:= LAcc.S.Sites + [LSite];
  for var I: Integer:= 0 to Min(High(AValues), High(AKinds)) do  { parallel arrays, always of one length }
  begin
    if LAcc.S.LitKind = elkNone then LAcc.S.LitKind:= AKinds[I]
    else if LAcc.S.LitKind <> AKinds[I] then LAcc.S.LitKind:= elkMixed;
    if IndexStr(AValues[I], LAcc.S.Values) < 0 then LAcc.S.Values:= LAcc.S.Values + [AValues[I]];
  end;
end;

procedure TScanRun.Taint(const AId: TSubjectId);
begin
  Inc(Acc(AId).S.Taints);
end;

procedure TScanRun.TaintNode(const N: TTSNode);
var
  LId: TSubjectId;
begin
  if SubjectOf(N, LId) then Taint(LId);
end;

{ One side of = / <> is a subject candidate, the other side decides: a code is a site, a blank is neutral,
  anything else taints. }
procedure TScanRun.CompareSide(const ASubjectNode, ALiteralNode: TTSNode);
var
  LId: TSubjectId;
  LValue: string;
  LKind: TEnumLitKind;
begin
  if not SubjectOf(ASubjectNode, LId) then Exit;
  var LClass: TLitClass:= ClassifyLiteral(ALiteralNode, LValue, LKind);
  if LClass = lcCode then AddSite(LId, eskCompare, [LValue], [LKind])
  else if LClass <> lcBlank then Taint(LId);  { a blank check is neutral }
end;

procedure TScanRun.OnIn(const ASubjectNode, ASetNode: TTSNode);
var
  LId: TSubjectId;
  LValues: TArray<string>;
  LKinds: TArray<TEnumLitKind>;
  LValue: string;
  LKind: TEnumLitKind;
begin
  if not SubjectOf(ASubjectNode, LId) then Exit;
  var LSet: TTSNode:= Unparen(ASetNode);
  if LSet.IsNull or (LSet.NodeType <> N_BRACKETS) then
  begin
    Taint(LId);
    Exit;
  end;
  LValues:= nil;
  LKinds:= nil;
  for var I: Integer:= 0 to LSet.NamedChildCount - 1 do
  begin
    var LClass: TLitClass:= ClassifyLiteral(LSet.NamedChild(I), LValue, LKind);
    if LClass = lcCode then
    begin
      LValues:= LValues + [LValue];
      LKinds:= LKinds + [LKind];
    end
    else if LClass <> lcBlank then  { a blank element is neutral }
    begin
      Taint(LId);
      Exit;
    end;
  end;
  if LValues <> nil then AddSite(LId, eskIn, LValues, LKinds);
end;

procedure TScanRun.OnBinary(const N: TTSNode);
var
  LId: TSubjectId;
begin
  var LOp: TTSNode:= N.ChildByField(F_OPERATOR);
  if LOp.IsNull then Exit;
  var LOpType: string:= LOp.NodeType;
  var LLhs: TTSNode:= N.ChildByField(F_LHS);
  var LRhs: TTSNode:= N.ChildByField(F_RHS);
  if (LOpType = K_EQ) or (LOpType = K_NEQ) then
  begin
    if IsLiteralNode(LRhs) then CompareSide(LLhs, LRhs)
    else if IsLiteralNode(LLhs) then CompareSide(LRhs, LLhs)
    else
    begin
      TaintNode(LLhs);
      TaintNode(LRhs);
    end;
  end
  else if (LOpType = K_IN) or ((LOpType = K_NOT) and (not LOp.NextSibling.IsNull) and (LOp.NextSibling.NodeType = K_IN)) then
    OnIn(LLhs, LRhs)
  else if MatchStr(LOpType, ORDER_OPS) then
  begin
    TaintNode(LLhs);
    TaintNode(LRhs);
  end
  else if MatchStr(LOpType, ARITH_OPS) then
  begin
    if SubjectOf(LLhs, LId) then Inc(Acc(LId).S.Arith);
    if SubjectOf(LRhs, LId) then Inc(Acc(LId).S.Arith);
  end;
end;

procedure TScanRun.OnAssign(const N: TTSNode);
var
  LId: TSubjectId;
  LValue: string;
  LKind: TEnumLitKind;
begin
  var LLhs: TTSNode:= N.ChildByField(F_LHS);
  if LLhs.IsNull or (LLhs.NodeType = N_INLINE_VAR) or not SubjectOf(LLhs, LId) then Exit;
  var LOp: TTSNode:= N.ChildByField(F_OPERATOR);
  if LOp.IsNull or (LOp.NodeType <> K_ASSIGN) then
  begin
    Taint(LId);
    Exit;
  end;
  case ClassifyLiteral(N.ChildByField(F_RHS), LValue, LKind) of
    lcCode: AddSite(LId, eskAssign, [LValue], [LKind]);
    lcNone: Inc(Acc(LId).S.OpaqueWrites);
    lcOther: Taint(LId);
    lcBlank: Inc(Acc(LId).S.BlankWrites);  { neutral: the value is cleared }
  end;
end;

procedure TScanRun.OnCase(const N: TTSNode);
var
  LId: TSubjectId;
  LSelector: TTSNode;
  LValues: TArray<string>;
  LKinds: TArray<TEnumLitKind>;
  LValue: string;
  LKind: TEnumLitKind;
begin
  LSelector:= Default(TTSNode);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType <> K_CASE then
    begin
      LSelector:= N.NamedChild(I);
      Break;
    end;
  if LSelector.IsNull or not SubjectOf(LSelector, LId) then Exit;
  LValues:= nil;
  LKinds:= nil;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
  begin
    var LArm: TTSNode:= N.NamedChild(I);
    if LArm.NodeType <> N_CASE_CASE then Continue;
    var LLabel: TTSNode:= LArm.ChildByField(F_LABEL);
    if LLabel.IsNull or (LLabel.NodeType <> N_CASE_LABEL) then Continue;
    for var J: Integer:= 0 to LLabel.NamedChildCount - 1 do
    begin
      var LItem: TTSNode:= LLabel.NamedChild(J);
      if (LItem.NodeType <> N_RANGE) and (ClassifyLiteral(LItem, LValue, LKind) = lcCode) then
      begin
        LValues:= LValues + [LValue];
        LKinds:= LKinds + [LKind];
      end
      else
      begin
        Taint(LId);
        Exit;
      end;
    end;
  end;
  if LValues <> nil then AddSite(LId, eskCase, LValues, LKinds);
end;

{ The identifiers directly under N (the names of a parameter group, a var line or an inline var). }
procedure TScanRun.AddIdents(const N: TTSNode; ASet: TDictionary<string, Boolean>);
begin
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType = N_IDENT then ASet.AddOrSetValue(Low(N.NamedChild(I)), True);
end;

{ Pushes the parameters and locals of one routine (var sections, inline vars of its body). }
procedure TScanRun.EnterRoutine(const N: TTSNode);
var
  LNodes: TList<TTSNode>;
begin
  var LSet: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  FLocals.Add(LSet);
  FRoutineIds.Add('r' + IntToStr(N.StartByte));
  LNodes:= TList<TTSNode>.Create;
  try
    var LHeader: TTSNode:= N.ChildByField(F_HEADER);
    if not LHeader.IsNull then CmpCollect(LHeader.ChildByField(F_ARGS), N_PARAM, LNodes);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = N_VARS then CmpCollect(N.NamedChild(I), N_VAR, LNodes);
    CmpCollect(N.ChildByField(F_BODY), N_INLINE_VAR, LNodes);
    CmpCollect(N.ChildByField(F_BODY), N_INLINE_VAR_NOINIT, LNodes);
    for var LDef: TTSNode in LNodes do AddIdents(LDef, LSet);
  finally
    LNodes.Free;
  end;
end;

procedure TScanRun.Walk(const N: TTSNode);
begin
  if N.IsNull then Exit;
  var LType: string:= N.NodeType;
  var LIsRoutine: Boolean:= LType = N_ROUTINE;
  if LIsRoutine then EnterRoutine(N);
  try
    if LType = N_BINARY then OnBinary(N)
    else if LType = N_ASSIGN then OnAssign(N)
    else if LType = N_CASE then OnCase(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      Walk(N.NamedChild(I));
  finally
    if LIsRoutine then
    begin
      FLocals.Last.Free;
      FLocals.Delete(FLocals.Count - 1);
      FRoutineIds.Delete(FRoutineIds.Count - 1);
    end;
  end;
end;

function TScanRun.Run(const ARoot: TTSNode): TArray<TEnumSubject>;
var
  LList: TList<TSubjectAcc>;
begin
  Walk(ARoot);
  LList:= TList<TSubjectAcc>.Create;
  try
    for var LAcc: TSubjectAcc in FSubjects.Values do
      if Length(LAcc.S.Sites) > 0 then LList.Add(LAcc);
    LList.Sort(TComparer<TSubjectAcc>.Construct(
      function(const A, B: TSubjectAcc): Integer
      begin
        Result:= A.Order - B.Order;
      end));
    Result:= nil;
    for var LAcc: TSubjectAcc in LList do Result:= Result + [LAcc.S];
  finally
    LList.Free;
  end;
end;

{ TEnumCandScan }

class function TEnumCandScan.ScanUnit(const ASrc: TBytes; const ARoot: TTSNode): TArray<TEnumSubject>;
var
  LRun: TScanRun;
begin
  if ARoot.IsNull then Exit(nil);
  LRun:= TScanRun.Create(ASrc);
  try
    Result:= LRun.Run(ARoot);
  finally
    LRun.Free;
  end;
end;

class function TEnumCandScan.IsEnumLike(const ASubject: TEnumSubject): Boolean;
const
  MIN_VALUES = 2;
  MIN_SITES = 2;
  MIN_INT_VALUES_WITHOUT_CASE = 3;
begin
  var LClean: Boolean:= (ASubject.Taints = 0) and (ASubject.LitKind in [elkText, elkInteger]);
  var LSmallSet: Boolean:= InRange(Length(ASubject.Values), MIN_VALUES, ENUM_MAX_VALUES);
  var LUsed: Boolean:= (Length(ASubject.Sites) >= MIN_SITES) and (ASubject.ReadSites >= 1);
  var LIntOk: Boolean:= (ASubject.LitKind <> elkInteger) or
    ((ASubject.Arith = 0) and (ASubject.HasCase or (Length(ASubject.Values) >= MIN_INT_VALUES_WITHOUT_CASE)));
  Result:= LClean and LSmallSet and LUsed and LIntOk;
end;

class function TEnumCandScan.ValuesText(const AValues: TArray<string>; AKind: TEnumLitKind): string;
var
  LParts: TArray<string>;
begin
  LParts:= nil;
  for var LValue: string in AValues do
    LParts:= LParts + [if AKind = elkText then QuotedStr(LValue) else LValue];
  Result:= string.Join(', ', LParts);
end;

end.
