unit DLT.T4gs3.FlagVerbMap;

/// <summary>The per-verb flag map of the drag-lint CLI
/// (flag -> TArgs field -> reading routine -> verb) and the verb -> subcommand map, derived from
/// src\cli\DRagLint.CLI.pas and its split units alone.</summary>
/// <remarks>Case rules: names, keys and most matches are case-insensitive; the lists of regex matches and the plain sets are not.
/// Tests: DLT.T4gs3.RunFlagVerbMap. Pure functions over text and the sources on disk; no state.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections;

type
  /// <summary>A set of strings, case-sensitive (HashSet[string]) or case-insensitive (PowerShell hashtable).</summary>
  TT4gStrSet = class
  strict private
    FItems: TDictionary<string, Boolean>;
  public
    /// <summary>Creates an empty set.</summary>
    /// <param name="pIgnoreCase">True = case-insensitive membership (ordinal).</param>
    constructor Create(pIgnoreCase: Boolean = False);  // dl:ok default-parameter@ab34 -- REVIEWED 2026-12-06 DTEST4G: mirrors the optional parameter of the .ps1 function it ports
    /// <summary>Frees the set.</summary>
    destructor Destroy; override;
    /// <summary>Adds one item.</summary>
    /// <param name="pItem">The item.</param>
    /// <returns>True when it was not in the set yet.</returns>
    function Add(const pItem: string): Boolean;
    /// <summary>Adds every item of another set.</summary>
    /// <param name="pOther">The other set; nil adds nothing.</param>
    procedure AddAll(pOther: TT4gStrSet);
    /// <summary>Membership test.</summary>
    /// <param name="pItem">The item.</param>
    /// <returns>True when present.</returns>
    function Contains(const pItem: string): Boolean;
    /// <summary>Removes one item.</summary>
    /// <param name="pItem">The item.</param>
    /// <returns>True when it was present.</returns>
    function Remove(const pItem: string): Boolean;
    /// <summary>Number of items.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>The items, sorted ordinal.</summary>
    /// <returns>A new array.</returns>
    function Sorted: TArray<string>;
  end;

  /// <summary>Name -> string set, case-insensitive keys (a PowerShell hashtable of HashSets); owns the sets.</summary>
  TT4gSetMap = class(TObjectDictionary<string, TT4gStrSet>)
  public
    /// <summary>Creates an empty map that owns its sets.</summary>
    constructor Create;
    /// <summary>The set under pKey, created (case-sensitive) on first use.</summary>
    /// <param name="pKey">The key.</param>
    /// <returns>The set; owned by the map.</returns>
    function Ensure(const pKey: string): TT4gStrSet;
    /// <summary>The keys, sorted ordinal.</summary>
    /// <returns>A new array.</returns>
    function SortedKeys: TArray<string>;
  end;

  /// <summary>Two offset-preserving projections of Pascal text.</summary>
  TT4gProjections = record
    /// <summary>Comments blanked, string literals kept.</summary>
    NoComments: string;
    /// <summary>Comments and string literals blanked.</summary>
    Code: string;
  end;

  /// <summary>The projections with inactive conditional branches blanked.</summary>
  TT4gResolved = record
    /// <summary>Comments blanked, strings kept, dead branches blanked.</summary>
    NoComments: string;
    /// <summary>Comments and strings blanked, dead branches blanked.</summary>
    Code: string;
    /// <summary>Directives that got no ruling, sorted, unique (case-insensitive).</summary>
    Unevaluated: TArray<string>;
  end;

  /// <summary>Flag -> TArgs fields, read off the ParseArgs chain.</summary>
  TT4gFlagFields = class
  public
    /// <summary>Flag -> the TArgs fields its branch assigns.</summary>
    Map: TT4gSetMap;  // dl:ok public-field@7c53 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Flags whose branch assigns no TArgs field, sorted unique.</summary>
    NoField: TArray<string>;  // dl:ok public-field@751b -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>'line N: text' of positional branches no flag claimed.</summary>
    Orphan: TArray<string>;  // dl:ok public-field@9cc7 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Creates the empty map.</summary>
    constructor Create;
    /// <summary>Frees the map.</summary>
    destructor Destroy; override;
  end;

  /// <summary>One top-level routine: the TArgs fields it reads and the routines it hands AArgs to.</summary>
  TT4gRoutine = class
  public
    /// <summary>Fields read (case-sensitive).</summary>
    Reads: TT4gStrSet;  // dl:ok public-field@9966 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Routines called with the whole TArgs record (case-sensitive).</summary>
    Calls: TT4gStrSet;  // dl:ok public-field@6a93 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Creates the two empty sets.</summary>
    constructor Create;
    /// <summary>Frees the sets.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Routine name (case-insensitive) -> TT4gRoutine; owns the values.</summary>
  TT4gRoutines = class(TObjectDictionary<string, TT4gRoutine>)
  public
    /// <summary>Creates an empty map that owns its routines.</summary>
    constructor Create;
  end;

  /// <summary>The whole chain: verb -> the flags that verb consumes (Get-CliVerbFlagMap).</summary>
  TT4gVerbFlagMap = class
  public
    /// <summary>Verb -> its flags (sets, case-sensitive).</summary>
    VerbFlags: TT4gSetMap;  // dl:ok public-field@1d13 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Flag -> TArgs fields.</summary>
    FlagFields: TT4gSetMap;  // dl:ok public-field@e256 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>TArgs field -> flags.</summary>
    FieldFlags: TT4gSetMap;  // dl:ok public-field@fba9 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Routine map of the CLI unit plus its split units.</summary>
    Routines: TT4gRoutines;  // dl:ok public-field@cd63 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Verb -> entry routines of its dispatch arm.</summary>
    Dispatch: TT4gSetMap;  // dl:ok public-field@5fc1 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Cross-verb (pre-dispatch + ResolveConsumerDbs) fields, sorted.</summary>
    GlobalFields: TArray<string>;  // dl:ok public-field@f130 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Flags binding no TArgs field.</summary>
    NoField: TArray<string>;  // dl:ok public-field@751b -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Fields no routine reads.</summary>
    NoReader: TArray<string>;  // dl:ok public-field@3e82 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Positional branches attributed to no flag.</summary>
    Orphan: TArray<string>;  // dl:ok public-field@9cc7 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Verbs whose dispatch target could not be resolved.</summary>
    NoEntry: TArray<string>;  // dl:ok public-field@6b34 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Conditional directives that got no ruling.</summary>
    Unevaluated: TArray<string>;  // dl:ok public-field@6d12 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Creates the empty maps.</summary>
    constructor Create;
    /// <summary>Frees the maps.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Verb -> the subcommands it accepts (Get-CliVerbSubcommandMap).</summary>
  TT4gVerbSubMap = class
  public
    /// <summary>Verb -> its subcommands; verbs with none are absent.</summary>
    VerbSubs: TT4gSetMap;  // dl:ok public-field@fde3 -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Every subcommand literal found, sorted.</summary>
    All: TArray<string>;  // dl:ok public-field@a7fe -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Literals in no verb's closure, sorted.</summary>
    Unbound: TArray<string>;  // dl:ok public-field@3f2b -- REVIEWED 2026-12-06 DTEST4G: result record of a pure port: plain data fields mirror the pscustomobject the .ps1 returned, read-only by convention
    /// <summary>Creates the empty map.</summary>
    constructor Create;
    /// <summary>Frees the map.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Raised where the PowerShell module throws (a moved or renamed anchor).</summary>
  ET4gFlagVerbMap = class(Exception);

  /// <summary>The functions of CliFlagVerbMap.ps1, one class function each.</summary>
  TT4gFlagVerbMap = class  // dl:ok high-response@0e90 -- REVIEWED 2026-12-06 DTEST4G: one class per ported .ps1 module: the response set is the module function count
  public
    /// <summary>ConvertTo-PascalProjections: lex Pascal text into two projections of the SAME length.</summary>
    /// <param name="pText">Pascal source.</param>
    /// <returns>NoComments (comments blanked, strings kept) and Code (both blanked); CR/LF and directives kept.</returns>
    class function Lex(const pText: string): TT4gProjections; static;
    /// <summary>Resolve-PascalConditionals: blank the branches the Win64 compiler would not compile.</summary>
    /// <param name="pNoComments">The lexer's NoComments projection.</param>
    /// <param name="pCode">The lexer's Code projection (directives are located here).</param>
    /// <returns>Both projections with dead regions blanked, plus the unevaluated directives.</returns>
    class function ResolveConditionals(const pNoComments, pCode: string): TT4gResolved; static;
    /// <summary>Get-CliFlagFieldMap over the ParseArgs span.</summary>
    /// <param name="pNoComments">ParseArgs span of the NoComments projection.</param>
    /// <param name="pCode">The same span of the Code projection.</param>
    /// <returns>A new map; the caller frees it.</returns>
    class function FlagFieldMap(const pNoComments, pCode: string): TT4gFlagFields; static;
    /// <summary>Get-ArgsCallees: routines a span hands the whole TArgs record to.</summary>
    /// <param name="pSpan">Lexed code.</param>
    /// <param name="pSelf">Routine to exclude (case-insensitive).</param>
    /// <returns>A new set; the caller frees it.</returns>
    class function ArgsCallees(const pSpan: string; const pSelf: string = ''): TT4gStrSet; static;  // dl:ok default-parameter@9fa4 -- REVIEWED 2026-12-06 DTEST4G: mirrors the optional parameter of the .ps1 function it ports
    /// <summary>Get-RoutineSpanRange: the implementation span of one top-level routine.</summary>
    /// <param name="pCode">Lexed code.</param>
    /// <param name="pName">Routine name (case-insensitive).</param>
    /// <param name="pStart">1-based start of the span.</param>
    /// <param name="pLen">Length of the span.</param>
    /// <returns>True when a header of pName with a body was found.</returns>
    class function RoutineSpan(const pCode, pName: string; out pStart, pLen: Integer): Boolean; static;
    /// <summary>Get-CliRoutineMap: routine -> reads / calls.</summary>
    /// <param name="pCode">Lexed code.</param>
    /// <returns>A new map; the caller frees it.</returns>
    class function RoutineMap(const pCode: string): TT4gRoutines; static;
    /// <summary>Get-CliSplitUnitCode: the resolved Code of src\cli\DRagLint.CLI.*.pas, each prefixed by LF.</summary>
    /// <param name="pCliPath">Path of DRagLint.CLI.pas.</param>
    /// <returns>The joined text.</returns>
    class function SplitUnitCode(const pCliPath: string): string; static;
    /// <summary>The split unit file names in the order SplitUnitCode reads them.</summary>
    /// <param name="pCliPath">Path of DRagLint.CLI.pas.</param>
    /// <returns>File names (no folder).</returns>
    class function SplitUnitNames(const pCliPath: string): TArray<string>; static;
    /// <summary>Remove-RefusalOnlyReads: blank `if .. Args.F .. then begin .. Exit(2); end;` blocks.</summary>
    /// <param name="pSpan">Lexed span.</param>
    /// <param name="pField">TArgs field name.</param>
    /// <returns>The span, same length, refusal-only blocks blanked.</returns>
    class function RemoveRefusalOnlyReads(const pSpan, pField: string): string; static;
    /// <summary>Get-CliVerbFlagMap: the whole chain.</summary>
    /// <param name="pCliPath">Path of DRagLint.CLI.pas.</param>
    /// <returns>A new map; the caller frees it.</returns>
    /// <exception cref="ET4gFlagVerbMap">An anchor the module needs (ParseArgs, the dispatcher, a refusal-only
    /// field, ResolveConsumerDbs) is missing.</exception>
    class function VerbFlagMap(const pCliPath: string): TT4gVerbFlagMap; static;
    /// <summary>Get-CliVerbSubcommandMap: verb -> subcommands.</summary>
    /// <param name="pCliPath">Path of DRagLint.CLI.pas.</param>
    /// <returns>A new map; the caller frees it.</returns>
    /// <exception cref="ET4gFlagVerbMap">The dispatcher implementation is missing.</exception>
    class function VerbSubcommandMap(const pCliPath: string): TT4gVerbSubMap; static;
    /// <summary>Sort-Object -Unique over strings: ordinal sort, case-insensitive de-duplication.</summary>
    /// <param name="pItems">Items.</param>
    /// <returns>A new array.</returns>
    class function SortUniqueCI(const pItems: TArray<string>): TArray<string>; static;
    /// <summary>PowerShell -split "`r?`n".</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The lines (a trailing empty element is kept).</returns>
    class function SplitLines(const pText: string): TArray<string>; static;
    /// <summary>PowerShell -contains (case-insensitive).</summary>
    /// <param name="pList">List.</param>
    /// <param name="pItem">Item.</param>
    /// <returns>True when present.</returns>
    class function HasCI(const pList: array of string; const pItem: string): Boolean; static;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions;

const
  CR = #13;
  LF = #10;
  RESULT_ASSIGN_RX = 'Result\.([A-Za-z_][A-Za-z0-9_]*)(?:\.[A-Za-z_][A-Za-z0-9_]*|\[[^\]]*\])*\s*:=';
  HEADER_RX = '(?m)^(?:procedure|function)\s+([A-Za-z_][A-Za-z0-9_]*)';
  BODY_RX = '(?m)^begin\b';
  ARGS_READ_RX = '(?<![A-Za-z0-9_.])Args\.([A-Za-z_][A-Za-z0-9_]*)';
  AARGS_READ_RX = '\bAArgs\.([A-Za-z_][A-Za-z0-9_]*)';
  ARM_RX = 'Args\.Command\s*=\s*''([a-z0-9-]+)''';
  FLAG_RX = '--[A-Za-z][A-Za-z0-9-]*';
  DIR_OPEN_LEN = 2;   // '{$'
  DIR_CLOSE_LEN = 1;  // '}'
  PASCAL_DEFINED: array[0..3] of string = ('WIN64', 'CPUX64', 'MSWINDOWS', 'WIN32API');
  PASCAL_UNDEFINED: array[0..6] of string = ('WIN32', 'CPUX86', 'LINUX', 'POSIX', 'MACOS', 'ANDROID', 'IOS');
  NOT_A_CALLEE: array[0..21] of string = ('if', 'and', 'or', 'not', 'while', 'until', 'case', 'then', 'do', 'to',
    'downto', 'in', 'is', 'xor', 'div', 'mod', 'Length', 'Assigned', 'SizeOf', 'High', 'Low', 'Ord');
  NOT_A_CALLEE_IO: array[0..1] of string = ('Writeln', 'Write');

{ TT4gStrSet }

constructor TT4gStrSet.Create(pIgnoreCase: Boolean);
begin
  inherited Create;
  FItems:= if pIgnoreCase then TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal) else TDictionary<string, Boolean>.Create;
end;

destructor TT4gStrSet.Destroy;
begin
  FItems.Free;
  inherited;
end;

function TT4gStrSet.Add(const pItem: string): Boolean;
begin
  Result:= not FItems.ContainsKey(pItem);
  if Result then FItems.Add(pItem, True);
end;

procedure TT4gStrSet.AddAll(pOther: TT4gStrSet);
begin
  if pOther = nil then Exit;
  for var S: string in pOther.Sorted do Add(S);
end;

function TT4gStrSet.Contains(const pItem: string): Boolean;
begin
  Result:= FItems.ContainsKey(pItem);
end;

function TT4gStrSet.Remove(const pItem: string): Boolean;
begin
  Result:= FItems.ContainsKey(pItem);
  if Result then FItems.Remove(pItem);
end;

function TT4gStrSet.Count: Integer;
begin
  Result:= FItems.Count;
end;

function TT4gStrSet.Sorted: TArray<string>;
begin
  Result:= FItems.Keys.ToArray;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ TT4gSetMap }

constructor TT4gSetMap.Create;
begin
  inherited Create([doOwnsValues], TIStringComparer.Ordinal);
end;

function TT4gSetMap.Ensure(const pKey: string): TT4gStrSet;
begin
  if not TryGetValue(pKey, Result) then
  begin
    Result:= TT4gStrSet.Create;
    Add(pKey, Result);
  end;
end;

function TT4gSetMap.SortedKeys: TArray<string>;
begin
  Result:= Keys.ToArray;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ TT4gFlagFields }

constructor TT4gFlagFields.Create;
begin
  inherited Create;
  Map:= TT4gSetMap.Create;
end;

destructor TT4gFlagFields.Destroy;
begin
  Map.Free;
  inherited;
end;

{ TT4gRoutine }

constructor TT4gRoutine.Create;
begin
  inherited Create;
  Reads:= TT4gStrSet.Create;
  Calls:= TT4gStrSet.Create;
end;

destructor TT4gRoutine.Destroy;
begin
  Calls.Free;
  Reads.Free;
  inherited;
end;

{ TT4gRoutines }

constructor TT4gRoutines.Create;
begin
  inherited Create([doOwnsValues], TIStringComparer.Ordinal);
end;

{ TT4gVerbFlagMap }

constructor TT4gVerbFlagMap.Create;
begin
  inherited Create;
  VerbFlags:= TT4gSetMap.Create;
  FlagFields:= TT4gSetMap.Create;
  FieldFlags:= TT4gSetMap.Create;
  Routines:= TT4gRoutines.Create;
  Dispatch:= TT4gSetMap.Create;
end;

destructor TT4gVerbFlagMap.Destroy;
begin
  Dispatch.Free;
  Routines.Free;
  FieldFlags.Free;
  FlagFields.Free;
  VerbFlags.Free;
  inherited;
end;

{ TT4gVerbSubMap }

constructor TT4gVerbSubMap.Create;
begin
  inherited Create;
  VerbSubs:= TT4gSetMap.Create;
end;

destructor TT4gVerbSubMap.Destroy;
begin
  VerbSubs.Free;
  inherited;
end;

{ helpers }

function IsCrLf(pCh: Char): Boolean; inline;
begin
  Result:= (pCh = CR) or (pCh = LF);
end;

procedure BlankRange(var pNc, pCd: string; pFrom, pTo: Integer);
begin
  for var K: Integer:= pFrom to pTo do
    if not IsCrLf(pNc[K]) then
    begin
      pNc[K]:= ' ';
      pCd[K]:= ' ';
    end;
end;

{ TT4gFlagVerbMap }

class function TT4gFlagVerbMap.HasCI(const pList: array of string; const pItem: string): Boolean;
begin
  for var S: string in pList do
    if SameText(S, pItem) then Exit(True);
  Result:= False;
end;

class function TT4gFlagVerbMap.SplitLines(const pText: string): TArray<string>;  // dl:ok method-order@648f -- REVIEWED 2026-12-06 DTEST4G: helpers kept beside their PowerShell counterparts in .ps1 order
begin
  Result:= StringReplace(pText, CR + LF, LF, [rfReplaceAll]).Split([LF]);
end;

class function TT4gFlagVerbMap.SortUniqueCI(const pItems: TArray<string>): TArray<string>;
begin
  var Seen: TT4gStrSet:= TT4gStrSet.Create(True);
  try
    var A: TArray<string>:= Copy(pItems);
    TArray.Sort<string>(A, TStringComparer.Ordinal);
    var L: TList<string>:= TList<string>.Create;
    try
      for var S: string in A do
        if Seen.Add(S) then L.Add(S);
      Result:= L.ToArray;
    finally
      L.Free;
    end;
  finally
    Seen.Free;
  end;
end;

class function TT4gFlagVerbMap.Lex(const pText: string): TT4gProjections;
begin
  var N: Integer:= Length(pText);
  var Nc: string:= pText;
  var Cd: string:= pText;
  UniqueString(Nc);
  UniqueString(Cd);
  var I: Integer:= 1;
  while I <= N do
  begin
    var Ch: Char:= pText[I];
    // { ... } : a comment unless it opens a directive
    if Ch = '{' then
    begin
      var IsDir: Boolean:= (I + 1 <= N) and (pText[I + 1] = '$');
      var J: Integer:= Pos('}', pText, I);
      if J = 0 then J:= N;
      if not IsDir then
        for var K: Integer:= I to J do
          if not IsCrLf(pText[K]) then
          begin
            Nc[K]:= ' ';
            Cd[K]:= ' ';
          end;
      I:= J + 1;
      Continue;
    end;
    // (* ... *)
    if (Ch = '(') and (I + 1 <= N) and (pText[I + 1] = '*') then
    begin
      var IsDir: Boolean:= (I + 2 <= N) and (pText[I + 2] = '$');
      var J: Integer:= Pos('*)', pText, I + 2);
      if J = 0 then J:= N - 1;
      J:= J + 1;
      if not IsDir then
        for var K: Integer:= I to J do
          if not IsCrLf(pText[K]) then
          begin
            Nc[K]:= ' ';
            Cd[K]:= ' ';
          end;
      I:= J + 1;
      Continue;
    end;
    // // to end of line
    if (Ch = '/') and (I + 1 <= N) and (pText[I + 1] = '/') then
    begin
      var K: Integer:= I;
      while (K <= N) and not IsCrLf(pText[K]) do
      begin
        Nc[K]:= ' ';
        Cd[K]:= ' ';
        Inc(K);
      end;
      I:= K;
      Continue;
    end;
    // 'string literal': kept in NoComments, blanked in Code
    if Ch = '''' then
    begin
      var J: Integer:= Pos('''', pText, I + 1);
      if J = 0 then J:= N;
      for var K: Integer:= I to J do
        if not IsCrLf(pText[K]) then Cd[K]:= ' ';
      I:= J + 1;
      Continue;
    end;
    Inc(I);
  end;
  Result.NoComments:= Nc;
  Result.Code:= Cd;
end;

type
  TCondFrame = record
    Active: Boolean;
    Decided: Boolean;
  end;

class function TT4gFlagVerbMap.ResolveConditionals(const pNoComments, pCode: string): TT4gResolved;
begin
  var Nc: string:= pNoComments;
  var Cd: string:= pCode;
  UniqueString(Nc);
  UniqueString(Cd);
  var Unev: TList<string>:= TList<string>.Create;
  var Stack: TList<TCondFrame>:= TList<TCondFrame>.Create;
  try
    var Scan: string:= pCode;
    var WordRx: TRegEx:= TRegEx.Create('^\S+\s+(.*)$', [roIgnoreCase]);
    var SpaceRx: TRegEx:= TRegEx.Create('\s+');
    for var M: TMatch in TRegEx.Matches(Scan, '\{\$[^}]*\}') do
    begin
      var Body: string:= Copy(M.Value, DIR_OPEN_LEN + 1, Length(M.Value) - DIR_OPEN_LEN - DIR_CLOSE_LEN).Trim;
      var Parts: TArray<string>:= SpaceRx.Split(Body, 2);
      var W: string:= '';
      if Length(Parts) > 0 then W:= Parts[0].ToUpperInvariant;
      var Rest: string:= '';
      var RM: TMatch:= WordRx.Match(Body);
      if RM.Success then Rest:= RM.Groups[1].Value.Trim;
      var F: TCondFrame;
      if (W = 'IFDEF') or (W = 'IFNDEF') then
      begin
        var Sym: string:= Rest.ToUpperInvariant;
        var Def: Boolean:= HasCI(PASCAL_DEFINED, Sym);
        var Undef: Boolean:= HasCI(PASCAL_UNDEFINED, Sym);
        if Def or Undef then
        begin
          F.Active:= (W = 'IFDEF') = Def;
          F.Decided:= True;
        end
        else
        begin
          F.Active:= True;
          F.Decided:= False;
          Unev.Add(M.Value);
        end;
        Stack.Add(F);
      end
      else if W = 'IF' then
      begin
        F.Active:= True;
        F.Decided:= False;
        Stack.Add(F);
        Unev.Add(M.Value);
      end
      else if W = 'ELSEIF' then
      begin
        if Stack.Count > 0 then
        begin
          F:= Stack.Last;
          F.Active:= True;
          F.Decided:= False;
          Stack[Stack.Count - 1]:= F;
        end;
        Unev.Add(M.Value);
      end
      else if W = 'ELSE' then
      begin
        if Stack.Count > 0 then
        begin
          F:= Stack.Last;
          // An undecided conditional keeps BOTH arms; a decided one flips.
          F.Active:= (not F.Decided) or (not F.Active);
          Stack[Stack.Count - 1]:= F;
        end;
      end
      else if ((W = 'ENDIF') or (W = 'IFEND')) and (Stack.Count > 0) then
        Stack.Delete(Stack.Count - 1);

      var Inactive: Boolean:= False;
      for var Fr: TCondFrame in Stack do
        if not Fr.Active then Inactive:= True;
      BlankRange(Nc, Cd, M.Index, M.Index + M.Length - 1);
      if Inactive then
      begin
        var NextAt: Integer:= Pos('{$', Scan, M.Index + M.Length);
        if NextAt = 0 then NextAt:= Length(Nc) + 1;
        BlankRange(Nc, Cd, M.Index + M.Length, NextAt - 1);
      end;
    end;
    Result.NoComments:= Nc;
    Result.Code:= Cd;
    Result.Unevaluated:= SortUniqueCI(Unev.ToArray);
  finally
    Stack.Free;
    Unev.Free;
  end;
end;

class function TT4gFlagVerbMap.FlagFieldMap(const pNoComments, pCode: string): TT4gFlagFields;
begin
  Result:= TT4gFlagFields.Create;
  try
    var NcLines: TArray<string>:= SplitLines(pNoComments);
    var CdLines: TArray<string>:= SplitLines(pCode);
    var FlagLit: TRegEx:= TRegEx.Create('\bA\s*=\s*''(' + FLAG_RX + ')''');
    var FlagStarts: TRegEx:= TRegEx.Create('A\.StartsWith\(''(' + FLAG_RX + ')''');
    var AssignRx: TRegEx:= TRegEx.Create(RESULT_ASSIGN_RX);
    var AssignRxCI: TRegEx:= TRegEx.Create(RESULT_ASSIGN_RX, [roIgnoreCase]);
    var ElseRx: TRegEx:= TRegEx.Create('^\s*else\b', [roIgnoreCase]);
    var ElseAnyRx: TRegEx:= TRegEx.Create('\belse\b', [roIgnoreCase]);
    var OpenRx: TRegEx:= TRegEx.Create('\b(begin|case|try|record)\b', [roIgnoreCase]);
    var EndRx: TRegEx:= TRegEx.Create('\bend\b', [roIgnoreCase]);

    // Pass 1: which lines OPEN a flag branch, and with which flags.
    var Starts: TDictionary<Integer, TArray<string>>:= TDictionary<Integer, TArray<string>>.Create;
    var Claimed: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
    var NoField: TList<string>:= TList<string>.Create;
    try
      for var I: Integer:= 0 to High(NcLines) do
      begin
        var Flags: TList<string>:= TList<string>.Create;
        try
          for var M: TMatch in FlagLit.Matches(NcLines[I]) do Flags.Add(M.Groups[1].Value);
          for var M: TMatch in FlagStarts.Matches(NcLines[I]) do Flags.Add(M.Groups[1].Value);
          if Flags.Count > 0 then Starts.Add(I, SortUniqueCI(Flags.ToArray));
        finally
          Flags.Free;
        end;
      end;
      var StartIdx: TArray<Integer>:= Starts.Keys.ToArray;
      TArray.Sort<Integer>(StartIdx);
      for var From: Integer in StartIdx do
      begin
        var Fields: TT4gStrSet:= TT4gStrSet.Create;
        try
          var Depth: Integer:= 0;
          var I: Integer:= From;
          while I <= High(CdLines) do
          begin
            if (I > From) and (Depth <= 0) and ElseRx.IsMatch(CdLines[I]) then Break;
            Claimed.AddOrSetValue(I, True);
            for var M: TMatch in AssignRx.Matches(CdLines[I]) do Fields.Add(M.Groups[1].Value);
            Inc(Depth, OpenRx.Matches(CdLines[I]).Count);
            Dec(Depth, EndRx.Matches(CdLines[I]).Count);
            Inc(I);
          end;
          for var Fl: string in Starts[From] do
          begin
            if Fields.Count = 0 then
            begin
              NoField.Add(Fl);
              Continue;
            end;
            Result.Map.Ensure(Fl).AddAll(Fields);
          end;
        finally
          Fields.Free;
        end;
      end;
      var Orphan: TList<string>:= TList<string>.Create;
      try
        for var I: Integer:= 0 to High(CdLines) do
        begin
          if Claimed.ContainsKey(I) then Continue;
          if ElseAnyRx.IsMatch(CdLines[I]) and AssignRxCI.IsMatch(CdLines[I]) then
            Orphan.Add(Format('line %d: %s', [I + 1, CdLines[I].Trim]));
        end;
        Result.Orphan:= Orphan.ToArray;
      finally
        Orphan.Free;
      end;
      Result.NoField:= SortUniqueCI(NoField.ToArray);
    finally
      NoField.Free;
      Claimed.Free;
      Starts.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

class function TT4gFlagVerbMap.ArgsCallees(const pSpan, pSelf: string): TT4gStrSet;
begin
  Result:= TT4gStrSet.Create;
  for var M: TMatch in TRegEx.Matches(pSpan, '(?<![A-Za-z0-9_.])([A-Za-z_][A-Za-z0-9_]*)\s*\(\s*(?:AArgs|Args)\b') do
  begin
    var Callee: string:= M.Groups[1].Value;
    if SameText(Callee, pSelf) then Continue;
    if HasCI(NOT_A_CALLEE, Callee) or HasCI(NOT_A_CALLEE_IO, Callee) then Continue;
    Result.Add(Callee);
  end;
end;

class function TT4gFlagVerbMap.RoutineSpan(const pCode, pName: string; out pStart, pLen: Integer): Boolean;
begin
  var Body: TRegEx:= TRegEx.Create(BODY_RX, [roIgnoreCase]);
  var Headers: TMatchCollection:= TRegEx.Matches(pCode, HEADER_RX);
  for var H: Integer:= 0 to Headers.Count - 1 do
  begin
    if not SameText(Headers[H].Groups[1].Value, pName) then Continue;
    var From: Integer:= Headers[H].Index;
    var UpTo: Integer:= Length(pCode) + 1;
    if H + 1 < Headers.Count then UpTo:= Headers[H + 1].Index;
    if Body.IsMatch(Copy(pCode, From, UpTo - From)) then
    begin
      pStart:= From;
      pLen:= UpTo - From;
      Exit(True);
    end;
  end;
  pStart:= 0;
  pLen:= 0;
  Result:= False;
end;

class function TT4gFlagVerbMap.RoutineMap(const pCode: string): TT4gRoutines;
begin
  Result:= TT4gRoutines.Create;
  try
    var Body: TRegEx:= TRegEx.Create(BODY_RX, [roIgnoreCase]);
    var AArgsRx: TRegEx:= TRegEx.Create(AARGS_READ_RX);
    var ArgsRx: TRegEx:= TRegEx.Create(ARGS_READ_RX);
    var Headers: TMatchCollection:= TRegEx.Matches(pCode, HEADER_RX);
    for var H: Integer:= 0 to Headers.Count - 1 do
    begin
      var Name: string:= Headers[H].Groups[1].Value;
      var From: Integer:= Headers[H].Index;
      var UpTo: Integer:= Length(pCode) + 1;
      if H + 1 < Headers.Count then UpTo:= Headers[H + 1].Index;
      var Span: string:= Copy(pCode, From, UpTo - From);
      if not Body.IsMatch(Span) then Continue;
      var R: TT4gRoutine;
      if not Result.TryGetValue(Name, R) then
      begin
        R:= TT4gRoutine.Create;
        Result.Add(Name, R);
      end;
      for var M: TMatch in AArgsRx.Matches(Span) do R.Reads.Add(M.Groups[1].Value);
      for var M: TMatch in ArgsRx.Matches(Span) do R.Reads.Add(M.Groups[1].Value);
      var Calls: TT4gStrSet:= ArgsCallees(Span, Name);
      try
        R.Calls.AddAll(Calls);
      finally
        Calls.Free;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

class function TT4gFlagVerbMap.SplitUnitNames(const pCliPath: string): TArray<string>;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(ExtractFileDir(pCliPath), 'DRagLint.CLI.*.pas');
  SetLength(Result, Length(Files));
  for var I: Integer:= 0 to High(Files) do Result[I]:= ExtractFileName(Files[I]);
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

class function TT4gFlagVerbMap.SplitUnitCode(const pCliPath: string): string;
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    var Dir: string:= ExtractFileDir(pCliPath);
    for var N: string in SplitUnitNames(pCliPath) do
    begin
      var Lx: TT4gProjections:= Lex(TFile.ReadAllText(TPath.Combine(Dir, N)));
      var R: TT4gResolved:= ResolveConditionals(Lx.NoComments, Lx.Code);
      SB.Append(LF).Append(R.Code);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

class function TT4gFlagVerbMap.RemoveRefusalOnlyReads(const pSpan, pField: string): string;
begin
  var Rx: string:= '(?is)\bif\s+(?:(?!\bthen\b).)*?\bArgs\.' + TRegEx.Escape(pField) +
    '\b(?:(?!\bthen\b).)*?\bthen\s+begin\b(?:(?!\bbegin\b|\bend\b).)*?\bExit\s*\(\s*2\s*\)\s*;\s*end\s*;';
  Result:= pSpan;
  UniqueString(Result);
  for var M: TMatch in TRegEx.Matches(pSpan, Rx) do
    for var K: Integer:= M.Index to M.Index + M.Length - 1 do Result[K]:= ' ';
end;

type
  TClosureKind = (ckFields, ckSubs);

function Closure(const pStart: string; pRoutines: TT4gRoutines; pPerRoutine: TT4gSetMap; pKind: TClosureKind): TT4gStrSet;
begin
  Result:= TT4gStrSet.Create;
  var Seen: TT4gStrSet:= TT4gStrSet.Create;
  var Todo: TStack<string>:= TStack<string>.Create;
  try
    Todo.Push(pStart);
    while Todo.Count > 0 do
    begin
      var R: string:= Todo.Pop;
      if not Seen.Add(R) then Continue;
      if pKind = ckSubs then
      begin
        var Subs: TT4gStrSet;
        if pPerRoutine.TryGetValue(R, Subs) then Result.AddAll(Subs);
      end;
      var Info: TT4gRoutine;
      if not pRoutines.TryGetValue(R, Info) then Continue;
      if pKind = ckFields then Result.AddAll(Info.Reads);
      for var C: string in Info.Calls.Sorted do
        if not Seen.Contains(C) then Todo.Push(C);
    end;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

type
  TDispatcher = record
    Name: string;
    RunBeg: Integer;
    RunEnd: Integer;
  end;

function FindDispatcher(const pCode: string): TDispatcher;
begin
  var Start, Len: Integer;
  Result.Name:= 'RunCommand';
  if not TT4gFlagVerbMap.RoutineSpan(pCode, Result.Name, Start, Len) then
  begin
    Result.Name:= 'Run';
    if not TT4gFlagVerbMap.RoutineSpan(pCode, 'Run', Start, Len) then
      raise ET4gFlagVerbMap.Create('the Run dispatcher implementation was not found in the lexed source');
  end;
  Result.RunBeg:= Start;
  Result.RunEnd:= Start + Len;
end;

function ArmHits(const pNoComments: string; const pD: TDispatcher): TArray<TMatch>;
begin
  var L: TList<TMatch>:= TList<TMatch>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pNoComments, ARM_RX) do
      if (M.Index >= pD.RunBeg) and (M.Index < pD.RunEnd) then L.Add(M);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TT4gFlagVerbMap.VerbFlagMap(const pCliPath: string): TT4gVerbFlagMap;
begin
  Result:= TT4gVerbFlagMap.Create;
  try
    var Lx: TT4gProjections:= Lex(TFile.ReadAllText(pCliPath));
    var Res: TT4gResolved:= ResolveConditionals(Lx.NoComments, Lx.Code);
    Result.Unevaluated:= Res.Unevaluated;

    // --- flag -> field
    var PaStart, PaLen: Integer;
    if not RoutineSpan(Res.Code, 'ParseArgs', PaStart, PaLen) then
      raise ET4gFlagVerbMap.Create('the ParseArgs implementation was not found in the lexed source');
    var FF: TT4gFlagFields:= FlagFieldMap(Copy(Res.NoComments, PaStart, PaLen), Copy(Res.Code, PaStart, PaLen));
    try
      for var Flag: string in FF.Map.SortedKeys do
      begin
        Result.FlagFields.Ensure(Flag).AddAll(FF.Map[Flag]);
        for var Fld: string in FF.Map[Flag].Sorted do Result.FieldFlags.Ensure(Fld).Add(Flag);
      end;
      Result.NoField:= FF.NoField;
      Result.Orphan:= FF.Orphan;
    finally
      FF.Free;
    end;

    // --- routine -> reads / calls
    Result.Routines.Free;
    Result.Routines:= RoutineMap(Res.Code + SplitUnitCode(pCliPath));

    // --- verb -> its dispatch arm
    var D: TDispatcher:= FindDispatcher(Res.Code);
    var Hits: TArray<TMatch>:= ArmHits(Res.NoComments, D);
    var ArmReads: TT4gSetMap:= TT4gSetMap.Create;
    try
      var ArgsRx: TRegEx:= TRegEx.Create(ARGS_READ_RX);
      for var A: Integer:= 0 to High(Hits) do
      begin
        var Verb: string:= Hits[A].Groups[1].Value;
        var From: Integer:= Hits[A].Index;
        var UpTo: Integer:= D.RunEnd;
        if A + 1 <= High(Hits) then UpTo:= Hits[A + 1].Index;
        var Span: string:= Copy(Res.Code, From, UpTo - From);
        var DSet: TT4gStrSet:= Result.Dispatch.Ensure(Verb);
        var RSet: TT4gStrSet:= ArmReads.Ensure(Verb);
        var Calls: TT4gStrSet:= ArgsCallees(Span, D.Name);
        try
          DSet.AddAll(Calls);
        finally
          Calls.Free;
        end;
        for var M: TMatch in ArgsRx.Matches(Span) do RSet.Add(M.Groups[1].Value);
      end;
      var NoEntry: TList<string>:= TList<string>.Create;
      try
        for var V: string in Result.Dispatch.SortedKeys do
        begin
          var AR: TT4gStrSet;
          if (Result.Dispatch[V].Count = 0) and ArmReads.TryGetValue(V, AR) and (AR.Count <= 1) then NoEntry.Add(V);
        end;
        Result.NoEntry:= SortUniqueCI(NoEntry.ToArray);
      finally
        NoEntry.Free;
      end;

      // --- cross-verb fields: read before the first arm, plus ResolveConsumerDbs
      var Glob: TT4gStrSet:= TT4gStrSet.Create;
      try
        var PreEnd: Integer:= D.RunEnd;
        if Length(Hits) > 0 then PreEnd:= Hits[0].Index;
        var PreSpan: string:= RemoveRefusalOnlyReads(Copy(Res.Code, D.RunBeg, PreEnd - D.RunBeg), 'Rule');
        for var M: TMatch in ArgsRx.Matches(PreSpan) do Glob.Add(M.Groups[1].Value);
        var PreCalls: TT4gStrSet:= ArgsCallees(PreSpan, D.Name);
        try  // dl:ok nested-try-depth@6723 -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
          for var C: string in PreCalls.Sorted do
          begin
            var Cl: TT4gStrSet:= Closure(C, Result.Routines, nil, ckFields);
            try
              Glob.AddAll(Cl);
            finally
              Cl.Free;
            end;
          end;
        finally
          PreCalls.Free;
        end;
        for var P: string in ['RuleConflict', 'Apply', 'Fix', 'LibraryDbs'] do  // LibraryDbs: LibraryDbArgRefused (1.69.1)
          if not Glob.Remove(P) then
            raise ET4gFlagVerbMap.CreateFmt('refusal-only field ''%s'' is no longer read before dispatch -- renamed or moved? update DLT.T4gs3.FlagVerbMap', [P]);
        if not Result.Routines.ContainsKey('ResolveConsumerDbs') then
          raise ET4gFlagVerbMap.Create('cross-verb DB resolver ''ResolveConsumerDbs'' not found in the routine map -- renamed? update DLT.T4gs3.FlagVerbMap');
        var Rc: TT4gStrSet:= Closure('ResolveConsumerDbs', Result.Routines, nil, ckFields);
        try  // dl:ok nested-try-depth@dccf -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
          Glob.AddAll(Rc);
        finally
          Rc.Free;
        end;
        Result.GlobalFields:= Glob.Sorted;
      finally
        Glob.Free;
      end;

      // --- verb -> flags
      for var Verb: string in Result.Dispatch.SortedKeys do
      begin
        var Fields: TT4gStrSet:= TT4gStrSet.Create;
        try
          Fields.AddAll(ArmReads[Verb]);
          for var Entry: string in Result.Dispatch[Verb].Sorted do
          begin
            var Cl: TT4gStrSet:= Closure(Entry, Result.Routines, nil, ckFields);
            try  // dl:ok nested-try-depth@c2e3 -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
              Fields.AddAll(Cl);
            finally
              Cl.Free;
            end;
          end;
          var Flags: TT4gStrSet:= Result.VerbFlags.Ensure(Verb);
          for var F: string in Fields.Sorted do
          begin
            var FS: TT4gStrSet;
            if Result.FieldFlags.TryGetValue(F, FS) then Flags.AddAll(FS);
          end;
        finally
          Fields.Free;
        end;
      end;
    finally
      ArmReads.Free;
    end;

    // --- fields nothing reads (allRead is case-sensitive, as in the module)
    var AllRead: TT4gStrSet:= TT4gStrSet.Create;
    var NoReader: TList<string>:= TList<string>.Create;
    try
      for var R: TT4gRoutine in Result.Routines.Values do AllRead.AddAll(R.Reads);
      for var F: string in Result.FieldFlags.SortedKeys do
        if not AllRead.Contains(F) then NoReader.Add(F);
      Result.NoReader:= NoReader.ToArray;
    finally
      NoReader.Free;
      AllRead.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ DRagLint.CLI.pas with the units its verbs were moved to in 2.7. A planted copy that stands alone is read alone. }
function VerbSource(const pCliPath: string): string;
const
  VERB_UNITS: array[0..6] of string = ('Support', 'QueryVerbs', 'IndexRun', 'LintRun', 'UsesVerbs', 'DocVerbs', 'OtherVerbs');
begin
  Result:= TFile.ReadAllText(pCliPath);
  for var Part: string in VERB_UNITS do
  begin
    var Moved: string:= ChangeFileExt(pCliPath, '.' + Part + '.pas');
    if TFile.Exists(Moved) then Result:= Result + LF + TFile.ReadAllText(Moved);
  end;
end;

class function TT4gFlagVerbMap.VerbSubcommandMap(const pCliPath: string): TT4gVerbSubMap;
begin
  Result:= TT4gVerbSubMap.Create;
  try
    var Lx: TT4gProjections:= Lex(VerbSource(pCliPath));
    var Res: TT4gResolved:= ResolveConditionals(Lx.NoComments, Lx.Code);
    var SubRx: TRegEx:= TRegEx.Create('(?:\bAArgs|(?<![A-Za-z0-9_.])Args)\.SubCommand\s*(?:=|<>)\s*''([a-z0-9][a-z0-9-]*)''');
    var Body: TRegEx:= TRegEx.Create(BODY_RX, [roIgnoreCase]);
    var PerRoutine: TT4gSetMap:= TT4gSetMap.Create;
    var AllSubs: TT4gStrSet:= TT4gStrSet.Create;
    var Bound: TT4gStrSet:= TT4gStrSet.Create;
    var Dispatch: TT4gSetMap:= TT4gSetMap.Create;
    try
      var Headers: TMatchCollection:= TRegEx.Matches(Res.Code, HEADER_RX);
      for var H: Integer:= 0 to Headers.Count - 1 do
      begin
        var Name: string:= Headers[H].Groups[1].Value;
        var From: Integer:= Headers[H].Index;
        var UpTo: Integer:= Length(Res.Code) + 1;
        if H + 1 < Headers.Count then UpTo:= Headers[H + 1].Index;
        if not Body.IsMatch(Copy(Res.Code, From, UpTo - From)) then Continue;
        for var M: TMatch in SubRx.Matches(Copy(Res.NoComments, From, UpTo - From)) do
        begin
          PerRoutine.Ensure(Name).Add(M.Groups[1].Value);
          AllSubs.Add(M.Groups[1].Value);
        end;
      end;

      var D: TDispatcher:= FindDispatcher(Res.Code);
      var Hits: TArray<TMatch>:= ArmHits(Res.NoComments, D);
      for var A: Integer:= 0 to High(Hits) do
      begin
        var Verb: string:= Hits[A].Groups[1].Value;
        var From: Integer:= Hits[A].Index;
        var UpTo: Integer:= D.RunEnd;
        if A + 1 <= High(Hits) then UpTo:= Hits[A + 1].Index;
        var DSet: TT4gStrSet:= Dispatch.Ensure(Verb);
        var Calls: TT4gStrSet:= ArgsCallees(Copy(Res.Code, From, UpTo - From), D.Name);
        try
          DSet.AddAll(Calls);
        finally
          Calls.Free;
        end;
        for var M: TMatch in SubRx.Matches(Copy(Res.NoComments, From, UpTo - From)) do
        begin
          PerRoutine.Ensure('Run:' + Verb).Add(M.Groups[1].Value);
          AllSubs.Add(M.Groups[1].Value);
        end;
      end;

      var Routines: TT4gRoutines:= RoutineMap(Res.Code + SplitUnitCode(pCliPath));
      try
        for var Verb: string in Dispatch.SortedKeys do
        begin
          var Subs: TT4gStrSet:= TT4gStrSet.Create;
          try  // dl:ok nested-try-depth@c3d5 -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
            var Own: TT4gStrSet;
            if PerRoutine.TryGetValue('Run:' + Verb, Own) then Subs.AddAll(Own);
            for var Entry: string in Dispatch[Verb].Sorted do
            begin
              var Cl: TT4gStrSet:= Closure(Entry, Routines, PerRoutine, ckSubs);
              try
                Subs.AddAll(Cl);
              finally
                Cl.Free;
              end;
            end;
            if Subs.Count > 0 then
            begin
              Result.VerbSubs.Ensure(Verb).AddAll(Subs);
              Bound.AddAll(Subs);
            end;
          finally
            Subs.Free;
          end;
        end;
      finally
        Routines.Free;
      end;
      Result.All:= AllSubs.Sorted;
      var Unb: TList<string>:= TList<string>.Create;
      try
        for var S: string in Result.All do
          if not Bound.Contains(S) then Unb.Add(S);
        Result.Unbound:= Unb.ToArray;
      finally
        Unb.Free;
      end;
    finally
      Dispatch.Free;
      Bound.Free;
      AllSubs.Free;
      PerRoutine.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
