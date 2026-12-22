unit uFfOther;

{ Fixture of DLTester twin DLT.T2k1.Flow (1.56 lane FIX-FLOW): the noreturn callee lives
  in ANOTHER unit than its caller, directive on the interface declaration only. }

interface

procedure Fail(const AText: string); noreturn;

implementation

uses
  System.SysUtils;

procedure Fail(const AText: string);
begin
  raise Exception.Create(AText);
end;

end.
