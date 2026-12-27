// overwrite-before-read: 0
unit Main;

{ TText is a string in Types and a number in the stranger }

interface

uses
  Types;

procedure Run(const AText: TText);

implementation

procedure Run(const AText: TText);
var
  Text: TText;
begin
  Text:= AText;
  Writeln(Text);
  Text:= '';
  Writeln('done');
end;

end.
