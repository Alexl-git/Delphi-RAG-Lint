unit DRagLint.V151.OO.Support;

{ Wave v151 lane OO -- checks of DRagLint.V151.OO (private to the lane).
  Every check reads the tree-sitter parse of ONE file (TAstParseCache) and
  decides on what that file says; nothing here needs the index. Evidence is
  positive only: a construct the file does not settle is left alone. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  ;

const
  /// <summary>Rule id: Equals override without GetHashCode override (or the reverse).</summary>
  EQUALS_HASH_RULE = 'equals-without-gethashcode';
  /// <summary>Rule id: an event field is called without a nil guard.</summary>
  EVENT_CALL_RULE = 'event-call-without-assigned';
  /// <summary>Rule id: two interfaces of one file carry the same GUID.</summary>
  DUP_GUID_RULE = 'duplicate-interface-guid';
  /// <summary>Rule id: an exported routine has no calling convention.</summary>
  DLL_EXPORT_RULE = 'dll-export-unsafe';
  /// <summary>Rule id: a money-named variable is a floating point type.</summary>
  MONEY_FLOAT_RULE = 'money-as-float';
  /// <summary>Rule id: a parameter carries a default value.</summary>
  DEFAULT_PARAM_RULE = 'default-parameter';
  /// <summary>Rule id: a property accessor only moves a field.</summary>
  TRIVIAL_ACCESSOR_RULE = 'trivial-accessor';
  /// <summary>Rule id: a forward declaration nothing before the full type needs.</summary>
  UNNEEDED_FORWARD_RULE = 'unneeded-forward-declaration';
  /// <summary>Rule id: non-generic TList / TObjectList items read through a cast.</summary>
  LEGACY_TLIST_RULE = 'legacy-tlist';
  /// <summary>Rule id: non-generic stack / queue items read through a cast.</summary>
  LEGACY_STACK_QUEUE_RULE = 'legacy-stack-queue';

/// <summary>Runs every lane-OO check that AWants asks for against one .pas file.</summary>
/// <param name="APath">The .pas file; unreadable or unparsable files give no finding.</param>
/// <param name="AWants">Tells whether a rule id is wanted by the run (honours --rule).</param>
/// <returns>All findings of the wanted rules; nil when none.</returns>
/// <remarks>
/// Not thread-safe (shared parse cache). Findings are 1-based line / column.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.OO.TV151OORules.CheckFile (DRagLint.V151.OO.pas)</para>
/// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V151.OO.Support.TOOScan.Create, DRagLint.V151.OO.Support.TOOScan.Run, TreeSitter.TTSTree.RootNode</para>
/// <para>Returns: nil; Scan.Run(PF.Tree.RootNode, AWants)</para>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
/// <seealso cref="DRagLint.V151.OO.Support.TOOScan.Create"/>
/// <seealso cref="DRagLint.V151.OO.Support.TOOScan.Run"/>
/// <seealso cref="TreeSitter.TTSTree.RootNode"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OOCheckFile(const APath: string; const AWants: TFunc<string, Boolean>): TArray<TLintFinding>;

/// <summary>Two interface declarations with one GUID that are the same interface, so the GUID is no copy by mistake.</summary>
/// <param name="AGuid">The GUID as it stands in the source, with or without quotes.</param>
/// <param name="AName">Name of the reported interface.</param>
/// <param name="AOther">Name of the interface that has the GUID already.</param>
/// <returns>True for the same name (alternative units, a template and its product), for the twins IRowsetSC, IRowsetP and IRowsetSCP (safecall, pointer parameters) of
/// IRowset, and for an interface id of the system (..-0000-0000-C000-000000000046).</returns>
function IsSameInterface(const AGuid, AName, AOther: string): Boolean;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Lint.DeclBody { WithoutComments }
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  ;

type
  TOOClassInfo = class
    Fields : TStringList;
    Getters: TDictionary<string, string>; { accessor lower -> property name }
    Setters: TDictionary<string, string>;
    Skip   : TStringList;                 { accessors with virtual / override / dynamic / message, or named by an implemented in-file interface }
    UnseenIntf: Boolean;                  { v161 FP-ORM3B: implements an interface this file does not declare -- any accessor may be one of its methods }
  end;

  TOOEvClass = class
    Aliases: TObjectDictionary<string, TStringList>; { event field lower -> names that reach it }
    Settable: TStringList;                           { event fields that a property writes }
    constructor Create;
    destructor Destroy; override;
  end;

  TOOKind = (lkNone, lkList, lkStack);

  TOOScan = class  // dl:ok high-response@9b5f -- REVIEWED 2026-11-14 v151 INT: one scanner class holding the per-rule checks of one lane; a split is beyond 1.51
  strict private
    FPath : string;
    FSrc  : TBytes;
    FOut  : TList<TLintFinding>;
    function Txt(const ANode: TTSNode): string;
    function Low(const ANode: TTSNode): string;
    procedure Add(const ARule, ASeverity, AMsg: string; const ANode: TTSNode);
    procedure Gather(const ANode: TTSNode; const AKind: string; AList: TList<TTSNode>);
    function HasAttr(const AProc: TTSNode; const AWords: array of string): Boolean;
    function ArgCount(const AProc: TTSNode): Integer;
    class function IsKeywordNode(const ANode: TTSNode): Boolean; static;
    function BodyStatements(const ABody: TTSNode): TArray<TTSNode>;
    function SimpleRef(const ANode: TTSNode): string;
    function ClassNameOfDecl(const AClass: TTSNode): string;
    function InExportedDecl(const ANode: TTSNode): Boolean;
    function IsTypeLibraryImport: Boolean;
    procedure CheckEqualsHash(const AClasses: TList<TTSNode>);
    procedure CheckDupGuid(const ARoot: TTSNode);
    procedure CheckDllExport(const ARoot: TTSNode);
    procedure CheckMoney(const ARoot: TTSNode);
    procedure CheckDefaultParam(const ARoot: TTSNode);
    procedure CheckForward(const ARoot: TTSNode);
    procedure CheckRoutineForward(const ANode: TTSNode; AInInterface: Boolean);
    function IsForward(const ADecl: TTSNode): Boolean;
    function NamesInside(const ANode: TTSNode; const AName: string): Boolean;
    procedure CheckTrivialAccessor(const ARoot: TTSNode; const AClasses: TList<TTSNode>);
    procedure CheckEventCall(const ARoot: TTSNode; const AClasses: TList<TTSNode>);
    procedure CheckLegacy(const ARoot: TTSNode; AList, AStack: Boolean);
  public
    constructor Create(const APath: string; const ASrc: TBytes);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode; const AWants: TFunc<string, Boolean>): TArray<TLintFinding>;
  end;

const
  { 2.9: no discount: that is as often a percentage }
  MONEY_TOKENS: array[0..26] of string = ('price', 'preis', 'amount', 'betrag', 'cost', 'kosten', 'salary',
    'gehalt', 'balance', 'saldo', 'money', 'geld', 'wage', 'lohn', 'fee', 'gebuehr', 'invoice', 'rechnung',
    'vat', 'mwst', 'tax', 'steuer', 'revenue', 'umsatz', 'payment', 'zahlung',
    'currency');
  { x .. sat: the amount of a drawing on an axis or of a colour part; an estimated cost: see CheckMoney }
  NOT_MONEY_TOKENS: array[0..29] of string = ('ambient', 'diffuse', 'specular', 'x', 'y', 'z', 'ax', 'ay', 'az', 'as', 'al', 'hue', 'sat', 'percent', 'pct', 'prozent', 'rate', 'factor', 'faktor',
    'ratio', 'count', 'anzahl', 'index', 'id', 'nr', 'number', 'type', 'scale', 'zoom', 'blur');
  FLOAT_TYPES: array[0..5] of string = ('double', 'single', 'extended', 'real', 'real48', 'comp');
  SAFE_CONVENTIONS: array[0..4] of string = ('stdcall', 'cdecl', 'safecall', 'winapi', 'pascal');
  EVENT_SUFFIXES: array[0..4] of string = ('event', 'notify', 'callback', 'handler', 'proc');
  LIST_ITEM_MEMBERS: array[0..3] of string = ('items', 'first', 'last', 'extract');
  STACK_ITEM_MEMBERS: array[0..3] of string = ('pop', 'peek', 'extract', 'first');

function OOCheckFile(const APath: string; const AWants: TFunc<string, Boolean>): TArray<TLintFinding>;
begin
  Result:= nil;
  var PF: TParsedFile:= TAstParseCache.Get(APath);
  if PF.Tree = nil then Exit;
  var Scan:= TOOScan.Create(APath, PF.Src);
  try
    Result:= Scan.Run(PF.Tree.RootNode, AWants);
  finally
    Scan.Free;
  end;
end;

{ TOOScan }

constructor TOOScan.Create(const APath: string; const ASrc: TBytes);
begin
  inherited Create;
  FPath:= APath;
  FSrc := ASrc;
  FOut := TList<TLintFinding>.Create;
end;

destructor TOOScan.Destroy;
begin
  FOut.Free;
  inherited;
end;

function TOOScan.Txt(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  var S: Integer:= Integer(ANode.StartByte);
  var L: Integer:= Integer(ANode.EndByte) - S;
  if (L > 0) and (S >= 0) and (S + L <= Length(FSrc)) then Result:= TEncoding.UTF8.GetString(FSrc, S, L);
end;

function TOOScan.Low(const ANode: TTSNode): string;
begin
  Result:= LowerCase(Txt(ANode));
end;

procedure TOOScan.Add(const ARule, ASeverity, AMsg: string; const ANode: TTSNode);
begin
  var F:= Default(TLintFinding);
  F.RuleId   := ARule;
  F.Severity := ASeverity;
  F.FilePath := FPath;
  F.StartLine:= Integer(ANode.StartPoint.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, ANode.StartPoint); { 1.52 BK-COLS2: character column }
  F.EndLine  := Integer(ANode.EndPoint.Row) + 1;
  F.EndCol   := TAstParseCache.CharCol(F.FilePath, ANode.EndPoint); { 1.52 BK-COLS2: character column }
  F.Message  := AMsg;
  FOut.Add(F);
end;

procedure TOOScan.Gather(const ANode: TTSNode; const AKind: string; AList: TList<TTSNode>);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = AKind then AList.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    Gather(ANode.NamedChild(I), AKind, AList);
end;

function TOOScan.HasAttr(const AProc: TTSNode; const AWords: array of string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to AProc.NamedChildCount - 1 do
  begin
    var C: TTSNode:= AProc.NamedChild(I);
    if C.NodeType <> 'procAttribute' then Continue;
    var T: string:= Low(C);
    for var W: string in AWords do
      if T = W then Exit(True);
  end;
end;

function CountChars(const AText: string; AChar: Char): Integer;
begin
  Result:= 0;
  for var C: Char in AText do
    if C = AChar then Inc(Result);
end;

function TOOScan.ArgCount(const AProc: TTSNode): Integer;
begin
  Result:= 0;
  var Args: TTSNode:= AProc.ChildByField('args');
  if Args.IsNull then Exit;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do
    if Args.NamedChild(I).NodeType = 'declArg' then
    begin
      var T: string:= Txt(Args.NamedChild(I));
      var Colon: Integer:= Pos(':', T);
      if Colon = 0 then Colon:= Length(T) + 1;
      Inc(Result, 1 + CountChars(Copy(T, 1, Colon - 1), ','));
    end;
end;

class function TOOScan.IsKeywordNode(const ANode: TTSNode): Boolean;
begin
  var T: string:= ANode.NodeType;
  Result:= (Length(T) > 1) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z']);
end;

function TOOScan.BodyStatements(const ABody: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  if ABody.IsNull then Exit;
  for var I: Integer:= 0 to ABody.NamedChildCount - 1 do
    if not IsKeywordNode(ABody.NamedChild(I)) then Result:= Result + [ABody.NamedChild(I)];
end;

{ The name behind `F` or `Self.F` (lowercase), '' for anything else. }
function TOOScan.SimpleRef(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'identifier' then Exit(Low(ANode));
  if ANode.NodeType = 'exprDot' then  // dl:ok collapsible-if@0a90 -- REVIEWED 2026-11-14 v151 INT: outer test guards a distinct shape; kept separate for the comment and later branches
    if Low(ANode.ChildByField('lhs')) = 'self' then Result:= Low(ANode.ChildByField('rhs'));
end;

function TOOScan.ClassNameOfDecl(const AClass: TTSNode): string;
begin
  Result:= '';
  var P: TTSNode:= AClass.Parent;
  while (not P.IsNull) and (P.NodeType <> 'declType') do P:= P.Parent;
  if not P.IsNull then Result:= Low(P.ChildByField('name'));
end;

{ default-parameter (FP-F3 1.67): True when the declaration holding ANode is visible to OTHER units -- it sits in the
  unit's interface section, outside a private / strict private class or record section. A routine body, the
  implementation section, a .dpr (no interface section) answer False: their callers recompile with the unit. }
function TOOScan.InExportedDecl(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var P: TTSNode:= ANode.Parent;
  while not P.IsNull do
  begin
    var K: string:= P.NodeType;
    if (K = 'defProc') or (K = 'implementation') then Exit(False);
    if K = 'interface' then Exit(True);
    if K = 'declSection' then
      for var I: Integer:= 0 to P.NamedChildCount - 1 do
      begin
        var C: TTSNode:= P.NamedChild(I);
        if not IsKeywordNode(C) then Break;
        if C.NodeType = 'kPrivate' then Exit(False);
      end;
    P:= P.Parent;
  end;
end;

{ unneeded-forward-declaration (FP-F3 1.67): True for a Type Library import unit -- a *_TLB.pas file, or one that
  carries the importer's "generated from data read from a Type Library" header. The IDE regenerates such a unit, so
  an edit to it is lost on the next import. }
function TOOScan.IsTypeLibraryImport: Boolean;
const
  HEADER_SCAN_BYTES = 4096;
begin
  if EndsText('_TLB.pas', FPath) then Exit(True);
  var Len: Integer:= Length(FSrc);
  if Len > HEADER_SCAN_BYTES then Len:= HEADER_SCAN_BYTES;
  if Len = 0 then Exit(False);
  var Head: string:= TEncoding.ANSI.GetString(FSrc, 0, Len);
  Result:= ContainsText(Head, 'generated from data read from a') and ContainsText(Head, 'Type Library');
end;

procedure TOOScan.CheckEqualsHash(const AClasses: TList<TTSNode>);
begin
  for var Cls: TTSNode in AClasses do
  begin
    var Procs:= TList<TTSNode>.Create;
    try
      Gather(Cls, 'declProc', Procs);
      var EqNode : TTSNode:= Default(TTSNode);
      var HashNode: TTSNode:= Default(TTSNode);
      for var P: TTSNode in Procs do
      begin
        if not HasAttr(P, ['override']) then Continue;
        var N: string:= Low(P.ChildByField('name'));
        { 2.8: only TObject.Equals has a partner; TGraphic.Equals(Graphic: TGraphic) is a virtual method of its own }
        if (N = 'equals') and (ArgCount(P) = 1) and TRegEx.IsMatch(Low(P), ':\s*(?:system\s*\.\s*)?tobject\s*\)') then  // dl:ok regex-created-in-loop@f2ca -- REVIEWED 2026-12-25: the pattern holds a value of this pass, or a cheap test before it lets few passes through
          EqNode:= P.ChildByField('name')
        else if (N = 'gethashcode') and (ArgCount(P) = 0) then HashNode:= P.ChildByField('name');
      end;
      if (not EqNode.IsNull) and HashNode.IsNull then
        Add(EQUALS_HASH_RULE, 'warning', 'Equals is overridden but GetHashCode is not: two equal objects can '
          + 'then hash differently, so a TDictionary or THashSet with the default comparer misses them.', EqNode)
      else if EqNode.IsNull and not HashNode.IsNull then
        Add(EQUALS_HASH_RULE, 'warning', 'GetHashCode is overridden but Equals is not: the hash then says '
          + 'nothing about equality and the two disagree.', HashNode);
    finally
      Procs.Free;
    end;
  end;
end;

function IsSameInterface(const AGuid, AName, AOther: string): Boolean;
const
  SYSTEM_IID = '-0000-0000-C000-000000000046';
  TWIN_ENDINGS: array[0..2] of string = ('SC', 'P', 'SCP');
begin
  Result:= SameText(AName, AOther) or ContainsText(AGuid, SYSTEM_IID);
  for var Ending: string in TWIN_ENDINGS do
    Result:= Result or SameText(AName, AOther + Ending) or SameText(AName + Ending, AOther);
end;

procedure TOOScan.CheckDupGuid(const ARoot: TTSNode);
begin
  var Intfs:= TList<TTSNode>.Create;
  var Seen := TDictionary<string, TTSNode>.Create;
  try
    Gather(ARoot, 'declIntf', Intfs);
    for var I: TTSNode in Intfs do
    begin
      var G: TTSNode:= I.ChildByField('guid');
      { a dispinterface shares the GUID of its dual interface by design (type-library units) }
      if G.IsNull or StartsStr('dispinterface', Low(I)) then Continue;
      var Key: string:= UpperCase(StringReplace(StringReplace(StringReplace(Txt(G), '''', '', [rfReplaceAll]),
        '[', '', [rfReplaceAll]), ']', '', [rfReplaceAll])).Trim;
      if Key = '' then Continue;
      var First: TTSNode;
      if Seen.TryGetValue(Key, First) then
      begin
        if IsSameInterface(Key, Txt(I.Parent.ChildByField('name')), Txt(First.Parent.Parent.ChildByField('name'))) then Continue;
        Add(DUP_GUID_RULE, 'warning', Format('This interface has the same GUID as the one declared at line %d; '
          + 'Supports and as cannot tell the two apart. Give one of them a new GUID.',
          [Integer(First.StartPoint.Row) + 1]), G);
      end
      else
        Seen.Add(Key, G);
    end;
  finally
    Seen.Free;
    Intfs.Free;
  end;
end;

procedure TOOScan.CheckDllExport(const ARoot: TTSNode);
begin
  var Exps:= TList<TTSNode>.Create;
  var Procs  := TList<TTSNode>.Create;
  try
    Gather(ARoot, 'declExport', Exps);
    if Exps.Count = 0 then Exit;
    Gather(ARoot, 'declProc', Procs);
    for var E: TTSNode in Exps do
    begin
      if E.NamedChildCount = 0 then Continue;
      var Name: string:= Low(E.NamedChild(0));
      var Found: Boolean:= False;
      var Safe : Boolean:= False;
      for var P: TTSNode in Procs do
      begin
        var PN: TTSNode:= P.ChildByField('name');
        if (PN.NodeType <> 'identifier') or (Low(PN) <> Name) then Continue;
        Found:= True;
        if HasAttr(P, SAFE_CONVENTIONS) then Safe:= True;
      end;
      if Found and not Safe then
        Add(DLL_EXPORT_RULE, 'warning', Format('Exported routine %s has no calling convention. The default '
          + '(register) is not part of any DLL contract; add stdcall, cdecl or safecall, and pass strings '
          + 'as PChar or WideString.', [Txt(E.NamedChild(0))]), E);
    end;
  finally
    Procs.Free;
    Exps.Free;
  end;
end;

{ camelCase / underscore split of a name into lowercase tokens. The last capital before a small letter starts a word, so
  the prefix of a parameter stands alone: APrice = a + price, VATRate = vat + rate (PREC28-B) }
function NameTokens(const AName: string): TArray<string>;
begin
  Result:= nil;
  var Cur: string:= '';
  for var I: Integer:= 1 to Length(AName) do
  begin
    var C: Char:= AName[I];
    var Starts: Boolean:= CharInSet(C, ['A'..'Z']) and (Cur <> '')
      and (not CharInSet(AName[I - 1], ['A'..'Z']) or ((I < Length(AName)) and CharInSet(AName[I + 1], ['a'..'z'])));
    if (C = '_') or Starts then
    begin
      if Cur <> '' then Result:= Result + [LowerCase(Cur)];
      Cur:= '';
      if C = '_' then Continue;
    end;
    Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-11-14 v151 INT: a few short pieces per call, not an accumulating large string
  end;
  if Cur <> '' then Result:= Result + [LowerCase(Cur)];
end;

(* v159 ORMGEN2 S5 (owner Q158-ORM-3): the 0-based rows inside a generated REGION 'DB-RAD <id>' ..
  ENDREGION 'DB-RAD <id>' block of the source. A declaration there mirrors a field-repository column: its
  name is the column's, its type the repository's VAR_TYPE, and update-orm rewrites the line, so a
  money-as-float finding at that site cannot be fixed there. REV-159 S6: a 'DLFR <id>' region is the same block
  after repo renumber-regions renamed it, so it counts too. A region of any other name is hand-written. *)
function DbRadRows(const ASrc: TBytes): TList<Integer>;
begin
  Result:= TList<Integer>.Create;
  var Lines:= TStringList.Create;
  try
    Lines.Text:= TEncoding.UTF8.GetString(ASrc);
    var Inside: Boolean:= False;
    for var I: Integer:= 0 to Lines.Count - 1 do
    begin
      var S: string:= UpperCase(Trim(Lines[I])).Replace(' ', '');
      if S.StartsWith('{$REGION''DB-RAD') or S.StartsWith('{$REGION''DLFR') then Inside:= True
      else if S.StartsWith('{$ENDREGION''DB-RAD') or S.StartsWith('{$ENDREGION''DLFR') then Inside:= False
      else if Inside then Result.Add(I);
    end;
  finally
    Lines.Free;
  end;
end;

procedure TOOScan.CheckMoney(const ARoot: TTSNode);
const
  DECL_KINDS: array[0..3] of string = ('declField', 'declVar', 'declArg', 'declProp');
  MONEY_WORDS = 'price|salary|money|invoice|revenue|payment|currency|account|customer|preis|betrag|rechnung|umsatz|zahlung|kunde|konto|\bpay(?!load)|\btax(?:es)?\b|\bcosts?\b';
begin
  if IsTypeLibraryImport then Exit; { 2.9: the types are those of the library }
  var List:= TList<TTSNode>.Create;
  var Generated:= DbRadRows(FSrc);
  try
    var SpeaksOfMoney: Boolean:= TRegEx.IsMatch(WithoutComments(Txt(ARoot)), MONEY_WORDS, [roIgnoreCase]);
    for var K: string in DECL_KINDS do Gather(ARoot, K, List);
    for var D: TTSNode in List do
    begin
      var NameN: TTSNode:= D.ChildByField('name');
      var TypeN: TTSNode:= D.ChildByField('type');
      if NameN.IsNull or TypeN.IsNull then Continue;
      if Generated.Contains(Integer(NameN.StartPoint.Row)) then Continue;
      var Ty: string:= Low(TypeN);
      if not MatchStr(Ty, FLOAT_TYPES) then Continue;
      var Money: Boolean:= False;
      { 2.9: the amount by which a routine changes a colour: Amount and no word more }
      var Other: Boolean:= (D.NodeType = 'declArg') and MatchText(Txt(NameN), ['Amount', 'AAmount', 'pAmount']) and (ContainsStr(Low(D.Parent), 'color') or ContainsStr(Low(D.Parent), 'rgb'));
      { 2.12: and the amount of an effect, a brush or a growth: Amount alone is money where the unit speaks of money elsewhere, too }
      Other:= Other or (MatchText(Txt(NameN), ['Amount', 'AAmount', 'pAmount', 'FAmount']) and not SpeaksOfMoney);
      { 2.8 PREC28-B: the cost unit of a query plan; an estimated price is money }
      Other:= Other or (MatchStr('estimated', NameTokens(Txt(NameN))) and MatchStr('cost', NameTokens(Txt(NameN))));
      for var Tok: string in NameTokens(Txt(NameN)) do
      begin
        if MatchStr(Tok, NOT_MONEY_TOKENS) then Other:= True;
        for var M: string in MONEY_TOKENS do
          if Tok = M then Money:= True;
      end;
      if Money and not Other then
        Add(MONEY_FLOAT_RULE, 'warning', Format('%s holds a money amount as %s. Binary floating point cannot '
          + 'represent most cent values; use Currency (or a scaled Int64 / decimal type).',
          [Txt(NameN), Txt(TypeN)]), NameN);
    end;
  finally
    Generated.Free;
    List.Free;
  end;
end;

procedure TOOScan.CheckDefaultParam(const ARoot: TTSNode);
begin
  var List:= TList<TTSNode>.Create;
  try
    Gather(ARoot, 'declArg', List);
    for var A: TTSNode in List do
    begin
      var D: TTSNode:= A.ChildByField('defaultValue');
      if D.IsNull or not InExportedDecl(A) then Continue;
      Add(DEFAULT_PARAM_RULE, 'hint', Format('Parameter %s has a default value. The value is compiled into every '
        + 'caller; an overload keeps it in one place and can be changed without recompiling callers.',
        [Txt(A.ChildByField('name'))]), D);
    end;
  finally
    List.Free;
  end;
end;

{ True when AWord stands in AText as a whole word. }
function HasWord(const AText, AWord: string): Boolean;
begin
  var LPos: Integer:= Pos(AWord, AText);
  while LPos > 0 do
  begin
    var LEnd: Integer:= LPos + Length(AWord);
    if ((LPos = 1) or not IsNameChar(AText[LPos - 1])) and ((LEnd > Length(AText)) or not IsNameChar(AText[LEnd])) then Exit(True);
    LPos:= Pos(AWord, AText, LPos + 1);
  end;
  Result:= False;
end;

{ True when the word AName (lowercase) occurs in or under ANode: in code, in the text of an asm block or in a compiler directive.
  A plain comment does not count. }
function TOOScan.NamesInside(const ANode: TTSNode; const AName: string): Boolean;
begin
  if ANode.NodeType = 'identifier' then Exit(Low(ANode) = AName);
  var LText: string:= Low(ANode);
  if not ContainsStr(LText, AName) then Exit(False);
  if (ANode.NodeType = 'comment') and not (StartsStr('{$', LText) or StartsStr('(*$', LText)) then Exit(False);
  if (ANode.NamedChildCount = 0) or StartsStr('asm', LText) then Exit(HasWord(LText, AName));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if NamesInside(ANode.NamedChild(I), AName) then Exit(True);
  Result:= False;
end;

{ True for a routine declaration with the directive `forward`; the grammar gives it a node of its own, beside the declaration in a class. }
function TOOScan.IsForward(const ADecl: TTSNode): Boolean;
begin
  if ADecl.NodeType <> 'declProc' then Exit(False);
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
    if (ADecl.NamedChild(I).NodeType = 'kForward') or (Low(ADecl.NamedChild(I)) = 'forward') then Exit(True);
  Result:= HasAttr(ADecl, ['forward']);
end;

{ 2.8 PALGAP28: `forward` at a routine. In the interface section every routine is a forward declaration already. Elsewhere it is needed
  only when the name occurs between it and the body; an overloaded routine is left alone there. }
procedure TOOScan.CheckRoutineForward(const ANode: TTSNode; AInInterface: Boolean);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var Decl: TTSNode:= ANode.NamedChild(I);
    if MatchStr(Decl.NodeType, ['unit', 'program', 'library', 'interface', 'implementation', 'defProc']) then
      CheckRoutineForward(Decl, Decl.NodeType = 'interface');
    if not IsForward(Decl) then Continue;
    var NameNode: TTSNode:= Decl.ChildByField('name');
    if not AInInterface and ContainsText(Txt(Decl), 'overload') then Continue;  { which of the bodies is its own is not judged }
    if AInInterface then
    begin
      Add(UNNEEDED_FORWARD_RULE, 'hint', Format('forward at %s is not needed: a routine in the interface section can be called before its body. '
        + 'Remove the directive.', [Txt(NameNode)]), Decl);
      Continue;
    end;
    for var J: Integer:= I + 1 to ANode.NamedChildCount - 1 do
    begin
      var Next: TTSNode:= ANode.NamedChild(J);
      if (Next.NodeType = 'defProc') and (Low(Next.ChildByField('header').ChildByField('name')) = Low(NameNode)) then
      begin
        Add(UNNEEDED_FORWARD_RULE, 'hint', Format('Forward declaration of %s is not needed: nothing between it and '
          + 'the body (line %d) mentions the routine. Remove it.', [Txt(NameNode), Integer(Next.StartPoint.Row) + 1]), Decl);
        Break;
      end;
      if NamesInside(Next, Low(NameNode)) then Break;
    end;
  end;
end;

procedure TOOScan.CheckForward(const ARoot: TTSNode);
begin
  if IsTypeLibraryImport then Exit;
  CheckRoutineForward(ARoot, False);
  var Blocks:= TList<TTSNode>.Create;
  try
    Gather(ARoot, 'declTypes', Blocks);
    for var B: TTSNode in Blocks do
    begin
      var Decls: TArray<TTSNode>:= nil;
      for var I: Integer:= 0 to B.NamedChildCount - 1 do
        if B.NamedChild(I).NodeType = 'declType' then Decls:= Decls + [B.NamedChild(I)];
      for var I: Integer:= 0 to High(Decls) do
      begin
        var TypeN: TTSNode:= Decls[I].ChildByField('type');
        if TypeN.IsNull then Continue;
        var Body: TTSNode:= TypeN;
        if (Body.NodeType = 'type') and (Body.NamedChildCount = 1) then Body:= Body.NamedChild(0);
        var IsFwd: Boolean:= ((Body.NodeType = 'declClass') or (Body.NodeType = 'declIntf'))
          and (Body.NamedChildCount = 1) and IsKeywordNode(Body.NamedChild(0));
        if not IsFwd then Continue;
        var Name: string:= Low(Decls[I].ChildByField('name'));
        var Full: Integer:= -1;
        for var J: Integer:= I + 1 to High(Decls) do
          if Low(Decls[J].ChildByField('name')) = Name then
          begin
            var T2: TTSNode:= Decls[J].ChildByField('type');
            var B2: TTSNode:= T2;
            if (B2.NodeType = 'type') and (B2.NamedChildCount = 1) then B2:= B2.NamedChild(0);
            if (B2.NodeType = 'declClass') or (B2.NodeType = 'declIntf') then  // dl:ok collapsible-if@8d7f -- REVIEWED 2026-11-14 v151 INT: outer test guards a distinct shape; kept separate for the comment and later branches
              if not ((B2.NamedChildCount = 1) and IsKeywordNode(B2.NamedChild(0))) then Full:= J;
            Break;
          end;
        if Full < 0 then Continue;
        { any mention of the name between the forward and the full declaration keeps the forward needed }
        var Used: Boolean:= False;
        for var J: Integer:= I + 1 to Full - 1 do
        begin
          var Ids:= TList<TTSNode>.Create;
          try
            Gather(Decls[J], 'identifier', Ids);
            for var Id: TTSNode in Ids do
              { 2.9: a generic type is declared as IWhen<T> and used as IWhen<T> or IWhen<Integer>: the name before the < counts }
              if ((Low(Id) = Name) or StartsStr(Low(Id) + '<', Name))
                and (Id.StartByte <> Decls[J].ChildByField('name').StartByte) then Used:= True;  { IWhen = interface declares another type }
          finally
            Ids.Free;
          end;
          if Used then Break;
        end;
        if not Used then
          Add(UNNEEDED_FORWARD_RULE, 'hint', Format('Forward declaration of %s is not needed: nothing between it and '
            + 'the full declaration (line %d) mentions the type. Remove it.',
            [Txt(Decls[I].ChildByField('name')), Integer(Decls[Full].StartPoint.Row) + 1]), Decls[I]);
      end;
    end;
  finally
    Blocks.Free;
  end;
end;

{ v161 FP-ORM3B: an accessor that implements an INTERFACE method is not
  "trivial plumbing" -- the interface needs the method, so the advice "let the
  property read the field and drop the method" cannot be followed (ORM3 COMMON\OBJECTS
  TmcX.GetY for ImcX: 2344 of 2346 findings). An in-file interface names its
  methods, which are skipped exactly; an interface this file cannot see (any
  heritage entry after the first, or a first entry named I<Upper> that is not
  declared here, or an in-file interface that extends another interface) may own any
  accessor, so the whole class is skipped. Plain classes keep firing.
  Guard: tests\lint\v161_fporm3b_trivial_accessor_intf.pas. }
procedure TOOScan.CheckTrivialAccessor(const ARoot: TTSNode; const AClasses: TList<TTSNode>);
const
  UNSEEN_MARK = '*';  { stands in a method list for "extends an interface this file does not declare" }
var
  Infos    : TObjectDictionary<string, TOOClassInfo>;
  IntfMeths: TObjectDictionary<string, TStringList>;

  function HeritageName(const ARef: TTSNode): string;
  begin
    Result:= Txt(ARef);
    var Lt: Integer:= Pos('<', Result);
    if Lt > 0 then Result:= Copy(Result, 1, Lt - 1);
    var Dot: Integer:= LastDelimiter('.', Result);
    if Dot > 0 then Result:= Copy(Result, Dot + 1, MaxInt);
    Result:= Trim(Result);
  end;

  function LooksLikeIntf(const AName: string): Boolean;
  begin
    Result:= (Length(AName) >= 2) and (AName[1] = 'I') and CharInSet(AName[2], ['A'..'Z']);
  end;

  { in-file interface name (lower) -> its method names (lower); UNSEEN_MARK when it extends another interface }
  procedure CollectIntfMethods;
  begin
    var IntfNodes:= TList<TTSNode>.Create;
    try
      Gather(ARoot, 'declIntf', IntfNodes);
      for var Intf: TTSNode in IntfNodes do
      begin
        var IName: string:= ClassNameOfDecl(Intf);
        if IName = '' then Continue;
        var Names:= TStringList.Create;
        IntfMeths.AddOrSetValue(IName, Names);
        var IProcs:= TList<TTSNode>.Create;
        try
          Gather(Intf, 'declProc', IProcs);
          for var IP: TTSNode in IProcs do Names.Add(Low(IP.ChildByField('name')));
        finally
          IProcs.Free;
        end;
        for var J: Integer:= 0 to Intf.NamedChildCount - 1 do
          if (Intf.NamedChild(J).NodeType = 'typeref')
             and not MatchStr(LowerCase(HeritageName(Intf.NamedChild(J))), ['iinterface', 'iunknown', 'iinvokable', 'idispatch']) then
            Names.Add(UNSEEN_MARK);
      end;
    finally
      IntfNodes.Free;
    end;
  end;

  { marks the methods AInfo's class takes from in-file interfaces, or UnseenIntf }
  procedure ResolveHeritage(const ACls: TTSNode; const AInfo: TOOClassInfo);
  begin
    var HeritagePos: Integer:= 0;
    for var J: Integer:= 0 to ACls.NamedChildCount - 1 do
    begin
      var Ref: TTSNode:= ACls.NamedChild(J);
      if Ref.NodeType <> 'typeref' then Continue;
      var HN: string:= HeritageName(Ref);
      var Names: TStringList;
      if IntfMeths.TryGetValue(LowerCase(HN), Names) then
      begin
        if Names.IndexOf(UNSEEN_MARK) >= 0 then AInfo.UnseenIntf:= True
        else AInfo.Skip.AddStrings(Names);
      end
      else if (HeritagePos > 0) or LooksLikeIntf(HN) then AInfo.UnseenIntf:= True;
      Inc(HeritagePos);
    end;
  end;
begin
  Infos:= TObjectDictionary<string, TOOClassInfo>.Create([doOwnsValues]);
  IntfMeths:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  var Defs:= TList<TTSNode>.Create;
  try
    CollectIntfMethods;
    for var Cls: TTSNode in AClasses do
    begin
      var CN: string:= ClassNameOfDecl(Cls);
      if CN = '' then Continue;
      var Info:= TOOClassInfo.Create;
      Info.Fields := TStringList.Create;
      Info.Getters:= TDictionary<string, string>.Create;
      Info.Setters:= TDictionary<string, string>.Create;
      Info.Skip   := TStringList.Create;
      Infos.AddOrSetValue(CN, Info);
      ResolveHeritage(Cls, Info);
      var Fs:= TList<TTSNode>.Create;
      var Ps:= TList<TTSNode>.Create;
      var Ms:= TList<TTSNode>.Create;
      try
        Gather(Cls, 'declField', Fs);
        Gather(Cls, 'declProp', Ps);
        Gather(Cls, 'declProc', Ms);
        for var F: TTSNode in Fs do Info.Fields.Add(Low(F.ChildByField('name')));
        for var P: TTSNode in Ps do
        begin
          var G: TTSNode:= P.ChildByField('getter');
          var S: TTSNode:= P.ChildByField('setter');
          if not G.IsNull then Info.Getters.AddOrSetValue(Low(G), Txt(P.ChildByField('name')));
          if not S.IsNull then Info.Setters.AddOrSetValue(Low(S), Txt(P.ChildByField('name')));
        end;
        for var M: TTSNode in Ms do
          if HasAttr(M, ['virtual', 'override', 'dynamic', 'message', 'abstract']) then
            Info.Skip.Add(Low(M.ChildByField('name')));
      finally
        Ms.Free;
        Ps.Free;
        Fs.Free;
      end;
    end;
    Gather(ARoot, 'defProc', Defs);
    for var D: TTSNode in Defs do
    begin
      var H: TTSNode:= D.ChildByField('header');
      if H.IsNull then Continue;
      var NameN: TTSNode:= H.ChildByField('name');
      if NameN.NodeType <> 'genericDot' then Continue;
      var Info: TOOClassInfo;
      if not Infos.TryGetValue(Low(NameN.ChildByField('lhs')), Info) then Continue;
      var Meth: string:= Low(NameN.ChildByField('rhs'));
      if Info.UnseenIntf or (Info.Skip.IndexOf(Meth) >= 0) then Continue;
      var Stm: TArray<TTSNode>:= BodyStatements(D.ChildByField('body'));
      if Length(Stm) <> 1 then Continue;
      var S: TTSNode:= Stm[0];
      if S.NodeType <> 'assignment' then Continue;
      var PropName: string;
      if Info.Getters.TryGetValue(Meth, PropName) and (ArgCount(H) = 0) then
      begin
        if (Low(S.ChildByField('lhs')) = 'result') and (Info.Fields.IndexOf(SimpleRef(S.ChildByField('rhs'))) >= 0) then
          Add(TRIVIAL_ACCESSOR_RULE, 'hint', Format('Getter %s only returns field %s. Let property %s read the '
            + 'field directly (read %s) and drop the method.',
            [Txt(NameN.ChildByField('rhs')), Txt(S.ChildByField('rhs')), PropName, Txt(S.ChildByField('rhs'))]),
            NameN.ChildByField('rhs'));
      end
      else if Info.Setters.TryGetValue(Meth, PropName) and (ArgCount(H) = 1) then
      begin
        var Args: TTSNode:= H.ChildByField('args');
        var PName: string:= '';
        if (not Args.IsNull) and (Args.NamedChildCount > 0) then PName:= Low(Args.NamedChild(0).ChildByField('name'));
        if (PName <> '') and (Low(S.ChildByField('rhs')) = PName)
          and (Info.Fields.IndexOf(SimpleRef(S.ChildByField('lhs'))) >= 0) then
          Add(TRIVIAL_ACCESSOR_RULE, 'hint', Format('Setter %s only assigns field %s. Let property %s write the '
            + 'field directly (write %s) and drop the method.',
            [Txt(NameN.ChildByField('rhs')), Txt(S.ChildByField('lhs')), PropName, Txt(S.ChildByField('lhs'))]),
            NameN.ChildByField('rhs'));
      end;
    end;
  finally
    Defs.Free;
    IntfMeths.Free;
    Infos.Free;
  end;
end;

constructor TOOEvClass.Create;
begin
  inherited Create;
  Settable:= TStringList.Create;
end;

destructor TOOEvClass.Destroy;
begin
  Settable.Free;
  inherited Destroy;
end;

procedure TOOScan.CheckEventCall(const ARoot: TTSNode; const AClasses: TList<TTSNode>);
const
  EVENT_FIELD = 'fon';
var
  Procedural: TStringList;
  Infos     : TObjectDictionary<string, TOOEvClass>;
  Defs      : TList<TTSNode>;

  function IsEventType(const ATypeLow: string): Boolean;
  begin
    if Procedural.IndexOf(ATypeLow) >= 0 then Exit(True);
    Result:= False;
    var T: string:= ATypeLow;
    if (Length(T) > 2) and (T[1] = 't') then
      for var S: string in EVENT_SUFFIXES do
        if EndsStr(S, T) then Exit(True);
  end;

  { the routine AClassLow.ANameLow of this unit; a null node when there is none }
  function MethodOf(const AClassLow, ANameLow: string): TTSNode;
  begin
    for var D: TTSNode in Defs do
    begin
      var N: TTSNode:= D.ChildByField('header').ChildByField('name');
      if (N.NodeType = 'genericDot') and (Low(N.ChildByField('lhs')) = AClassLow) and (Low(N.ChildByField('rhs')) = ANameLow) then Exit(D);
    end;
    Result:= Default(TTSNode);
  end;

  { AText, in lower case, tests whether the event AName has a handler }
  function Tests(const AText, AName: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(AText, '\bassigned\s*\(\s*(?:self\s*\.\s*)?' + AName + '\s*\)|\b' + AName + '\s*(?:<>|=)\s*nil\b|\bnil\s*(?:<>|=)\s*(?:self\s*\.\s*)?' + AName + '\b');
  end;

  { AStatement runs whenever ABody does }
  function AlwaysRuns(const AStatement, ABody: TTSNode): Boolean;
  begin
    var Up: TTSNode:= AStatement;
    while not Up.IsNull and (Up.StartByte > ABody.StartByte) do
    begin
      if not MatchStr(Up.NodeType, ['assignment', 'statement', 'statements', 'block', 'try', 'with']) then Exit(False);
      Up:= Up.Parent;
    end;
    Result:= True;
  end;

  { AValue, assigned to an event in the constructor or method AHeader, is a handler: a method of the class, an anonymous one, a
    parameter without the default nil (the caller has to name one), or the event of an object the class owns (kept to call it on) }
  function IsHandler(const AValue, AClassLow: string; const AHeader: TTSNode): Boolean;
  begin
    if TRegEx.IsMatch(AValue, '^(?:procedure|function)\b') or not MethodOf(AClassLow, AValue).IsNull then Exit(True);
    var Args: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      Gather(AHeader, 'declArg', Args);
      var OwnArgs: Integer:= Args.Count;
      { the default value may stand in the class only }
      for var Cls: TTSNode in AClasses do
        if ClassNameOfDecl(Cls) = AClassLow then Gather(Cls, 'declArg', Args);
      var IsArg: Boolean:= False;
      for var I: Integer:= 0 to Args.Count - 1 do
        if ((I < OwnArgs) or IsArg) and NamesInside(Args[I], TRegEx.Match(AValue, '\w+').Value) then  // dl:ok regex-created-in-loop@7538 -- REVIEWED 2026-12-26 GUARDS28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
        begin
          if not Args[I].ChildByField('defaultValue').IsNull or not TRegEx.IsMatch(AValue, '^\w+$') then Exit(False);  // dl:ok regex-created-in-loop@3864 -- REVIEWED 2026-12-26 GUARDS28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
          IsArg:= True;
        end;
      if IsArg then Exit(True);
    finally
      Args.Free;
    end;
    Result:= TRegEx.IsMatch(AValue, '\.\s*on\w+$');
  end;

  { every value the class gives AFieldLow is a handler, a constructor sets it on every way, and no property can clear it }
  function AlwaysHasHandler(const AInfo: TOOEvClass; const AClassLow, AFieldLow: string): Boolean;
  begin
    Result:= False;
    if AInfo.Settable.IndexOf(AFieldLow) >= 0 then Exit;
    for var D: TTSNode in Defs do
    begin
      var H: TTSNode:= D.ChildByField('header');
      var N: TTSNode:= H.ChildByField('name');
      if (N.NodeType <> 'genericDot') or (Low(N.ChildByField('lhs')) <> AClassLow) or StartsStr('destructor', Low(H)) then Continue;
      var Body: TTSNode:= D.ChildByField('body');
      var Sets:= TList<TTSNode>.Create;
      try
        Gather(Body, 'assignment', Sets);
        for var S: TTSNode in Sets do
        begin
          if SimpleRef(S.ChildByField('lhs')) <> AFieldLow then Continue;
          var Value: string:= TRegEx.Replace(Low(S.ChildByField('rhs')), '^@?\s*(?:self\s*\.\s*)?', '');  // dl:ok regex-created-in-loop@dd6d -- REVIEWED 2026-12-26 GUARDS28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
          if not IsHandler(Value, AClassLow, H) and not (TRegEx.IsMatch(Value, '^\w+$') and Tests(Low(Body), Value)) then Exit(False);  // dl:ok regex-created-in-loop@540e -- REVIEWED 2026-12-26 GUARDS28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
          if StartsStr('constructor', Low(H)) and AlwaysRuns(S, Body) then Result:= True;
        end;
      finally
        Sets.Free;
      end;
    end;
  end;

  { ABody asks a routine HasDrawCellHandler of the class, which tests the event field AFieldLow = fondrawcell }
  function AskedByName(const ABody: TTSNode; const AClassLow, AFieldLow: string): Boolean;
  begin
    Result:= False;
    if not StartsStr(EVENT_FIELD, AFieldLow) then Exit;
    for var M: TMatch in TRegEx.Matches(Low(ABody), '\bhas' + Copy(AFieldLow, Length(EVENT_FIELD) + 1, MaxInt) + '\w*') do
    begin
      var Asked: TTSNode:= MethodOf(AClassLow, M.Value);
      if not Asked.IsNull and Tests(Low(Asked.ChildByField('body')), AFieldLow) then Exit(True);
    end;
  end;

  { 2.11: AMention stands in the then part of an if that goes there only when the event AName has a handler }
  function UnderTestOf(const AMention: TTSNode; const AName: string): Boolean;
  begin
    Result:= False;
    var OtherWay: TRegEx:= TRegEx.Create('\b(?:not|or|xor)\b|=\s*nil\b|\bnil\s*=');
    var Below: TTSNode:= AMention;
    var Up: TTSNode:= AMention.Parent;
    while not Up.IsNull and not MatchStr(Up.NodeType, ['defProc', 'lambda']) do
    begin
      var Act: TTSNode:= Up.ChildByField('then');
      if MatchStr(Up.NodeType, ['if', 'ifElse']) and not Act.IsNull and (Act.StartByte = Below.StartByte) then
      begin
        var Cond: string:= Low(Up.ChildByField('condition'));
        if Tests(Cond, AName) and not OtherWay.IsMatch(Cond) then Exit(True);
      end;
      Below:= Up;
      Up:= Up.Parent;
    end;
  end;

  { 2.11: AMethodLow is a private method of AClassLow, and each place of the unit that names it (a call, Synchronize(EnterDirectory))
    is reached with a handler in the event AFieldLow only }
  function EveryCallerTests(const AClassLow, AMethodLow, AFieldLow: string): Boolean;
  begin
    var IsPrivate: Boolean:= False;
    var Replaceable: TRegEx:= TRegEx.Create('\b(?:virtual|dynamic|override|message)\b');
    for var Cls: TTSNode in AClasses do
    begin
      if ClassNameOfDecl(Cls) <> AClassLow then Continue;
      var Decls:= TList<TTSNode>.Create;
      try
        Gather(Cls, 'declProc', Decls);
        for var P: TTSNode in Decls do
          if Low(P.ChildByField('name')) = AMethodLow then
          begin
            var Section: TTSNode:= P.Parent;
            if Section.NodeType <> 'declSection' then Exit(False);
            var Here: Boolean:= False;
            for var I: Integer:= 0 to Section.NamedChildCount - 1 do
              Here:= Here or (Section.NamedChild(I).NodeType = 'kPrivate');
            if not Here or Replaceable.IsMatch(Low(P)) then Exit(False);
            IsPrivate:= True;
          end;
      finally
        Decls.Free;
      end;
    end;
    Result:= False;
    if not IsPrivate then Exit;
    var Names:= TList<TTSNode>.Create;
    try
      Gather(ARoot, 'identifier', Names);
      for var N: TTSNode in Names do
      begin
        if (Low(N) <> AMethodLow) or MatchStr(N.Parent.NodeType, ['declProc', 'genericDot']) then Continue;
        if not UnderTestOf(N, AFieldLow) then Exit(False);
        Result:= True;
      end;
    finally
      Names.Free;
    end;
  end;

begin
  Procedural:= TStringList.Create;
  Infos     := TObjectDictionary<string, TOOEvClass>.Create([doOwnsValues]);
  Defs      := TList<TTSNode>.Create;
  var TypeDs:= TList<TTSNode>.Create;
  try
    Gather(ARoot, 'declType', TypeDs);
    for var TD: TTSNode in TypeDs do
    begin
      var T: string:= Low(TD.ChildByField('type'));
      if (StartsStr('procedure', T) or StartsStr('function', T) or StartsStr('reference', T))
        and (ContainsStr(T, 'of object') or StartsStr('reference', T)) then
        Procedural.Add(Low(TD.ChildByField('name')));
    end;
    for var Cls: TTSNode in AClasses do
    begin
      var CN: string:= ClassNameOfDecl(Cls);
      if CN = '' then Continue;
      var Info:= TOOEvClass.Create;
      Info.Aliases:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
      Infos.AddOrSetValue(CN, Info);
      var Fs:= TList<TTSNode>.Create;
      var Ps:= TList<TTSNode>.Create;
      try
        Gather(Cls, 'declField', Fs);
        Gather(Cls, 'declProp', Ps);
        for var F: TTSNode in Fs do
          if IsEventType(Low(F.ChildByField('type'))) then
          begin
            var L:= TStringList.Create;
            L.Add(Low(F.ChildByField('name')));
            Info.Aliases.AddOrSetValue(Low(F.ChildByField('name')), L);
          end;
        for var P: TTSNode in Ps do
        begin
          var G: TTSNode:= P.ChildByField('getter');
          var L: TStringList;
          if (not G.IsNull) and Info.Aliases.TryGetValue(Low(G), L) then L.Add(Low(P.ChildByField('name')));
          if not P.ChildByField('setter').IsNull then Info.Settable.Add(Low(P.ChildByField('setter')));
        end;
      finally
        Ps.Free;
        Fs.Free;
      end;
    end;
    Gather(ARoot, 'defProc', Defs);
    for var D: TTSNode in Defs do
    begin
      var H: TTSNode:= D.ChildByField('header');
      if H.IsNull then Continue;
      var NameN: TTSNode:= H.ChildByField('name');
      if NameN.NodeType <> 'genericDot' then Continue;
      var Info: TOOEvClass;
      if not Infos.TryGetValue(Low(NameN.ChildByField('lhs')), Info) then Continue;
      var Body: TTSNode:= D.ChildByField('body');
      if Body.IsNull then Continue;
      var Flat: string:= StringReplace(StringReplace(StringReplace(Low(Body), ' ', '', [rfReplaceAll]), #13, '', [rfReplaceAll]),
        #10, '', [rfReplaceAll]);
      var Stmts:= TList<TTSNode>.Create;
      try
        Gather(Body, 'statement', Stmts);
        for var S: TTSNode in Stmts do
        begin
          if S.NamedChildCount <> 1 then Continue;
          var C: TTSNode:= S.NamedChild(0);
          var Ref: string:= '';
          if C.NodeType = 'exprCall' then Ref:= SimpleRef(C.ChildByField('entity'))
          else if C.NodeType = 'identifier' then Ref:= Low(C);
          if Ref = '' then Continue;
          for var Pair in Info.Aliases do
            if Pair.Value.IndexOf(Ref) >= 0 then
            begin
              var Guarded: Boolean:= False;
              for var A: string in Pair.Value do
                if ContainsStr(Flat, 'assigned(' + A + ')') or ContainsStr(Flat, 'assigned(self.' + A + ')')
                  or ContainsStr(Flat, A + '<>nil') or ContainsStr(Flat, A + '=nil')
                  or ContainsStr(Flat, 'nil<>' + A) or ContainsStr(Flat, 'nil=' + A)
                  or ContainsStr(Flat, 'self.' + A + '<>nil') or ContainsStr(Flat, 'self.' + A + '=nil') then
                  Guarded:= True;
              { 2.8: the class gives the field a handler of its own; 2.9: always, and nothing takes it away }
              Guarded:= Guarded or AlwaysHasHandler(Info, Low(NameN.ChildByField('lhs')), Pair.Key);
              { 2.8: if HasDrawCellHandler then FOnDrawCell(..): the test has a name; 2.9: and tests this field }
              Guarded:= Guarded or AskedByName(Body, Low(NameN.ChildByField('lhs')), Pair.Key)
                or EveryCallerTests(Low(NameN.ChildByField('lhs')), Low(NameN.ChildByField('rhs')), Pair.Key);
              var EvName: string:= Txt(if C.NodeType = 'identifier' then C else C.ChildByField('entity'));
              if not Guarded then
                Add(EVENT_CALL_RULE, 'warning', Format('Event %s is called without checking that a handler is '
                  + 'assigned; with no handler this raises an access violation. Wrap the call in '
                  + 'if Assigned(%s) then.', [EvName, EvName]), C);
            end;
        end;
      finally
        Stmts.Free;
      end;
    end;
  finally
    TypeDs.Free;
    Defs.Free;
    Infos.Free;
    Procedural.Free;
  end;
end;

procedure TOOScan.CheckLegacy(const ARoot: TTSNode; AList, AStack: Boolean);
type
  { the casts of one list: one declaration with a type parameter repairs them all }
  TListCasts = record
    List : string;
    First: TTSNode; { the argument of the first cast }
    Place: TTSNode;
    Count: Integer;
  end;
var
  Kinds: TDictionary<string, TOOKind>;
  Lists: TList<TListCasts>;

  function KindOfType(const ATypeLow: string): TOOKind;
  begin
    var T: string:= ATypeLow;
    if StartsStr('system.classes.', T) then T:= Copy(T, 16, MaxInt);  // dl:ok magic-literal@9a1a -- REVIEWED 2026-11-14 v151 INT: a spec value / fixed offset or length read at its single use site; a named constant adds nothing
    if StartsStr('system.contnrs.', T) then T:= Copy(T, 16, MaxInt);  // dl:ok magic-literal@d20b -- REVIEWED 2026-11-14 v151 INT: a spec value / fixed offset or length read at its single use site; a named constant adds nothing
    if (T = 'tlist') or (T = 'tobjectlist') then Exit(lkList);
    if (T = 'tstack') or (T = 'tqueue') or (T = 'tobjectstack') or (T = 'tobjectqueue') then Exit(lkStack);
    Result:= lkNone;
  end;

  { the container name a cast argument reads from, with the accessed member }
  function Source(const AArg: TTSNode; out AMember: string): string;
  begin
    Result:= '';
    AMember:= '';
    if AArg.IsNull then Exit;
    if AArg.NodeType = 'exprSubscript' then
    begin
      var E: TTSNode:= AArg.ChildByField('entity');
      if E.NodeType = 'exprDot' then
      begin
        if Low(E.ChildByField('rhs')) <> 'items' then Exit;
        Result:= SimpleRef(E.ChildByField('lhs'));
        AMember:= 'items';
      end
      else
      begin
        Result:= SimpleRef(E);
        AMember:= 'items';
      end;
    end
    else if AArg.NodeType = 'exprDot' then
    begin
      Result:= SimpleRef(AArg.ChildByField('lhs'));
      AMember:= Low(AArg.ChildByField('rhs'));
    end;
  end;

  procedure Judge(const AArg, AReport: TTSNode);
  begin
    var Member: string;
    var Src: string:= Source(AArg, Member);
    if Src = '' then Exit;
    var K: TOOKind;
    if not Kinds.TryGetValue(Src, K) then Exit;
    if (K = lkList) and AList and MatchStr(Member, LIST_ITEM_MEMBERS) then
    begin
      var At: Integer:= 0;
      while (At < Lists.Count) and (Lists[At].List <> Src) do Inc(At);
      var Casts: TListCasts:= Default(TListCasts);
      if At < Lists.Count then Casts:= Lists[At] else Lists.Add(Casts);
      if (Casts.Count = 0) or (AReport.StartByte < Casts.Place.StartByte) then
      begin
        Casts.First:= AArg;
        Casts.Place:= AReport;
      end;
      Casts.List:= Src;
      Inc(Casts.Count);
      Lists[At]:= Casts;
    end
    else if (K = lkStack) and AStack and MatchStr(Member, STACK_ITEM_MEMBERS) then
      Add(LEGACY_STACK_QUEUE_RULE, 'hint', Format('Items of the non-generic stack or queue are read through a '
        + 'cast (%s). Use TStack<T>, TQueue<T> or their object variants.', [Txt(AArg)]), AReport);
  end;

begin
  Kinds:= TDictionary<string, TOOKind>.Create;
  Lists:= TList<TListCasts>.Create;
  var Decls:= TList<TTSNode>.Create;
  var Calls:= TList<TTSNode>.Create;
  var Bins := TList<TTSNode>.Create;
  try
    for var K: string in ['declField', 'declVar', 'declArg'] do Gather(ARoot, K, Decls);
    for var D: TTSNode in Decls do
    begin
      var N: string:= Low(D.ChildByField('name'));
      if N = '' then Continue;
      var TN: TTSNode:= D.ChildByField('type');
      var Kd: TOOKind:= if TN.IsNull then lkNone else KindOfType(Low(TN));
      var Old: TOOKind;
      if Kinds.TryGetValue(N, Old) and (Old <> Kd) then Kd:= lkNone;
      Kinds.AddOrSetValue(N, Kd);
    end;
    Gather(ARoot, 'exprCall', Calls);
    for var C: TTSNode in Calls do
    begin
      var E: TTSNode:= C.ChildByField('entity');
      if E.NodeType <> 'identifier' then Continue;
      var En: string:= Txt(E);
      if not ((Length(En) > 1) and (En[1] = 'T') and CharInSet(En[2], ['A'..'Z'])) then Continue;
      var Args: TTSNode:= C.ChildByField('args');
      if Args.IsNull or (Args.NamedChildCount <> 1) then Continue;
      Judge(Args.NamedChild(0), C);
    end;
    Gather(ARoot, 'exprBinary', Bins);
    for var B: TTSNode in Bins do
      if B.ChildByField('operator').NodeType = 'kAs' then Judge(B.ChildByField('lhs'), B);
    for var Casts: TListCasts in Lists do
      Add(LEGACY_TLIST_RULE, 'hint', Format('Items of the non-generic list %s are read through a cast. Use '
        + 'TList<T> or TObjectList<T> so the element type is checked by the compiler.', [Txt(Casts.First)])
        + (if Casts.Count > 1 then Format(' %d casts of this list stand in the unit.', [Casts.Count]) else ''), Casts.Place);
  finally
    Bins.Free;
    Calls.Free;
    Decls.Free;
    Lists.Free;
    Kinds.Free;
  end;
end;

function TOOScan.Run(const ARoot: TTSNode; const AWants: TFunc<string, Boolean>): TArray<TLintFinding>;
begin
  var Classes:= TList<TTSNode>.Create;
  try
    Gather(ARoot, 'declClass', Classes);
    if AWants(EQUALS_HASH_RULE) then CheckEqualsHash(Classes);
    if AWants(DUP_GUID_RULE) then CheckDupGuid(ARoot);
    if AWants(DLL_EXPORT_RULE) then CheckDllExport(ARoot);
    if AWants(MONEY_FLOAT_RULE) then CheckMoney(ARoot);
    if AWants(DEFAULT_PARAM_RULE) then CheckDefaultParam(ARoot);
    if AWants(UNNEEDED_FORWARD_RULE) then CheckForward(ARoot);
    if AWants(TRIVIAL_ACCESSOR_RULE) then CheckTrivialAccessor(ARoot, Classes);
    if AWants(EVENT_CALL_RULE) then CheckEventCall(ARoot, Classes);
    if AWants(LEGACY_TLIST_RULE) or AWants(LEGACY_STACK_QUEUE_RULE) then
      CheckLegacy(ARoot, AWants(LEGACY_TLIST_RULE), AWants(LEGACY_STACK_QUEUE_RULE));
  finally
    Classes.Free;
  end;
  Result:= FOut.ToArray;
end;

end.
