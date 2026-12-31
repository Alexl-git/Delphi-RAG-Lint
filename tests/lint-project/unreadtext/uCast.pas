unit uCast;

interface

type
  THand = type Integer;

  TBox = class
    FHand: THand;
    procedure Plain(pHand: THand);
    procedure Local;
    procedure Off;
    procedure Member;
    {$IFDEF WIRED}
    {$I boxmembers.inc}
    {$ENDIF}
  end;

var
  GHand: THand;
  GSize: THand;
  GOff: THand;
  GFree: THand;

procedure Take(pHand: THand);

implementation

procedure Take(pHand: THand);
begin
  GHand := pHand;
end;

procedure TBox.Plain(pHand: THand);
begin
  Take(THand(pHand));
  Take(THand(GHand));
end;

procedure TBox.Local;
{$IFDEF WIRED}
{$I locals.inc}
{$ENDIF}
begin
  Take(THand(GSize));
end;

procedure TBox.Off;
{$IFDEF WIRED}
var
  GOff: Double;
{$ENDIF}
begin
  Take(THand(GOff));
end;

procedure TBox.Member;
begin
  Take(THand(FHand));
  Take(THand(GFree));
end;

end.
