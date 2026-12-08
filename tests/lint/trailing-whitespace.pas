unit TrailingWhitespaceFixture;
{ trailing-whitespace (v167 RC-F2): a line that ends in a space or a TAB; ''' string content is data. }

interface

implementation

procedure Run;
var
  X: Integer;
  S: string;
begin
  X := 1;  
  // comment 
  X := 2;
  S := '''
    keep these  
    ''';
  X := 3;	
    
  S := ' ';
end;

end.