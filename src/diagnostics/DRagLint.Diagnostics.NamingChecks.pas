unit DRagLint.Diagnostics.NamingChecks;

{ v0.68/v0.69 -- naming-convention rules driven by TNamingConfig.
  Rules implemented here:
    type-name-prefix      : class/interface/pointer type name must carry the
                            configured prefix. A pointer may also be called after
                            its target (TPName = ^TName).
    field-name-prefix     : PRIVATE class instance field name must carry the
                            configured prefix. Owner ruling 2026-08-13: F is a
                            backing-field convention, so it is required in
                            private/strict-private sections only.
    param-name-prefix     : routine parameter name must carry the configured
                            prefix.
    method-pascalcase     : routine/method name must match MethodCase.
    const-casing          : constant name must match one of ConstCase. A family
                            of Prefix_Name constants is exempt -- see ConstFamilyPrefix.
    local-var-casing      : local variable name must match LocalCase. 1-char
                            names (i, j, k) are EXEMPT -- see the emit site.
                            lName is accepted in a unit whose locals wear the
                            l prefix as a rule -- see DropHouseLocals.
    local-field-prefix    : local variable wears the field (or param) prefix,
                            so it reads as an object field and is not one.
                            Split out of local-var-casing 2026-08-10.
    unit-name-matches-file: unit name must equal the file base name
                            (case-insensitive).
    reserved-word-casing  : Pascal keyword tokens must be all-lowercase
                            (begin/end/var/...); True/False/nil exempt. }

interface

uses
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Config-driven naming-convention checks (pure AST, no DB required for
  /// prefix rules). The store is optional and is used only for the exception-class
  /// sub-check of type-name-prefix.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas)</para>
  /// <para>Used in units: DRagLint.CLI</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNamingChecker = class
  public
    /// <summary>Runs the configured naming rules against a single .pas file and
    /// returns one TLintFinding per violation.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ANaming">Naming config from TLintConfig.Naming; prefix fields
    /// set to '' disable that prefix rule.</param>
    /// <param name="AStore">Optional symbol store; when non-nil, enables the
    /// exception-ancestry sub-check for type-name-prefix.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore=nil).</param>
    /// <param name="ALibStore">Optional platform LIBRARY index (the second hop of a
    /// split ancestry chain); nil disables the hop. AStore is the project index.</param>
    /// <returns>Array of findings (severity 'info', except the type-name-prefix
    /// index-gap finding, which is 'error'); empty when the file is clean or could
    /// not be parsed.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Thread-safe if the parse cache is thread-safe for the caller's
    /// use pattern; the checker itself has no shared mutable state.
    /// Prefix matching is case-SENSITIVE (so a 'PName' param fails the lowercase
    /// 'p' ParamPrefix and is flagged). field-name-prefix is VISIBILITY-scoped:
    /// the prefix is required in private and strict-private sections only,
    /// because F marks a field that BACKS a property. Public, published,
    /// protected and implicit-first fields are part of the type's surface and
    /// are exempt -- which is also what excuses the IDE's auto-generated DFM
    /// component dump, since that is written into the implicit-first section.
    /// local-var-casing fires only for variables declared inside a defProc body
    /// (not unit-level var sections or class fields).
    /// An l prefix (lName) is accepted in a unit where at least three locals and
    /// three quarters of all of them wear it; another lower-case local still fires.
    /// const-casing is silent on two or more constants of the file that share a
    /// PascalCase prefix (InspStatus_Done, InspStatus_Failed) while const_case
    /// allows PascalCase; a lone Max_Items still fires. type-name-prefix accepts a
    /// pointer named after its target, TPName = ^TName, beside PName.
    /// A param prefix may be set off with an underscore (p_Code). A two-letter
    /// local (FS) is an abbreviation, not prefix plus name. In a type library
    /// import unit the names come from the type library, so no naming-style rule
    /// reports there. A class that already wears the class prefix draws no
    /// index-gap finding unless its unknown ancestor is named like an exception.
    /// unit-name-matches-file fires when the unit name differs from the file
    /// base name (case-insensitive); program/library roots are skipped.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas)</para>
    /// <para>Calls: ChangeFileExt, CharInSet, ClassHeritageText, ClassifyClassOrigin, CollectFieldNames, ConstFamilyPrefix, Copy, Default, Delete, DRagLint.Diagnostics.NamingChecks.ConfusableFindings (+65 more)</para>
    /// <para>Returns: nil; Deduped.ToArray</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.NamingChecks.ConfusableFindings"/>
    /// <seealso cref="DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.Visit"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ANaming: TNamingConfig;
      const AStore: ISymbolStore = nil; AFileId: Int64 = 0;
      const ALibStore: ISymbolStore = nil): TArray<TLintFinding>;
  end;

implementation

uses
  DRagLint.Lint.InReach,  // dl:unit DRagLint.Lint.InReach accepted -- IN_LIBRARY is an argument of the lookups of that unit
  System.RegularExpressions,
  TreeSitter,
  DRagLint.Diagnostics.ParseCache;

const
  LOCAL_CASE_MSG_START = 'Local variable "';
  HOUSE_LOCAL_PREFIX   = 'l';

{ Returns True when AName carries APrefix (matched case-SENSITIVELY) followed
  by an uppercase letter. An empty APrefix always returns False (disables the
  check for that prefix). The prefix match must be exact case so that the
  lowercase ParamPrefix 'p' is not satisfied by a capital-P name: a param named
  'PName' must FAIL HasPrefix(.,'p') and therefore be flagged.
  Examples: HasPrefix('TFoo','T')=True; HasPrefix('Tfoo','T')=False;
  HasPrefix('Things','T')=False; HasPrefix('T','T')=False;
  HasPrefix('pName','p')=True; HasPrefix('PName','p')=False.
  NOTE: used ONLY for the param-name-prefix check and the local-var-casing
  field/param-carry smell (where a strict next-char-uppercase guard is
  intentional). type-name-prefix and field-name-prefix use StartsWithPrefix
  (relaxed -- accepts Tfrm, FfID). }
function HasPrefix(const AName, APrefix: string): Boolean;
var
  PLen: Integer;
begin
  Result:= False;
  PLen:= Length(APrefix);
  if PLen = 0 then Exit;
  if Length(AName) <= PLen then Exit;
  { Case-SENSITIVE prefix comparison (not SameText) -- see remark above. }
  if Copy(AName, 1, PLen) <> APrefix then Exit;
  { char immediately after the prefix must be A..Z (uppercase) to avoid
    matching e.g. 'Things' against prefix 'T'. }
  Result:= CharInSet(AName[PLen + 1], ['A'..'Z']);
end;

{ v161 FP-SCOPE (FP-NOISE request 8): HasPrefix, widened for a parameter whose first
  character after the prefix is a DIGIT -- A32Bit, A16Bit, p1Value. ORM3 names such
  parameters after a bit width or an ordinal, and the digit cannot be a lowercase word
  start, so the name reads as prefix + word exactly as pName does. The prefix match is
  still case-SENSITIVE: P1 stays a violation of prefix 'p'. Used only by param-name-prefix
  for the ACCEPTED prefixes; the field-prefix check keeps HasPrefix.
  Examples: HasPrefixOrDigit('A32Bit','A')=True; HasPrefixOrDigit('p1','p')=True;
  HasPrefixOrDigit('P1','p')=False; HasPrefixOrDigit('Count','A')=False. }
function HasPrefixOrDigit(const AName, APrefix: string): Boolean;
begin
  Result:= HasPrefix(AName, APrefix);
  if (not Result) and (APrefix <> '') and (Length(AName) > Length(APrefix))
     and (Copy(AName, 1, Length(APrefix)) = APrefix) then
    Result:= CharInSet(AName[Length(APrefix) + 1], ['0'..'9']);
end;

{ FPFIX26-1: True when AName is APrefix, one underscore and a name: p_CodeLetter, p_prop. The underscore only sets the
  prefix off, the convention is the same. Case-SENSITIVE like HasPrefix, so P_Code stays a violation of prefix 'p'.
  Used only by param-name-prefix for the ACCEPTED prefixes: f_Total still lacks one.
  Examples: HasUnderscoredPrefix('p_Code','p')=True; HasUnderscoredPrefix('p_','p')=False;
  HasUnderscoredPrefix('P_Code','p')=False. }
function HasUnderscoredPrefix(const AName, APrefix: string): Boolean;
begin
  Result:= (APrefix <> '') and (Length(AName) > Length(APrefix) + 1) and StartsStr(APrefix + '_', AName)
    and CharInSet(AName[Length(APrefix) + 2], ['A'..'Z', 'a'..'z', '0'..'9']);
end;

{ FPFIX26-1: True when ASrc is a type library import unit: the importer names it *_TLB.pas and writes a fixed warning
  above the interface section. Only the text before `interface` is read, so a unit that merely quotes the warning
  further down is not one. }
function IsTypeLibraryImport(const AFile: string; const ASrc: TBytes): Boolean;
const
  HEAD_BYTES = 4096; { the warning is the first comment of the unit }
  HEAD_MARK  = 'generated from data read from a';
  HEAD_MARK2 = 'Type Library. If this type library is explicitly or indirectly';
var
  Head: string ;
  P   : Integer;
begin
  if EndsText('_TLB.pas', AFile) then Exit(True);
  Head:= TEncoding.ANSI.GetString(ASrc, 0, if Length(ASrc) < HEAD_BYTES then Length(ASrc) else HEAD_BYTES);
  P:= Pos(#10'interface', LowerCase(Head));
  if P > 0 then SetLength(Head, P);
  Result:= ContainsText(Head, HEAD_MARK) and ContainsText(Head, HEAD_MARK2);
end;

{ Returns True when AName starts with APrefix (case-SENSITIVE, exact match)
  and has at least one more character after the prefix. Unlike HasPrefix, the
  character after the prefix does NOT need to be uppercase -- so TfrmMain and
  FfID are accepted as carrying their respective prefixes. An empty APrefix
  always returns False (disables the check for that prefix).
  Used for type-name-prefix (class/pointer) and field-name-prefix checks so
  that common form-class and field naming conventions (Tfrm..., FfID...) do
  not produce false positives.
  Examples: StartsWithPrefix('TfrmMain','T')=True;
  StartsWithPrefix('TFoo','T')=True; StartsWithPrefix('T','T')=False;
  StartsWithPrefix('Widget','T')=False. }
function StartsWithPrefix(const AName, APrefix: string): Boolean;
var
  PLen: Integer;
begin
  Result:= False;
  PLen:= Length(APrefix);
  if PLen = 0 then Exit;
  if Length(AName) <= PLen then Exit;
  Result:= Copy(AName, 1, PLen) = APrefix;
end;

{ 2.8 PREC28-B: a pointer type in the lower-case spelling of the prefix (pdsCBRType = ^dsCBRType) carries the prefix:
  Pascal names have no case. The name after the prefix must be there. }
function PointerHasPrefix(const AName, APrefix: string): Boolean;
begin
  Result:= StartsWithPrefix(AName, APrefix) or StartsWithPrefix(UpperCase(AName), UpperCase(APrefix));
end;

{ 2.8 PREC28-B: __TWinControl = class(TWinControl) opens the protected members of its ancestor; the underscores
  keep it apart from the class it opens, the T is there. }
function WithoutUnderscores(const AName: string): string;
begin
  Result:= AName;
  while Result.StartsWith('_') do Delete(Result, 1, 1);
end;

{ True when AName carries the field prefix APrefix and has at least one more
  character after it. An exact-case prefix always matches. A prefix that differs
  only in case (Pascal is case-insensitive: fFLDRID is a legitimate "f" backing
  field of the same convention as FFldRid) must be followed by a non-lowercase
  character, so a plain word that merely starts with the letter (filter, ff_tb)
  is still reported. Used only by field-name-prefix. An empty APrefix returns False.
  Examples: FieldHasPrefix('fFLDRID','F')=True; FieldHasPrefix('FName','F')=True;
  FieldHasPrefix('Name','F')=False; FieldHasPrefix('F','F')=False;
  FieldHasPrefix('filter','F')=False. }
function FieldHasPrefix(const AName, APrefix: string): Boolean;
var
  PLen: Integer;
begin
  Result:= False;
  PLen:= Length(APrefix);
  if PLen = 0 then Exit;
  if Length(AName) <= PLen then Exit;
  if not SameText(Copy(AName, 1, PLen), APrefix) then Exit;
  Result:= (Copy(AName, 1, PLen) = APrefix) or (not CharInSet(AName[PLen + 1], ['a'..'z']));
end;

{ True when AName is a Get/Set accessor whose remainder contains an underscore
  (GetATTR_SYSTID, Set_INIFile): the remainder is a DB column or a type-library
  member name the author cannot rename, so method-pascalcase does not apply.
  The character right after Get/Set must be '_' or non-lowercase, so Setup_Form
  and Getter_x (ordinary methods) are still reported.
  Examples: IsUnderscoreAccessor('GetATTR_SYSTID')=True;
  IsUnderscoreAccessor('Set_INIFile')=True; IsUnderscoreAccessor('do_it')=False;
  IsUnderscoreAccessor('Setup_Form')=False. }
function IsUnderscoreAccessor(const AName: string): Boolean;
const
  ACCESSOR_PREFIX_LEN = 3; { length of 'Get' / 'Set' }
begin
  Result:= (Length(AName) > ACCESSOR_PREFIX_LEN)
    and (StartsText('Get', AName) or StartsText('Set', AName))
    and (Pos('_', AName) > ACCESSOR_PREFIX_LEN)
    and (not CharInSet(AName[ACCESSOR_PREFIX_LEN + 1], ['a'..'z']));
end;
{ The identifier written right after 'class(' in AClassText -- a declClass
  node's text, 'class(EDatabaseError)' -> 'EDatabaseError'; a unit qualifier
  (Data.DB.EDatabaseError) is dropped. '' when the class names no ancestor
  (class; / class end / class abstract). Only the FIRST entry of the list is
  returned (class(TFoo, IBar) -> TFoo). }
function DirectAncestorNameOf(const AClassText: string): string;
var
  S: string ;
  P: Integer;
begin
  Result:= '';
  S:= Trim(AClassText);
  if not StartsText('class', S) then Exit;
  S:= Trim(Copy(S, Length('class') + 1, MaxInt));
  if (S = '') or (S[1] <> '(') then Exit;
  S:= Copy(S, 2, MaxInt);
  P:= 1;
  while (P <= Length(S)) and (CharInSet(S[P], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.'])) do Inc(P);
  Result:= Copy(S, 1, P - 1);
  if Result.Contains('.') then Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

{ 1.65 FP165: the entries of a heritage list with unit qualifiers and generic arguments dropped:
  'TInterfacedObject, IDataSvc<TPair<A, B>>, U.IBar' -> TInterfacedObject, IDataSvc, IBar. }
function SplitHeritage(const AList: string): TArray<string>;
var
  Depth: Integer;
  Start: Integer;
  Names: TList<string>;

  { The entry AList[Start..AEnd-1]: generic arguments and unit qualifier cut. }
  procedure Flush(AEnd: Integer);
  var
    Cur: string;
  begin
    Cur:= Copy(AList, Start, AEnd - Start);
    if Cur.Contains('<') then Cur:= Copy(Cur, 1, Pos('<', Cur) - 1);
    Cur:= Trim(Cur);
    if Cur.Contains('.') then Cur:= Copy(Cur, LastDelimiter('.', Cur) + 1, MaxInt);
    if Cur <> '' then Names.Add(Cur);
    Start:= AEnd + 1;
  end;

begin
  Names:= TList<string>.Create;
  try
    Depth:= 0;
    Start:= 1;
    for var I: Integer:= 1 to Length(AList) do
      if AList[I] = '<' then Inc(Depth)
      else if AList[I] = '>' then Dec(Depth)
      else if (AList[I] = ',') and (Depth = 0) then Flush(I);
    Flush(Length(AList) + 1);
    Result:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

{ 1.65 FP165: the heritage list of a declClass node's text, '' when it names none:
  'class(TInterfacedObject, IFoo) ... end' -> 'TInterfacedObject, IFoo'; `class abstract(TBase)`
  and `class sealed(TBase)` included. }
function ClassHeritageText(const AClassText: string): string;
var
  S    : string ;
  Depth: Integer;
begin
  Result:= '';
  S:= Trim(AClassText);
  if not StartsText('class', S) then Exit;
  S:= Trim(Copy(S, Length('class') + 1, MaxInt));
  if StartsText('abstract', S) then S:= Trim(Copy(S, Length('abstract') + 1, MaxInt))
  else if StartsText('sealed', S) then S:= Trim(Copy(S, Length('sealed') + 1, MaxInt));
  if (S = '') or (S[1] <> '(') then Exit;
  Depth:= 0;
  for var I: Integer:= 1 to Length(S) do
  begin
    if S[I] = '(' then Inc(Depth)
    else if S[I] = ')' then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(Copy(S, 2, I - 2));
    end;
  end;
end;

{ 1.65 FP165: the methods the interfaces named in AHeritage declare, their ancestor interfaces
  included (the project index, then the library; depth-capped against a cyclic index). A class
  method with one of these names implements the interface, so the interface declaration -- not
  the implementor -- chose its parameter names. Empty when neither store is given. }
function InterfaceMethodNames(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const AHeritage: TArray<string>): TArray<string>;
const
  CMaxDepth = 8;
var
  Names: TList<string>;
  Seen : TList<string>;

  { AFrom: the file that writes AName, or IN_LIBRARY }
  procedure Walk(const AName: string; AFrom: Int64; ADepth: Integer);
  begin
    if (ADepth > CMaxDepth) or Seen.Contains(LowerCase(AName)) then Exit;
    Seen.Add(LowerCase(AName));
    for var Store: ISymbolStore in [AStore, ALibStore] do
    begin
      if Store = nil then Continue;
      var Named: TArray<TSymbol>:= Store.FindSymbolsByExactName(AName);
      if Store = AStore then Named:= InReach(AStore, AFrom, Named);
      for var Sym: TSymbol in Named do
      begin
        if Sym.Kind <> skInterface then Continue;
        for var Kid: TSymbol in Store.FindAllChildSymbols(Sym.Id) do
          if (Kid.Kind in [skMethod, skFunction, skProcedure]) and not Names.Contains(LowerCase(Kid.Name)) then
            Names.Add(LowerCase(Kid.Name));
        for var Anc: string in SplitHeritage(Sym.Heritage) do Walk(Anc, if Store = AStore then Sym.FileId else IN_LIBRARY, ADepth + 1);
      end;
    end;
  end;

begin
  Names:= TList<string>.Create;
  Seen := TList<string>.Create;
  try
    for var H: string in AHeritage do Walk(H, AFileId, 0);
    Result:= Names.ToArray;
  finally
    Seen .Free;
    Names.Free;
  end;
end;

type
  { Where a class's ancestry ends: an Exception descendant, a plain class, or
    not decidable from the indexes at hand. }
  TTypeOrigin = (toException, toClass, toUnknown);

{ True when the library index declares AName as a class, interface or record. }
function LibraryKnowsType(const ALibStore: ISymbolStore; const AName: string): Boolean;
var
  Sym: TSymbol;
begin
  Result:= False;
  for Sym in ALibStore.FindSymbolsByExactName(AName) do
    if Sym.Kind in [skClass, skInterface, skRecord] then Exit(True);
end;

{ Classifies a class declaration for type-name-prefix (design: plan
  2026-10-16-type-name-prefix-ancestry sec 4 + rulings R2). AUnknownLeaf is set
  only when the answer is toUnknown BECAUSE a library index was consulted and
  an ancestor is in neither index (the caller then raises the index-gap error);
  otherwise it is ''. Steps:
   1. AExcPrefix = ''                    -> toClass (rule half disabled).
   2. AStore = nil (store-less lint)     -> only the direct ancestor as written
      is certain: none or TObject -> toClass, Exception -> toException, anything
      else -> toUnknown (silent).
   3. AStore has no class/interface/record named ATypeName (stale index: the
      unit was edited after indexing) -> toUnknown (silent, no gap error).
      AStore says descendant of Exception -> toException.
   4. No unresolved ancestor leaves       -> toClass (fully in-project chain).
   5. Any leaf is Exception, or descends it in ALibStore -> toException.
   6. ALibStore = nil                     -> toClass when every leaf is TObject,
      else toUnknown (silent: no index for the hop).
   7. Every leaf is TObject or known to the library as a class/interface/record
      -> toClass.
   8. Otherwise                           -> toUnknown, AUnknownLeaf = first
      leaf the library does not know.
  Why not a name heuristic: EKeyViolation = class(EDatabaseError) was planned
  as TEKeyViolation (ORM3 BASICS.PAS, 2026-10-16); the name says nothing about
  the real ancestry. Full account: docs\INBOX-type-name-prefix-exception-ancestry.md }
function ClassifyByWrittenAncestor(const ADirectAncestorText: string): TTypeOrigin;
var
  Direct: string;
begin
  Direct:= DirectAncestorNameOf(ADirectAncestorText);
  if (Direct = '') or SameText(Direct, 'TObject') then Result:= toClass
  else if SameText(Direct, 'Exception') then Result:= toException
  else Result:= toUnknown;
end;

{ Steps 5-8 of ClassifyClassOrigin over the unresolved leaves of a class. }
function ClassifyLeaves(const ALibStore: ISymbolStore; const ALeaves: TArray<string>;
  out AUnknownLeaf: string): TTypeOrigin;
var
  Leaf: string;
begin
  AUnknownLeaf:= '';
  Result:= toClass;
  for Leaf in ALeaves do
    if SameText(Leaf, 'Exception')
      or ((ALibStore <> nil) and ALibStore.IsDescendantOf(Leaf, 'Exception', 0)) then Exit(toException);
  { TObject is a certain plain-class root, known without any library index. }
  for Leaf in ALeaves do
    if not SameText(Leaf, 'TObject') then
    begin
      if ALibStore = nil then Exit(toUnknown);
      if not LibraryKnowsType(ALibStore, Leaf) then
      begin
        AUnknownLeaf:= Leaf;
        Exit(toUnknown);
      end;
    end;
end;

function ClassifyClassOrigin(const AStore, ALibStore: ISymbolStore; const ATypeName: string;
  AFileId: Int64; const ADirectAncestorText, AExcPrefix: string; out AUnknownLeaf: string): TTypeOrigin;
var
  Leaves: TArray<string>;
begin
  AUnknownLeaf:= '';
  if AExcPrefix = '' then Result:= toClass
  else if AStore = nil then Result:= ClassifyByWrittenAncestor(ADirectAncestorText)
  else if not LibraryKnowsType(AStore, ATypeName) then Result:= toUnknown
  else if AStore.IsDescendantOf(ATypeName, 'Exception', AFileId) then Result:= toException
  else
  begin
    Leaves:= AStore.UnresolvedAncestorNames(ATypeName, AFileId);
    Result:= if Length(Leaves) = 0 then toClass else ClassifyLeaves(ALibStore, Leaves, AUnknownLeaf);
  end;
end;

{ The prefix a class must carry for its origin; '' for toUnknown (no verdict). }
function ExpectedClassPrefix(AOrigin: TTypeOrigin; const ANaming: TNamingConfig): string;
begin
  case AOrigin of
    toException: Result:= ANaming.ExceptionPrefix;
    toClass    : Result:= ANaming.ClassPrefix;
  else           Result:= '';
  end;
end;

{ Returns True when S is a short all-uppercase abbreviation (e.g. GLE, BS, OK,
  FF, ID) that should be exempt from PascalCase / camelCase requirements.
  Criteria: length 1..4, every character is A..Z or 0..9, and at least one
  character is A..Z (rules out pure-digit tokens). No underscores allowed.
  Used to suppress method-pascalcase and local-var-casing false positives on
  common Delphi short-caps names.
  Examples: IsShortAllCaps('GLE')=True; IsShortAllCaps('BS')=True;
  IsShortAllCaps('OK')=True; IsShortAllCaps('FF')=True;
  IsShortAllCaps('ABCDE')=False (>4 chars); IsShortAllCaps('Foo')=False. }
function IsShortAllCaps(const S: string): Boolean;
var
  I      : Integer;
  HasLet : Boolean;
begin
  Result:= False;
  if (S = '') or (Length(S) > 4) then Exit;
  HasLet:= False;
  for I:= 1 to Length(S) do
  begin
    if CharInSet(S[I], ['A'..'Z']) then HasLet:= True
    else if not CharInSet(S[I], ['0'..'9']) then Exit; { lowercase or underscore -> False }
  end;
  Result:= HasLet;
end;

{ Returns True when S looks like PascalCase:
  - first char is A..Z
  - no underscore characters
  - not all-uppercase-and-digits (i.e. not UPPER_SNAKE_CASE).
  An empty string returns False. }
function IsPascalCase(const S: string): Boolean;
var
  I       : Integer;
  HasLower: Boolean;
begin
  Result:= False;
  if S = '' then Exit;
  if not CharInSet(S[1], ['A'..'Z']) then Exit;
  { reject names with underscores }
  for I:= 1 to Length(S) do
    if S[I] = '_' then Exit;
  { require at least one lowercase letter (distinguishes PascalCase from
    UPPER_CASE names like 'OK' or 'ID'); single-letter uppercase names like
    'P' are accepted (short local/counter names). }
  HasLower:= False;
  for I:= 1 to Length(S) do
    if CharInSet(S[I], ['a'..'z']) then begin HasLower:= True;
    Break; end;
  { single-char uppercase identifiers (P, I, J, ...) are PascalCase-compliant }
  Result:= HasLower or (Length(S) = 1);
end;

{ Returns True when S looks like UPPER_SNAKE_CASE:
  - only chars A..Z, 0..9, '_'
  - at least one letter present. }
function IsUpperSnake(const S: string): Boolean;
var
  I      : Integer;
  HasLet : Boolean;
begin
  Result:= False;
  if S = '' then Exit;
  HasLet:= False;
  for I:= 1 to Length(S) do
  begin
    if CharInSet(S[I], ['A'..'Z']) then HasLet:= True
    else if not CharInSet(S[I], ['0'..'9', '_']) then Exit;
  end;
  Result:= HasLet;
end;

{ Returns True when S looks like camelCase:
  - first char is a..z
  - no underscores. }
function IsCamelCase(const S: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if S = '' then Exit;
  if not CharInSet(S[1], ['a'..'z']) then Exit;
  for I:= 1 to Length(S) do
    if S[I] = '_' then Exit;
  Result:= True;
end;

{ Dispatches on ACase to the appropriate casing predicate.
  Supported values: 'PascalCase', 'UPPER_CASE', 'camelCase'.
  Returns True (no finding) for any unknown ACase value. }
function MatchesCase(const S, ACase: string): Boolean;
begin
  if ACase = 'PascalCase' then Result:= IsPascalCase(S)
  else if ACase = 'UPPER_CASE' then Result:= IsUpperSnake(S)
  else if ACase = 'camelCase' then Result:= IsCamelCase(S)
  else Result:= True; { unknown case style: skip }
end;

{ Returns True when S matches ANY of the casing styles in ACases.
  Returns True (no finding) when ACases is empty. }
function MatchesAnyCase(const S: string; const ACases: TArray<string>): Boolean;
var
  C: string;
begin
  Result:= True;
  if Length(ACases) = 0 then Exit;
  for C in ACases do
    if MatchesCase(S, C) then Exit;
  Result:= False;
end;

{ The shared prefix of an enum-style constant name: 'InspStatus' for
  InspStatus_NotStarted, '' when S has another shape. The first segment must be
  PascalCase and every later one start with a capital or a digit, so wm_Exit,
  MAX_items and Max_ are no such names. One name alone proves no convention: the
  caller needs a second constant with the same prefix. }
function ConstFamilyPrefix(const S: string): string;
var
  Parts: TArray<string>;
  I    : Integer;
begin
  Result:= '';
  Parts:= S.Split(['_']);
  if (Length(Parts) <= 1) or not IsPascalCase(Parts[0]) then Exit;
  for I:= 1 to High(Parts) do
    if (Parts[I] = '') or not CharInSet(Parts[I][1], ['A'..'Z', '0'..'9']) then Exit;
  Result:= Parts[0];
end;

{ Returns True when AType is a tree-sitter keyword node kind: 'k' followed by an
  uppercase letter (kBegin, kEnd, kVar, kClass, kAnd, ...). Symbol-operator kinds
  (kEq, kGt, kNeq) also match the pattern but are filtered out by the alphabetic
  text guard in the caller. }
function IsKeywordKind(const AType: string): Boolean;
begin
  Result:= (Length(AType) >= 2) and (AType[1] = 'k')
    and CharInSet(AType[2], ['A'..'Z']);
end;

{ Returns True when every character of S is an ASCII letter (A..Z or a..z) and S
  is non-empty. Used to keep reserved-word-casing on word keywords (and, begin)
  and off symbol-operator keyword nodes (=, <>) whose text is not alphabetic. }
function IsWordAllAlpha(const S: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if S = '' then Exit;
  for I:= 1 to Length(S) do
    if not CharInSet(S[I], ['A'..'Z', 'a'..'z']) then Exit;
  Result:= True;
end;

{ Returns True for keyword tokens that Delphi convention does NOT write in all
  lowercase, so reserved-word-casing must not flag them: True, False, nil.
  Compared case-insensitively against the lowercased token text. }
function IsCaseExemptKeyword(const ALowerText: string): Boolean;
begin
  Result:= (ALowerText = 'true') or (ALowerText = 'false') or (ALowerText = 'nil');
end;

{ Returns True for the property directives Delphi does not reserve (read, write,
  index, default, stored, nodefault, implements, readonly, writeonly, dispid,
  name). FPFIX24-7 P1: they are contextual words, so `Read FX Write FX` is not a
  casing lapse. Reserved words (begin, function) and the calling-convention /
  external directives are NOT listed and still fire. Takes the lowercased text. }
function IsPropertyDirectiveWord(const ALowerText: string): Boolean;
begin
  Result:= MatchText(ALowerText, ['read', 'write', 'index', 'default', 'stored',
    'nodefault', 'implements', 'readonly', 'writeonly', 'dispid', 'name']);
end;

{ Returns True when AName is a conventional loop-counter / coordinate identifier
  (i, j, k, n, x, y) that is exempt from the short-identifier check. Case-
  insensitive. }
function IsLoopCounterName(const AName: string): Boolean;
begin
  Result:= SameText(AName, 'i') or SameText(AName, 'j') or SameText(AName, 'k')  // dl:ok boolean-expression-complexity@3a72 -- REVIEWED 2026-11-21 SLZ-S04: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    or SameText(AName, 'n') or SameText(AName, 'x') or SameText(AName, 'y');
end;

{ Returns True when AName carries one of APrefixes as a Hungarian type prefix:
  it starts with the prefix (case-sensitive) AND the next character is uppercase
  (so 'intCount' = int+Count, 'lpszName' = lpsz+Name, but 'internal' = int+e..
  is NOT flagged). An empty prefix is ignored. }
function HasHungarianPrefix(const AName: string; const APrefixes: TArray<string>): Boolean;
var
  Pfx: string;
  PLen: Integer;
begin
  Result:= False;
  for Pfx in APrefixes do
  begin
    PLen:= Length(Pfx);
    if PLen = 0 then Continue;
    if Length(AName) <= PLen then Continue;
    if Copy(AName, 1, PLen) <> Pfx then Continue;
    if CharInSet(AName[PLen + 1], ['A'..'Z']) then Exit(True);
  end;
end;

const
  EXTERNAL_NAME  = 'externalsym'; { mark of a declaration ConfusableFindings must not ask to rename }
  MIN_CAPS_WORD  = 4; { an all-capitals local of this length is a word, not a prefixed abbreviation }

{ confusable-identifier (owner ask 2026-10-13): two declarations whose names
  are the same once underscores are dropped -- StationType_Operator beside
  StationTypeOperator. Delphi already ignores case, so the underscore is the
  only thing telling them apart, and code that means one silently compiles
  against the other. Also what makes a const-casing rename unsafe, which is why
  that fix asks the index before renaming. One warning per LATER declaration,
  naming the first. Called once per scope: the unit/class level, and each
  routine body for its own local consts and vars (T-06) -- a local is never
  compared with the unit level or with another routine's locals. }
function ConfusableFindings(const AFile: string; const ADecls: TArray<TLintFinding>): TArray<TLintFinding>;
var
  FirstByKey: TDictionary<string, Integer>;
  I, J      : Integer;
  Key       : string;
  F         : TLintFinding;
begin
  Result:= nil;
  FirstByKey:= TDictionary<string, Integer>.Create;
  try
    for I:= 0 to High(ADecls) do
    begin
      Key:= LowerCase(StringReplace(ADecls[I].Message, '_', '', [rfReplaceAll]));
      if Key = '' then Continue;
      if not FirstByKey.TryGetValue(Key, J) then
      begin
        FirstByKey.Add(Key, I);
        Continue;
      end;
      { the SAME identifier twice (a redeclaration, or a class const and a unit
        const of one name) is not this rule's business }
      if SameText(ADecls[I].Message, ADecls[J].Message) then Continue;
      if ADecls[I].RuleId = EXTERNAL_NAME then Continue; { 2.8: the name of a C header constant cannot be changed here }
      F:= ADecls[I];
      F.RuleId  := 'confusable-identifier';
      F.Severity:= 'warning';
      F.FilePath:= AFile;
      F.Message := Format('"%s" differs from "%s" (line %d) only by underscores -- two names ' +
        'this close are easy to confuse, and code meant for one compiles against the other; rename one',
        [ADecls[I].Message, ADecls[J].Message, ADecls[J].StartLine]);
      Result:= Result + [F];
    end;
  finally
    FirstByKey.Free;
  end;
end;
class function TNamingChecker.Check(const AFile: string; const ANaming: TNamingConfig;
  const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  Src       : TBytes             ;
  PF        : TParsedFile        ;
  Findings  : TList<TLintFinding>;
  { Section state for field-name-prefix: True while the walker is inside an
    EXPLICIT visibility section (private/protected/public/published/strict).
    A declField reached while this is False is in the implicit-first section
    (the auto-generated DFM published component dump) and gets the T-typed skip;
    a declField reached while this is True must carry the F prefix regardless
    of type. Saved/restored around each declSection recursion. }
  InExplicitSection: Boolean;
  { Section state for field-name-prefix: True while the walker is inside an
    explicit PRIVATE (or STRICT PRIVATE) section. That is the only place the F
    prefix is required -- see the owner ruling quoted at the declField handler. }
  InPrivateSection: Boolean;
  { Body state for local-var-casing: True while the walker is inside a defProc
    body (implementation block). Saved/restored on defProc entry. Local var
    sections inside a defProc are the ones we check; unit-level var sections
    reached while this is False are skipped. }
  InProcBody: Boolean;
  { Method-case skip flag: True when method-pascalcase should be suppressed
    for declProc nodes in the current scope. Set True when entering a declClass
    body (implicit-first assumption for direct members) and updated by each
    declSection: True for published or implicit-first sections, False for
    private/protected/public sections. Saved/restored around each declSection
    and declClass recursion. Form event handlers (btnOkClick etc.) declared in
    the published or implicit-first section are IDE-generated / DFM-wired and
    must not be renamed, so they are exempt from the PascalCase requirement. }
  CurSectionSkipsMethodCase: Boolean;
  { method-pascalcase FP-DOC.1b: names of the declField members of the class being walked
    (saved/restored around declClass), and the lowercase event-handler names the unit's
    DFM binds (loaded lazily from the index's dfm-prop literals; DfmLoaded guards it). }
  CurClassFields: TArray<string>;
  { param-name-prefix 1.65 FP165: lowercase names of the interface methods the class being walked
    implements (InterfaceMethodNames; saved/restored around declClass). }
  CurClassIntfMethods: TArray<string>;
  DfmHandlers   : TArray<string>;
  DfmLoaded     : Boolean;
  { True while the walker is inside a RECORD type declaration. The "F" backing-
    field convention is a CLASS convention: a record is a data carrier whose
    member names are part of its public shape, and an API-mapped record
    (RM_PROCESS_INFO.dwProcessId, TWMKey.CharCode) has names dictated by the
    external header -- renaming them breaks the mapping. Saved/restored around
    declType recursion. }
  InRecordDecl: Boolean;
  { True when the file is a type-library import (IsTypeLibraryImport): its names
    come from the COM type library and a new import writes them again, so the
    naming-style rules are suppressed for the whole unit (EmitAt). }
  IsTypeLibraryUnit: Boolean;
  { lower-case names of the EXTERNALSYM directives of the file; built at the first question (IsExternalSym) }
  ExternalSyms: THashSet<string>;
  { confusable-identifier: every const and var of the CURRENT scope, as
    (Message = name, StartLine, StartCol, EndCol). The unit/class level is
    compared once the walk is done; a defProc swaps in its own list and compares
    it on exit (T-06); see ConfusableFindings. }
  Decls: TList<TLintFinding>;
  { const-casing: the family prefixes seen so far. The value is the one constant
    that carries the prefix, or '' once a second, different one does. }
  GeneratedUnit: Integer;  { -1 = not asked yet; see IsGeneratedUnit }
  CRoutines: Integer;      { -1 = not asked yet; see DeclaresCRoutines }
  ConstFamilies: TDictionary<string, string>;
  { const-casing: family prefix of a reported constant, by its Findings index. }
  ConstFamilyOf: TDictionary<Integer, string>;
  HouseLocals  : Integer; { locals of the unit that wear the l prefix: lName }
  OtherLocals  : Integer; { its other locals of two letters or more }

  function NodeStr(const N: TTSNode): string;
  var
    S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { True when this routine declaration carries a test-framework attribute, in
    which case method-pascalcase must not fire on it.

    WHY. `Subject_does_the_thing` is not a style lapse in a DUnitX suite -- the
    runner PRINTS the method name, so the underscores are the failure report.
    It is the near-universal xUnit convention, and reported by DataCopy
    (2026-08-31) at 330 findings on one test project: 71% of that project's
    entire report, every one of them wrong. A rule that floods is the defect,
    and 330 `dl:ok` markers would each record something untrue about the code.

    SCOPED BY THE ATTRIBUTE, NOT BY THE PROJECT, which is the whole point. A
    coarser "skip test projects" would also silence genuine casing lapses in
    test HELPERS -- and `PlainHelper` in a fixture should still be checked. The
    attribute is already in the declaration this walker parses, so this needs no
    new information and no config.

    THE GRAMMAR WAS PROBED, NOT ASSUMED (tools\dumpnode), and the first attempt
    was wrong in exactly the way this repo keeps being wrong. The node is
    `rttiAttributes` -- PLURAL, and a single named child of the declProc holding
    EVERY attribute on that declaration:

      declProc #1 at line 8: ChildCount=4 NamedChildCount=3
          child[ 0] rttiAttributes named=True  | [Test]
          child[ 1] kProcedure     named=True  | procedure
          child[ 2] identifier     named=True  | Widget_does_the_thing

      rttiAttributes #3 at line 10: ChildCount=6 NamedChildCount=2
          child[ 1] identifier     named=True  | Test
          child[ 4] exprCall       named=True  | TestCase('a','1,2')

    There is NO node type `attribute` in a parsed unit at all -- `dumpnode
    AttrProbe.pas attribute` reports none -- which also means the parser's
    "Custom attribute [Foo] usage" branch keyed on that name is dead, and no
    `attribute` ref is ever emitted. Filed separately; not this rule's problem.

    TWO CHILD SHAPES, because a parameterised attribute is not an identifier:
    `[Test]` arrives as `identifier`, `[TestCase('a','1,2')]` as `exprCall`
    whose entity is the name. Matching only identifiers would silently miss
    every `[TestCase]`, which is the more common DUnitX form. }
  function HasTestAttribute(const N: TTSNode): Boolean;
  const
    { DUnitX's method-level attributes. TestFixture is a CLASS attribute and is
      deliberately absent: a fixture class still has ordinary helpers, and
      exempting the whole class is the coarse behaviour rejected above. }
    TEST_ATTRS: array[0..7] of string = (
      'Test', 'TestCase', 'TestCaseProvider', 'Setup', 'TearDown',
      'SetupFixture', 'TearDownFixture', 'RepeatTest');
  var
    I, J   : Integer;
    Attrs  : TTSNode;
    Item   : TTSNode;
    Nm     : TTSNode;
    S      : string ;
  begin
    Result:= False;
    if N.IsNull then Exit;
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      Attrs:= N.NamedChild(I);
      if Attrs.IsNull or (Attrs.NodeType <> 'rttiAttributes') then Continue;
      for J:= 0 to Attrs.NamedChildCount - 1 do
      begin
        Item:= Attrs.NamedChild(J);
        if Item.IsNull then Continue;
        if Item.NodeType = 'identifier' then
          S:= Trim(NodeStr(Item))
        else if Item.NodeType = 'exprCall' then
        begin
          Nm:= Item.ChildByField('entity');
          if Nm.IsNull then Continue;
          S:= Trim(NodeStr(Nm));
        end
        else Continue;
        for var K:= Low(TEST_ATTRS) to High(TEST_ATTRS) do
          if SameText(S, TEST_ATTRS[K]) then Exit(True);
      end;
    end;
  end;

  { True when a declType's type expression is a record (optionally packed).
    Grammar-agnostic on purpose: the leading keyword of the type text is the
    one signal that cannot drift with the tree-sitter node naming. }
  function TypeNodeIsRecord(const ATypeNode: TTSNode): Boolean;
  var
    S: string;
  begin
    Result:= False;
    if ATypeNode.IsNull then Exit;
    S:= Trim(NodeStr(ATypeNode));
    if StartsText('packed', S) then S:= Trim(Copy(S, Length('packed') + 1, MaxInt));
    Result:= StartsText('record', S);
  end;

  { 2.7: True when a declType declares an enumeration, `(clRed, clGreen)`. }
  function TypeNodeIsEnum(const ATypeNode: TTSNode): Boolean;
  begin
    if ATypeNode.NodeType = 'declEnum' then Exit(True);
    for var LIndex: Integer:= 0 to ATypeNode.NamedChildCount - 1 do
      if ATypeNode.NamedChild(LIndex).NodeType = 'declEnum' then Exit(True);
    Result:= False;
  end;

  { True for a type name that mirrors an external C/Win32 header --
    ALL-CAPS with underscores (RM_PROCESS_INFO, LOGFONTW). Renaming these
    breaks the correspondence with the API they map, so the T-prefix
    convention does not apply. }
  function IsApiStyleTypeName(const AName: string): Boolean;
  var
    Ch: Char;
  begin
    Result:= AName.Contains('_');
    if not Result then Exit;
    for Ch in AName do
      if CharInSet(Ch, ['a'..'z']) then Exit(False);
  end;

  { 2.8 PREC28-B: the unit was imported from a service description or a type library: it uses the invoke registry of the
    WSDL importer or declares LIBID_ constants. The names are those of the other side. The banner the importer writes is a
    comment, and a comment silences nothing. }
  function IsGeneratedUnit: Boolean;
  begin
    if GeneratedUnit < 0 then
      GeneratedUnit:= Ord(TRegEx.IsMatch(TEncoding.ANSI.GetString(PF.Src),
        '^\s*(uses\s[^;{/]*\b(Soap\.)?InvokeRegistry\b|(const\s+)?LIBID_\w+\s*:\s*TGUID\b)', [roIgnoreCase, roMultiLine]));
    Result:= GeneratedUnit = 1;
  end;

  { Emit one finding pointing at the name identifier node. }
  { const-casing: AName, about to be reported, may belong to a Prefix_Name family. }
  procedure NoteConstFamily(const AName: string);
  var
    Prefix, First: string;
  begin
    if not MatchStr('PascalCase', ANaming.ConstCase) then Exit;
    Prefix:= ConstFamilyPrefix(AName);
    if Prefix = '' then Exit;
    if not ConstFamilies.TryGetValue(Prefix, First) then ConstFamilies.Add(Prefix, AName)
    else if not SameText(First, AName) then ConstFamilies[Prefix]:= '';
    ConstFamilyOf.Add(Findings.Count, Prefix);
  end;

  { Drops the const-casing findings of every prefix that two or more constants share. }
  procedure DropConstFamilies;
  var
    I     : Integer;
    Prefix: string;
  begin
    for I:= Findings.Count - 1 downto 0 do
      if ConstFamilyOf.TryGetValue(I, Prefix) and (ConstFamilies[Prefix] = '') then Findings.Delete(I);
  end;

  { FPHARV27-B: the l prefix is the house style of a unit when at least three locals and three quarters of all of them
    wear it: its lName findings go. One lStray among PascalCase names stays, and so does badName in the house unit. }
  procedure DropHouseLocals;
  const
    MIN_HOUSE_LOCALS = 3;
    OTHERS_PER_HOUSE = 3; { three house names for each other one = three quarters }
  begin
    if (HouseLocals < MIN_HOUSE_LOCALS) or (OtherLocals * OTHERS_PER_HOUSE > HouseLocals) then Exit;
    for var I: Integer:= Findings.Count - 1 downto 0 do
      if SameText(Findings[I].RuleId, 'local-var-casing') and StartsStr(LOCAL_CASE_MSG_START, Findings[I].Message)
        and HasPrefix(Copy(Findings[I].Message, Length(LOCAL_CASE_MSG_START) + 1), HOUSE_LOCAL_PREFIX) then Findings.Delete(I);
  end;

  { 2.8: AName stands in an EXTERNALSYM directive of this file: a C header chose the name. }
  function IsExternalSym(const AName: string): Boolean;
  begin
    if ExternalSyms = nil then
    begin
      ExternalSyms:= THashSet<string>.Create;
      for var M: TMatch in TRegEx.Matches(TEncoding.ANSI.GetString(Src), '\{\$EXTERNALSYM\s+(\w+)', [roIgnoreCase]) do
        ExternalSyms.Add(LowerCase(M.Groups[1].Value));
    end;
    Result:= ExternalSyms.Contains(LowerCase(AName));
  end;

  { 2.8 PREC28-B: the unit declares routines with a C calling convention or imports them. Read without the comments. }
  function DeclaresCRoutines: Boolean;
  begin
    if CRoutines < 0 then
      CRoutines:= Ord(TRegEx.IsMatch(TRegEx.Replace(TEncoding.ANSI.GetString(Src), '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*', ' ', [roSingleLine]),
        ';\s*(cdecl|stdcall|external)\b', [roIgnoreCase]));
    Result:= CRoutines = 1;
  end;

  { 2.8 PREC28-B: the type mirrors one of a C header: EXTERNALSYM says so, the C way to write it does (_SecBuffer,
    tagPOINT, LPWSABUF), or the unit gives it the Delphi name in a second line (TWSAData = WSAData;). }
  function IsHeaderType(const AName: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(AName, '^(_+[A-Za-z]|_*tag[A-Z]|LP[A-Z0-9]{2,}$)') or IsExternalSym(AName)
      or (TRegEx.IsMatch(AName, '^[a-z][a-z0-9]*_[a-z0-9_]+$') and DeclaresCRoutines) { jpeg_source_mgr, dtls1_timeout_st }
      or TRegEx.IsMatch(TEncoding.ANSI.GetString(Src), '\b' + ANaming.ClassPrefix + '\w+\s*=\s*(type\s+)?' + TRegEx.Escape(AName) + '\s*;', [roIgnoreCase]);
  end;

  { Remember a const/var declaration for confusable-identifier. }
  procedure NoteDecl(const ANameNode: TTSNode; const AName: string);
  var
    D: TLintFinding;
  begin
    if AName = '' then Exit;
    D:= Default(TLintFinding);
    D.Message  := AName;
    D.StartLine:= Integer(ANameNode.StartPoint.Row) + 1;
    D.StartCol := TAstParseCache.CharCol(AFile, ANameNode.StartPoint); { 1.52 BK-COLS2: character column }
    D.EndLine  := D.StartLine;
    D.EndCol   := D.StartCol + Length(AName);
    if IsExternalSym(AName) then D.RuleId:= EXTERNAL_NAME;
    Decls.Add(D);
  end;

  procedure EmitAt(const ANameNode: TTSNode; const ARuleId, AMessage: string;
    const ASeverity: string = 'info');
  const
    { the rules that ask for another name; confusable-identifier and unit-name-matches-file still speak }
    RENAME_RULES: array[0..7] of string = ('type-name-prefix', 'field-name-prefix', 'param-name-prefix',
      'method-pascalcase', 'const-casing', 'local-var-casing', 'local-field-prefix', 'hungarian-or-short-identifier');
  var
    P: TTSPoint     ;
    F: TLintFinding ;
  begin
    if IsTypeLibraryUnit and MatchStr(ARuleId, RENAME_RULES) then Exit;
    P:= ANameNode.StartPoint;
    F:= Default(TLintFinding);
    F.RuleId   := ARuleId;
    F.Severity := ASeverity;
    F.Message  := AMessage;
    F.FilePath := AFile;
    F.StartLine:= Integer(P.Row   ) + 1;
    F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
    F.EndLine  := F.StartLine;
    F.EndCol   := F.StartCol + Length(Trim(NodeStr(ANameNode)));
    Findings.Add(F);
  end;

  { Emit a hungarian-or-short-identifier finding for a declaration name when the
    rule is enabled. Short check: shorter than MinIdentifierLen and not a loop
    counter. Hungarian check: carries a configured type prefix. At most one
    finding per name (short takes precedence). }
  procedure EmitShortHungarian(const ANameNode: TTSNode; const AName: string);
  begin
    if not ANaming.ShortIdentifierCheck then Exit;
    if AName = '' then Exit;
    if IsLoopCounterName(AName) then Exit;
    if Length(AName) < ANaming.MinIdentifierLen then
      EmitAt(ANameNode, 'hungarian-or-short-identifier',
        Format('Identifier "%s" is shorter than %d characters',
          [AName, ANaming.MinIdentifierLen]))
    else if HasHungarianPrefix(AName, ANaming.HungarianPrefixes) then
      EmitAt(ANameNode, 'hungarian-or-short-identifier',
        Format('Identifier "%s" uses a Hungarian type prefix', [AName]));
  end;

  { True when AName is on the configured exempt list (whole name, case-insensitive). }
  function IsParamExempt(const AName: string): Boolean;
  begin
    Result:= False;
    for var Ex: string in ANaming.ParamExempt do
      if SameText(AName, Ex) then Exit(True);
  end;

  { v160 FP-NOISE: whether the parameter NAMES of a routine header are not the
    code's to choose, so param-name-prefix stays silent on all of them (the
    short-identifier check still runs). ORM3 1.59 sample: 11 of 30 findings were
    these shapes. AProc is the declProc (or defProc header) node, AArgs its args, ANameNode its name.
    ANotChosen on ParamPrefixCheck carries this verdict for the whole header.
      * `override`  -- the ancestor's declaration names them (AssignTo(Dest));
      * `external`  -- an import mirrors the C header (PrintWindow(hdcBlt));
      * 1.65 FP165: a class method whose name an implemented interface declares -- the interface
        declaration names them and is checked itself (CurClassIntfMethods);
      * an IDE event handler: a published / implicit-first section method with a
        `Sender` parameter -- the event type names Key, Shift, CanClose
        (AInEventSection = CurSectionSkipsMethodCase, as method-pascalcase);
      * a QUALIFIED implementation header (TForm1.Work): the class-body
        declaration is checked, and reporting the same parameter at both lines
        made one defect two findings (1466 of 4407 on ORM3). }
  function ParamNamesNotChosen(const AProc, AArgs, ANameNode: TTSNode;
    AInEventSection: Boolean): Boolean;
  begin
    { A qualified header, or (1.65 FP165) a class method implementing an interface method -- the
      interface names them (MatchText of an empty CurClassIntfMethods is False). }
    if (not ANameNode.IsNull) and ((LastDelimiter('.', Trim(NodeStr(ANameNode))) > 0)
      or MatchText(Trim(NodeStr(ANameNode)), CurClassIntfMethods)) then Exit(True);
    { Directives are direct named children or sit under procAttribute (as
      TDeclRun.HasKeyword reads them). }
    for var K: Integer:= 0 to AProc.NamedChildCount - 1 do
    begin
      var C: TTSNode:= AProc.NamedChild(K);
      if MatchStr(C.NodeType, ['kOverride', 'kExternal', 'procExternal']) then Exit(True);
      if C.NodeType = 'procAttribute' then
        for var J: Integer:= 0 to C.NamedChildCount - 1 do
          if MatchStr(C.NamedChild(J).NodeType, ['kOverride', 'kExternal', 'procExternal']) then Exit(True);
    end;
    Result:= False;
    if (not AInEventSection) or AArgs.IsNull then Exit;
    for var K: Integer:= 0 to AArgs.NamedChildCount - 1 do
    begin
      var Arg: TTSNode:= AArgs.NamedChild(K);
      for var J: Integer:= 0 to Arg.NamedChildCount - 1 do
        if (Arg.NamedChild(J).NodeType = 'identifier') and SameText(Trim(NodeStr(Arg.NamedChild(J))), 'Sender') then
          Exit(True);
    end;
  end;

  { Names of every declField of AClass (any depth: declSection children). }
  procedure CollectFieldNames(const AClass: TTSNode; var AAcc: TArray<string>);
  begin
    for var K: Integer:= 0 to AClass.NamedChildCount - 1 do
    begin
      var C: TTSNode:= AClass.NamedChild(K);
      if C.NodeType = 'declField' then
      begin
        var FN: TTSNode:= C.ChildByField('name');
        if not FN.IsNull then AAcc:= AAcc + [Trim(NodeStr(FN))];
      end
      else if C.NodeType = 'declSection' then CollectFieldNames(C, AAcc);
    end;
  end;

  { True when the unit's own DFM binds AName as an event handler (an index
    dfm-prop literal `OnXxx = AName` of the sibling .dfm). False without an index.
    REVFIX-162A S5: the sibling .dfm is found by ONE indexed path lookup
    (FindFileIdByPath, case-insensitive), not by walking every file of the
    index -- that was O(units x files) store reads in lint-all. }
  function IsDfmBoundHandler(const AName: string): Boolean;

    { v163 FP-TAIL163: an event property is On<X>, After<X> or Before<X> with an
      upper-case X (OnClick, AfterScroll, BeforePost -- the TDataSet events carry no
      On prefix). FP-DOC.1b read only On* rows, so a handler bound only by
      AfterScroll was still reported. `Afterward` is not an event property. }
    function IsEventPropName(const AProp: string): Boolean;
    const
      CEventPrefixes: array[0..2] of string = ('On', 'After', 'Before');
    begin
      Result:= False;
      for var Pfx: string in CEventPrefixes do
        if StartsStr(Pfx, AProp) and (Length(AProp) > Length(Pfx))
          and CharInSet(AProp[Length(Pfx) + 1], ['A'..'Z']) then
          Exit(True);
    end;

  begin
    if not DfmLoaded then
    begin
      DfmLoaded:= True;
      if AStore <> nil then
      begin
        var Fid: Int64:= AStore.FindFileIdByPath(ChangeFileExt(ExpandFileName(AFile), '.dfm'));
        if Fid > 0 then
          for var Lit: TStringLiteral in AStore.GetLiteralsByKind(Fid, 'dfm-prop') do
          begin
            var Prop: string:= Lit.OwnerName;
            var P: Integer:= LastDelimiter('.', Prop);
            if P > 0 then Prop:= Copy(Prop, P + 1, MaxInt);
            if IsEventPropName(Prop) and (Trim(Lit.Text) <> '') and (not SameText(Trim(Lit.Text), 'nil')) then
              DfmHandlers:= DfmHandlers + [Trim(Lit.Text)];
          end;
      end;
    end;
    Result:= MatchText(AName, DfmHandlers);
  end;

  { method-pascalcase FP-DOC.1b (1.62): an IDE-generated component event handler
    is named by the IDE after the component field and the event
    (btnPrintFormClick, edtNameChange) and cannot be renamed without breaking
    the DFM wiring -- but one the author declared in a non-published section
    (so the section exemption does not apply) still looks like a method.
    A CLASS method is exempt only when (a) the unit's DFM binds it as an event
    handler (index dfm-prop facts), or (b) it starts with lowercase, its first
    parameter is `Sender: TObject` (case-insensitive: the IDE has emitted both
    Sender and sender) AND its name begins with the name of a field declared in
    the same class (the component, plus a non-empty event suffix). Everything
    else (doThing(Sender: TObject), setPAR1(val: Integer)) is reported. }
  function IsComponentEventHandler(const AName: string; const AArgs: TTSNode): Boolean;
  begin
    Result:= False;
    if AName = '' then Exit;
    if IsDfmBoundHandler(AName) then Exit(True);
    if (not CharInSet(AName[1], ['a'..'z'])) or AArgs.IsNull
      or (AArgs.NamedChildCount = 0) then Exit;
    var Arg: TTSNode:= AArgs.NamedChild(0);
    var TypeNode: TTSNode:= Arg.ChildByField('type');
    var HasSender: Boolean:= False;
    if (Arg.NodeType = 'declArg') and (not TypeNode.IsNull) and SameText(Trim(NodeStr(TypeNode)), 'TObject') then
      for var J: Integer:= 0 to Arg.NamedChildCount - 1 do
        if (Arg.NamedChild(J).NodeType = 'identifier')
          and SameText(Trim(NodeStr(Arg.NamedChild(J))), 'Sender') then
          HasSender:= True;
    if HasSender then
      for var Fld: string in CurClassFields do
        if (Fld <> '') and (Length(AName) > Length(Fld)) and StartsText(Fld, AName) then Result:= True;
  end;
  { method-pascalcase: a name the author cannot choose -- a Get/Set accessor named after
    a DB column or type-library member (IsUnderscoreAccessor) or, for a CLASS method
    only (AClassMethod), an IDE component event handler (IsComponentEventHandler). A
    standalone routine is never an IDE handler. }
  function IsUnrenamableMethodName(const AName: string; const AArgs: TTSNode;
    AClassMethod: Boolean): Boolean;
  begin
    Result:= IsUnderscoreAccessor(AName) or (AClassMethod and IsComponentEventHandler(AName, AArgs))
      or SameText(AName, '_AddRef') or SameText(AName, '_Release');
  end;
  { method-pascalcase FPFIX24-7 P2: True when the routine declaration carries an
    `external` directive (a C / DLL import: cdecl external 'x.dll'). Its name is
    dictated by the exporting library and cannot be renamed. Matches the whole word in the
    text of the node given (a declProc, or a defProc header). }
  function HasExternalDirective(const AProc: TTSNode): Boolean;
  var
    Txt: string;
    P: Integer;
  begin
    Result:= False;
    Txt:= LowerCase(NodeStr(AProc));
    P:= Pos('external', Txt);
    while P > 0 do
    begin
      if ((P = 1) or (not CharInSet(Txt[P - 1], ['a'..'z', '0'..'9', '_'])))
        and ((P + 8 > Length(Txt)) or (not CharInSet(Txt[P + 8], ['a'..'z', '0'..'9', '_']))) then
        Exit(True);
      P:= PosEx('external', Txt, P + 1);
    end;
  end;
  { param-name-prefix (owner ruling Q7, 1.52.2). A parameter passes when it
    carries ONE of the accepted prefixes (ANaming.ParamPrefixes, default p and
    A; HasPrefix, so the next character must be uppercase, or the prefix set off
    with an underscore: p_Code, HasUnderscoredPrefix), or -- while
    ANaming.ParamHungarian is 'allowed' (the default) -- a typed Hungarian
    prefix from ANaming.HungarianPrefixes (strName, bDone). A parameter
    wearing the FIELD prefix (FName) is ALWAYS reported, even when F is on
    the accepted list: it reads as an object field and is not one. An empty
    accepted list disables the rule. `Sender` is exempt: the VCL/FMX event
    signature (TNotifyEvent and kin) names it, every IDE-generated handler
    carries it, and pSender would be noise on every form. A single-letter
    name (N, S, B, ...) is exempt too (owner ruling card C, 2026-11-20): it is
    a deliberate throwaway, and pN reads worse than N. The names in
    ANaming.ParamExempt (default Value, Source, Owner; owner ruling
    2026-11-23, whole name, case-insensitive) are exempt as well; an empty list
    exempts nothing. }
  procedure ParamPrefixCheck(const ANameNode: TTSNode; const AName: string; ANotChosen: Boolean);
  begin
    if ANotChosen or (Length(ANaming.ParamPrefixes) = 0) then Exit;
    if SameText(AName, 'Sender') or (Length(AName) = 1) or IsParamExempt(AName) then Exit;
    if (ANaming.FieldPrefix <> '') and HasPrefix(AName, ANaming.FieldPrefix) then
    begin
      EmitAt(ANameNode, 'param-name-prefix',
        Format('Parameter "%s" wears the field prefix "%s"; use one of: %s',
          [AName, ANaming.FieldPrefix, string.Join(', ', ANaming.ParamPrefixes)]));
      Exit;
    end;
    for var Pfx: string in ANaming.ParamPrefixes do
      if HasPrefixOrDigit(AName, Pfx) or HasUnderscoredPrefix(AName, Pfx) then Exit;
    if SameText(ANaming.ParamHungarian, 'allowed')
      and HasHungarianPrefix(AName, ANaming.HungarianPrefixes) then Exit;
    EmitAt(ANameNode, 'param-name-prefix',
      Format('Parameter "%s" should start with one of the prefixes: %s',
        [AName, string.Join(', ', ANaming.ParamPrefixes)]));
  end;

  { True when ATypeNode (the `type:` field child of a declType) is a pointer
    type declaration: a `declType` whose type child is a `typeref` prefixed
    with '^' (the tree-sitter grammar represents `^T` as a `typeptr` or similar).
    In practice the grammar wraps the caret as a `kCaret` or `typePointer` node;
    we check the raw text for a leading '^'. }
  function TypeNodeIsPointer(const ATypeNode: TTSNode): Boolean;
  var
    Raw: string;
  begin
    Result:= False;
    if ATypeNode.IsNull then Exit;
    Raw:= Trim(NodeStr(ATypeNode));
    Result:= (Raw <> '') and (Raw[1] = '^');
  end;

  { True for a pointer named after its target: TPAdvizor = ^TAdvizor puts the
    pointer prefix behind the T that every type carries. }
  function IsPointerNamedAfterTarget(const AName: string; const ATypeNode: TTSNode): Boolean;
  var
    Target: string;
  begin
    Target:= Trim(Trim(NodeStr(ATypeNode)).Substring(1));
    Result:= (ANaming.ClassPrefix <> '') and StartsStr(ANaming.ClassPrefix, Target)
      and (AName = ANaming.ClassPrefix + ANaming.PointerPrefix + Target.Substring(Length(ANaming.ClassPrefix)));
  end;

  { True when ASection (a declSection) carries an explicit visibility keyword.
    Mirrors the keyword check in DRagLint.Parser.Delphi13.VisibilityOfSection
    (replicated here because that function is implementation-only). A section
    with no kPrivate/kProtected/kPublic/kPublished/kStrict named child is the
    implicit-first section (its members are auto-generated published fields). }
  function SectionIsExplicit(const ASection: TTSNode): Boolean;
  var
    K : Integer;
    Ch: TTSNode;
    NT: string ;
  begin
    Result:= False;
    for K:= 0 to ASection.NamedChildCount - 1 do
    begin
      Ch:= ASection.NamedChild(K);
      NT:= Ch.NodeType;
      if (NT = 'kPrivate') or (NT = 'kProtected') or (NT = 'kPublic')
        or (NT = 'kPublished') or (NT = 'kStrict') then
      begin
        Result:= True;
        Exit;
      end;
    end;
  end;

  { True when ASection (a declSection) has the explicit 'published' keyword.
    Used together with SectionIsExplicit to determine whether a section is
    the published visibility section (as opposed to private/protected/public).
    Form event-handler declarations live in published sections and are IDE-
    generated / DFM-wired -- skipped for method-pascalcase. }
  { True when ASection (a declSection) is a PRIVATE section. `strict private`
    carries both kStrict and kPrivate, so testing kPrivate alone covers both --
    and correctly does NOT match `strict protected`, which carries kProtected. }
  function SectionIsPrivate(const ASection: TTSNode): Boolean;
  var
    K: Integer;
  begin
    Result:= False;
    for K:= 0 to ASection.NamedChildCount - 1 do
      if ASection.NamedChild(K).NodeType = 'kPrivate' then Exit(True);
  end;

  function SectionIsPublished(const ASection: TTSNode): Boolean;
  var
    K : Integer;
    Ch: TTSNode;
  begin
    Result:= False;
    for K:= 0 to ASection.NamedChildCount - 1 do
    begin
      Ch:= ASection.NamedChild(K);
      if Ch.NodeType = 'kPublished' then begin Result:= True;
      Exit; end;
    end;
  end;

  { Find the first named child of AParent whose NodeType = AType. }
  function FindChildOfType(const AParent: TTSNode; const AType: string): TTSNode;
  var
    K: Integer;
  begin
    Result:= Default(TTSNode);
    for K:= 0 to AParent.NamedChildCount - 1 do
      if AParent.NamedChild(K).NodeType = AType then
        Exit(AParent.NamedChild(K));
  end;

  { Walk the entire AST once; emit findings for each rule whose prefix is set. }
  procedure Visit(const N: TTSNode);  // dl:ok method-too-long@330e, deep-nesting@e3cc, too-many-exit-points@7d6d, cyclomatic-complexity@a6ad, cognitive-complexity@180d -- REVIEWED 2026-11-21 SLZ-S04: measured 311 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); REVIEWED 2026-11-29 FP-NOISE: 504 lines (+2 for the param-name-prefix verdict); SLZ-S04 deferral stands -- design-level, restructuring risks the checker behaviour ; REVIEWED 2026-12-01 FP-DOC.1b: +4 lines (class-field capture at declClass), same deferral; REVIEWED 2026-12-02 FP165: +5 lines (interface-method capture at declClass for param-name-prefix), same deferral; REVIEWED 2026-12-15 v169 INT-ROLL7: only a DECIDE-167 comment was added; deferral stands; REVIEWED 2026-12-20 v171: +5 lines (const family note, pointer named after its target), same deferral
  var
    I        : Integer;
    NameNode : TTSNode;
    TypeNode : TTSNode;
    HdrNode  : TTSNode;
    ArgsNode : TTSNode;
    ArgNode  : TTSNode;
    NameId   : TTSNode;
    TypeStart: Integer;
    TypeName : string ;
    ArgName  : string ;
    J        : Integer;
    Origin     : TTypeOrigin;
    UnknownLeaf: string     ;
    VarTypeStart: Integer;
    VarNameId: TTSNode;
  begin
    if N.IsNull then Exit;

    { reserved-word-casing: a keyword (kXxx) token whose source text is not
      all-lowercase, when KeywordCase='lowercase'. Excludes symbol-operator
      keyword kinds (non-alphabetic text) and the convention-exempt literals
      True/False/nil. Does NOT Exit -- the walk continues so other rules and
      child nodes are still visited (keyword nodes are leaves anyway). }
    if (ANaming.KeywordCase = 'lowercase') and IsKeywordKind(N.NodeType) then
    begin
      var KwText: string:= Trim(NodeStr(N));
      if (KwText <> '') and IsWordAllAlpha(KwText)
        and (not IsCaseExemptKeyword(LowerCase(KwText)))
        and (not IsPropertyDirectiveWord(LowerCase(KwText)))
        and (KwText <> LowerCase(KwText)) then
        EmitAt(N, 'reserved-word-casing',
          Format('Reserved word "%s" should be written in lowercase', [KwText]));
    end;

    { unit-name-matches-file: check the unit declaration name vs the file base.
      Only 'unit' roots are checked; 'program' and 'library' are skipped.
      The moduleName named child holds the full unit name (e.g. Foo.Bar). We
      compare case-insensitively against ChangeFileExt(ExtractFileName(AFile),''). }
    if N.NodeType = 'unit' then
    begin
      var ModNode: TTSNode:= FindChildOfType(N, 'moduleName');
      if not ModNode.IsNull then
      begin
        { A moduleName node spans the WHOLE dotted name, so its source text
          carries whatever the author wrote BETWEEN the tokens, and Trim removes
          only the ENDS -- `unit Alpha  .Config;` used to reach SameText below as
          'Alpha  .Config' and fire this rule against a file correctly named
          Alpha.Config.pas. Strip every whitespace byte, which for this node is
          exactly re-joining the tokens (the grammar is `ident ('.' ident)*`, so
          nothing legal in it sorts below #32). `<= ' '` and not a four-way match
          on #32/#9/#13/#10: #11 and #12 are Pascal whitespace too and neither
          renders. Canonical definition is
          DRagLint.Parser.Delphi13.StripModuleNameWhitespace, which is what writes
          unit_uses.unit_name and the skUnit symbol name; replicated here rather
          than exported because that unit's helpers are implementation-only and
          this file already replicates VisibilityOfSection for the same reason
          (see the note above). Latent today -- 0 of 7098 kind='unit' symbols
          across Delphi-RAG-lint / ORM3 / library-Win64 / M2022 carry embedded
          whitespace, because we align `uses` clauses and not `unit` lines.
          TWO VALUES ON PURPOSE: UnitNameRaw is what the author wrote and is what
          the MESSAGE quotes -- a diagnostic echoing the real source text is
          defensible, and on a genuine mismatch the padding is worth seeing.
          UnitName is the stripped form and is the only one COMPARED (and the only
          one emptiness-tested, so an all-whitespace name cannot fire). }
        var UnitNameRaw: string:= NodeStr(ModNode);
        var UnitName   : string:= UnitNameRaw;
        for var Wi: Integer:= Length(UnitName) downto 1 do
          if UnitName[Wi] <= ' ' then Delete(UnitName, Wi, 1);
        var FileBase: string:= ChangeFileExt(ExtractFileName(StringReplace(AFile, '/', PathDelim, [rfReplaceAll])), '');
        { Skip the synthetic live-diagnostics buffer: the IDE plugin snapshots an
          unsaved editor buffer to %TEMP%\drag-lint-live-<tickcount>.pas and lints
          THAT, so FileBase is a random temp name that never matches any real unit
          name -- the rule would fire on EVERY unsaved edit of EVERY unit. The
          saved file (e.g. SOFTWID.PAS) is checked normally. See
          DragLint.Plugin.LiveDiagnostics 'drag-lint-live-%d.pas'. }
        if (UnitName <> '') and (not SameText(UnitName, FileBase)) and
           (not StartsText('drag-lint-live-', FileBase)) then
          EmitAt(ModNode, 'unit-name-matches-file',
            Format('Unit name "%s" does not match file name "%s"',
              [UnitNameRaw, FileBase]));
      end;
      { Still recurse so inner declarations are checked by other rules. }
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      Exit;
    end;

    { type-name-prefix: visit declType nodes in interface/implementation sections.
      Grammar note: ChildByField('type') on a declType returns a wrapper node
      (the raw type expression). For classes, declClass is a *named child* of
      that wrapper (not the wrapper itself); for interfaces, the wrapper IS
      declIntf directly. We check both patterns below. }
    if N.NodeType = 'declType' then
    begin
      NameNode:= N.ChildByField('name');
      TypeNode:= N.ChildByField('type');
      if (not NameNode.IsNull) and (not TypeNode.IsNull) then
      begin
        TypeName:= Trim(NodeStr(NameNode));
        if TypeName <> '' then
        begin
          { Locate the inner class/interface node. For classes it is a named
            child of the type wrapper; for interfaces the wrapper IS declIntf. }
          var ClassBodyNode: TTSNode:= Default(TTSNode);
          for I:= 0 to TypeNode.NamedChildCount - 1 do
          begin
            var Ch: TTSNode:= TypeNode.NamedChild(I);
            if Ch.NodeType = 'declClass' then begin ClassBodyNode:= Ch;
            Break; end;
          end;
          if TypeNode.NodeType = 'declClass' then ClassBodyNode:= TypeNode;

          if not ClassBodyNode.IsNull then
          begin
            { Three-valued origin (see ClassifyClassOrigin): exception, plain
              class, or unknown. Unknown never guesses a letter -- with a
              library index it raises the index-gap error, without one it is
              silent. docs\INBOX-type-name-prefix-exception-ancestry.md
              FPFIX26-1: a class that already wears the class prefix has no
              letter to decide, so the gap is not reported on it -- except when
              the unknown ancestor is itself named like an exception
              (TFailure = class(EVendorBase)): there the T is in doubt. }
            Origin:= ClassifyClassOrigin(AStore, ALibStore, TypeName, AFileId,
              NodeStr(ClassBodyNode), ANaming.ExceptionPrefix, UnknownLeaf);
            if (Origin = toUnknown) and (UnknownLeaf <> '') then
            begin
              if (not StartsWithPrefix(TypeName, ANaming.ClassPrefix))
                or HasPrefix(UnknownLeaf, ANaming.ExceptionPrefix) then
                EmitAt(NameNode, 'type-name-prefix', TypePrefixGapMessage(UnknownLeaf, TypeName), 'error');
            end
            else if Origin = toException then
            begin
              if (ANaming.ExceptionPrefix <> '') and (not StartsWithPrefix(TypeName, ANaming.ExceptionPrefix)) then
                EmitAt(NameNode, 'type-name-prefix',
                  TypePrefixFindingMessage('Exception class', TypeName, ExpectedClassPrefix(Origin, ANaming)));
            end
            else if Origin = toClass then
            begin
              { Two exemptions, both cases where the name is NOT ours to choose:
                - an API-mapped record/struct (RM_PROCESS_INFO) mirrors an
                  external header verbatim;
                - an attribute class follows the Delphi '...Attribute' naming
                  contract (declared INICaptionAttribute, written [INICaption]),
                  where a T prefix would be wrong.
                Also report a record AS a record: emitting 'Class "..."' for a
                record type misnames the construct in the message.
                StartsWithPrefix is used (not HasPrefix) so that form-style
                names such as TfrmAssignGroups pass the T-prefix check. }
              if (ANaming.ClassPrefix <> '') and (not StartsWithPrefix(WithoutUnderscores(TypeName), ANaming.ClassPrefix))  // dl:ok boolean-expression-complexity@db45 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
                and (not IsApiStyleTypeName(TypeName))
                and (not EndsText('Attribute', TypeName)) and (not IsGeneratedUnit)
                and (not (TypeNodeIsRecord(TypeNode) and IsHeaderType(TypeName))) { a C header has no classes }
                { 2.8 PREC28-B: IgnoreMemoryLeaks = class(TCustomAttribute) is written [IgnoreMemoryLeaks] }
                and (not TRegEx.IsMatch(NodeStr(ClassBodyNode), '^\s*class\s*(\w+\s*)?\(\s*[\w.]*Attribute\b', [roIgnoreCase])) then
                EmitAt(NameNode, 'type-name-prefix',
                  TypePrefixFindingMessage(IfThen(TypeNodeIsRecord(TypeNode), 'Record', 'Class'),
                    TypeName, ExpectedClassPrefix(Origin, ANaming)));
            end;
          end
          else if TypeNode.NodeType = 'declIntf' then
          begin
            if (ANaming.InterfacePrefix <> '') and (not StartsWithPrefix(TypeName, ANaming.InterfacePrefix)) then
              EmitAt(NameNode, 'type-name-prefix',
                TypePrefixFindingMessage('Interface', TypeName, ANaming.InterfacePrefix));
          end
          else if TypeNodeIsEnum(TypeNode) then
          begin
            if (ANaming.ClassPrefix <> '') and (not StartsWithPrefix(TypeName, ANaming.ClassPrefix)) and (not IsApiStyleTypeName(TypeName)) and (UpperCase(TypeName) <> TypeName) { WSACOMPLETIONTYPE mirrors a C header }  // dl:ok boolean-expression-complexity@0d6e -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
              and (not IsHeaderType(TypeName)) and (not IsGeneratedUnit) then
              EmitAt(NameNode, 'type-name-prefix', TypePrefixFindingMessage('Enumeration', TypeName, ANaming.ClassPrefix));
          end
          else if (TypeNodeIsPointer(TypeNode)) and ((ANaming.PointerPrefix <> '') and (not PointerHasPrefix(TypeName, ANaming.PointerPrefix)))  // dl:ok boolean-expression-complexity@1b8b -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
            and not (IsPointerNamedAfterTarget(TypeName, TypeNode) or IsHeaderType(TypeName) or IsGeneratedUnit) then EmitAt(NameNode, 'type-name-prefix',
                TypePrefixFindingMessage('Pointer type', TypeName, ANaming.PointerPrefix));
        end;
      end;
      { Still recurse for nested type declarations. Carry "inside a record"
        down the subtree so field-name-prefix can exempt record members. }
      var SavedInRecord: Boolean:= InRecordDecl;
      if TypeNodeIsRecord(TypeNode) then InRecordDecl:= True;
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      InRecordDecl:= SavedInRecord;
      Exit;
    end;

    { declClass: entering a class body. Reset section context for the two
      orthogonal tracking flags:
      - InExplicitSection stays False for direct (implicit-first) members and
        is updated per declSection (unchanged semantics for field-name-prefix).
      - CurSectionSkipsMethodCase is set True here so that any declProc
        encountered directly under the class body (without an enclosing
        declSection) is treated as the implicit-first section and is exempt
        from method-pascalcase. Each nested declSection will override it.
      Save/restore both flags around recursion. }
    if N.NodeType = 'declClass' then
    begin
      var SavedSkipMeth   : Boolean:= CurSectionSkipsMethodCase;
      var SavedExplicit   : Boolean:= InExplicitSection;
      var SavedPrivate    : Boolean:= InPrivateSection;
      var SavedFields     : TArray<string>:= CurClassFields;
      var SavedIntfMeths  : TArray<string>:= CurClassIntfMethods;
      CurClassFields:= nil;
      CollectFieldNames(N, CurClassFields);
      CurClassIntfMethods:= nil;
      if (Length(ANaming.ParamPrefixes) > 0) and ((AStore <> nil) or (ALibStore <> nil)) then
        CurClassIntfMethods:= InterfaceMethodNames(AStore, ALibStore, AFileId, SplitHeritage(ClassHeritageText(NodeStr(N))));
      CurSectionSkipsMethodCase := True; { implicit-first until a section is entered }
      InExplicitSection         := False;
      InPrivateSection          := False; { implicit-first members are published, never private }
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      CurSectionSkipsMethodCase := SavedSkipMeth;
      InExplicitSection         := SavedExplicit;
      InPrivateSection          := SavedPrivate;
      CurClassFields            := SavedFields;
      CurClassIntfMethods       := SavedIntfMeths;
      Exit;
    end;

    { declSection: an explicit visibility section sets InExplicitSection=True
      for the duration of its subtree so the field guard below knows the
      enclosed fields are NOT implicit-first members. A keyword-less declSection
      (rare) is treated as implicit (False). Also updates CurSectionSkipsMethodCase:
      True for published or implicit-first sections (exempt from method-pascalcase);
      False for private/protected/public (still checked). Save/restore around
      recursion. }
    if N.NodeType = 'declSection' then
    begin
      var SavedSection : Boolean:= InExplicitSection;
      var SavedSkipMeth: Boolean:= CurSectionSkipsMethodCase;
      var SavedPrivate : Boolean:= InPrivateSection;
      InExplicitSection         := SectionIsExplicit(N);
      InPrivateSection          := SectionIsPrivate(N);
      CurSectionSkipsMethodCase := (not InExplicitSection) or SectionIsPublished(N);
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      InExplicitSection         := SavedSection;
      InPrivateSection          := SavedPrivate;
      CurSectionSkipsMethodCase := SavedSkipMeth;
      Exit;
    end;

    { field-name-prefix: visit declField nodes inside class bodies.

      OWNER RULING (2026-08-13): `F` is a BACKING-FIELD convention. It marks a
      private field that backs a property, so the property and its storage can
      share a name (`FCount` / `Count`). A field that is part of a type's public
      surface -- a public/published data member, a record-like carrier such as
      TGroup's seven public fields -- is not backing anything, and prefixing it
      would put an implementation marker in an API name. So the rule now applies
      in PRIVATE (and strict private) sections only.

      This REPLACES a type-based heuristic that got the question wrong from both
      ends. It asked "is the type T-something?" to detect the IDE's auto-
      generated DFM component dump, and honoured that skip only in the
      implicit-first section. On a hand-written class in an implicit-first
      section, that exempted `Name: TStringList` and `Ready: Boolean` while
      flagging `Count: Integer` and `Caption: string` -- a split with no meaning,
      because the declared TYPE never had any bearing on whether a field backs a
      property. Visibility does, and it is what the convention is actually about.

      The DFM component dump is still exempt, now for the right reason: it is
      written into the implicit-first (published) section, which is not private.
      Nothing type-shaped is needed to reach that conclusion. }
    if N.NodeType = 'declField' then
    begin
      if (ANaming.FieldPrefix <> '') and (not InRecordDecl) and InPrivateSection then
      begin
        NameNode:= N.ChildByField('name');
        if not NameNode.IsNull then
        begin
          TypeName:= Trim(NodeStr(NameNode));
          if (TypeName <> '') and (not FieldHasPrefix(TypeName, ANaming.FieldPrefix)) then
            EmitAt(NameNode, 'field-name-prefix',
              Format('Private field "%s" should start with the "%s" prefix',
                [TypeName, ANaming.FieldPrefix]));
        end;
      end;
      { Recurse into children (the type node may contain nested expressions). }
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      Exit;
    end;

    { method-pascalcase: on declProc nodes check that the routine name matches
      ANaming.MethodCase. Also fires on defProc header names so both the forward
      declaration and implementation bodies are checked (de-dup handles doubles
      from the same name/line). Operator overloads (name starting with 'operator'
      case-insensitively) are skipped.
      param-name-prefix: visit both declProc (forward/interface declarations)
      and defProc (implementations). Each physical header is checked independently.
      NOTE: declProc has 'args' as a direct field; defProc has 'args' nested
      under 'header'. Both patterns are handled below. }
    if N.NodeType = 'declProc' then
    begin
      NameNode:= N.ChildByField('name');
      { method-pascalcase: skip when the section is published or implicit-first
        (DFM event handlers are IDE-generated / DFM-wired and not renamable).
        Also skip short all-caps abbreviations (FF, OK, BS, etc.). }
      if (not NameNode.IsNull) and (ANaming.MethodCase <> '')
        and (not CurSectionSkipsMethodCase) then
      begin
        var MethName: string:= Trim(NodeStr(NameNode));
        { A QUALIFIED name here (TForm1.btnOkClick) is an implementation header,
          not a class-body declaration -- the grammar reaches it through this
          same node type. It arrives with no enclosing declSection, so
          CurSectionSkipsMethodCase is False and the published/implicit-first
          exemption never applied: every DFM event handler
          (drpFromDropFiles, edtBckPropertiesButtonClick -- named by the IDE
          after their component and unrenamable without breaking the DFM
          wiring) was reported at its implementation line. The class-body
          declProc is the authoritative check for these, exactly as the defProc
          branch below already documents. }
        if ((MethName <> '') and (not StartsText('operator', MethName))  // dl:ok boolean-expression-complexity@60ef -- REVIEWED 2026-11-21 SLZ-S04: 7 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          and (LastDelimiter('.', MethName) = 0)) and ((not MatchesCase(MethName, ANaming.MethodCase))
            and (not IsShortAllCaps(MethName))
            and (not IsUnrenamableMethodName(MethName, N.ChildByField('args'), True))
            and (not IsTypeLibraryUnit)
            and (not HasExternalDirective(N))
            and (not HasTestAttribute(N))) then EmitAt(NameNode, 'method-pascalcase',
              Format('Method "%s" should be %s', [MethName, ANaming.MethodCase]));
      end;
      if (Length(ANaming.ParamPrefixes) > 0) or ANaming.ShortIdentifierCheck then
      begin
        ArgsNode:= N.ChildByField('args');
        var SkipPfx: Boolean:= ParamNamesNotChosen(N, ArgsNode, NameNode, CurSectionSkipsMethodCase);
        if not ArgsNode.IsNull then
        begin
          for I:= 0 to ArgsNode.NamedChildCount - 1 do
          begin
            ArgNode:= ArgsNode.NamedChild(I);
            if ArgNode.NodeType <> 'declArg' then Continue;
            TypeNode:= ArgNode.ChildByField('type');
            TypeStart:= MaxInt;
            if not TypeNode.IsNull then TypeStart:= Integer(TypeNode.StartByte);
            for J:= 0 to ArgNode.NamedChildCount - 1 do
            begin
              NameId:= ArgNode.NamedChild(J);
              if NameId.NodeType <> 'identifier' then Continue;
              if Integer(NameId.StartByte) >= TypeStart then Continue;
              ArgName:= Trim(NodeStr(NameId));
              if SameText(ArgName, 'Self') then Continue;
              ParamPrefixCheck(NameId, ArgName, SkipPfx);
              EmitShortHungarian(NameId, ArgName);
            end;
          end;
        end;
      end;
      { Recurse into the body/local sections (may contain nested routines). }
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      Exit;
    end;

    { defProc: the implementation body of a routine. Set InProcBody=True so
      local-var-casing fires for declVar children of this body. Also check the
      header name for method-pascalcase (catches implementation-only routines
      and complements the declProc check; de-dup handles any overlap).
      Also check params for param-name-prefix via the header node. }
    if N.NodeType = 'defProc' then
    begin
      HdrNode:= N.ChildByField('header');
      if not HdrNode.IsNull then
      begin
        { method-pascalcase on the defProc header name.
          For qualified names (TClass.Method) the corresponding declProc in the
          class body is the authoritative check -- the implementation body is
          supplementary for implementation-only (non-forward) unit routines only.
          Qualified defProc names are therefore skipped here: if the class method
          was published or implicit-first the declProc check already suppressed it;
          if it was private/public the declProc check already caught it.
          Skipping qualified names also avoids double-reporting for non-event
          class methods. Un-qualified names (unit-level routines with no forward
          declaration) are still checked. }
        NameNode:= HdrNode.ChildByField('name');
        if (not NameNode.IsNull) and (ANaming.MethodCase <> '') then
        begin
          var MethName: string:= Trim(NodeStr(NameNode));
          var DotPos: Integer:= LastDelimiter('.', MethName);
          { Skip qualified names (class method implementations -- handled by declProc). }
          if DotPos = 0 then
          begin
            var SimpleName: string:= MethName;
            { Skip short all-caps abbreviations (FF, OK, BS, etc.) to avoid FP. }
            if (SimpleName <> '') and (not StartsText('operator', SimpleName)) then
            begin
              { HasTestAttribute here covers an attributed STANDALONE routine.
                Class-method tests never reach this branch -- their names are
                qualified, and DotPos above sends them to declProc, which is the
                authoritative check for them. }
              if (not MatchesCase(SimpleName, ANaming.MethodCase))
                and (not IsShortAllCaps(SimpleName))
                and (not IsUnrenamableMethodName(SimpleName, HdrNode.ChildByField('args'), False))
                and (not IsTypeLibraryUnit)
                and (not HasExternalDirective(HdrNode))
                and (not HasTestAttribute(N)) then
                EmitAt(NameNode, 'method-pascalcase',
                  Format('Method "%s" should be %s', [SimpleName, ANaming.MethodCase]));
            end;
          end;
        end;
        { param-name-prefix on the defProc args }
        if (Length(ANaming.ParamPrefixes) > 0) or ANaming.ShortIdentifierCheck then
        begin
          ArgsNode:= HdrNode.ChildByField('args');
          var SkipPfx: Boolean:= ParamNamesNotChosen(HdrNode, ArgsNode, NameNode, False);  // dl:ok duplicate-code@c512 -- REVIEWED 2026-11-29 FP-NOISE: the declProc / defProc param walks (153 tokens), same SLZ-S04 deferral as the marker it replaces
          if not ArgsNode.IsNull then
          begin
            for I:= 0 to ArgsNode.NamedChildCount - 1 do
            begin
              ArgNode:= ArgsNode.NamedChild(I);
              if ArgNode.NodeType <> 'declArg' then Continue;
              TypeNode:= ArgNode.ChildByField('type');
              TypeStart:= MaxInt;
              if not TypeNode.IsNull then TypeStart:= Integer(TypeNode.StartByte);
              for J:= 0 to ArgNode.NamedChildCount - 1 do
              begin
                NameId:= ArgNode.NamedChild(J);
                if NameId.NodeType <> 'identifier' then Continue;
                if Integer(NameId.StartByte) >= TypeStart then Continue;
                ArgName:= Trim(NodeStr(NameId));
                if SameText(ArgName, 'Self') then Continue;
                ParamPrefixCheck(NameId, ArgName, SkipPfx);
                EmitShortHungarian(NameId, ArgName);
              end;
            end;
          end;
        end;
      end;
      { Enter proc body scope for local-var-casing. confusable-identifier
        compares this routine's own locals with each other only (T-06), so
        they collect into a fresh list; the enclosing one is restored after. }
      var SavedInProcBody: Boolean:= InProcBody;
      var SavedDecls: TList<TLintFinding>:= Decls;
      InProcBody:= True;
      Decls:= TList<TLintFinding>.Create;
      try
        for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
        Findings.AddRange(ConfusableFindings(AFile, Decls.ToArray));
      finally
        Decls.Free;
        Decls:= SavedDecls;
        InProcBody:= SavedInProcBody;
      end;
      Exit;
    end;

    { const-casing: visit declConst nodes (covers unit-level, class, and
      resourcestring consts). Fire when the name does not match any of
      ANaming.ConstCase. Skipped when ConstCase is empty. }
    if N.NodeType = 'declConst' then
    begin
      { confusable-identifier collects every const, whatever const_case says }
      NameNode:= N.ChildByField('name');
      if not NameNode.IsNull then NoteDecl(NameNode, Trim(NodeStr(NameNode)));
      if Length(ANaming.ConstCase) > 0 then
      begin
        NameNode:= N.ChildByField('name');
        if not NameNode.IsNull then
        begin
          var ConstName: string:= Trim(NodeStr(NameNode));
          { the IsTypeLibraryUnit test must be here, not only in EmitAt: NoteConstFamily records the index of the finding }
          if (ConstName <> '') and (not IsTypeLibraryUnit) and (not MatchesAnyCase(ConstName, ANaming.ConstCase)) then
          begin
            NoteConstFamily(ConstName);
            EmitAt(NameNode, 'const-casing',
              Format('Constant "%s" should be %s',
                [ConstName, String.Join(' or ', ANaming.ConstCase)]));
          end;
        end;
      end;
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      Exit;
    end;

    { local-var-casing: visit declVar nodes ONLY when inside a defProc body
      (InProcBody=True). Unit-level var sections and class fields are skipped.
      Fire when the name does not match ANaming.LocalCase, OR when the name
      carries the FieldPrefix or ParamPrefix (a local named like a field/param
      is a naming-convention smell). Skipped when LocalCase=''. }
    if N.NodeType = 'declVar' then
    begin
      for I:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(I).NodeType = 'identifier' then NoteDecl(N.NamedChild(I), Trim(NodeStr(N.NamedChild(I))));
      if InProcBody and ((ANaming.LocalCase <> '') or ANaming.ShortIdentifierCheck) then
      begin
        TypeNode:= N.ChildByField('type');
        VarTypeStart:= MaxInt;
        if not TypeNode.IsNull then VarTypeStart:= Integer(TypeNode.StartByte);
        for I:= 0 to N.NamedChildCount - 1 do
        begin
          VarNameId:= N.NamedChild(I);
          if VarNameId.NodeType <> 'identifier' then Continue;
          if Integer(VarNameId.StartByte) >= VarTypeStart then Continue;
          var VarName: string:= Trim(NodeStr(VarNameId));
          if VarName = '' then Continue;
          { Fire when casing is wrong OR the name carries field/param prefix.
            Short all-caps abbreviations (GLE, BS, MS, etc.) are exempt from
            the casing check -- they are intentional initialisms, not casing
            violations. The field/param prefix-carry check still uses HasPrefix
            (strict: next-char must be uppercase) so that e.g. a local named
            'Form' is NOT flagged as carrying the 'F' prefix -- only 'FCount'
            (F + uppercase next char) would fire the carry check. }
          if ANaming.LocalCase <> '' then
          begin
            { v(2026-08-10, owner ruling): TWO rules, not one message for two
              unrelated complaints.

              This fired once for "wrong casing" OR "wears a field/param
              prefix", which are different defects with different fixes and
              wildly different value. On drag-lint's own source it produced 195
              findings, of which 116 were the single loop counter `i` -- so the
              22 locals genuinely named FName/FIdx/FRoot, which really do read
              as fields and are worth renaming, could never be seen. Merging a
              high-noise check with a high-signal one destroys the signal, and
              neither half could be tuned or suppressed without the other.

              1-CHARACTER NAMES ARE EXEMPT FROM CASING. `i`, `j`, `k` are
              universal loop counters; "rename i to I" is churn with no reader
              benefit, and it was 135 of the 195. The exemption is on LENGTH,
              not on "looks like a counter": `fi` at two characters still
              fires, because there a reader gains something.

              That case is also why the split was necessary rather than
              cosmetic -- the autofix for `fi` proposed `Fi`, which under this
              codebase's own F-is-a-field convention invents a fake field
              prefix. A casing fix that manufactures a prefix violation is
              precisely what happens when one rule owns both concepts. }
            { 2.4 DLAUTOFIX24 (owner ruling O2): a trailing underscore is accepted -- Name_, Text_, ClassName_
              dodge a keyword / member name, and the naming fixer already reads them as conforming. The
              casing is judged on the stem without the trailing underscores. }
            var CaseStem: string:= VarName.TrimRight(['_']);
            var CasingBad: Boolean:= (CaseStem <> '')
              and (not MatchesCase(CaseStem, ANaming.LocalCase))
              and (not IsShortAllCaps(CaseStem))
              and (Length(CaseStem) > 1);
            var HasFieldPfx: Boolean:= (ANaming.FieldPrefix <> '') and HasPrefix(VarName, ANaming.FieldPrefix);
            { DECIDE-167 (owner 2026-12-07): the TField exemption NOISEFIX-167 added here is gone. A local
              variable is hand-written by definition, so FText: TField as a local is checked again; the
              exemption now covers only IDE-generated fields (published section of a form/datamodule,
              <dataset><FIELDNAME>), which are class fields this local-variable walk never visits. }
            var HasParamPfx: Boolean:= (ANaming.ParamPrefix <> '') and HasPrefix(VarName, ANaming.ParamPrefix);
            { FPFIX26-1: two letters in capitals (FS, FF, FN) are an abbreviation, there is no name behind the
              prefix. FID and FName keep the finding: a whole name follows the F. }
            if (Length(VarName) = 2) and IsShortAllCaps(VarName) then HasFieldPfx:= False;
            { 2.8: a word or field name in capitals (FIELDNAME, FTRID) starts with an F, it wears no prefix; and the p of
              pBuff: Pointer / pItem: PItem says pointer, not parameter. }
            if (Length(VarName) >= MIN_CAPS_WORD) and (VarName = UpperCase(VarName)) then HasFieldPfx:= False;
            if HasParamPfx and (not TypeNode.IsNull) and TRegEx.IsMatch(Trim(NodeStr(TypeNode)), '^(\^|P[A-Z]|(?i:pointer)$)') then HasParamPfx:= False;  // dl:ok regex-created-in-loop@7dda -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
            { Prefix first, and the two are mutually exclusive: an F-prefixed
              local is reported ONLY as local-field-prefix, never also as a
              casing violation, so one declaration never draws two findings for
              what a reader will fix with one rename. }
            if HasPrefix(VarName, HOUSE_LOCAL_PREFIX) then Inc(HouseLocals)
            else if Length(CaseStem) > 1 then Inc(OtherLocals);
            if HasFieldPfx or HasParamPfx then
              EmitAt(VarNameId, 'local-field-prefix',
                Format('Local variable "%s" carries the "%s" %s prefix -- that prefix is reserved for %s, so a local wearing it reads as one',
                  [VarName,
                   IfThen(HasFieldPfx, ANaming.FieldPrefix, ANaming.ParamPrefix),  // dl:ok ifthen-both-branches@26f2 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                   IfThen(HasFieldPfx, 'field', 'parameter'),
                   IfThen(HasFieldPfx, 'object fields', 'parameters')]))
            else if CasingBad then
              EmitAt(VarNameId, 'local-var-casing',
                Format(LOCAL_CASE_MSG_START + '%s" should be %s', [VarName, ANaming.LocalCase]));
          end;
          EmitShortHungarian(VarNameId, VarName);
        end;
      end;
      for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
      Exit;
    end;

    { Default: recurse into all named children. }
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure Visit

var
  Seen   : TDictionary<string, Boolean>;
  Raw    : TArray<TLintFinding>        ;
  Deduped: TList<TLintFinding>         ;
  LF     : TLintFinding                ;
  Key    : string                      ;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  Decls   := TList<TLintFinding>.Create;
  ExternalSyms:= nil;
  GeneratedUnit:= -1;
  CRoutines:= -1;
  ConstFamilies:= TDictionary<string, string>.Create;
  ConstFamilyOf:= TDictionary<Integer, string>.Create;
  InExplicitSection         := False; { root and class-body level = implicit-first section }
  InPrivateSection          := False; { ... which is never private, so F is not required there }
  InProcBody                := False; { not inside a routine body at the root level }
  InRecordDecl              := False;
  HouseLocals               := 0;
  OtherLocals               := 0;
  CurSectionSkipsMethodCase := False; { root-level routines are always checked }
  DfmLoaded := False;
  IsTypeLibraryUnit:= IsTypeLibraryImport(AFile, Src);
  try
    Visit(PF.Tree.RootNode);
    DropConstFamilies;
    DropHouseLocals; { after DropConstFamilies, which goes by the index of a finding }
    Raw:= Findings.ToArray + ConfusableFindings(AFile, Decls.ToArray);
  finally
    Findings.Free;
    Decls.Free;
    ConstFamilies.Free;
    ConstFamilyOf.Free;
    ExternalSyms.Free;
  end;
  { De-duplicate by (RuleId, StartLine, StartCol) -- a declProc that is also
    a named child of its defProc can otherwise cause double-emission. }
  Seen:= TDictionary<string, Boolean>.Create;
  Deduped:= TList<TLintFinding>.Create;
  try
    for LF in Raw do
    begin
      Key:= LF.RuleId + ':' + IntToStr(LF.StartLine) + ':' + IntToStr(LF.StartCol);
      if not Seen.ContainsKey(Key) then
      begin
        Seen.Add(Key, True);
        Deduped.Add(LF);
      end;
    end;
    Result:= Deduped.ToArray;
  finally
    Deduped.Free;
    Seen.Free;
  end;
end; // function Check

end.
