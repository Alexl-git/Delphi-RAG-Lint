unit Vcl.ExtCtrls;

interface

uses
  System.Classes, Vcl.Graphics;

type
  TBevelCut = (bvNone, bvLowered, bvRaised, bvSpace);

  { as the VCL declares them: the clause stands in the custom class, the class of the palette only publishes }
  TCustomPanel = class(TComponent)
  private
    FBevelOuter: TBevelCut;
    FColor: Integer;
    FCaption: string;
    function IsColorStored: Boolean;
  protected
    property BevelOuter: TBevelCut read FBevelOuter write FBevelOuter default bvRaised;
    property Color: Integer read FColor write FColor stored IsColorStored default clBtnFace;
    property Caption: string read FCaption write FCaption;
  end;

  TPanel = class(TCustomPanel)
  published
    property BevelOuter;
    property Caption;
    property Color;
  end;

  TColumnItem = class(TPersistent)
  end;

  TList2 = class(TComponent)
  private
    FColumns: TColumnItem;
    FLeft: Integer;
    FTag: Integer;
  published
    property Columns: TColumnItem read FColumns write FColumns;
    property Left: Integer read FLeft write FLeft;
    property Tag: Integer read FTag write FTag default 0;
  end;

implementation

function TCustomPanel.IsColorStored: Boolean;
begin
  Result:= FColor <> 0;
end;

end.
