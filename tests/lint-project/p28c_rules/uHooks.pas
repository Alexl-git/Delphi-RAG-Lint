unit uHooks;

interface

uses
  System.Classes;

type
  TPort = class
  private
    FItems: TList;
  public
    function Ready: Boolean; virtual;
    function Keep(pItem: Pointer): Boolean;
    function Twice(pValue: Integer): Integer;
  end;

  TNetPort = class(TPort)
  public
    function Ready: Boolean; override;
  end;

implementation

function TPort.Ready: Boolean;
begin
  Result := True;
end;

function TPort.Keep(pItem: Pointer): Boolean;
begin
  FItems.Insert(0, pItem);
  Result := True;
end;

function TPort.Twice(pValue: Integer): Integer;
begin
  Result := pValue * 2;
end;

function Later(const pValue: Double): Double;
{$IFDEF USE_INLINE} inline; {$ENDIF}
begin
  Result := pValue + 1;
end;

function TNetPort.Ready: Boolean;
begin
  inherited Ready;
  Keep(Self);
  Twice(3); // HIT
  Later(1.5); // HIT
  Result := False;
end;

end.
