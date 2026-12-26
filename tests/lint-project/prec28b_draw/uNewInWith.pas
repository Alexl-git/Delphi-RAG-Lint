unit uNewInWith;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Classes;

type
  TBox = class
  public
    Width: Integer;
    Caption: string;
    procedure Paint;
  end;
  THolder = class
  private
    FBox: TBox;
  public
    Width: Integer;
    Caption: string;
    procedure Paint;
    procedure Fresh(AWidth: Integer);
    procedure Copied;
    procedure Kept;
  end;

implementation

procedure TBox.Paint;
begin
  Inc(Width);
end;

procedure THolder.Paint;
begin
  Inc(Width);
end;

{ silent: the block is there to fill the new object }
procedure THolder.Fresh(AWidth: Integer);
begin
  with TBox.Create do
  try
    Width := AWidth;
    Paint;
  finally
    Free;
  end;
end;

procedure THolder.Copied;
begin
  with TBox.Create do
  try
    Caption := Caption;  // HIT
  finally
    Free;
  end;
end;

procedure THolder.Kept;
begin
  with FBox do
    Paint;  // HIT
end;

end.
