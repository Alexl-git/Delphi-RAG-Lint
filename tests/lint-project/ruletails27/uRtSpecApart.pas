unit uRtSpecApart;

{ The implementor of uRtSpec.IApart in another unit: the interface stays reported. }

interface

uses
  uRtSpec;

type
  TApart = class(TInterfacedObject, IApart)
  end;

implementation

end.
