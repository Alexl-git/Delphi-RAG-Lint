unit uMb2;

{ Same declarations as uMb1, the METHOD body first, a function this time. }

interface

function Unhook(pA: Integer): Boolean;

implementation

type
  THooks = class
  public
    function Unhook(pA: Integer): Boolean;
  end;

procedure Y;
begin
end;

function THooks.Unhook(pA: Integer): Boolean;
begin
  Y; // ENC:uMb2.THooks.Unhook
  Result:= True;
end;

function Unhook(pA: Integer): Boolean;
begin
  Y; // ENC:uMb2.Unhook
  Result:= False;
end;

end.
