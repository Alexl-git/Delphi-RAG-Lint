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

procedure Y;  // dl:ok empty-procedure-body@ae0a -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
end;

procedure Unhook(pA: Integer);  // dl:ok unused-parameter@0a5c -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  Y; // ENC:uMb1.Unhook
end;

procedure THooks.Unhook(pA: Integer);  // dl:ok unused-parameter@baef, method-could-be-static@baef -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  Y; // ENC:uMb1.THooks.Unhook
end;

end.
