unit DRagLint.FieldRepo.OrmUses;

{ v159 ORMGEN2 S6 (owner Q158-ORM-4): the uses clauses of the units the ORM generator writes, computed
  from what each unit names instead of a fixed list per template. A unit is listed when a symbol the
  section names is declared there: the drag-lint index answers first (TOrmUnitResolver over the
  project and library DBs), the generator's own table (TOrmUnitMap) when the index does not know the
  symbol (no DB given, or a unit not indexed yet such as a sibling the same run generates).
  Spec: docs\superpowers\specs\2026-11-29-ormgen-v2-lint-clean-design.md, slice S6. }

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Answers the unit that declares a symbol, from the drag-lint index.</summary>
  /// <param name="pSymbol">A bare identifier the generated code names (type, routine, constant).</param>
  /// <returns>The declaring unit; '' when the index does not know the symbol or more than one unit
  /// declares it (the generator's table decides then).</returns>
  TOrmUnitResolver = reference to function(const pSymbol: string): string;

  /// <summary>The generator's own symbol -> unit table: the fallback of a TOrmUnitResolver.</summary>
  /// <remarks>Case-insensitive keys. Built by OrmDefaultUnitMap; the generator adds the per-table
  /// names (Imc&lt;T&gt; -> i&lt;T&gt;, Tmc&lt;T&gt; -> u&lt;T&gt;, enumeration types). The caller owns it.</remarks>
  TOrmUnitMap = class(TDictionary<string, string>)
  public
    /// <summary>Creates an empty, case-insensitive table.</summary>
    constructor Create;
  end;

/// <summary>A new table holding every symbol the generator's templates name, with its unit.</summary>
/// <returns>The table; the caller frees it.</returns>
function OrmDefaultUnitMap: TOrmUnitMap;

/// <summary>The units one section of Object Pascal code needs, in the order their first symbol occurs.</summary>
/// <param name="pCode">The section text (its own uses clause is ignored).</param>
/// <param name="pOwnUnit">The unit the section belongs to; never listed.</param>
/// <param name="pResolver">The index; nil = the table only.</param>
/// <param name="pMap">The generator's table; nil = the index only.</param>
/// <returns>Unit names, no duplicates (case-insensitive), never System or pOwnUnit.</returns>
/// <remarks>Symbols are the identifiers the code names (not after a '.', not declared in the code
/// itself, no keyword), plus the type a member access needs in scope (a string helper for `.Trim`,
/// TStrings for `.SQL.Add`, the TFDParam setters, the enumeration helpers of MSCTYPES ...).</remarks>
function OrmNeededUnits(const pCode, pOwnUnit: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): TArray<string>;

/// <summary>Rewrites both uses clauses of a unit the generator just wrote: each lists exactly the
/// units its section needs (OrmNeededUnits), the implementation section not repeating the interface.</summary>
/// <param name="pText">The whole unit text, CRLF lines.</param>
/// <param name="pResolver">The index; nil = the table only.</param>
/// <param name="pMap">The generator's table.</param>
/// <returns>The unit text with the clauses replaced (a clause that would be empty is removed, a missing
/// one is inserted after the section keyword line and the line after it).</returns>
function OrmComputeUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;

/// <summary>update-orm over an EXISTING unit: drops the units the generator knows (TableTools
/// boilerplate and its own table) that nothing in the unit needs, adds the needed ones it lacks, and
/// keeps every other unit where it is.</summary>
/// <param name="pText">The unit text.</param>
/// <param name="pResolver">The index. Must not be nil: without it hand-written code could lose a unit
/// the table cannot see; update-orm does not call this then.</param>
/// <param name="pMap">The generator's table.</param>
/// <param name="pChanges">Receives one 'uses -X' / 'uses +X' entry per unit removed / added.</param>
/// <returns>The unit text; byte-identical when nothing changes.</returns>
/// <remarks>System.SysUtils is never removed from an existing unit: its string helpers are reached by
/// member syntax only, which hand-written code may use anywhere.</remarks>
function OrmRefreshUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  out pChanges: TArray<string>): string;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  { every symbol the templates name -> its unit (the TableTools / ORM3 runtime layout) }
  DEFAULT_UNITS: array [0 .. 79] of array [0 .. 1] of string = (
    ('Format', 'System.SysUtils'), ('Exception', 'System.SysUtils'), ('Trim', 'System.SysUtils'),
    ('SysErrorMessage', 'System.SysUtils'), ('TEncoding', 'System.SysUtils'), ('TBytes', 'System.SysUtils'),
    ('StrToDate', 'System.SysUtils'), ('StrToTime', 'System.SysUtils'), ('StrToDateTime', 'System.SysUtils'),
    ('FormatSettings', 'System.SysUtils'), ('IntToStr', 'System.SysUtils'), ('Now', 'System.SysUtils'),
    ('Date', 'System.SysUtils'), ('Time', 'System.SysUtils'), ('EncodeDate', 'System.SysUtils'),
    ('TStringHelper', 'System.SysUtils'), ('TPersistent', 'System.Classes'), ('TComponent', 'System.Classes'),
    ('TStringList', 'System.Classes'), ('TStrings', 'System.Classes'), ('TStream', 'System.Classes'),
    ('TCollection', 'System.Classes'), ('pidWin32', 'System.Classes'), ('pidWin64', 'System.Classes'),
    ('ComponentPlatformsAttribute', 'System.Classes'), ('TPicture', 'Vcl.Graphics'),
    ('TSQLTimeStamp', 'Data.SqlTimSt'), ('TSQLTimeStampOffset', 'Data.SqlTimSt'),
    ('NullSQLTimeStamp', 'Data.SqlTimSt'), ('SQLTimeStampToStr', 'Data.SqlTimSt'),
    ('TBcd', 'Data.FmtBcd'), ('TBlobField', 'Data.DB'), ('TField', 'Data.DB'),
    ('TFDQuery', 'FireDAC.Comp.Client'), ('TFDCommand', 'FireDAC.Comp.Client'),
    ('TFDConnection', 'FireDAC.Comp.Client'), ('TFDCustomTransaction', 'FireDAC.Comp.Client'), ('TFDTransaction', 'FireDAC.Comp.Client'),
    ('EFDException', 'FireDAC.Stan.Error'), ('TFDParam', 'FireDAC.Stan.Param'),
    ('TFDParams', 'FireDAC.Stan.Param'), ('TFDDatSRow', 'FireDAC.DatS'),
    ('DWORD', 'Winapi.Windows'), ('ERROR_SUCCESS', 'Winapi.Windows'),
    ('InjectAttribute', 'Spring.Container.Common'), ('Inject', 'Spring.Container.Common'),
    ('IABZLoggingSys', 'iLoggingServiceP'), ('TLogContext', 'iLoggingServiceP'),
    ('TMessageType', 'iLoggingServiceP'), ('mtError', 'iLoggingServiceP'), ('mtInfo', 'iLoggingServiceP'),
    ('mtWarning', 'iLoggingServiceP'), ('IDataService', 'IuMicObject'), ('IThreadStorage', 'IuMicObject'),
    ('IMicObject', 'IuMicObject'), ('TPipeClientConnection', 'uPipeClientConnection'),
    ('TPipeMessageHeader', 'Pipes.Protocol'), ('TCommandID', 'Pipes.Protocol'), ('cmdLoad', 'Pipes.Protocol'),
    ('cmdSave', 'Pipes.Protocol'), ('cmdDelete', 'Pipes.Protocol'), ('cmdNextID', 'Pipes.Protocol'),
    ('rspData', 'Pipes.Protocol'), ('rspOK', 'Pipes.Protocol'), ('rspNotFound', 'Pipes.Protocol'),
    ('CommandIDToStr', 'Pipes.Protocol'), ('EUndefinedKeyValue', 'CommonExceptions'),
    ('TABZMemoryStream', 'MStreams'), ('NewName', 'MStreams'), ('Get1Byte', 'MStreams'),
    ('Set1Byte', 'MStreams'), ('GetBytes', 'MStreams'), ('SetBytes', 'MStreams'),
    ('LoadImageField', 'MStreams'), ('SaveImageField', 'MStreams'), ('TMicObjectBase', 'uMicObjectBase'),
    ('TMicServerDataService', 'uMicServerDataService'), ('TMicClientDataService', 'uMicClientDataService'),
    ('IntegerToBcd', 'Data.FmtBcd'), ('DateTimeToSQLTimeStamp', 'Data.SqlTimSt'));

  { a member access whose type (helper, inline setter) must be in scope although no identifier names it }
  MEMBER_NEEDS: array [0 .. 9] of array [0 .. 1] of string = (
    ('\.Trim\b', 'TStringHelper'),
    ('\.(SQL|CommandText)\.(Add|Clear|Text)\b', 'TStrings'),
    ('\.Params\s*\[', 'TFDParams'),
    ('\.Params\s*\[', 'TCollection'),
    ('\.ParamByName\s*\(', 'TFDParam'),
    ('\.AsSQLTimeStamp\b', 'TSQLTimeStamp'),
    ('\.AsFMTBCD\b', 'TBcd'),
    ('\.Define\.Rows\b', 'TFDDatSRow'),
    ('\.(ToByte|FromByte|FromInteger)\b', '@enum-helper'),
    ('\.Text\s*:?=', 'TStrings'));

  { the units TableTools wrote into every generated unit, and the ones this generator emits: what
    OrmRefreshUses may remove from an existing unit when nothing there needs it }
  REMOVABLE_UNITS: array [0 .. 21] of string = ('Spring.Container.Common', 'Data.FmtBcd', 'System.Classes',
    'Data.SqlTimSt', 'FireDAC.Comp.DataSet', 'System.StrUtils', 'FireDAC.Stan.Intf', 'FireDAC.Stan.Option',
    'FireDAC.DApt.Intf', 'FireDAC.DApt', 'FireDAC.DatS', 'FireDAC.Stan.Param', 'FireDAC.Stan.Error',
    'FireDAC.Comp.Client', 'Data.DB', 'Vcl.Graphics', 'System.Variants', 'MStreams', 'CommonExceptions',
    'iLoggingServiceP', 'Winapi.Windows', 'Pipes.Protocol');

  PASCAL_WORDS: array [0 .. 92] of string = ('and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const',
    'constructor', 'destructor', 'dispinterface', 'div', 'do', 'downto', 'else', 'end', 'except', 'exports',
    'file', 'finalization', 'finally', 'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited',
    'initialization', 'inline', 'interface', 'is', 'label', 'library', 'mod', 'nil', 'not', 'object', 'of', 'or',
    'out', 'packed', 'procedure', 'program', 'property', 'raise', 'record', 'repeat', 'resourcestring', 'set',
    'shl', 'shr', 'string', 'then', 'threadvar', 'to', 'try', 'type', 'unit', 'until', 'uses', 'var', 'while',
    'with', 'xor', 'abstract', 'override', 'overload', 'reintroduce', 'virtual', 'dynamic', 'private',
    'protected', 'public', 'published', 'strict', 'static', 'read', 'write', 'default', 'stored', 'result',
    'self', 'true', 'false', 'exit', 'length', 'low', 'high', 'ord', 'inc', 'dec', 'move');

  { members of the base classes the generated units derive from (TMicObjectBase, TMicServerDataService,
    TMicClientDataService): a generated unit names them unqualified, they are never a unit's symbol -- without this
    the index found Log in FMX.Types and listed it (measured on the fixture, v159 ORMGEN2) }
  BASE_MEMBERS: array [0 .. 59] of string = ('Log', 'DeleteByKey', 'RequestNextID', 'KeyError', 'KeyPayload', 'KeyText',
    'CheckKeys', 'NextID', 'Load', 'Save', 'Ready', 'Finish', 'Failed', 'Send', 'ReportReply', 'ReadReply', 'ObjectPayload',
    'FQryLoad', 'FQrySave', 'FCmdNextID', 'ThreadStorage', 'GetThreadStorage', 'SetThreadStorage', 'Modified', 'FModified',
    'GetModified', 'SetModified', 'Initialize', 'Reader', 'Writer', 'Assign', 'AssignTo', 'PrepareLoadSql', 'PrepareSaveSql',
    'LoadKeys', 'ReadRow', 'SaveKeys', 'WriteParams',
    { inherited TObject / TComponent members and the System types: never a unit of their own }
    'Create', 'Destroy', 'Free', 'Owner', 'Integer', 'Int64', 'Boolean', 'Byte', 'SmallInt', 'Word', 'Cardinal', 'Double',
    'Single', 'Char', 'TObject', 'TInterfacedObject', 'TGUID', 'IInterface', 'Default', 'SizeOf', 'Assigned', 'Copy');

  { a unit that hand-written code reaches by member syntax only (string helpers) }
  NEVER_REMOVED = 'System.SysUtils';

constructor TOrmUnitMap.Create;
begin
  inherited Create(TIStringComparer.Ordinal);
end;

function OrmDefaultUnitMap: TOrmUnitMap;
var
  I: Integer;
begin
  Result:= TOrmUnitMap.Create;
  for I:= Low(DEFAULT_UNITS) to High(DEFAULT_UNITS) do
    Result.AddOrSetValue(DEFAULT_UNITS[I][0], DEFAULT_UNITS[I][1]);
  { '' = a member, no unit: the index is not asked }
  for I:= Low(BASE_MEMBERS) to High(BASE_MEMBERS) do
    Result.AddOrSetValue(BASE_MEMBERS[I], '');
end;

{ The code with comments, compiler directives and string literals blanked (same length, same lines), so a
  regex over it sees only code. }
function CodeOnly(const pText: string): string;
var
  SB: TStringBuilder;
  I, N: Integer;
  C: Char;

  procedure Blank(pUntil: Integer);
  begin
    while I <= pUntil do
    begin
      SB.Append(if CharInSet(pText[I], [#13, #10]) then pText[I] else ' ');
      Inc(I);
    end;
  end;

begin
  SB:= TStringBuilder.Create;
  try
    N:= Length(pText);
    I:= 1;
    while I <= N do
    begin
      C:= pText[I];
      if (C = '/') and (I < N) and (pText[I + 1] = '/') then
        Blank(PosEx(#10, pText + #10, I) - 1)
      else if C = '{' then
        Blank(PosEx('}', pText + '}', I))
      else if (C = '(') and (I < N) and (pText[I + 1] = '*') then
        Blank(PosEx('*)', pText + '*)', I) + 1)
      else if C = '''' then
      begin
        var J: Integer:= I + 1;
        while (J <= N) and ((pText[J] <> '''') or ((J < N) and (pText[J + 1] = ''''))) do
          Inc(J, if pText[J] = '''' then 2 else 1);
        Blank(if J > N then N else J);
      end
      else
      begin
        SB.Append(C);
        Inc(I);
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ The code without its uses clause(s): from a `uses` word to the next ';'. }
function WithoutUses(const pCode: string): string;
begin
  Result:= TRegEx.Replace(pCode, '(?is)\buses\b[^;]*;', ' ');
end;

{ Identifiers the code declares itself: names before ':' (fields, parameters, variables), after
  procedure / function / constructor / destructor / property, before '=' of a type or const declaration,
  and the last part of a qualified method header (TX.Name). }
function DeclaredNames(const pCode: string): TDictionary<string, Boolean>;
var
  M: TMatch;
begin
  Result:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  for M in TRegEx.Matches(pCode, '([A-Za-z_]\w*)\s*(?=:(?!=))') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
  for M in TRegEx.Matches(pCode, '(?i)\b(?:procedure|function|constructor|destructor|property)\s+([A-Za-z_]\w*)(?:\.([A-Za-z_]\w*))?') do
  begin
    Result.AddOrSetValue(M.Groups[1].Value, True);
    if (M.Groups.Count > 2) and (M.Groups[2].Value <> '') then
      Result.AddOrSetValue(M.Groups[2].Value, True);
  end;
  for M in TRegEx.Matches(pCode, '(?m)^\s*([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*=\s*(?:class|interface|record|type|\()') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
  for M in TRegEx.Matches(pCode, '(?i)\bvar\s+([A-Za-z_]\w*)') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
end;

function UnitOf(const pSymbol: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;
begin
  Result:= '';
  if (pMap <> nil) and pMap.TryGetValue(pSymbol, Result) and (Result = '') then
    Exit;
  var Mapped: string:= Result;
  if Assigned(pResolver) and not pSymbol.StartsWith('@') then
    Result:= pResolver(pSymbol);
  if Result = '' then
    Result:= Mapped;
end;

function OrmNeededUnits(const pCode, pOwnUnit: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): TArray<string>;
var
  Code: string;
  Declared, Seen, Listed: TDictionary<string, Boolean>;
  M: TMatch;
  Ident, U: string;
  Order: TList<TPair<Integer, string>>;
  I: Integer;

  procedure Need(pAt: Integer; const pSymbol: string);
  begin
    U:= UnitOf(pSymbol, pResolver, pMap);
    if (U <> '') and not SameText(U, 'System') and not SameText(U, pOwnUnit) and not Listed.ContainsKey(U) then
    begin
      Listed.Add(U, True);
      Order.Add(TPair<Integer, string>.Create(pAt, U));
    end;
  end;

begin
  Code:= WithoutUses(CodeOnly(pCode));
  Declared:= DeclaredNames(Code);
  Seen:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  Listed:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  Order:= TList<TPair<Integer, string>>.Create;
  try
    for M in TRegEx.Matches(Code, '(?<![\w.&])&?([A-Za-z_]\w*)') do
    begin
      Ident:= M.Groups[1].Value;
      if Seen.ContainsKey(Ident) or Declared.ContainsKey(Ident) or MatchText(Ident, PASCAL_WORDS) then
        Continue;
      Seen.Add(Ident, True);
      Need(M.Index, Ident);
    end;
    for I:= Low(MEMBER_NEEDS) to High(MEMBER_NEEDS) do
    begin
      M:= TRegEx.Match(Code, MEMBER_NEEDS[I][0], [roIgnoreCase]);
      if M.Success then
        Need(M.Index, MEMBER_NEEDS[I][1]);
    end;
    Order.Sort(TComparer<TPair<Integer, string>>.Construct(
      function(const pLeft, pRight: TPair<Integer, string>): Integer
      begin
        Result:= pLeft.Key - pRight.Key;
      end));
    Result:= nil;
    for I:= 0 to Order.Count - 1 do
      Result:= Result + [Order[I].Value];
  finally
    Order.Free;
    Listed.Free;
    Seen.Free;
    Declared.Free;
  end;
end;

type
  { where one section's uses clause sits in a unit text (1-based char positions; Start = 0: none) }
  TUsesSpan = record
    Keyword: Integer; { the section keyword's line end (insertion point when there is no clause) }
    Start: Integer;   { the 'uses' word }
    Finish: Integer;  { one past the ';' }
    Units: TArray<string>;
  end;

{ The section keyword line (interface / implementation) and the uses clause right after it. }
function FindUses(const pCode, pKeyword: string; pFrom: Integer): TUsesSpan;
var
  M, U: TMatch;
begin
  Result:= Default(TUsesSpan);
  M:= TRegEx.Match(Copy(pCode, pFrom, MaxInt), '(?im)^[ \t]*' + pKeyword + '\b[^\r\n]*\r?\n');
  if not M.Success then
    Exit;
  Result.Keyword:= pFrom + M.Index - 1 + M.Length;
  U:= TRegEx.Match(Copy(pCode, Result.Keyword, MaxInt), '(?is)\A\s*\buses\b([^;]*);');
  if not U.Success then
    Exit;
  Result.Start:= Result.Keyword + TRegEx.Match(U.Value, '(?i)\buses\b').Index - 1;
  Result.Finish:= Result.Keyword + U.Length;
  for var S: string in U.Groups[1].Value.Split([',']) do
    if TRegEx.Replace(S, '(?i)\s+in\s+.*', '').Trim <> '' then
      Result.Units:= Result.Units + [TRegEx.Replace(S, '(?is)\s+in\s+.*', '').Trim];
end;

function UsesText(const pUnits: TArray<string>): string;
var
  I: Integer;
begin
  Result:= 'uses';
  for I:= 0 to High(pUnits) do
    Result:= Result + #13#10'  ' + pUnits[I] + (if I = High(pUnits) then ';' else ',');
end;

{ Replaces (or inserts, or removes) the clause of one span; returns the text. }
function ReplaceClause(const pText: string; const pSpan: TUsesSpan; const pUnits: TArray<string>): string;
begin
  if pSpan.Start > 0 then
  begin
    { an emptied clause takes its line end with it }
    Result:= Copy(pText, 1, pSpan.Start - 1) + (if Length(pUnits) = 0 then
      Copy(pText, pSpan.Finish + (if Copy(pText, pSpan.Finish, 2) = #13#10 then 2 else 0), MaxInt)
      else UsesText(pUnits) + Copy(pText, pSpan.Finish, MaxInt));
  end
  else if Length(pUnits) = 0 then
    Result:= pText
  else
  begin
    { after the keyword line and the (blank) line that follows it, as the generator lays a unit out }
    var At: Integer:= PosEx(#10, pText + #10, pSpan.Keyword) + 1;
    Result:= Copy(pText, 1, At - 1) + UsesText(pUnits) + #13#10#13#10 + Copy(pText, At, MaxInt);
  end;
end;

function UnitName(const pText: string): string;
begin
  Result:= TRegEx.Match(pText, '(?im)^\s*unit\s+([\w.]+)').Groups[1].Value;
end;

function OrmComputeUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;
var
  Code, Own: string;
  Intf, Impl: TUsesSpan;
  IntfUnits, ImplUnits: TArray<string>;
begin
  Own:= UnitName(pText);
  Code:= CodeOnly(pText);
  Intf:= FindUses(Code, 'interface', 1);
  if Intf.Keyword = 0 then
    Exit(pText);
  Impl:= FindUses(Code, 'implementation', Intf.Keyword);
  if Impl.Keyword = 0 then
    Exit(pText);
  IntfUnits:= OrmNeededUnits(Copy(pText, Intf.Keyword, Impl.Keyword - Intf.Keyword), Own, pResolver, pMap);
  ImplUnits:= nil;
  for var U: string in OrmNeededUnits(Copy(pText, Impl.Keyword, MaxInt), Own, pResolver, pMap) do
    if not MatchText(U, IntfUnits) then
      ImplUnits:= ImplUnits + [U];
  { implementation first: its positions lie after the interface clause }
  Result:= ReplaceClause(pText, Impl, ImplUnits);
  Result:= ReplaceClause(Result, Intf, IntfUnits);
end;

function OrmRefreshUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  out pChanges: TArray<string>): string;
var
  Code, Own: string;
  Intf, Impl: TUsesSpan;
  NeedIntf, NeedImpl, NewIntf, NewImpl: TArray<string>;

  function Refresh(const pOld, pNeed, pOther: TArray<string>): TArray<string>;
  begin
    Result:= nil;
    for var U: string in pOld do
      if MatchText(U, pOther) then
        pChanges:= pChanges + ['uses -' + U]
      else if MatchText(U, pNeed) or not MatchText(U, REMOVABLE_UNITS) or SameText(U, NEVER_REMOVED) then
        Result:= Result + [U]
      else
        pChanges:= pChanges + ['uses -' + U];
    for var U: string in pNeed do
      if not MatchText(U, Result) and not MatchText(U, pOther) then
      begin
        Result:= Result + [U];
        pChanges:= pChanges + ['uses +' + U];
      end;
  end;

begin
  pChanges:= nil;
  Result:= pText;
  Own:= UnitName(pText);
  Code:= CodeOnly(pText);
  Intf:= FindUses(Code, 'interface', 1);
  if Intf.Keyword = 0 then
    Exit;
  Impl:= FindUses(Code, 'implementation', Intf.Keyword);
  if Impl.Keyword = 0 then
    Exit;
  NeedIntf:= OrmNeededUnits(Copy(pText, Intf.Keyword, Impl.Keyword - Intf.Keyword), Own, pResolver, pMap);
  NeedImpl:= OrmNeededUnits(Copy(pText, Impl.Keyword, MaxInt), Own, pResolver, pMap);
  NewIntf:= Refresh(Intf.Units, NeedIntf, nil);
  { a unit the interface lists serves the implementation too }
  NewImpl:= Refresh(Impl.Units, NeedImpl, NewIntf);
  if Length(pChanges) = 0 then
    Exit;
  Result:= ReplaceClause(Result, Impl, NewImpl);
  Result:= ReplaceClause(Result, Intf, NewIntf);
end;

end.
