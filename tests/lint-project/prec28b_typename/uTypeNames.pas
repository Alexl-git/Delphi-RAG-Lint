unit uTypeNames;

{ type-name-prefix: the lower-case p is the pointer prefix, underscores before the T keep it (PREC28-B). }

interface

uses
  System.Classes;

type
  TBlock = record
    Size: Integer;
  end;
  pBlockType = ^TBlock;
  hBlock = ^TBlock; // HIT
  TStreamHolder = class
    Stream: TMemoryStream;
  end;
  __TStreamHolder = class(TStreamHolder);
  Holder = class // HIT
  end;
  _Holder = class // HIT
  end;

implementation

end.