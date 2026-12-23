unit uFxMirrorBase;

{ FPFIX25-7 fixture: TCPoint mirrors a C struct (all-lower-case fields kept from the C header); TFxMixedRec has a mixed-case field; TFxPlainThing is an ordinary class. }

interface

type
  TCPoint = record
    row   : Cardinal;
    column: Cardinal;
  end;

  TFxMixedRec = record
    rowId: Integer;
  end;

  TFxPlainThing = class(TObject)
  public
    count: Integer;
  end;

implementation

end.
