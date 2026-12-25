unit DRagLint.Report.OutEffect;

{ What changes for the caller when a var parameter becomes an out parameter. For a type with counted or finalized parts (strings,
  interfaces, dynamic arrays, variants, records and arrays that hold one) the compiler clears the variable of the caller before the
  call; for all other types nothing happens. }

interface

uses
  DRagLint.Core.Interfaces
  ;

/// <summary>What a list says beside a parameter that could be out.</summary>
/// <param name="AStore">The open project index.</param>
/// <param name="AType">The type of the parameter as written.</param>
/// <param name="AFileId">The file that declares the parameter; a type of the same file wins over others of that name.</param>
/// <returns>'' when out changes nothing for the caller; otherwise a sentence that out clears the value of the caller before the
/// call, or that it may do so because the index does not know the type.</returns>
function OutNote(const AStore: ISymbolStore; const AType: string; AFileId: Int64): string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.Core.Model
  ;

type
  TOutEffect = (oeNothing, oeClears, oeUnknown);

const
  MAX_DEPTH = 8;
  CLEARED   : array[0..7] of string = ('variant', 'olevariant', 'tbytes', 'iinterface', 'iunknown', 'idispatch', 'tarray', 'utf8string');
  UNTOUCHED : array[0..8] of string = ('pchar', 'shortstring', 'tdatetime', 'tdate', 'ttime', 'tguid', 'textfile', 'tobject', 'tclass');
  CLEARING_START : array[0..2] of string = ('array of ', 'reference to ', 'tarray<');
  UNTOUCHED_START: array[0..7] of string = ('^', '(', 'string[', 'set of ', 'class of ', 'file of ', 'procedure', 'function');
  OF_WORD   = ' of ';
  TYPE_WORD = 'type ';
  PACKED_WORD = 'packed ';
  SYSTEM_UNIT = 'system.';
  FINALIZER = 'Finalize';
  CLEARS_TEXT  = 'out clears the caller''s value before the call';
  UNKNOWN_TEXT = 'type %s is not in this index: out may clear the caller''s value before the call';

function EffectOf(const AStore: ISymbolStore; const AType: string; AFileId: Int64; ADepth: Integer): TOutEffect; forward;

function StartsWithOne(const AText: string; const AStarts: array of string): Boolean;
begin
  Result:= False;
  for var LStart: string in AStarts do
    if StartsStr(LStart, AText) then Exit(True);
end;

{ One field that is cleared makes the record cleared; one that is not known leaves the record not known. }
function EffectOfRecord(const AStore: ISymbolStore; const ARecord: TSymbol; ADepth: Integer): TOutEffect;
begin
  Result:= oeNothing;
  for var LMember: TSymbol in AStore.FindAllChildSymbols(ARecord.Id) do
  begin
    if SameText(LMember.Name, FINALIZER) and (LMember.Kind <> skField) then Exit(oeClears);
    if LMember.Kind <> skField then Continue;
    case EffectOf(AStore, LMember.Signature, ARecord.FileId, ADepth) of
      oeClears : Exit(oeClears);
      oeUnknown: Result:= oeUnknown;
    end;
  end;
end;

{ A declared name: the type of the own file, else every type of that name must agree. }
function EffectOfName(const AStore: ISymbolStore; const AName: string; AFileId: Int64; ADepth: Integer): TOutEffect;
begin
  Result:= oeUnknown;
  var LSeen: Boolean:= False;
  for var LFound: TSymbol in AStore.FindSymbolsByNameAnyCase(AName) do
  begin
    var LOne: TOutEffect;
    case LFound.Kind of
      skInterface: LOne:= oeClears;
      skClass, skEnum: LOne:= oeNothing;
      skRecord: LOne:= EffectOfRecord(AStore, LFound, ADepth);
      skTypeAlias: LOne:= EffectOf(AStore, LFound.Signature, LFound.FileId, ADepth);
    else
      Continue;
    end;
    if LFound.FileId = AFileId then Exit(LOne);
    if LSeen and (LOne <> Result) then Exit(oeUnknown);
    LSeen:= True;
    Result:= LOne;
  end;
end;

function EffectOf(const AStore: ISymbolStore; const AType: string; AFileId: Int64; ADepth: Integer): TOutEffect;
begin
  var LType: string:= LowerCase(string.Join(' ', AType.Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty)));
  if StartsStr(TYPE_WORD, LType) then Delete(LType, 1, Length(TYPE_WORD));
  if StartsStr(PACKED_WORD, LType) then Delete(LType, 1, Length(PACKED_WORD));
  if StartsStr(SYSTEM_UNIT, LType) then Delete(LType, 1, Length(SYSTEM_UNIT));
  if (LType = '') or (ADepth > MAX_DEPTH) then Exit(oeUnknown);
  if MatchStr(LType, CLEARED) or StartsWithOne(LType, CLEARING_START) then Exit(oeClears);
  if LType.StartsWith('array') then
    Exit(EffectOf(AStore, LType.Substring(LType.IndexOf(OF_WORD) + Length(OF_WORD)), AFileId, ADepth + 1));
  if MatchStr(LType, UNTOUCHED) or StartsWithOne(LType, UNTOUCHED_START) or LType.Contains('..') then Exit(oeNothing);
  case AStore.ResolveTypeCategory(LType, AFileId) of
    tcString, tcInterface: Result:= oeClears;
    tcRecord, tcUnknown: Result:= EffectOfName(AStore, LType, AFileId, ADepth + 1);
  else
    Result:= oeNothing;
  end;
end;

function OutNote(const AStore: ISymbolStore; const AType: string; AFileId: Int64): string;
begin
  case EffectOf(AStore, AType, AFileId, 0) of
    oeClears : Result:= CLEARS_TEXT;
    oeUnknown: Result:= Format(UNKNOWN_TEXT, [AType]);
  else
    Result:= '';
  end;
end;

end.