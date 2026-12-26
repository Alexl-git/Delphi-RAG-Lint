unit uWeak;
interface
uses Winapi.Windows, System.Classes;
procedure ReadOld(AStream: TStream; AKind: Cardinal);
implementation
const
  CALG_DES = $6601;
  CALG_RC4 = $6801;
var
  EVP_des_cbc: Pointer;
type
  TDCP_des = class
    procedure Init(AKey: Pointer);
  end;
  TRunner = class
    class procedure Execute(AStream: TStream);
  end;
class procedure TRunner.Execute(AStream: TStream);
begin
end;
procedure LoadEncrypted(AStream: TStream; AAlg: Cardinal);
begin
end;
procedure ReadOld(AStream: TStream; AKind: Cardinal);
begin
  LoadEncrypted(AStream, CALG_DES); // HIT weak-cipher
  case AKind of
    CALG_RC4: TRunner.Execute(AStream);
  end;
end;
procedure TDCP_des.Init(AKey: Pointer); // OK weak-cipher
var Other: TDCP_des; // OK weak-cipher
begin
  Other := TDCP_des(AKey); // OK weak-cipher
  Other.Free;
end;
procedure Encrypt(AStream: TStream);
var Cipher: TDCP_des; // OK weak-cipher
begin
  Cipher := TDCP_des.Create; // HIT weak-cipher
  Cipher.Free;
end;
procedure LoadByName(out AProc: Pointer; const AName: string);
begin
  AProc := GetProcAddress(0, PChar(AName));
end;
procedure LoadAll;
begin
  LoadByName(EVP_des_cbc, 'EVP_des_cbc'); // OK weak-cipher
  RegisterClasses([TDCP_des]); // OK weak-cipher
end;
end.