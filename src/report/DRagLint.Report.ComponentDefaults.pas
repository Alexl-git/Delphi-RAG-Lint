unit DRagLint.Report.ComponentDefaults;

{ drag-lint 2.13: what a property is on the components whose form file does not set it. A form file leaves out a property that has the value of its
  `default` clause; the clause is read from the source of the class, so an index with the class and its files is needed. }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Report.Components,
  DRagLint.Report.ComponentTable;

/// <summary>Fills TCensusProp.DefaultText and DefaultMayDiffer where some component does not set the property.</summary>
/// <param name="pStores">The open indexes, the project first; the second one is taken as the library. Empty = nothing is known.</param>
/// <param name="pForms">The components of the form files: the first form with a class says which units declare it.</param>
/// <param name="pRows">The classes; changed in place.</param>
/// <remarks>Nothing is filled when several classes of the name disagree, for a property more than one object deep, and for a class that stands on a form
/// as a frame: there the frame's own form file has the value.</remarks>
procedure FindDefaults(const pStores: TArray<ISymbolStore>; const pForms: TComponentForms; const pRows: TArray<TCensusClass>);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.Lint.DfmLoad;

const
  KIND_FRAME = 'inline';

type
  { Where a class stands first. }
  TFirstPlace = record
    FormPath: string;
    IsFrame: Boolean;
  end;

function FirstPlaces(const pForms: TComponentForms): TDictionary<string, TFirstPlace>;
begin
  Result:= TDictionary<string, TFirstPlace>.Create;
  for var Component in pForms.Components do
  begin
    var Key:= LowerCase(Component.ClassName);
    var Place: TFirstPlace;
    if not Result.TryGetValue(Key, Place) then
    begin
      Place.FormPath:= pForms.Forms[Component.FormNo].FilePath;
      Place.IsFrame:= False;
    end;
    Place.IsFrame:= Place.IsFrame or SameText(Component.BlockKind, KIND_FRAME);
    Result.AddOrSetValue(Key, Place);
  end;
end;

{ The object properties whose own properties the forms set: Font for Font.Name. }
function SubObjects(const pRows: TArray<TCensusClass>): TArray<string>;
begin
  Result:= nil;
  for var Row in pRows do
    for var Prop in Row.Props do
    begin
      var Dot:= Prop.Path.IndexOf('.');
      if (Dot > 0) and not MatchText(Prop.Path.Substring(0, Dot), Result) then
        Result:= Result + [Prop.Path.Substring(0, Dot)];
    end;
end;

{ What pChain says about a property; '' when it is not published there or has no clause. }
function DefaultIn(const pChain: TDfmClassChain; const pPath: string; out pMayDiffer: Boolean): string;
begin
  pMayDiffer:= False;
  for var Row in pChain.PublishedProps do
    if SameText(Row.Path, pPath) then
    begin
      pMayDiffer:= Row.StoredElsewhere;
      Exit(Row.DefaultText);
    end;
  Result:= '';
end;

procedure FillRow(const pChains: TArray<TDfmClassChain>; const pRow: TCensusClass);
begin
  for var I:= 0 to High(pRow.Props) do
    if pRow.Props[I].NotSet > 0 then
    begin
      var Text:= '';
      var MayDiffer:= False;
      for var C:= 0 to High(pChains) do
      begin
        var Differs: Boolean;
        var One:= DefaultIn(pChains[C], pRow.Props[I].Path, Differs);
        if (C > 0) and not SameText(One, Text) then
        begin
          Text:= '';
          Break;
        end;
        Text:= One;
        MayDiffer:= MayDiffer or Differs;
      end;
      pRow.Props[I].DefaultText:= Text;
      pRow.Props[I].DefaultMayDiffer:= MayDiffer and (Text <> '');
    end;
end;

procedure FindDefaults(const pStores: TArray<ISymbolStore>; const pForms: TComponentForms; const pRows: TArray<TCensusClass>);
begin
  if Length(pStores) = 0 then
    Exit;
  var Lib: ISymbolStore:= if Length(pStores) > 1 then pStores[1] else nil;
  var Chains:= NewDfmClassChains(pStores[0], Lib, SubObjects(pRows), True);
  var Places:= FirstPlaces(pForms);
  try
    for var Row in pRows do
    begin
      var Place: TFirstPlace;
      if (Row.Props = nil) or not Places.TryGetValue(LowerCase(Row.Name), Place) or Place.IsFrame then
        Continue;
      FillRow(Chains.ChainsOf(Row.Name, Place.FormPath), Row);
    end;
  finally
    Places.Free;
  end;
end;

end.
