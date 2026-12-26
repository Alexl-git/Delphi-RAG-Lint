unit Vendor.Styles;

interface

uses
  Vendor.Frames;

type
  TStyleFrame = Vendor.Frames.TFrame;

procedure Measured(out AFrame: TStyleFrame);

implementation

procedure Measured(out AFrame: TStyleFrame);
begin
  AFrame.Left := 1;
  AFrame.Right := 1;
end;

end.
