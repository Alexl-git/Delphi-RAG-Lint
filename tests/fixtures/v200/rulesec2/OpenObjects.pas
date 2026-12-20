unit OpenObjects;

{ Fixture of world-access-dacl and named-pipe-default-security: every FIRE line reports, nothing else does. }

interface

uses
  Winapi.Windows, Winapi.AccCtrl, Winapi.AclAPI, System.SysUtils;

implementation

const
  PIPE_NAME = '\\.\pipe\fixture';
  WORLD_SDDL = 'D:(A;OICI;GA;;;WD)'; // FIRE world-access-dacl
  OWNER_SDDL = 'D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GA;;;OW)'; // NEAR-MISS system, administrators, owner
  READ_SDDL = 'D:(A;;GR;;;WD)(A;;GA;;;BA)'; // NEAR-MISS everyone may only read
  DENY_SDDL = 'D:(D;;GA;;;AN)(A;;GA;;;BA)'; // NEAR-MISS a deny entry
  HEX_SDDL = 'D:P(A;;0x1f01ff;;;S-1-1-0)'; // FIRE world-access-dacl
  OPEN_SDDL = 'D:NO_ACCESS_CONTROL'; // FIRE world-access-dacl

procedure NullDacl;
var
  SA: TSecurityAttributes;
  SD: TSecurityDescriptor;
begin
  InitializeSecurityDescriptor(@SD, SECURITY_DESCRIPTOR_REVISION);
  SetSecurityDescriptorDacl(@SD, True, nil, False); // FIRE world-access-dacl
  SA.lpSecurityDescriptor := @SD;
  CreateMutex(@SA, False, 'Global\fixture');
end;

procedure NullDaclCast;
var
  SD: TSecurityDescriptor;
begin
  SetSecurityDescriptorDacl(@SD, BOOL(1), PACL(nil), False); // FIRE world-access-dacl
end;

procedure RealDacl(AAcl: PACL);
var
  SD: TSecurityDescriptor;
begin
  SetSecurityDescriptorDacl(@SD, True, AAcl, False); // NEAR-MISS a real list
  SetSecurityDescriptorDacl(@SD, False, nil, False); // NEAR-MISS no list present: the default one applies
end;

procedure Everyone(AName: string);
var
  EA: EXPLICIT_ACCESS;
begin
  BuildExplicitAccessWithName(@EA, 'EVERYONE', GENERIC_ALL, SET_ACCESS, 0); // FIRE world-access-dacl
  BuildExplicitAccessWithName(@EA, 'EVERYONE', GENERIC_READ, SET_ACCESS, 0); // NEAR-MISS read only
  BuildExplicitAccessWithName(@EA, 'EVERYONE', GENERIC_ALL, DENY_ACCESS, 0); // NEAR-MISS a deny entry
  BuildExplicitAccessWithName(@EA, PChar(AName), GENERIC_ALL, SET_ACCESS, 0); // NEAR-MISS unknown trustee
end;

procedure Pipes(ASA: PSecurityAttributes);
var
  H: THandle;
  SA: TSecurityAttributes;
begin
  H := CreateNamedPipe(PIPE_NAME, PIPE_ACCESS_DUPLEX, 0, 1, 512, 512, 0, nil); // FIRE named-pipe-default-security
  CloseHandle(H);
  H := CreateNamedPipeW(PIPE_NAME, PIPE_ACCESS_INBOUND, 0, 1, 512, 512, 0, nil); // FIRE named-pipe-default-security
  CloseHandle(H);
  H := CreateNamedPipe(PIPE_NAME, PIPE_ACCESS_DUPLEX, 0, 1, 512, 512, 0, ASA); // NEAR-MISS attributes given
  CloseHandle(H);
  H := CreateNamedPipe(PIPE_NAME, PIPE_ACCESS_DUPLEX, 0, 1, 512, 512, 0, @SA); // NEAR-MISS attributes given
  CloseHandle(H);
end;

procedure PipeNilDescriptor;
var
  SA: TSecurityAttributes;
begin
  SA.nLength := SizeOf(SA);
  SA.lpSecurityDescriptor := nil;
  SA.bInheritHandle := True;
  CloseHandle(CreateNamedPipe(PIPE_NAME, PIPE_ACCESS_DUPLEX, 0, 1, 512, 512, 0, @SA)); // FIRE named-pipe-default-security
end;

end.