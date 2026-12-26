unit DRagLint.MCP.AnswerCut;

{ 2.9 W3-6: the size limit of an MCP answer that is a JSON OBJECT (call_tree, happens_before, metrics, repair_order ...).
  DRagLint.MCP.CliTools.Bounded always cut an ARRAY answer; an object went out whole, however long. }

interface

/// <summary>Shortens a JSON object to a size by leaving out the last entries of its longest lists.</summary>
/// <param name="pJson">The document; anything but a JSON object comes back unchanged.</param>
/// <param name="pMaxChars">The size to reach, in characters.</param>
/// <param name="pNote">Which lists were cut and how many entries each keeps; '' when nothing was left out.</param>
/// <returns>pJson itself when it is short enough; without its layout when that is enough; otherwise with shorter lists.
/// Every member stays, a list keeps at least its first entry, and a total the document states stays the real total.</returns>
/// <remarks>The longest list is cut first; in a tree the lists nearest the root are cut before the deeper ones. A document
/// whose size is not in lists can stay longer than pMaxChars.</remarks>
function CutDocument(const pJson: string; pMaxChars: Integer; out pNote: string): string;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // dl:ok unused-unit-in-uses -- H2443: TJSONArray's inline routines need it in sight
  System.JSON;

{ The list to cut below pFrom: along the longest member of each object, the first list with two entries or more. pName is
  extended by the way there. nil when there is none. }
function LongestList(pFrom: TJSONValue; var pName: string): TJSONArray;
begin
  Result:= nil;
  while pFrom <> nil do
  begin
    if pFrom is TJSONArray then
    begin
      var List: TJSONArray:= TJSONArray(pFrom);
      if List.Count >= 2 then Exit(List);
      if List.Count = 0 then Exit;
      pFrom:= List.Items[0];
      Continue;
    end;
    if pFrom is not TJSONObject then Exit;
    var Longest: Integer:= 0;
    var Next: TJSONPair:= nil;
    for var Pair: TJSONPair in TJSONObject(pFrom) do
      if (Pair.JsonValue is TJSONArray) or (Pair.JsonValue is TJSONObject) then
      begin
        var Size: Integer:= Length(Pair.JsonValue.ToJSON);
        if Size <= Longest then Continue;
        Longest:= Size;
        Next:= Pair;
      end;
    if Next = nil then Exit;
    pName:= pName + (if pName = '' then '' else '.') + Next.JsonString.Value; // dl:ok concat-in-loop@6323 -- one step per level of the document
    pFrom:= Next.JsonValue;
  end;
end;

function CutDocument(const pJson: string; pMaxChars: Integer; out pNote: string): string;
begin
  Result:= pJson;
  pNote:= '';
  if Length(pJson) <= pMaxChars then Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if Doc is not TJSONObject then Exit;
    Result:= Doc.ToJSON;
    while Length(Result) > pMaxChars do
    begin
      var Name: string:= '';
      var List: TJSONArray:= LongestList(Doc, Name);
      if List = nil then Break;
      var Excess: Integer:= Length(Result) - pMaxChars;
      var Before: Integer:= List.Count;
      while (List.Count > 1) and (Excess > 0) do
      begin
        var Last: TJSONValue:= List.Remove(List.Count - 1);
        try
          Dec(Excess, Length(Last.ToJSON) + 1);
        finally
          Last.Free;
        end;
      end;
      pNote:= pNote + Format('%s%s: %d of %d', [if pNote = '' then '' else ', ', Name, List.Count, Before]); // dl:ok concat-in-loop@f7f3 -- one step per shortened list
      Result:= Doc.ToJSON;
    end;
  finally
    Doc.Free;
  end;
end;

end.
