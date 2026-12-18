unit FixpointExternal;

{ 1.70.1 DOCFIX fixture (ORM3 COMMON uPipesBase shape): a full declaration followed by its signature-less
  `external` completion clause. The clause is the same routine, not an overload, and it has no result type
  of its own to document. AddAce is the positive control: a real external overload pair. }

interface

type
  TAclRec = record
    Size: Integer;
  end;

function InitAcl(var pAcl: TAclRec; nAclLength, dwAclRevision: Cardinal): LongBool; stdcall;
function InitAcl; external 'advapi32.dll' name 'InitializeAcl';

function AddAce(var pAcl: TAclRec): LongBool; overload; stdcall; external 'advapi32.dll' name 'AddAce1';
function AddAce(var pAcl: TAclRec; pMask: Cardinal): LongBool; overload; stdcall; external 'advapi32.dll' name 'AddAce2';

/// <summary>Calls both routines.</summary>
procedure UseAcl;

implementation

procedure UseAcl;
var
  A: TAclRec;
begin
  InitAcl(A, 0, 2);
  AddAce(A);
  AddAce(A, 1);
end;

end.