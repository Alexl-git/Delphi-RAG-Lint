unit uPaint;

{ used-before-assignment: EndPaint of a handler that paints into the DC of the message or into its own (PREC28-B). }

interface

type
  TPaintInfo = record
    Dc: Integer;
    Erase: Boolean;
  end;

function BeginPaint(AWnd: Integer; var AInfo: TPaintInfo): Integer;
procedure EndPaint(AWnd: Integer; const AInfo: TPaintInfo);
procedure DrawAll(AWnd, AMessageDc: Integer);
procedure DrawNone(AWnd, AMessageDc: Integer);

implementation

function BeginPaint(AWnd: Integer; var AInfo: TPaintInfo): Integer;
begin
  AInfo.Dc := AWnd;
  AInfo.Erase := False;
  Result := AWnd;
end;

procedure EndPaint(AWnd: Integer; const AInfo: TPaintInfo);
begin
  Writeln(AWnd, AInfo.Dc);
end;

procedure DrawAll(AWnd, AMessageDc: Integer);
var
  Dc: Integer;
  Info: TPaintInfo;
begin
  Dc := AMessageDc;
  if Dc = 0 then
    Dc := BeginPaint(AWnd, Info);
  Writeln(Dc);
  if AMessageDc = 0 then
    EndPaint(AWnd, Info);
end;

procedure DrawNone(AWnd, AMessageDc: Integer);
var
  Info: TPaintInfo;
begin
  if AMessageDc = 0 then
    EndPaint(AWnd, Info); // HIT
end;

end.
