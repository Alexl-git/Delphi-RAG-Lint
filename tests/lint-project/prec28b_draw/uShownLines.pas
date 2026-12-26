unit uShownLines;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Classes, Vcl.StdCtrls;

type
  TLevel = (lvLow, lvHigh);

procedure ShowAll(AList: TListBox; ALines: TStrings);
procedure FillAll(AList: TListBox; ALines: TStrings);
procedure FillLevels(AList: TListBox);

implementation

{ silent: every line is shown at once }
procedure ShowAll(AList: TListBox; ALines: TStrings);
var
  I: Integer;
begin
  for I := 0 to ALines.Count - 1 do
  begin
    AList.Items.Add(ALines[I]);
    AList.Update;
  end;
end;

procedure FillAll(AList: TListBox; ALines: TStrings);
var
  I: Integer;
begin
  for I := 0 to ALines.Count - 1 do
    AList.Items.Add(ALines[I]);  // HIT
end;

{ silent: two values }
procedure FillLevels(AList: TListBox);
var
  L: TLevel;
begin
  for L := Low(TLevel) to High(TLevel) do
    AList.Items.Add(Char(65 + Ord(L)));
end;

end.
