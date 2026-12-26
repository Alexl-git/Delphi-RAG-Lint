unit DRagLint.Lint.InReach;

{ 2.8 -- which of the symbols of a name can this file mean?

  A rule about TCriticalSection, TTask or Sleep stands down when the project declares one of its own. Asking "is there one
  in the project?" silenced the rule everywhere because of one class in a unit that the linted file never names. }

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  ;

/// <summary>The symbols that a plain name in a file can mean: those of the file itself, and those in the interface of a unit
/// it uses.</summary>
/// <param name="AStore">The index that holds the file and the symbols; nil gives an empty result.</param>
/// <param name="AFileId">The file that contains the name; 0 when it is not indexed, then nothing is taken away.</param>
/// <param name="ASymbols">Symbols of one name, of any kind.</param>
/// <returns>The part of ASymbols in reach, in the same order.</returns>
/// <remarks>The members of a class always stay: a call can reach a method of a class whose unit the file does not use. Reads
/// the index only when a symbol of another file is among ASymbols.</remarks>
function InReach(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;

implementation

uses
  System.SysUtils
  ;

function InReach(const AStore: ISymbolStore; AFileId: Int64; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;
const
  SECTION_IMPLEMENTATION = 'implementation';
  DOT = '.';
  MEMBER_KINDS = [skMethod, skConstructor, skDestructor, skField, skProperty, skComponent];
begin
  if (AStore = nil) or (ASymbols = nil) then Exit(nil);
  if AFileId = 0 then Exit(ASymbols);
  Result:= nil;
  var LUses: TArray<TUnitUse>:= nil;
  for var LSymbol: TSymbol in ASymbols do
  begin
    var LSeen: Boolean:= (LSymbol.FileId = AFileId) or (LSymbol.Kind in MEMBER_KINDS);
    if (not LSeen) and not SameText(LSymbol.Section, SECTION_IMPLEMENTATION) then
    begin
      if LUses = nil then LUses:= AStore.GetUnitUsesForFile(AFileId);
      var LUnit: string:= ChangeFileExt(ExtractFileName(AStore.GetFilePath(LSymbol.FileId).Replace('/', '\')), '');
      for var LUse: TUnitUse in LUses do
        LSeen:= LSeen or SameText(LUnit, LUse.UnitName) or LUnit.EndsWith(DOT + LUse.UnitName, {IgnoreCase=}True);
    end;
    if LSeen then Result:= Result + [LSymbol];
  end;
end;

end.