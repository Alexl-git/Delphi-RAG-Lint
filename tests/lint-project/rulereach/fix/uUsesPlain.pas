unit uUsesPlain;

{ unused-unit-in-uses: uLeafA and uLeafB stand on one line, so one run takes one of them; uLeafC shares its line with a comment. }

interface

type
  TPlain = class
    procedure Run;
  end;

implementation

uses
  uEmptyIf, uLeafA, uLeafB, { the shapes }
  uLeafC { the colours }, uLeafD;

procedure TPlain.Run;
begin
  Run(LEAF_D = 1, False);
end;

end.
