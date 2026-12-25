unit DRagLint.Doc.FromBase;

{ The documentation of a method that has none of its own: an override and the implementation of an interface method keep the
  contract of the base, so the text of the base is shown in its place, marked with the name of the base. `site`, the hover
  and get_symbol_doc read it here, so they never disagree. The way up is the dispatch edges of the index; a base in another
  index (the library) is not reached. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>The documentation to show for a symbol.</summary>
  TShownDoc = record
    /// <summary>The fields; what the documenter wrote for the symbol itself stays (its callers, its exceptions).</summary>
    Doc: TParsedDoc;
    /// <summary>The qualified name of the declaration the text comes from; '' when it is the symbol's own.</summary>
    InheritedFrom: string;
  end;

/// <summary>The documentation of a symbol, with the text of its base where it has none.</summary>
/// <param name="AStore">The index that holds the symbol; must not be nil.</param>
/// <param name="ASymbolId">The symbol.</param>
/// <returns>The own comment when a person wrote one without inheritdoc. Else the nearest base with text fills what is
/// missing: first the overridden method, then the interface methods, then their bases. An own text beside inheritdoc wins
/// over the text of the base, element by element.</returns>
function ShownDoc(const AStore: ISymbolStore; ASymbolId: Int64): TShownDoc;

/// <summary>ShownDoc for a tooltip: the summary ends with a line that names the base.</summary>
/// <param name="AStore">The index that holds the symbol; must not be nil.</param>
/// <param name="ASymbolId">The symbol.</param>
/// <returns>The fields; HasContent = False when neither the symbol nor a base has a comment.</returns>
function HoverDoc(const AStore: ISymbolStore; ASymbolId: Int64): TParsedDoc;

implementation

uses
  System.SysUtils
  , System.JSON
  , System.Generics.Collections
  , DRagLint.Doc.OwnText
  ;

const
  { bases looked at for one symbol }
  MAX_BASES = 60;
  CERTAIN = 'certain';
  KIND_OVERRIDE = 'override';
  J_NAME = 'name';
  J_TYPE = 'type';
  J_DESC = 'desc';
  LF = #10;

function ReadItems(const AJson: string): TJSONArray;
begin
  var LValue: TJSONValue:= TJSONObject.ParseJSONValue(AJson);
  if LValue is TJSONArray then Exit(TJSONArray(LValue));
  LValue.Free;
  Result:= TJSONArray.Create;
end;

function DescOf(const AItems: TJSONArray; const AKey, AName: string): string;
begin
  for var LItem: TJSONValue in AItems do
    if SameText(LItem.GetValue<string>(AKey, ''), AName) then Exit(OwnItemText(LItem.GetValue<string>(J_DESC, '')));
  Result:= '';
end;

{ The own items the base does not describe, then the items of the base a person described, each with the own description
  where there is one. }
function MergeItems(const AOwn, ABase, AKey: string): string;
begin
  var LOwn: TJSONArray:= ReadItems(AOwn);
  var LBase: TJSONArray:= ReadItems(ABase);
  var LMerged: TJSONArray:= TJSONArray.Create;
  try
    for var LItem: TJSONValue in LOwn do
      if DescOf(LBase, AKey, LItem.GetValue<string>(AKey, '')) = '' then LMerged.AddElement(TJSONValue(LItem.Clone));
    for var LItem: TJSONValue in LBase do
    begin
      var LName: string:= LItem.GetValue<string>(AKey, '');
      var LDesc: string:= DescOf(LBase, AKey, LName);
      if LDesc = '' then Continue;
      var LOwnDesc: string:= DescOf(LOwn, AKey, LName);
      LMerged.AddElement(TJSONObject.Create.AddPair(AKey, LName).AddPair(J_DESC, if LOwnDesc <> '' then LOwnDesc else LDesc));
    end;
    Result:= if LMerged.Count = 0 then AOwn else LMerged.ToJSON;
  finally
    LMerged.Free;
    LBase.Free;
    LOwn.Free;
  end;
end;

function FirstText(const AOwn, ABase: string): string;
begin
  Result:= if AOwn <> '' then AOwn else ABase;
end;

function Merge(const AOwn, ABase: TParsedDoc): TParsedDoc;
begin
  Result:= AOwn;
  if not AOwn.HasContent then Result.Format:= ABase.Format;
  Result.HasContent:= True;
  Result.Summary:= FirstText(OwnProse(AOwn.Summary), OwnProse(ABase.Summary));
  var LRemarks: string:= FirstText(OwnProse(AOwn.Remarks), OwnProse(ABase.Remarks));
  Result.Remarks:= (LRemarks + LF + FactsBlock(AOwn.Remarks)).Trim;
  var LReturns: string:= FirstText(OwnItemText(AOwn.ReturnsText), OwnItemText(ABase.ReturnsText));
  if LReturns <> '' then Result.ReturnsText:= LReturns;
  Result.ExampleText:= FirstText(OwnProse(AOwn.ExampleText), OwnProse(ABase.ExampleText));
  Result.ParamsJsonRaw:= MergeItems(AOwn.ParamsJsonRaw, ABase.ParamsJsonRaw, J_NAME);
  Result.ExceptionsJsonRaw:= MergeItems(AOwn.ExceptionsJsonRaw, ABase.ExceptionsJsonRaw, J_TYPE);
end;

{ The bases of a symbol the index is certain of: the overridden method in front of the interface methods. }
function BasesOf(const AStore: ISymbolStore; ASymbolId: Int64): TArray<TDispatchLink>;
begin
  Result:= nil;
  var LLinks: TArray<TDispatchLink>:= AStore.FindDispatchLinks(ASymbolId, True);
  for var LOverride: Boolean in [True, False] do
    for var LLink: TDispatchLink in LLinks do
      if (LLink.Confidence = CERTAIN) and ((LLink.Kind = KIND_OVERRIDE) = LOverride) then Result:= Result + [LLink];
end;

function ShownDoc(const AStore: ISymbolStore; ASymbolId: Int64): TShownDoc;
begin
  Result:= Default(TShownDoc);
  Result.Doc:= AStore.GetSymbolDoc(ASymbolId);
  if (DocStateOf(Result.Doc.RawBlock) = dsOwn) and not AsksForInherited(Result.Doc.RawBlock) then Exit;
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    LSeen.Add(ASymbolId, True);
    var LQueue: TArray<TDispatchLink>:= BasesOf(AStore, ASymbolId);
    var LNext: Integer:= 0;
    while (LNext < Length(LQueue)) and (LNext < MAX_BASES) do
    begin
      var LLink: TDispatchLink:= LQueue[LNext];
      Inc(LNext);
      if not LSeen.TryAdd(LLink.OtherId, True) then Continue;
      var LBase: TParsedDoc:= AStore.GetSymbolDoc(LLink.OtherId);
      if (DocStateOf(LBase.RawBlock) = dsOwn) and not AsksForInherited(LBase.RawBlock) then
      begin
        Result.Doc:= Merge(Result.Doc, LBase);
        Result.InheritedFrom:= LLink.OtherQName;
        Exit;
      end;
      LQueue:= LQueue + BasesOf(AStore, LLink.OtherId);
    end;
  finally
    LSeen.Free;
  end;
end;

function HoverDoc(const AStore: ISymbolStore; ASymbolId: Int64): TParsedDoc;
begin
  var LShown: TShownDoc:= ShownDoc(AStore, ASymbolId);
  Result:= LShown.Doc;
  if LShown.InheritedFrom <> '' then
    Result.Summary:= (Result.Summary + LF + Format('(inherited from %s)', [LShown.InheritedFrom])).Trim;
end;

end.
