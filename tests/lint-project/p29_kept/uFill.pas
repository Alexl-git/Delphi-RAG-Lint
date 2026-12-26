unit uFill;

{ Lists that repaint for every line although the shape looks like one the rule leaves out. }

interface

implementation

procedure Fill(cbNames: TListBox; cbKinds: TComboBox; Names: TStrings);
var
  I: Integer;
begin
  for I:= 0 to Names.Count - 1 do
    cbNames.Items.Add(Names[I]); // HIT
  for I:= 0 to Names.Count - 1 do
    cbKinds.Items.Add(Names[I]);
end;

procedure FillUntil(lstNames: TListBox; Names: TStrings);
var
  I: Integer;
begin
  for I:= 0 to Names.Count - 1 do
  begin
    lstNames.Items.Add(Names[I]); // HIT
    if Names[I] = '' then
    begin
      lstNames.Items.Add('end');
      Break;
    end;
  end;
end;

end.
