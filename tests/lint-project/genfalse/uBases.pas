unit uBases;

{ FALSE318B: speculative-generality. The heirs are in uHeirs, but for the pairs TCustomX and TX. }

interface

type
  TPart = class
  protected
    procedure Hidden;
  end;

  TPartKept = class
  protected
    procedure Hidden;
  end;

  TMade = class // HIT speculative-generality
    procedure Go;
  end;

  TAsked = class // HIT speculative-generality
    procedure Go;
  end;

  TGrown = class // HIT speculative-generality
    procedure Go;
  end;

  TIdle = class // HIT speculative-generality
    procedure Go;
  end;

  TSigned = class // HIT speculative-generality
    procedure Go;
  end;

  TCustomBox = class
  private
    FWidth: Integer;
  protected
    property Width: Integer read FWidth write FWidth;
  end;

  TBox = class(TCustomBox)
  published
    property Width;
  end;

  TCustomLid = class // HIT speculative-generality
    procedure Go;
  end;

  TLid = class(TCustomLid)
    procedure Open;
  end;

implementation

var
  GCount: Integer;

procedure TPart.Hidden;
begin
  GCount:= 1;
end;

procedure TPartKept.Hidden;
begin
  GCount:= 2;
end;

procedure TMade.Go;
begin
  GCount:= 3;
end;

procedure TAsked.Go;
begin
  GCount:= 4;
end;

procedure TGrown.Go;
begin
  GCount:= 5;
end;

procedure TIdle.Go;
begin
  GCount:= 6;
end;

procedure TSigned.Go;
begin
  GCount:= 9;
end;

procedure TCustomLid.Go;
begin
  GCount:= 7;
end;

procedure TLid.Open;
begin
  GCount:= 8;
end;

end.
