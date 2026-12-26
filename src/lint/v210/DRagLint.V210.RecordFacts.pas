unit DRagLint.V210.RecordFacts;

{ What the 2.1 data-shape rules know about a type declared in the project: the holes the compiler leaves in a record, the
  fields that hold only a pointer, the resource a record frees itself, and the field a class hashes. Read from the parse tree of the
  declaring unit; the index only answers which unit declares a name. Every answer is "not found" instead of a guess. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

type
  /// <summary>State of a compiler switch at one place of a unit.</summary>
  /// <remarks>
  /// ssUnknown: the last directive stands inside a conditional.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.RecordFacts.pas), DRagLint.V210.RecordFacts.TSwitchMap.FullBoolean (DRagLint.V210.RecordFacts.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSwitchState = (ssDefault, ssOn, ssOff, ssUnknown);

  /// <summary>The $B and $A directives of one unit, read from the text on disk.</summary>
  /// <remarks>
  /// Comments and strings are skipped. Include files are not followed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.RecordFacts.pas) ?, DRagLint.V210.BooleanEval.CheckBooleanEval (DRagLint.V210.BooleanEval.pas) ?, DRagLint.V210.RecordFacts.TTypeFactReader.OpenScope (DRagLint.V210.RecordFacts.pas), DRagLint.V210.RecordFacts.TTypeFactReader.Switches (DRagLint.V210.RecordFacts.pas) ?</para>
  /// <para>Used in units: DRagLint.V210.BooleanEval, DRagLint.V210.RecordFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSwitchMap = class
  strict private type
    TEntry = record
      Offset: Integer;
      Name: Char;
      Value: string;
    end;
  var
    FEntries: TList<TEntry>;
    FDepth: Integer;
    procedure AddDirective(AOffset: Integer; const AText: string);
    procedure Scan(const ASrc: TBytes);
    function LastValue(AName: Char; AOffset: Integer): string;
  public
    /// <summary>Reads the directives.</summary>
    /// <param name="ASrc">The unit's bytes before preprocessing.</param>
    constructor Create(const ASrc: TBytes);
    destructor Destroy; override;
    /// <summary>State of $B (complete Boolean evaluation) at an offset.</summary>
    /// <param name="AOffset">Byte offset.</param>
    /// <returns>ssDefault when no directive stands before it.</returns>
    function FullBoolean(AOffset: Integer): TSwitchState;
    /// <summary>Largest field alignment $A allows at an offset.</summary>
    /// <param name="AOffset">Byte offset.</param>
    /// <returns>1, 2, 4, 8 or 16; 0 when unknown. Without a directive 8, the compiler default.</returns>
    function MaxAlign(AOffset: Integer): Integer;
  end;

  /// <summary>Facts of one record type.</summary>
  TRecordFacts = record
    /// <summary>False: not a record of the project, or its declaration is ambiguous; nothing else is set.</summary>
    Found: Boolean;
    /// <summary>First field that holds a string, dynamic array or Variant; '' for none.</summary>
    TextField: string;
    /// <summary>First ShortString field; '' for none.</summary>
    ShortField: string;
    /// <summary>First field that holds a pointer or an object; '' for none.</summary>
    PointerField: string;
    /// <summary>Description of the first alignment hole that exists on Win32 and on Win64; '' when none is proven.</summary>
    Hole: string;
    /// <summary>The record declares `class operator Equal` and `function GetHashCode`.</summary>
    HasEquality: Boolean;
    /// <summary>The record declares `class operator Assign`.</summary>
    HasAssign: Boolean;
    /// <summary>The field one of its own methods frees; '' for none.</summary>
    OwnedField: string;
    /// <summary>That method.</summary>
    FreeMethod: string;
  end;

  /// <summary>Answers type facts for the unit being linted.</summary>
  /// <remarks>
  /// Not thread-safe; lives for one CheckFile call, because it keeps nodes of the parse cache.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.BooleanEval.pas) ?, declaration (DRagLint.V210.DataShapes.pas) ?, declaration (DRagLint.V210.ExceptionFlow.pas) ?, DRagLint.V210.BooleanEval.CheckBooleanEval (DRagLint.V210.BooleanEval.pas) ?, DRagLint.V210.DataShapes.TV210DataShapeRules.CheckFile (DRagLint.V210.DataShapes.pas) (+13 more)</para>
  /// <para>Used in units: DRagLint.V210.BooleanEval, DRagLint.V210.DataShapes, DRagLint.V210.ExceptionFlow, DRagLint.V210.HidesRtl, DRagLint.V210.KeyRules, DRagLint.V210.OwningCopy, DRagLint.V210.RecordBytes, DRagLint.V210.RecordFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTypeFactReader = class  // dl:ok high-response@553f -- REVIEWED 2026-12-20 v210 RULEDATA: the one shared type reader of the data-shape rules; small lookup methods
  strict private type
    TScope = class
      FileId: Int64;
      Src: TBytes;
      Root: TTSNode;
      Types: TDictionary<string, TTSNode>;
      Switches: TSwitchMap;
      destructor Destroy; override;
    end;
    TSpan = record
      Size: Integer;
      Align: Integer;  { 0 = unknown }
      Hole: string;
    end;
    TField = record
      Name: string;
      TypeNode: TTSNode;
    end;
    TFoundType = record
      Scope: TScope;
      Body: TTSNode;  { the child of the declaration's `type` node }
    end;
  class var
    FRunFacts: TDictionary<string, TRecordFacts>;  { facts by declaring file and name, for one lint-all run }
    FRunGeneration: Integer;
  var
    FUnit: TBugShapeUnit;
    FRoot: TTSNode;
    FScopes: TObjectDictionary<string, TScope>;
    FRecords: TDictionary<string, TRecordFacts>;
    class destructor Destroy;
    function OpenScope(const APath: string; AFileId: Int64): TScope;
    procedure CollectTypes(AScope: TScope; const ANode: TTSNode);
    function FindType(AScope: TScope; const AName: string; out AFound: TFoundType): Boolean;
    function FactsOf(AScope: TScope; const AName: string): TRecordFacts;
    function IsForeignKind(AScope: TScope; const AName: string; AKind: TSymbolKind; out APath: string): Boolean;
    class function TypeBody(const ADecl: TTSNode): TTSNode; static;
    class function NameOf(AScope: TScope; const ABody: TTSNode): string; static;
    class function IsRecordBody(const ABody: TTSNode): Boolean; static;
    class function HasChild(const ANode: TTSNode; const AType: string): Boolean; static;
    function Fields(AScope: TScope; const ARecord: TTSNode; out AComplete: Boolean): TArray<TField>;
    function SpanOf(AScope: TScope; const ABody: TTSNode; APtrSize, ADepth: Integer): TSpan;
    function ArraySpan(AScope: TScope; const ABody: TTSNode; APtrSize, ADepth: Integer): TSpan;
    function RecordSpan(AScope: TScope; const ARecord: TTSNode; APtrSize, ADepth: Integer): TSpan;
    procedure NoteField(AScope: TScope; const ABody: TTSNode; const APath: string; var AFacts: TRecordFacts; ADepth: Integer);
    procedure NoteFields(AScope: TScope; const ARecord: TTSNode; const APrefix: string; var AFacts: TRecordFacts; ADepth: Integer);
    class procedure NoteMethods(AScope: TScope; const ARecord: TTSNode; var AFacts: TRecordFacts); static;
    procedure NoteOwnership(AScope: TScope; const ATypeName: string; const ARecord: TTSNode; var AFacts: TRecordFacts);
    class function MethodBodies(AScope: TScope; const ATypeName: string): TArray<TPair<string, TTSNode>>; static;
  public
    /// <summary>Opens the reader on the unit being linted.</summary>
    /// <param name="AUnit">The unit; must outlive the reader.</param>
    /// <param name="ARoot">Root node of the unit's tree.</param>
    constructor Create(AUnit: TBugShapeUnit; const ARoot: TTSNode);
    destructor Destroy; override;
    /// <summary>Facts of a record type as the linted unit sees the name.</summary>
    /// <param name="AName">Type name, unqualified.</param>
    /// <returns>Found is False for a library type, a class, and a name declared twice in its unit.</returns>
    function RecordOf(const AName: string): TRecordFacts;
    /// <summary>The type a pointer type points to.</summary>
    /// <param name="AName">Pointer type name.</param>
    /// <returns>'' when AName is not a pointer type of the project.</returns>
    function Pointee(const AName: string): string;
    /// <summary>The field a class hashes although it can change after construction.</summary>
    /// <param name="AName">Class name.</param>
    /// <returns>The field; '' when the class does not override GetHashCode, or every field it reads is set by constructors only.</returns>
    function MutableHashField(const AName: string): string;
    /// <summary>The directives of the linted unit.</summary>
    /// <returns>Owned by this object; nil when the unit cannot be read.</returns>
    function Switches: TSwitchMap;
    /// <summary>Root node of the linted unit.</summary>
    property Root: TTSNode read FRoot;
  end;

/// <summary>Every node of one type below a node, in source order.</summary>
/// <param name="ANode">Where to start; a null node gives nil.</param>
/// <param name="AType">Node type.</param>
/// <returns>The nodes; ANode itself counts.</returns>
function NodesBelow(const ANode: TTSNode; const AType: string): TArray<TTSNode>;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.Math
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.Api
  , DRagLint.V151.CMP.Support
  ;

const
  MAX_DEPTH = 8;
  DEFAULT_ALIGN = 8;
  PTR_SIZES: array[0..1] of Integer = (4, 8);
  MAX_ELEMENTS = 1_000_000;
  MAX_TYPE_BYTES = 1 shl 28;  { above it a size is not worked out: an Integer holds the sum of several such fields }
  RANGE_ENDS = 2;   { low..high }
  MIN_SWITCH = 2;   { a letter and its value }
  MAX_SHORT_STRING = 255;
  GUID_SIZE = 16;
  SIZE_WORD = 2;
  SIZE_LONG = 4;
  SIZE_QUAD = 8;
  ONE_BYTE: array[0..8] of string = ('byte', 'shortint', 'boolean', 'ansichar', 'bytebool', 'uint8', 'int8', 'utf8char', 'uchar');
  TWO_BYTES: array[0..6] of string = ('word', 'smallint', 'char', 'widechar', 'wordbool', 'uint16', 'int16');
  FOUR_BYTES: array[0..13] of string = ('integer', 'cardinal', 'longbool', 'single', 'dword', 'longint', 'longword', 'bool',
    'fixedint', 'fixeduint', 'uint32', 'int32', 'tcolor', 'uint');
  EIGHT_BYTES: array[0..8] of string = ('int64', 'uint64', 'double', 'real', 'currency', 'comp', 'tdatetime', 'tdate', 'ttime');
  POINTER_SIZED: array[0..4] of string = ('nativeint', 'nativeuint', 'thandle', 'hwnd', 'intptr');
  POINTERS: array[0..10] of string = ('pointer', 'pchar', 'pansichar', 'pwidechar', 'pbyte', 'pinteger', 'pword', 'pcardinal',
    'tobject', 'tstream', 'tstringlist');
  TEXTS: array[0..9] of string = ('string', 'ansistring', 'unicodestring', 'rawbytestring', 'widestring', 'utf8string', 'tbytes',
    'variant', 'olevariant', 'tarray');
  RELEASE_ROUTINES: array[0..8] of string = ('freemem', 'dispose', 'freeandnil', 'closehandle', 'fileclose', 'globalfree',
    'localfree', 'heapfree', 'virtualfree');
  RELEASE_METHODS: array[0..2] of string = ('free', 'destroy', 'disposeof');
  CONDITIONAL_OPEN: array[0..4] of string = ('ifdef', 'ifndef', 'if', 'ifopt', 'ifc');
  CONDITIONAL_CLOSE: array[0..1] of string = ('endif', 'ifend');
  SWITCH_BOOL = 'B';
  SWITCH_ALIGN = 'A';
  VALUE_ON = '+';
  VALUE_OFF = '-';
  VALUE_UNKNOWN = '?';
  N_IDENT = 'identifier';
  N_RECORD = 'declClass';
  N_TYPEREF = 'typeref';
  N_STRING = 'declString';
  N_ARRAY = 'declArray';
  N_FIELD = 'declField';
  N_PROC = 'declProc';
  F_TYPE = 'type';
  SELF_DOT = 'self.';

function NodesBelow(const ANode: TTSNode; const AType: string): TArray<TTSNode>;
begin
  Result:= nil;
  if ANode.IsNull then Exit;
  var LList: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ANode, AType, LList);
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

{ TSwitchMap }

constructor TSwitchMap.Create(const ASrc: TBytes);
begin
  inherited Create;
  FEntries:= TList<TEntry>.Create;
  Scan(ASrc);
end;

destructor TSwitchMap.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

{ AText is the directive without its brackets and the dollar sign: `B+`, `R-,B+`, `ALIGN 4`. }
procedure TSwitchMap.AddDirective(AOffset: Integer; const AText: string);
var
  LEntry: TEntry;
begin
  var LWords: TArray<string>:= AText.Trim.ToLower.Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty);
  if LWords = nil then Exit;
  if MatchStr(LWords[0], CONDITIONAL_OPEN) then Inc(FDepth)
  else if MatchStr(LWords[0], CONDITIONAL_CLOSE) then Dec(FDepth);
  LEntry.Offset:= AOffset;
  if MatchStr(LWords[0], ['booleval', 'align']) and (Length(LWords) > 1) then
  begin
    LEntry.Name:= LWords[0].ToUpper.Chars[0];
    LEntry.Value:= if LWords[1] = 'on' then VALUE_ON else if LWords[1] = 'off' then VALUE_OFF else LWords[1];
    if FDepth > 0 then LEntry.Value:= VALUE_UNKNOWN;
    FEntries.Add(LEntry);
    Exit;
  end;
  for var LPart: string in AText.Split([',']) do
  begin
    var LSwitch: string:= LPart.Trim.ToUpper;
    if (Length(LSwitch) < MIN_SWITCH) or not CharInSet(LSwitch.Chars[0], [SWITCH_BOOL, SWITCH_ALIGN]) then Continue;
    if not CharInSet(LSwitch.Chars[1], ['+', '-', '0'..'9']) then Continue;
    LEntry.Name:= LSwitch.Chars[0];
    LEntry.Value:= if FDepth > 0 then VALUE_UNKNOWN else LSwitch.Substring(1).Trim;
    FEntries.Add(LEntry);
  end;
end;

procedure TSwitchMap.Scan(const ASrc: TBytes);
begin
  var LText: string:= TEncoding.ANSI.GetString(ASrc);
  var I: Integer:= 1;
  while I <= Length(LText) do
  begin
    var LStop: string:= '';
    if LText[I] = '''' then LStop:= ''''
    else if LText[I] = '{' then LStop:= '}'
    else if (LText[I] = '(') and (Copy(LText, I + 1, 1) = '*') then LStop:= '*)'
    else if (LText[I] = '/') and (Copy(LText, I + 1, 1) = '/') then LStop:= #10;
    if LStop = '' then
    begin
      Inc(I);
      Continue;
    end;
    var LBody: Integer:= I + (if LStop = '*)' then Length(LStop) else 1);
    var LEnd: Integer:= PosEx(LStop, LText, LBody);
    if LEnd = 0 then Exit;
    if CharInSet(LText[I], ['{', '(']) and (Copy(LText, LBody, 1) = '$') then
      AddDirective(I - 1, Copy(LText, LBody + 1, LEnd - LBody - 1));
    I:= LEnd + Length(LStop);
  end;
end;

function TSwitchMap.LastValue(AName: Char; AOffset: Integer): string;
begin
  Result:= '';
  for var LEntry: TEntry in FEntries do
    if (LEntry.Offset < AOffset) and (LEntry.Name = AName) then Result:= LEntry.Value;
end;

function TSwitchMap.FullBoolean(AOffset: Integer): TSwitchState;
begin
  var LValue: string:= LastValue(SWITCH_BOOL, AOffset);
  if LValue = '' then Result:= ssDefault
  else if LValue = VALUE_ON then Result:= ssOn
  else if LValue = VALUE_OFF then Result:= ssOff
  else Result:= ssUnknown;
end;

function TSwitchMap.MaxAlign(AOffset: Integer): Integer;
begin
  var LValue: string:= LastValue(SWITCH_ALIGN, AOffset);
  if (LValue = '') or (LValue = VALUE_ON) then Result:= DEFAULT_ALIGN
  else if LValue = VALUE_OFF then Result:= 1
  else Result:= StrToIntDef(LValue, 0);
end;

{ TTypeFactReader.TScope }

destructor TTypeFactReader.TScope.Destroy;
begin
  Types.Free;
  Switches.Free;
  inherited Destroy;
end;

{ TTypeFactReader }

class destructor TTypeFactReader.Destroy;
begin
  FRunFacts.Free;
end;

constructor TTypeFactReader.Create(AUnit: TBugShapeUnit; const ARoot: TTSNode);
begin
  inherited Create;
  FRoot:= ARoot;
  FUnit:= AUnit;
  FScopes:= TObjectDictionary<string, TScope>.Create([doOwnsValues]);
  FRecords:= TDictionary<string, TRecordFacts>.Create;
end;

destructor TTypeFactReader.Destroy;
begin
  FRecords.Free;
  FScopes.Free;
  inherited Destroy;
end;

{ Files every type declaration by name; a name declared twice (a nested type, a conditional) becomes a null node. }
procedure TTypeFactReader.CollectTypes(AScope: TScope; const ANode: TTSNode);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if LChild.NodeType = 'block' then Continue;
    if LChild.NodeType = 'declType' then
    begin
      var LName: string:= CmpLow(AScope.Src, LChild.NamedChild(0));
      var LBody: TTSNode:= TypeBody(LChild);
      if (not LBody.IsNull) and (LBody.NodeType = N_RECORD) and (LBody.NamedChildCount <= 1) then Continue;  { forward }
      if AScope.Types.ContainsKey(LName) then AScope.Types[LName]:= Default(TTSNode)
      else AScope.Types.Add(LName, LChild);
    end;
    CollectTypes(AScope, LChild);
  end;
end;

function TTypeFactReader.OpenScope(const APath: string; AFileId: Int64): TScope;
begin
  if FScopes.TryGetValue(APath.ToLower, Result) then Exit;
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(APath);
  if (LParsed.Tree <> nil) and (LParsed.Src <> nil) then
  begin
    Result:= TScope.Create;
    Result.FileId:= AFileId;
    Result.Src:= LParsed.Src;
    Result.Root:= LParsed.Tree.RootNode;
    Result.Switches:= TSwitchMap.Create(LParsed.RawSrc);
    Result.Types:= TDictionary<string, TTSNode>.Create;
    CollectTypes(Result, Result.Root);
  end;
  FScopes.Add(APath.ToLower, Result);
end;

class function TTypeFactReader.TypeBody(const ADecl: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
    if (ADecl.NamedChild(I).NodeType = F_TYPE) and (ADecl.NamedChild(I).NamedChildCount > 0) then Exit(ADecl.NamedChild(I).NamedChild(0));
end;

{ The written name of a typeref, qualification dropped; '' for a pointer type. `TArray<T>` gives tarray. }
class function TTypeFactReader.NameOf(AScope: TScope; const ABody: TTSNode): string;
begin
  Result:= '';
  if ABody.IsNull or (ABody.NodeType <> N_TYPEREF) then Exit;
  if (ABody.NamedChildCount > 0) and (ABody.NamedChild(0).NodeType = 'typerefPtr') then Exit;
  Result:= CmpLow(AScope.Src, ABody);
  if Result.Contains('<') then Result:= Result.Substring(0, Result.IndexOf('<'));
  Result:= Result.Substring(Result.LastIndexOf('.') + 1);
end;

class function TTypeFactReader.HasChild(const ANode: TTSNode; const AType: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to ANode.ChildCount - 1 do
    if ANode.Child(I).NodeType = AType then Exit(True);
end;

class function TTypeFactReader.IsRecordBody(const ABody: TTSNode): Boolean;
begin
  Result:= (not ABody.IsNull) and (ABody.NodeType = N_RECORD) and HasChild(ABody, 'kRecord');
end;

{ The declaration a name means in AScope: the scope's own unit first, then the one the index picks by the uses clause. }
function TTypeFactReader.FindType(AScope: TScope; const AName: string; out AFound: TFoundType): Boolean;
var
  LDecl: TTSNode;
begin
  AFound:= Default(TFoundType);
  if AName = '' then Exit(False);
  if AScope.Types.TryGetValue(AName, LDecl) then
  begin
    AFound.Scope:= AScope;
    if not LDecl.IsNull then AFound.Body:= TypeBody(LDecl);
    Exit(not AFound.Body.IsNull);
  end;
  Result:= False;
  var LStore: ISymbolStore:= FUnit.Ctx.Store;
  if (LStore = nil) or (AScope.FileId = 0) then Exit;
  var LSymbol: TSymbol:= ClassInReach(LStore, AName, AScope.FileId);
  if LSymbol.Id = 0 then
  begin
    var LPlain: TArray<TSymbol>:= InReach(LStore, AScope.FileId, LStore.FindSymbolsByNameOfKinds(AName, [skEnum, skTypeAlias]));
    if Length(LPlain) <> 1 then Exit;
    LSymbol:= LPlain[0];
  end;
  AFound.Scope:= OpenScope(LStore.GetFilePath(LSymbol.FileId), LSymbol.FileId);
  if (AFound.Scope = nil) or not AFound.Scope.Types.TryGetValue(LSymbol.Name.ToLower, LDecl) or LDecl.IsNull then Exit;
  AFound.Body:= TypeBody(LDecl);
  Result:= not AFound.Body.IsNull;
end;

{ The instance fields in order; AComplete is False when a variant part or an unreadable member follows them. }
function TTypeFactReader.Fields(AScope: TScope; const ARecord: TTSNode; out AComplete: Boolean): TArray<TField>;
var
  LFields: TArray<TField>;
  LComplete: Boolean;

  procedure AddDecl(const ADecl: TTSNode);
  var
    LField: TField;
  begin
    LField.TypeNode:= TypeBody(ADecl);
    if LField.TypeNode.IsNull then LComplete:= False;
    for var K: Integer:= 0 to ADecl.NamedChildCount - 1 do
      if ADecl.NamedChild(K).NodeType = N_IDENT then
      begin
        LField.Name:= CmpText(AScope.Src, ADecl.NamedChild(K));
        LFields:= LFields + [LField];
      end;
  end;

  procedure Walk(const ANode: TTSNode);
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    begin
      var LChild: TTSNode:= ANode.NamedChild(I);
      var LKind: string:= LChild.NodeType;
      if LKind = N_FIELD then AddDecl(LChild)
      else if LKind = 'declSection' then Walk(LChild)
      else if (LKind = 'declVars') and not HasChild(LChild, 'kClass') then
      begin
        for var J: Integer:= 0 to LChild.NamedChildCount - 1 do
          if LChild.NamedChild(J).NodeType = 'declVar' then AddDecl(LChild.NamedChild(J));
      end
      else if MatchStr(LKind, ['declVariant', 'ERROR', 'kAlign']) then LComplete:= False;
    end;
  end;

begin
  LFields:= nil;
  LComplete:= True;
  Walk(ARecord);
  AComplete:= LComplete;
  Result:= LFields;
end;

function TTypeFactReader.ArraySpan(AScope: TScope; const ABody: TTSNode; APtrSize, ADepth: Integer): TSpan;
var
  LLow: Int64;
  LHigh: Int64;
begin
  Result:= Default(TSpan);
  var LCount: Int64:= 1;
  var LRanges: Integer:= 0;
  for var I: Integer:= 0 to ABody.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ABody.NamedChild(I);
    if LChild.NodeType = 'range' then
    begin
      Inc(LRanges);
      if (LChild.NamedChildCount <> RANGE_ENDS) or not CmpIntLiteral(CmpLow(AScope.Src, LChild.NamedChild(0)), LLow)
        or not CmpIntLiteral(CmpLow(AScope.Src, LChild.NamedChild(1)), LHigh) or (LHigh < LLow)
        or (LLow < Low(Integer)) or (LHigh > High(Integer)) then Exit;
      LCount:= LCount * (LHigh - LLow + 1);
      if LCount > MAX_ELEMENTS then Exit;
    end
    else if not MatchStr(LChild.NodeType, ['kArray', 'kOf', F_TYPE]) then Exit;
  end;
  if LRanges = 0 then
  begin
    if CmpLow(AScope.Src, ABody).StartsWith('arrayof') then
    begin
      Result.Size:= APtrSize;
      Result.Align:= APtrSize;
    end;
    Exit;
  end;
  Result:= SpanOf(AScope, TypeBody(ABody), APtrSize, ADepth);
  if LCount * Result.Size > MAX_TYPE_BYTES then Exit(Default(TSpan));
  Result.Size:= Result.Size * Integer(LCount);
end;

{ Size and natural alignment of a type; Align = 0 when anything about it is unknown. }
function TTypeFactReader.SpanOf(AScope: TScope; const ABody: TTSNode; APtrSize, ADepth: Integer): TSpan;
var
  LFound: TFoundType;
  LLength: Int64;

  procedure Put(ASize, AAlign: Integer);
  begin
    Result.Size:= ASize;
    Result.Align:= AAlign;
  end;

begin
  Result:= Default(TSpan);
  if ABody.IsNull or (ADepth > MAX_DEPTH) then Exit;
  var LKind: string:= ABody.NodeType;
  if LKind = N_STRING then
  begin
    if not HasChild(ABody, '[') then Put(APtrSize, APtrSize)
    else if CmpIntLiteral(CmpLow(AScope.Src, ABody.NamedChild(ABody.NamedChildCount - 1)), LLength)
      and (LLength >= 0) and (LLength <= MAX_SHORT_STRING) then Put(LLength + 1, 1);
  end
  else if LKind = N_ARRAY then Result:= ArraySpan(AScope, ABody, APtrSize, ADepth + 1)
  else if LKind = N_RECORD then
  begin
    if IsRecordBody(ABody) then Result:= RecordSpan(AScope, ABody, APtrSize, ADepth + 1) else Put(APtrSize, APtrSize);
  end
  else if LKind = 'declEnum' then
  begin
    if not CmpLow(AScope.Src, ABody).Contains('=') and (ABody.NamedChildCount <= MAX_SHORT_STRING) then Put(1, 1);
  end
  else if LKind = N_TYPEREF then
  begin
    var LName: string:= NameOf(AScope, ABody);
    if LName = '' then Put(APtrSize, APtrSize)
    else if FindType(AScope, LName, LFound) then Result:= SpanOf(LFound.Scope, LFound.Body, APtrSize, ADepth + 1)
    else if MatchStr(LName, ONE_BYTE) then Put(1, 1)
    else if MatchStr(LName, TWO_BYTES) then Put(SIZE_WORD, SIZE_WORD)
    else if MatchStr(LName, FOUR_BYTES) then Put(SIZE_LONG, SIZE_LONG)
    else if MatchStr(LName, EIGHT_BYTES) then Put(SIZE_QUAD, SIZE_QUAD)
    else if LName = 'tguid' then Put(GUID_SIZE, SIZE_LONG)
    else if LName = 'shortstring' then Put(MAX_SHORT_STRING + 1, 1)
    else if MatchStr(LName, POINTER_SIZED) or MatchStr(LName, POINTERS) or (MatchStr(LName, TEXTS) and not LName.EndsWith('variant')) then
      Put(APtrSize, APtrSize);
  end;
end;

function TTypeFactReader.RecordSpan(AScope: TScope; const ARecord: TTSNode; APtrSize, ADepth: Integer): TSpan;
var
  LComplete: Boolean;

  function Gap(AOffset, AAlign: Integer): Integer;
  begin
    Result:= (AAlign - AOffset mod AAlign) mod AAlign;
  end;

begin
  Result:= Default(TSpan);
  var LMax: Integer:= if HasChild(ARecord, 'kPacked') then 1 else AScope.Switches.MaxAlign(ARecord.StartByte);
  var LFields: TArray<TField>:= Fields(AScope, ARecord, LComplete);
  if (LMax = 0) or HasChild(ARecord, 'kAlign') or HasChild(ARecord, 'ERROR') then Exit;
  var LOffset: Integer:= 0;
  var LAlign: Integer:= 1;
  for var LField: TField in LFields do
  begin
    var LSpan: TSpan:= SpanOf(AScope, LField.TypeNode, APtrSize, ADepth);
    if LSpan.Align = 0 then Exit;
    var LFieldAlign: Integer:= Min(LSpan.Align, LMax);
    var LGap: Integer:= Gap(LOffset, LFieldAlign);
    if Result.Hole = '' then
      if LGap > 0 then Result.Hole:= Format('%d unused byte(s) before %s', [LGap, LField.Name])
      else if LSpan.Hole <> '' then Result.Hole:= Format('%s inside %s', [LSpan.Hole, LField.Name]);
    LOffset:= LOffset + LGap + LSpan.Size;
    LAlign:= Max(LAlign, LFieldAlign);
  end;
  if not LComplete then Exit;
  var LTail: Integer:= Gap(LOffset, LAlign);
  if (LTail > 0) and (Result.Hole = '') then Result.Hole:= Format('%d unused byte(s) after %s', [LTail, LFields[High(LFields)].Name]);
  Result.Size:= LOffset + LTail;
  Result.Align:= LAlign;
end;

procedure TTypeFactReader.NoteField(AScope: TScope; const ABody: TTSNode; const APath: string; var AFacts: TRecordFacts; ADepth: Integer);
var
  LFound: TFoundType;

  procedure Put(var AField: string);
  begin
    if AField = '' then AField:= APath;
  end;

begin
  if ABody.IsNull or (ADepth > MAX_DEPTH) then Exit;
  var LKind: string:= ABody.NodeType;
  if LKind = N_STRING then
  begin
    if HasChild(ABody, '[') then Put(AFacts.ShortField) else Put(AFacts.TextField);
  end
  else if LKind = N_ARRAY then
  begin
    if CmpLow(AScope.Src, ABody).StartsWith('arrayof') then Put(AFacts.TextField)
    else NoteField(AScope, TypeBody(ABody), APath, AFacts, ADepth + 1);
  end
  else if LKind = N_RECORD then
  begin
    if IsRecordBody(ABody) then NoteFields(AScope, ABody, APath + '.', AFacts, ADepth + 1)
    else if not HasChild(ABody, 'kInterface') then Put(AFacts.PointerField);
  end
  else if LKind = N_TYPEREF then
  begin
    var LName: string:= NameOf(AScope, ABody);
    if (LName = '') or MatchStr(LName, POINTERS) then Put(AFacts.PointerField)
    else if MatchStr(LName, TEXTS) then Put(AFacts.TextField)
    else if LName = 'shortstring' then Put(AFacts.ShortField)
    else if FindType(AScope, LName, LFound) then NoteField(LFound.Scope, LFound.Body, APath, AFacts, ADepth + 1);
  end;
end;

procedure TTypeFactReader.NoteFields(AScope: TScope; const ARecord: TTSNode; const APrefix: string; var AFacts: TRecordFacts; ADepth: Integer);
var
  LComplete: Boolean;
begin
  for var LField: TField in Fields(AScope, ARecord, LComplete) do
    NoteField(AScope, LField.TypeNode, APrefix + LField.Name, AFacts, ADepth);
end;

class procedure TTypeFactReader.NoteMethods(AScope: TScope; const ARecord: TTSNode; var AFacts: TRecordFacts);
begin
  var LProcs: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ARecord, N_PROC, LProcs);
    var LEqual: Boolean:= False;
    var LHash: Boolean:= False;
    for var LProc: TTSNode in LProcs do
    begin
      var LText: string:= CmpLow(AScope.Src, LProc);
      LEqual:= LEqual or LText.StartsWith('classoperatorequal(');
      LHash:= LHash or LText.StartsWith('functiongethashcode');
      AFacts.HasAssign:= AFacts.HasAssign or LText.StartsWith('classoperatorassign(');
    end;
    AFacts.HasEquality:= LEqual and LHash;
  finally
    LProcs.Free;
  end;
end;

{ Lower-case method name and defProc of every method of ATypeName implemented in the scope's unit. }
class function TTypeFactReader.MethodBodies(AScope: TScope; const ATypeName: string): TArray<TPair<string, TTSNode>>;
begin
  Result:= nil;
  var LProcs: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(AScope.Root, 'defProc', LProcs);
    for var LProc: TTSNode in LProcs do
      for var I: Integer:= 0 to LProc.NamedChild(0).NamedChildCount - 1 do
      begin
        var LName: TTSNode:= LProc.NamedChild(0).NamedChild(I);
        if LName.NodeType <> 'genericDot' then Continue;
        var LText: string:= CmpLow(AScope.Src, LName);
        if LText.StartsWith(ATypeName.ToLower + '.') then
          Result:= Result + [TPair<string, TTSNode>.Create(LText.Substring(Length(ATypeName) + 1), LProc)];
      end;
  finally
    LProcs.Free;
  end;
end;

{ The field a routine body releases: FreeMem(F), FreeAndNil(F), F.Free ..; '' for none. AFields holds lower-case names. }
function ReleasedField(const ASrc: TBytes; const ABody: TTSNode; AFields: TList<string>): string;

  function Own(const AText: string): string;
  begin
    Result:= if AText.StartsWith(SELF_DOT) then AText.Substring(Length(SELF_DOT)) else AText;
  end;

begin
  Result:= '';
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ABody, 'exprDot', LNodes);
    for var LDot: TTSNode in LNodes do
    begin
      var LOwner: string:= Own(CmpLow(ASrc, LDot.ChildByField('lhs')));
      if MatchStr(CmpLow(ASrc, LDot.ChildByField('rhs')), RELEASE_METHODS) and AFields.Contains(LOwner) then Exit(LOwner);
    end;
    LNodes.Clear;
    CmpCollect(ABody, 'exprCall', LNodes);
    for var LCall: TTSNode in LNodes do
    begin
      if (TBugShapeUnit.ArgCount(LCall) = 0) or not MatchStr(CmpLow(ASrc, LCall.ChildByField('entity')), RELEASE_ROUTINES) then Continue;
      var LArg: string:= Own(CmpLow(ASrc, TBugShapeUnit.Arg(LCall, 0)));
      if AFields.Contains(LArg) then Exit(LArg);
    end;
  finally
    LNodes.Free;
  end;
end;

procedure TTypeFactReader.NoteOwnership(AScope: TScope; const ATypeName: string; const ARecord: TTSNode; var AFacts: TRecordFacts);
var
  LComplete: Boolean;
begin
  var LNames: TList<string>:= TList<string>.Create;
  try
    for var LField: TField in Fields(AScope, ARecord, LComplete) do LNames.Add(LField.Name.ToLower);
    for var LMethod: TPair<string, TTSNode> in MethodBodies(AScope, ATypeName) do
    begin
      AFacts.OwnedField:= ReleasedField(AScope.Src, LMethod.Value, LNames);
      AFacts.FreeMethod:= LMethod.Key;
      if AFacts.OwnedField <> '' then Exit;
    end;
    AFacts.FreeMethod:= '';
  finally
    LNames.Free;
  end;
end;

{ Answers without parsing: True when AName is declared in another unit and is of kind AKind. APath is that unit. }
function TTypeFactReader.IsForeignKind(AScope: TScope; const AName: string; AKind: TSymbolKind; out APath: string): Boolean;
begin
  APath:= '';
  if AScope.Types.ContainsKey(AName) or (FUnit.Ctx.Store = nil) or (AScope.FileId = 0) then Exit(False);
  var LSymbol: TSymbol:= ClassInReach(FUnit.Ctx.Store, AName, AScope.FileId);
  Result:= (LSymbol.Id <> 0) and (LSymbol.Kind = AKind);
  if Result then APath:= FUnit.Ctx.Store.GetFilePath(LSymbol.FileId);
end;

function TTypeFactReader.FactsOf(AScope: TScope; const AName: string): TRecordFacts;
var
  LFound: TFoundType;
begin
  Result:= Default(TRecordFacts);
  if not FindType(AScope, AName, LFound) or not IsRecordBody(LFound.Body) then Exit;
  Result.Found:= True;
  NoteFields(LFound.Scope, LFound.Body, '', Result, 0);
  NoteMethods(LFound.Scope, LFound.Body, Result);
  NoteOwnership(LFound.Scope, AName, LFound.Body, Result);
  Result.Hole:= RecordSpan(LFound.Scope, LFound.Body, PTR_SIZES[0], 0).Hole;
  if RecordSpan(LFound.Scope, LFound.Body, PTR_SIZES[1], 0).Hole = '' then Result.Hole:= '';
end;

function TTypeFactReader.RecordOf(const AName: string): TRecordFacts;
var
  LPath: string;
begin
  var LName: string:= AName.ToLower;
  if FRecords.TryGetValue(LName, Result) then Exit;
  Result:= Default(TRecordFacts);
  var LScope: TScope:= OpenScope(FUnit.Ctx.Path, FUnit.Ctx.FileId);
  if (LScope <> nil) and LScope.Types.ContainsKey(LName) then Result:= FactsOf(LScope, LName)
  else if (LScope <> nil) and IsForeignKind(LScope, LName, skRecord, LPath) then
  begin
    if FRunFacts = nil then FRunFacts:= TDictionary<string, TRecordFacts>.Create;
    if (V151RunGeneration = 0) or (V151RunGeneration <> FRunGeneration) then FRunFacts.Clear;
    FRunGeneration:= V151RunGeneration;
    var LKey: string:= LPath.ToLower + '|' + LName;
    if not FRunFacts.TryGetValue(LKey, Result) then
    begin
      Result:= FactsOf(LScope, LName);
      FRunFacts.Add(LKey, Result);
    end;
  end;
  FRecords.Add(LName, Result);
end;
function TTypeFactReader.Pointee(const AName: string): string;
var
  LFound: TFoundType;
begin
  Result:= '';
  var LScope: TScope:= OpenScope(FUnit.Ctx.Path, FUnit.Ctx.FileId);
  if (LScope = nil) or not FindType(LScope, AName.ToLower, LFound) or (LFound.Body.NodeType <> N_TYPEREF) then Exit;
  var LText: string:= CmpLow(LFound.Scope.Src, LFound.Body);
  if LText.StartsWith('^') then Result:= LText.Substring(1);
end;

function TTypeFactReader.MutableHashField(const AName: string): string;
var
  LPath: string;
  LFound: TFoundType;
  LComplete: Boolean;
begin
  Result:= '';
  var LScope: TScope:= OpenScope(FUnit.Ctx.Path, FUnit.Ctx.FileId);
  if (LScope = nil) or not (LScope.Types.ContainsKey(AName.ToLower) or IsForeignKind(LScope, AName.ToLower, skClass, LPath)) then Exit;
  if not FindType(LScope, AName.ToLower, LFound) or (LFound.Body.NodeType <> N_RECORD) or IsRecordBody(LFound.Body) then Exit;
  var LMethods: TArray<TPair<string, TTSNode>>:= MethodBodies(LFound.Scope, AName);
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  var LRead: TList<string>:= TList<string>.Create;
  try
    for var LMethod: TPair<string, TTSNode> in LMethods do
      if LMethod.Key = 'gethashcode' then CmpCollect(LMethod.Value, N_IDENT, LNodes);
    for var LNode: TTSNode in LNodes do LRead.Add(CmpLow(LFound.Scope.Src, LNode));
    if LRead.Count = 0 then Exit;
    for var LMethod: TPair<string, TTSNode> in LMethods do
    begin
      if HasChild(LMethod.Value.NamedChild(0), 'kConstructor') then Continue;
      LNodes.Clear;
      CmpCollect(LMethod.Value, 'assignment', LNodes);
      for var LNode: TTSNode in LNodes do
      begin
        var LTarget: string:= CmpLow(LFound.Scope.Src, LNode.ChildByField('lhs'));
        if LTarget.StartsWith(SELF_DOT) then LTarget:= LTarget.Substring(Length(SELF_DOT));
        for var LField: TField in Fields(LFound.Scope, LFound.Body, LComplete) do
          if SameText(LField.Name, LTarget) and LRead.Contains(LTarget) then Exit(LField.Name);
      end;
    end;
    LNodes.Clear;
    CmpCollect(LFound.Body, 'declProp', LNodes);
    for var LProp: TTSNode in LNodes do
      for var LField: TField in Fields(LFound.Scope, LFound.Body, LComplete) do
        if LRead.Contains(LField.Name.ToLower) and CmpText(LFound.Scope.Src, LProp).ToLower.Contains('write ' + LField.Name.ToLower) then
          Exit(LField.Name);
  finally
    LRead.Free;
    LNodes.Free;
  end;
end;

function TTypeFactReader.Switches: TSwitchMap;
begin
  var LScope: TScope:= OpenScope(FUnit.Ctx.Path, FUnit.Ctx.FileId);
  Result:= if LScope = nil then nil else LScope.Switches;
end;

end.