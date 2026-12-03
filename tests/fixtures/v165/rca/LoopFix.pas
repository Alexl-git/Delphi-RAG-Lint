unit LoopFix;

interface

implementation

uses
  System.Classes;

procedure Fixable(List: TStringList);
var
  b: Byte;
  n: Integer;
begin
  for b := 0 to List.Count - 1 do
    Inc(n);
  for b := List.Count - 1 downto 0 do
    Inc(n);
end;

procedure SharedDecl(List: TStringList);
var
  i, j: Byte;
begin
  for i := 0 to List.Count - 1 do
    j := i;
end;

procedure PassedOn(List: TStringList);
var
  w: Word;
begin
  for w := 0 to List.Count - 1 do
    Consume(w);
end;

procedure PassedNested(List: TStringList);
var
  nx: Byte;
begin
  for nx := 0 to List.Count - 1 do
    Consume(Other(1), nx);
end;

procedure PassedMultiLine(List: TStringList);
var
  ml: Byte;
begin
  for ml := 0 to List.Count - 1 do
    Consume(Other(1),
      ml);
end;
end.
