unit DRagLint.Lint.SwitchGroups;

{ repeated-type-switch: which case statements over one selector text switch over one and the same type.

  A selector is compared by its text (`FState`, `N.Kind`), and fields of one name in unrelated classes may hold different
  enumerations. The labels tell: a label is an enumeration value, and the index knows its enumeration. When the index does
  not know every label (an enumeration of a library, a constant), two case statements belong together when they name a common
  label. }

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , System.Generics.Collections
  ;

type
  /// <summary>Splits the case statements of one selector text by the type they switch over.</summary>
  /// <remarks>Keeps the enumeration of every label it was asked about. Not thread-safe.</remarks>
  TSwitchGroups = class
  strict private
    FStore : ISymbolStore;
    FValues: TDictionary<string, TArray<TSymbol>>;  { a name -> the enumeration values of that name }
    function EnumsOf(const ALabel: string; AFileId: Int64): TArray<Int64>;
    function EnumOf(const ALabels: TArray<string>; AFileId: Int64): Int64;
    function TokensOf(const ALabels: TArray<string>; AFileId: Int64): TArray<string>;
  public
    /// <summary>Creates a splitter over one index.</summary>
    /// <param name="AStore">The project index; not nil.</param>
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>The names in the label list of one arm: `phBusy, TPhase.phDone` gives phbusy and tphase.phdone.</summary>
    /// <param name="AArm">The source text of the arm; the text up to its colon counts.</param>
    /// <returns>The names in lower case; nil when the labels are numbers or texts.</returns>
    class function LabelsOfArm(const AArm: string): TArray<string>; static;
    /// <summary>Numbers the case statements by group.</summary>
    /// <param name="ALabels">The labels of each case statement, as LabelsOfArm gives them.</param>
    /// <param name="AFiles">For each case statement the file it stands in: a label means a value that file can see.</param>
    /// <returns>One number per case statement, in the same order; equal numbers switch over the same type.</returns>
    function Split(const ALabels: TArray<TArray<string>>; const AFiles: TArray<Int64>): TArray<Integer>;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

const
  NAME_RX    = '&?[A-Za-z_]\w*(?:\s*\.\s*&?[A-Za-z_]\w*)*';
  NO_CODE_RX = '\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*|''[^'']*''|[#$][0-9A-Fa-f]+';
  { Tokens: T + enumeration id, or L + label. Case statements that share one are one group. }
  TOKEN_ENUM  = 'T';
  TOKEN_LABEL = 'L';

constructor TSwitchGroups.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FValues:= TDictionary<string, TArray<TSymbol>>.Create;
end;

destructor TSwitchGroups.Destroy;
begin
  FValues.Free;
  inherited;
end;

class function TSwitchGroups.LabelsOfArm(const AArm: string): TArray<string>;
begin
  Result:= nil;
  var Code: string:= TRegEx.Replace(AArm, NO_CODE_RX, ' ');
  for var M: TMatch in TRegEx.Matches(Code.Split([':'])[0], NAME_RX) do
    Result:= Result + [LowerCase(M.Value.Replace(' ', '').Replace('&', ''))];
end;

{ The enumerations the file can see that declare ALabel; a qualifier (tphase.phdone) must be the name of the enumeration. }
function TSwitchGroups.EnumsOf(const ALabel: string; AFileId: Int64): TArray<Int64>;
begin
  Result:= nil;
  var Parts: TArray<string>:= ALabel.Split(['.']);
  var Name: string:= Parts[High(Parts)];
  var Values: TArray<TSymbol>;
  if not FValues.TryGetValue(Name, Values) then
  begin
    Values:= FStore.FindSymbolsByNameOfKinds(Name, [skEnumValue]);
    FValues.Add(Name, Values);
  end;
  for var S: TSymbol in InReach(FStore, AFileId, Values) do
    if (Length(Parts) = 1) or SameText(FStore.GetSymbolById(S.ParentId).Name, Parts[High(Parts) - 1]) then Result:= Result + [S.ParentId];
end;

{ The one enumeration that declares every label; 0 when a label is unknown or more than one enumeration declares them all. }
function TSwitchGroups.EnumOf(const ALabels: TArray<string>; AFileId: Int64): Int64;
begin
  Result:= 0;
  var Common: TArray<Int64>:= nil;
  for var I: Integer:= 0 to High(ALabels) do
  begin
    var Here: TArray<Int64>:= EnumsOf(ALabels[I], AFileId);
    if I > 0 then
    begin
      var Kept: TArray<Int64>:= nil;
      for var Id: Int64 in Here do
        if TArray.Contains<Int64>(Common, Id) then Kept:= Kept + [Id];
      Here:= Kept;
    end;
    Common:= Here;
  end;
  if Length(Common) = 1 then Result:= Common[0];
end;

function TSwitchGroups.TokensOf(const ALabels: TArray<string>; AFileId: Int64): TArray<string>;
begin
  var Enum: Int64:= EnumOf(ALabels, AFileId);
  if Enum <> 0 then Exit(TArray<string>.Create(TOKEN_ENUM + IntToStr(Enum)));
  if Length(ALabels) = 0 then Exit(TArray<string>.Create(TOKEN_LABEL));
  Result:= nil;
  for var L: string in ALabels do Result:= Result + [TOKEN_LABEL + L];
end;

function TSwitchGroups.Split(const ALabels: TArray<TArray<string>>; const AFiles: TArray<Int64>): TArray<Integer>;
begin
  Result:= nil;
  SetLength(Result, Length(ALabels));
  var GroupOf: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var I: Integer:= 0 to High(ALabels) do
    begin
      Result[I]:= I;
      for var Token: string in TokensOf(ALabels[I], AFiles[I]) do
      begin
        var Group: Integer;
        if not GroupOf.TryGetValue(Token, Group) then GroupOf.Add(Token, Result[I])
        else if Group <> Result[I] then
        begin
          { this case statement links two groups; the number of a group is the place of one of its members }
          var Late: Integer:= Result[I];
          for var J: Integer:= 0 to I do
            if Result[J] = Late then Result[J]:= Group;
          for var Known: string in GroupOf.Keys.ToArray do
            if GroupOf[Known] = Late then GroupOf[Known]:= Group;
        end;
      end;
    end;
  finally
    GroupOf.Free;
  end;
end;

end.
