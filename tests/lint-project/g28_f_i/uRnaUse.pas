unit uRnaUse;

{ Two records are named TRnaInfo, one of them inside a class. The with block writes the one of uRnaReal. }

interface

uses
  uRnaBox, uRnaReal;

type
  TRnaUse = class
  private
    FInfo: TRnaInfo; // OK read-never-assigned
  public
    procedure Go;
  end;

implementation

procedure TRnaUse.Go;
begin
  with FInfo do
  begin
    Size := 8;
    Mask := 1;
  end;
  Show(FInfo);
end;

end.
