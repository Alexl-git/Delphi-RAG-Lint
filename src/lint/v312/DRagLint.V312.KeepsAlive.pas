unit DRagLint.V312.KeepsAlive;

{ field-could-be-local: a field may be there only to keep an object alive. An interface reference, a method reference, or a record or an
  array that holds one gives its object up when the variable ends: a local variable at the end of the routine, a field with its owner. }

interface

uses
  DRagLint.Core.Interfaces;

/// <summary>Does a variable of this type count references, so that what it refers to lives as long as the variable?</summary>
/// <param name="AStore">The index of the project; must not be nil.</param>
/// <param name="ALibStore">The platform library index; nil = none.</param>
/// <param name="AFileId">The file that writes the type.</param>
/// <param name="ATypeText">The type as written.</param>
/// <returns>True for an interface, a method reference, a Variant, and an array or a record that holds one of them. A name no index knows
/// counts as an interface when it is written like one (I and a capital letter).</returns>
/// <remarks>A class is none: a reference to an object keeps nothing alive.</remarks>
function KeepsAlive(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ATypeText: string): Boolean;

implementation

uses
  System.StrUtils
  , System.SysUtils
  , DRagLint.Core.Model
  , DRagLint.Lint.InReach
  ;

const
  { an alias of an alias, a record in a record: deeper than this nothing is known }
  MAX_DEPTH = 8;
  TYPE_KINDS = [skClass, skInterface, skEnum, skRecord, skTypeAlias];
  METHOD_REFERENCE = 'reference to ';
  { types of the RTL, for a run without a library index }
  COUNTED: array[0..8] of string = ('tproc', 'tfunc', 'tpredicate', 'tcomparison', 'tthreadprocedure', 'variant', 'olevariant', 'tvalue',
    'tinterfacedynarray');

function KeepsAliveAt(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ATypeText: string; ADepth: Integer): Boolean;  // dl:ok too-many-exit-points@0e7d -- one form of a type text per line, each with its answer

  { AIn declares the type; AHome is the file its text belongs to, 0 in the library. }
  function Declared(const AIn: ISymbolStore; const ASymbol: TSymbol; AHome: Int64): Boolean;
  begin
    case ASymbol.Kind of
      skInterface: Result:= True;
      skTypeAlias: Result:= KeepsAliveAt(AStore, ALibStore, AHome, ASymbol.Signature, ADepth + 1);
      skRecord:
        begin
          Result:= False;
          for var Member: TSymbol in AIn.FindAllChildSymbols(ASymbol.Id) do
            if (Member.Kind = skField) and KeepsAliveAt(AStore, ALibStore, AHome, Member.Signature, ADepth + 1) then Exit(True);
        end;
    else
      Result:= False;
    end;
  end;

begin
  if ADepth > MAX_DEPTH then Exit(False);
  var Text: string:= Trim(ATypeText);
  for var Prefix: string in ['type ', 'packed '] do
    if Text.StartsWith(Prefix, True) then Text:= Trim(Text.Substring(Length(Prefix)));
  if Text.StartsWith(METHOD_REFERENCE, True) then Exit(True);
  if Text.StartsWith('array', True) then
  begin
    var Element: Integer:= Text.ToLower.IndexOf('of ');
    Exit((Element > 0) and KeepsAliveAt(AStore, ALibStore, AFileId, Text.Substring(Element + Length('of ')), ADepth + 1));
  end;
  var Leaf: string:= Trim(Text.Split(['<'])[0]);
  Leaf:= Leaf.Substring(Leaf.LastIndexOf('.') + 1);
  if (Leaf = '') or (Leaf.IndexOfAny([' ', '^', '(', '[']) >= 0) then Exit(False);  { a pointer, a set, a range, a method of an object }
  if SameText(Leaf, 'TArray') and Text.EndsWith('>') then
    Exit(KeepsAliveAt(AStore, ALibStore, AFileId, Text.Substring(Text.IndexOf('<') + 1).TrimRight(['>']), ADepth + 1));
  var Known: Boolean:= False;
  for var Symbol: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(Leaf)) do
    if Symbol.Kind in TYPE_KINDS then
    begin
      Known:= True;
      if Declared(AStore, Symbol, Symbol.FileId) then Exit(True);
    end;
  if Known then Exit(False);
  if MatchText(Leaf, COUNTED) then Exit(True);
  if ALibStore <> nil then
    for var Symbol: TSymbol in ALibStore.FindSymbolsByNameAnyCase(Leaf) do
      if Symbol.Kind in TYPE_KINDS then
      begin
        Known:= True;
        if Declared(ALibStore, Symbol, 0) then Exit(True);
      end;
  Result:= not Known and (Length(Leaf) > 1) and (Leaf[1] = 'I') and CharInSet(Leaf[2], ['A'..'Z']);
end;

function KeepsAlive(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const ATypeText: string): Boolean;
begin
  Result:= KeepsAliveAt(AStore, ALibStore, AFileId, ATypeText, 0);
end;

end.
