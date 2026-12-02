unit HardcodedStringV163Excl;

{ v163 FP-TAIL163 (PROBE3 (b) hardcoded-string ~50 %): none of these statements may raise hardcoded-string. }

interface

procedure Work(AName: string; AID: Integer);

implementation

uses
  System.SysUtils;

procedure Work(AName: string; AID: Integer);
begin
  { test assertions: DUnit Check* / Fail, DUnitX Assert.* }
  Check('LookupList.Insert', False, 'server rejected the insert step');
  CheckEquals(1, AID, 'the row count after insert is wrong');
  CheckTrue(AID > 0, 'probe vanished between insert and delete');
  Fail('this branch must never run in the test');
  Assert.AreEqual(1, AID, 'the row count after delete is wrong');
  Assert.IsTrue(AID > 0, 'fresh station load returned no rows');
  { programmer-error exceptions: the message is for the developer }
  if AName = '' then raise EArgumentNilException.Create('the host argument is nil here');
  if AID < 0 then raise EArgumentOutOfRangeException.CreateFmt('histogram needs %d bins, got none', [AID]);
  raise ENotImplemented.Create('this branch is not implemented yet');
  raise EInvalidOperation.Create('connection freed from inside a stream sink');
  { code-location prefix: Routine: / TClass.Method: / Unit.Name: }
  raise EDatabaseError.Create('CompGroup2.ViewModel: MSCLIST metadata not in the cache');
  raise EDatabaseError.CreateFmt('TFieldsInfoFactory: unknown field type for field %s', [AName]);
  raise Exception.Create('PersistScanToDB: cannot reserve the scan id');
  AName:= 'BuildSchema: FOLDERS metadata not in the cache';
end;

end.