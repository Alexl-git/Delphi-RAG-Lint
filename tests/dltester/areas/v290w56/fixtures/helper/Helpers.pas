unit Helpers;
{ A class helper has an Append of its own: it counts and hands on another builder. }
interface
uses System.SysUtils;
type
  TNumber = record
    Value: Integer;
  end;
  TBuilderHelper = class helper for TStringBuilder
    function Append(const A: TNumber): TStringBuilder; overload;
  end;
var
  GCount: Integer;
  GShared: TStringBuilder;
function HHelper(const A: TNumber): string;
function HHelperChain(const A: TNumber): string;
implementation
function TBuilderHelper.Append(const A: TNumber): TStringBuilder;
begin
  Inc(GCount);
  Result:= GShared;
end;
function HHelper(const A: TNumber): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(A);
  Result:= B.ToString;
  B.Free;
end;
function HHelperChain(const A: TNumber): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(A).Append('x');
  Result:= B.ToString;
  B.Free;
end;
end.
