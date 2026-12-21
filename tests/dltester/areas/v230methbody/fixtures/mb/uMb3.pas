unit uMb3;

{ Controls: the class in the interface before the free declaration, and an
  implementation-only free routine named like a method. }

interface

type
  THooks = class
  public
    procedure Unhook;
    procedure Hook;
  end;

procedure Unhook;

implementation

procedure Y;
begin
end;

procedure Unhook;
begin
  Y; // ENC:uMb3.Unhook
end;

procedure THooks.Unhook;
begin
  Y; // ENC:uMb3.THooks.Unhook
end;

procedure Hook;
begin
  Y; // ENC:uMb3.Hook
end;

procedure THooks.Hook;
begin
  Y; // ENC:uMb3.THooks.Hook
end;

end.
