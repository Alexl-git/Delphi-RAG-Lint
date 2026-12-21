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

procedure Y;  // dl:ok empty-procedure-body@ae0a -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
end;

procedure Unhook;
begin
  Y; // ENC:uMb3.Unhook
end;

procedure THooks.Unhook;  // dl:ok method-could-be-static@8f01 -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  Y; // ENC:uMb3.THooks.Unhook
end;

procedure Hook;
begin
  Y; // ENC:uMb3.Hook
end;

procedure THooks.Hook;  // dl:ok method-could-be-static@f832 -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  Y; // ENC:uMb3.THooks.Hook
end;

end.
