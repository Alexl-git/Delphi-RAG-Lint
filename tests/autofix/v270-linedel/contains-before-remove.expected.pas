unit Fixture;

interface

procedure Run;

implementation

uses
  System.Generics.Collections;

procedure Run;
var
  D: TDictionary<string, Integer>;
begin
  D:= TDictionary<string, Integer>.Create;
  try
    D.Add('a', 1);
    D.Add('b', 1);
    D.Add('c', 1);
    D.Add('d', 1);
    D.Add('e', 1);
    D.Remove('a');
    D.Remove('b');
    D.Remove('c'); Writeln('two on a line ', D.Count);
    if D.ContainsKey('d') then // a note
      D.Remove('d');
    if D.ContainsKey('x') then
    begin
      {$IFDEF ALT}
      Writeln('alt');
      {$ENDIF}
      D.Remove('x');
    end;
    if D.Count > 0 then
      D.Remove('e');
    Writeln(D.Count);
  finally
    D.Free;
  end;
end;

end.
