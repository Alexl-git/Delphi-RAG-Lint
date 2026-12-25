unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
var
  S: string;
begin   
  S:= '''
    one   
    two
    ''';  
  Writeln(Length(S));	
end;

end.
