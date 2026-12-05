unit RcfTwoUnit;

interface

procedure RunAll;

implementation
var
  GCount: Integer;
  GText: string;

procedure RunAll;
begin
  GCount:= 1;  
  // count 
    
  GText:= '''
    keep  
    '''; 
  GCount:= GCount + Length(GText);	
end;

end.