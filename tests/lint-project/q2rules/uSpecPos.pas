unit uSpecPos;

{ Q2RULES fixture: two speculative abstractions.
  * IOnlyOne has exactly ONE implementor (TOnlyOne).
  * TLonelyBase has exactly ONE direct descendant (TLonelyHeir).
  Each base declaration line is tagged EXPECT. }

interface

type
  IOnlyOne = interface // EXPECT speculative-generality
    ['{6B1F8D52-3C0A-4E7B-9A21-5D4C8E7F1A01}']
    procedure Go;
  end;

  TOnlyOne = class(TInterfacedObject, IOnlyOne)
    procedure Go;
  end;

  TLonelyBase = class // EXPECT speculative-generality
    procedure Run; virtual;
  end;

  TLonelyHeir = class(TLonelyBase)
    procedure Run; override;
  end;

implementation

var
  GSink: Integer;

procedure TOnlyOne.Go;
begin
  GSink:= 1;
end;

procedure TLonelyBase.Run;
begin
  GSink:= 2;
end;

procedure TLonelyHeir.Run;
begin
  inherited Run;
  GSink:= GSink + 1;
end;

end.
