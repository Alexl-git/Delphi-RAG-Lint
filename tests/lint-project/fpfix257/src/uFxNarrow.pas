unit uFxNarrow;

{ argument-narrows: a NativeInt Tag handed to an Integer parameter is no narrowing; an Int64 variable is (positive control). }

interface

uses
  uFxBase;

procedure FxTagTests(ATagged: TFxTagged; AWide: Int64);

implementation

procedure FxTagTests(ATagged: TFxTagged; AWide: Int64);
begin
  FxTakeInt(ATagged.Tag);  // CONTROL-NARROW-TAG
  FxTakeInt(AWide);  // TRIGGER-NARROW-WIDE
end;

end.
