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

procedure Y;  // dl:ok empty-procedure-body@ae0a -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
end;

function THooks.Unhook(pA: Integer): Boolean;  // dl:ok unused-parameter@e736, method-could-be-static@e736 -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  Y; // ENC:uMb2.THooks.Unhook
  Result:= True;
end;

function Unhook(pA: Integer): Boolean;  // dl:ok unused-parameter@b740 -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  Y; // ENC:uMb2.Unhook
  Result:= False;
end;

end.
