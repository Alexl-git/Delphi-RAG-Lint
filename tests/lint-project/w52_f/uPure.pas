unit uPure;

interface

uses
  System.Classes;

type
  TBill = class
  private
    FSum: Double;
    FLog: TStringList;
  public
    function Total(A: Double): Double;
    function Joined(const S: string): Integer;
    function Noted(A: Integer): Integer;
    procedure Run;
  end;

implementation

function TBill.Total(A: Double): Double;
begin
  {$IFDEF TRACE_ALL}
  A:= A + 0;
  {$ENDIF}
  Result:= FSum + A;
end;

function TBill.Joined(const S: string): Integer;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    L.Add(S);
    Result:= L.Count;
  finally
    L.Free;
  end;
end;

function TBill.Noted(A: Integer): Integer;
begin
  FLog.Add('x');
  Result:= A;
end;

procedure TBill.Run;
begin
  Total(1); // HIT discarded-effect-free-result
  Joined('a');
  Noted(1); // OK discarded-effect-free-result
end;

end.
