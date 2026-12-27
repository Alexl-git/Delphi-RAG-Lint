unit Builders;
interface
uses System.SysUtils;
type
  TText = record
    Value: string;
    class operator Implicit(const A: TText): string;
  end;
  TMyBuilder = class(TStringBuilder)
    function ToString: string; override;
  end;
  TOwner = class
  private
    FB: TStringBuilder;
  public
    function HField(const A: string): string;
    function HAliasField(const A: string): string;
    function HAliasCall(const A: string): string;
    function HSelfProp(const A: string): string;
    procedure HKeep;
    function HHand: TStringBuilder;
    property B: TStringBuilder read FB;
  end;
var
  GCount: Integer;
  GShared: TStringBuilder;
function Next: Integer;
procedure Show(A: TObject);
function Tell(A: Integer): TObject;
function EBuild(const A: string; N: Integer): string;
function EChain(const A: string; N: Integer): string;
function ELines(const A: TArray<string>): string;
function ETwo(const A: string): string;
function EResult(const A: string): string;
function HObject(A: TObject): string;
function HBoolean(A: Boolean): string;
function HRecord(const A: TText): string;
function HEnum(const A: TText): string;
function HCompare(A, B: Integer): string;
function HNext: string;
function HTell: string;
procedure HParam(AB: TStringBuilder; const A: string);
procedure HParamChain(AB: TStringBuilder; const A: string);
function HAlias(AB: TStringBuilder; const A: string): string;
function HGlobal(const A: string): string;
function HProp(AO: TOwner; const A: string): string;
function HDescendant(const A: string): string;
function HMade(const A: string): string;
function HCastMade(const A: string): string;
procedure HPassed;
function HTwins(const A: string; AO: TObject): string;
function HNested(const A: string): string;
function HMaybe(AB: TStringBuilder; const A: string): string;
function HAliasProp(AO: TOwner; const A: string): string;
implementation
class operator TText.Implicit(const A: TText): string;
begin
  Inc(GCount);
  Result:= A.Value;
end;
function TMyBuilder.ToString: string;
begin
  Inc(GCount);
  Result:= inherited ToString;
end;
function Next: Integer;
begin
  Inc(GCount);
  Result:= GCount;
end;
procedure Show(A: TObject);
begin
  if A <> nil then Inc(GCount);
end;
function Tell(A: Integer): TObject;
begin
  Result:= nil;
end;
function EBuild(const A: string; N: Integer): string;
var
  B: TStringBuilder;
begin
  B:= TStringBuilder.Create;
  try
    B.Append(A);
    B.Append(N);
    B.Append(' ').Append(A[1]);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;
function EChain(const A: string; N: Integer): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create(Length(A) + 1);
  try
    B.Append(IntToStr(N)).Append(', ').AppendLine(IntToStr(N) + #13 + A);
    B.AppendLine;
    if B.Length > 2 then B.Length:= B.Length - 2;
    Result:= B.ToString;
  finally
    FreeAndNil(B);
  end;
end;
function ELines(const A: TArray<string>): string;
begin
  var B:= TStringBuilder.Create;
  try
    for var S: string in A do B.AppendLine(S);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;
function ETwo(const A: string): string;
var
  B, C: TStringBuilder;
begin
  B:= TStringBuilder.Create;
  C:= TStringBuilder.Create(A);
  B.Append((A + 'x')).Append(Length(A) * 2 div 3);
  C.Clear;
  Result:= B.ToString + C.ToString;
  B.Free;
  C.Free;
end;
function EResult(const A: string): string;
begin
  Result:= A;
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(Result);
  Result:= B.ToString;
  B.Free;
end;
function HObject(A: TObject): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(A);
  Result:= B.ToString;
  B.Free;
end;
function HBoolean(A: Boolean): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(A);
  Result:= B.ToString;
  B.Free;
end;
function HRecord(const A: TText): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(A);
  Result:= B.ToString;
  B.Free;
end;
function HEnum(const A: TText): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create(A);
  Result:= B.ToString;
  B.Free;
end;
function HCompare(A, B: Integer): string;
begin
  var C: TStringBuilder:= TStringBuilder.Create;
  C.Append(A = B);
  Result:= C.ToString;
  C.Free;
end;
function HNext: string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(Next);
  Result:= B.ToString;
  B.Free;
end;
function HTell: string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  B.Append(Tell(1));
  Result:= B.ToString;
  B.Free;
end;
procedure HParam(AB: TStringBuilder; const A: string);
begin
  AB.Append(A);
end;
procedure HParamChain(AB: TStringBuilder; const A: string);
begin
  AB.Append(A).Append('x');
end;
function HAlias(AB: TStringBuilder; const A: string): string;
var
  B: TStringBuilder;
begin
  B:= AB;
  B.Append(A);
  Result:= A;
end;
function HGlobal(const A: string): string;
begin
  GShared.Append(A);
  Result:= A;
end;
function HProp(AO: TOwner; const A: string): string;
begin
  AO.B.Append(A);
  Result:= A;
end;
function HAliasProp(AO: TOwner; const A: string): string;
begin
  var B: TStringBuilder:= AO.B;
  B.Append(A);
  Result:= A;
end;
function HDescendant(const A: string): string;
var
  B: TStringBuilder;
begin
  B:= TMyBuilder.Create;
  B.Append(A);
  Result:= B.ToString;
  B.Free;
end;
function HMade(const A: string): string;
var
  B: TStringBuilder;
begin
  B:= TStringBuilder.Create;
  B.Free;
  B:= TMyBuilder.Create;
  Result:= B.ToString;
  B.Free;
end;
function HCastMade(const A: string): string;
var
  B: TStringBuilder;
begin
  B:= TStringBuilder(TMyBuilder.Create);
  Result:= B.ToString;
  B.Free;
end;
procedure HPassed;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  Show(B);
  Writeln(B.ToString);
end;
function HTwins(const A: string; AO: TObject): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  if A <> '' then
  begin
    var X: string:= A;
    B.Append(X);
  end
  else
  begin
    var X: TObject:= AO;
    B.Append(X);
  end;
  Result:= B.ToString;
  B.Free;
end;
function HNested(const A: string): string;
var
  B: TStringBuilder;
  procedure Swap;
  begin
    B:= GShared;
  end;
begin
  B:= TStringBuilder.Create;
  Swap;
  B.Append(A);
  Result:= A;
end;
function HMaybe(AB: TStringBuilder; const A: string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  if A = '' then B:= AB;
  B.Append(A);
  Result:= A;
end;
function TOwner.HField(const A: string): string;
begin
  FB.Append(A);
  Result:= A;
end;
function TOwner.HAliasField(const A: string): string;
begin
  var C: TStringBuilder:= FB;
  C.Append(A);
  Result:= A;
end;
function TOwner.HAliasCall(const A: string): string;
begin
  var C: TStringBuilder:= FB.Append('');
  C.Append(A);
  Result:= A;
end;
function TOwner.HSelfProp(const A: string): string;
begin
  B.Append(A);
  Result:= A;
end;
procedure TOwner.HKeep;
begin
  FB:= TStringBuilder.Create;
  FB.Clear;
end;
function TOwner.HHand: TStringBuilder;
begin
  Result:= FB;
  Result.Append('x');
end;
end.
