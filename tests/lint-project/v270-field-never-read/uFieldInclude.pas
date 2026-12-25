unit uFieldInclude;

{ field-written-never-read: the only read of FShown stands in an include file; FHidden has none. }

interface

type
  TIncluded = class
  private
    FShown: Integer;
    FHidden: Integer;               // HIT
  public
    procedure Fill;
    procedure Show;
  end;

implementation

procedure TIncluded.Fill;
begin
  FShown:= 1;
  FHidden:= 1;
end;

{$I uFieldInclude.inc}

end.
