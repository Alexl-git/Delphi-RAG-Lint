unit uZeroGuard;

{ used-before-assignment: two tests of one number, the first one fills the record (PREC28-B). }

interface

type
  TPaint = record
    Context: Integer;
  end;

procedure PaintOwn(AWindow, AContext: Integer);
procedure PaintOther(AWindow, AContext: Integer);

implementation

function OpenPaint(AWindow: Integer; var APaint: TPaint): Integer; external 'user32.dll';
function ClosePaint(AWindow: Integer; const APaint: TPaint): Integer; external 'user32.dll';

procedure PaintOwn(AWindow, AContext: Integer);
var
  Paint: TPaint;
begin
  if AContext = 0 then
    OpenPaint(AWindow, Paint);
  if AContext = 0 then
    ClosePaint(AWindow, Paint);
end;

procedure PaintOther(AWindow, AContext: Integer);
var
  Paint: TPaint;
begin
  if AContext = 0 then
    OpenPaint(AWindow, Paint);
  if AContext <> 0 then
    ClosePaint(AWindow, Paint); // HIT
end;

end.
