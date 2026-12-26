unit Vendor.Frames;

interface

uses
  System.Generics.Collections;

type
  TFrame = class
  public
    Marks: TList<TObject>;
  end;

  TMark = class
  public
    constructor Create(AFrame: TFrame);
  end;

  TColourMark = class(TMark)
  public
    Colour: Integer;
  end;

implementation

constructor TMark.Create(AFrame: TFrame);
begin
  inherited Create;
  AFrame.Marks.Add(Self);
end;

end.
