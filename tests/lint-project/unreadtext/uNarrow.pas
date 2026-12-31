unit uNarrow;

interface

type
  TBase = class
  private
    FCount: Integer;
  public
    property Count: Integer read FCount;
    procedure Beep;
  end;

  TWide = class(TBase)
  public
    {$I widemembers.inc}
    procedure Wide;
  end;

  TPlain = class(TBase)
  public
    procedure Plain;
  end;

  TOnPlain = procedure(const pItem: TPlain);

procedure ShowInc(const pItem: TPlain);
procedure ShowOff(const pItem: TPlain);
procedure ShowCalled(const pItem: TPlain);
procedure ShowWide(const pItem: TWide);
procedure ShowGood(const pItem: TPlain);

var
  OnPlain: TOnPlain;

implementation

procedure TBase.Beep;
begin
  FCount := 1;
end;

procedure TWide.Wide;
begin
  Beep;
end;

procedure TPlain.Plain;
begin
  Beep;
end;

procedure ShowInc(const pItem: TPlain);
begin
  pItem.Beep;
end;

procedure ShowOff(const pItem: TPlain);
begin
  pItem.Beep;
end;

procedure ShowCalled(const pItem: TPlain);
begin
  pItem.Beep;
end;

procedure ShowWide(const pItem: TWide);
begin
  if pItem.Count > 0 then Exit;
end;

procedure ShowGood(const pItem: TPlain);
begin
  pItem.Beep;
end;

procedure Wire;
begin
  {$I wire.inc}
  {$IFDEF WIRED}
  OnPlain := ShowOff;
  ShowCalled(nil);
  {$ENDIF}
end;

initialization
  Wire;

end.
