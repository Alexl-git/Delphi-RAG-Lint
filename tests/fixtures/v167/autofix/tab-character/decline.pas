unit RcfTwoUnit;

interface

procedure RunAll;

implementation
var
  GText: string;

procedure RunAll;
begin
  GText:= 'a	b';
  GText:= '''
	keep
	''';
end;

end.