unit uDropSource;

{ unused-private-member: a private method that an interface of the class asks for (PREC28-B). }

interface

uses
  Winapi.Windows, Winapi.ActiveX;

type
  ICounter = interface
    ['{6F0C2B52-2A32-4B0C-9C0E-0E7E2F1B7A11}']
    function Total: Integer;
  end;
  TDragSource = class(TInterfacedObject, IDropSource)
  private
    function QueryContinueDrag(fEscapePressed: BOOL; grfKeyState: Longint): HResult; stdcall;
    function GiveFeedback(dwEffect: Longint): HResult; stdcall;
  end;
  TCounter = class(TInterfacedObject, ICounter)
  private
    function Total: Integer;
    function Spare: Integer; // HIT
  end;

implementation

function TDragSource.QueryContinueDrag(fEscapePressed: BOOL; grfKeyState: Longint): HResult;
begin
  Result := S_OK;
end;

function TDragSource.GiveFeedback(dwEffect: Longint): HResult;
begin
  Result := DRAGDROP_S_USEDEFAULTCURSORS;
end;

function TCounter.Total: Integer;
begin
  Result := 1;
end;

function TCounter.Spare: Integer;
begin
  Result := 2;
end;

end.
