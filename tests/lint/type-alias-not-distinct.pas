unit TypeAliasNotDistinct;

interface

uses
  System.Generics.Collections;

type
  TFoo = class end;
  TSystID = Int64;
  TCode = type string;
  TA = TSystID;  // HIT
  TB = TypeAliasNotDistinct.TCode;  // HIT
  TC = type TFoo;  // MISS
  TID = Integer;  // MISS
  TName = System.string;  // MISS
  TIntList = TList<Integer>;  // MISS
  TFooClass = class of TFoo;  // MISS
  TFooPtr = ^TFoo;  // MISS
  WTS_INFO_CLASS = _WTS_INFO_CLASS;  // MISS

implementation

end.