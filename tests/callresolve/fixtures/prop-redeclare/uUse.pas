unit uUse;

interface

uses uProp;

type
  TUse = class
  private
    FM: TMid;
    FL: TLeaf;
    FN: TNoAnc;
    FX: Integer;
  public
    procedure RedRead;
    procedure RedWrite;
    procedure RedTwice;
    procedure RedField;
    procedure RedIndex;
    procedure PartRead;
    procedure PartWrite;
    procedure ShadowRead;
    procedure LostRead;
    procedure DotRead;
    procedure DotWrite;
  end;

implementation

procedure TUse.RedRead; begin FX:= FM.Val; end;
procedure TUse.RedWrite; begin FM.Val:= 1; end;
procedure TUse.RedTwice; begin FX:= FL.Val; end;
procedure TUse.RedField; begin FX:= FM.Fld; end;
procedure TUse.RedIndex; begin FX:= FM.Items[0]; end;
procedure TUse.PartRead; begin FX:= FM.Part; end;
procedure TUse.PartWrite; begin FM.Part:= 1; end;
procedure TUse.ShadowRead; begin FX:= FL.Plain; end;
procedure TUse.LostRead; begin FX:= FN.Lost; end;
procedure TUse.DotRead; begin FX:= FM.Dot; end;
procedure TUse.DotWrite; begin FM.Dot:= 1; end;

end.
