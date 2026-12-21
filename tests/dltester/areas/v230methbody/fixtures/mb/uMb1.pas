unit uMb1;

{ EurekaLog EHook shape: the free routine is declared in the interface, the class with a
  same-name method in the implementation, and the FREE body comes first. }

interface

procedure Unhook(pA: Integer);

implementation

type
  THooks = class
  public
    procedure Unhook(pA: Integer);
  end;

procedure Y;
begin
end;

procedure Unhook(pA: Integer);
begin
  Y; // ENC:uMb1.Unhook
end;

procedure THooks.Unhook(pA: Integer);
begin
  Y; // ENC:uMb1.THooks.Unhook
end;

end.
