unit Mix;

{ 2.2 LSPS6: interface-object-mixing with an alias source the index cannot type. TWidget is declared nowhere the index
  sees, so only a DelphiLSP fact (a type deriving from TComponent, ignoring _AddRef / _Release) can silence the rule.
  Line markers: "// FIRE" = reports when a fact for that site is missing or the library cannot place the type;
  "// FACT" = the test writes a fact answering TLibControl (a TComponent descendant) for the alias source of that line;
  "// PLAINFACT" = the fact answers TLibPlain (no ref-counting escape). }

interface

type
  IThing = interface
    ['{6F1A3C52-8B1E-4E55-9D0A-3B2F0C7D1A11}']
    procedure Go;
  end;

procedure UseNoFact;
procedure UseComponentFact;
procedure UsePlainFact;

implementation

procedure UseNoFact;
var
  I: IThing;
  C: TWidget;
begin
  I:= C; // ALIAS NOFACT
  C.Free; // FIRE
end;

procedure UseComponentFact;
var
  I: IThing;
  C: TWidget;
begin
  I:= C; // ALIAS FACT
  C.Free; // FACT
end;

procedure UsePlainFact;
var
  I: IThing;
  C: TWidget;
begin
  I:= C; // ALIAS PLAINFACT
  C.Free; // FIRE
end;

end.
