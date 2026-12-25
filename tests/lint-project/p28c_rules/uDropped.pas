unit uDropped;

interface

type
  TPainter = class
  protected
    function DoDraw(pWidth: Integer): Boolean; virtual;
  public
    function Draw(pWidth, pHeight: Integer): Boolean; overload;
    function Draw(pWidth: Integer): Boolean; overload;
    function Doubled(pWidth: Integer): Integer;
  end;

  TScreenPainter = class(TPainter)
  protected
    function DoDraw(pWidth: Integer): Boolean; override;
  end;

procedure Paint(pPainter: TPainter);

implementation

function TPainter.Draw(pWidth, pHeight: Integer): Boolean;
begin
  Result := Draw(pWidth * pHeight);
end;

function TPainter.DoDraw(pWidth: Integer): Boolean;
begin
  Result := False;
end;

function TScreenPainter.DoDraw(pWidth: Integer): Boolean;
begin
  Writeln(pWidth);
  Result := True;
end;

function TPainter.Draw(pWidth: Integer): Boolean;
begin
  Result := DoDraw(pWidth);
end;

function TPainter.Doubled(pWidth: Integer): Integer;
begin
  Result := pWidth * 2;
end;

procedure Paint(pPainter: TPainter);
begin
  pPainter.Draw(8);
  pPainter.Draw(8, 9);
  pPainter.Doubled(8); // HIT
end;

end.
