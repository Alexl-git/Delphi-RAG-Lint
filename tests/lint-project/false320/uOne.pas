unit uOne;

{ unused-enum-value. TAnchor is declared in uTwo too: a property of either may be streamed. }

interface

uses
  System.Classes;

type
  TAnchor = (anLeft, anMid, anRight);
  TState = (stIdle, stBusy,
    stLast); // HIT unused-enum-value
  TTone = (tnLow, tnMid,
    tnHigh); // HIT unused-enum-value
  TSize = (szSmall, szNormal, szLarge);
  J_COLOR_SPACE = (JCS_UNKNOWN, JCS_GRAY, JCS_YCCK);
  cairo_status_t = (CAIRO_OK, CAIRO_NO_MEMORY, CAIRO_BAD);
  TAction = (acNone, acRun);
  TCap = (cpFlat, cpRound, cpSharp);
  TMix = (mxCopy, mxOver,
    mxXor); // HIT unused-enum-value
  TSetCap = function(pPen: Pointer; pWidth: Single;
    pCap: TCap): Integer; stdcall;
  TOnMix = function(pMix: TMix): Integer of object;
  TBox = class(TComponent)
  strict private
    FCap: TCap;
    FMix: TMix;
    FAnchor: TAnchor;
    FState: TState;
    FTone: TTone;
    FSpace: J_COLOR_SPACE;
    FStatus: cairo_status_t;
    FAction: TAction;
  public
    procedure Run(pSize: TSize);
  published
    property Anchor: TAnchor read FAnchor write FAnchor;
  end;

implementation

const
  WIDTHS: array [TSize] of Integer = (12, 19, 21);

procedure TBox.Run(pSize: TSize);
begin
  if (FAnchor = anMid) and (FState = stBusy) and (FTone = tnMid) then Tag:= WIDTHS[pSize];
  if pSize = szNormal then FSpace:= JCS_GRAY;
  if FSpace = JCS_GRAY then FStatus:= CAIRO_NO_MEMORY;
  if FStatus = CAIRO_NO_MEMORY then FAction:= acRun;
  if (FAction = acRun) and (FCap = cpRound) and (FMix = mxOver) then Tag:= 0;
end;

end.
