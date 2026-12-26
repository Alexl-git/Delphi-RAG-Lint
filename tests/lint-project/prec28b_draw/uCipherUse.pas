unit uCipherUse;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils;

type
  TIdBlockCipherIntercept = class
    procedure Use(ASource: TIdBlockCipherIntercept);
  end;

var
  DES_ecb_encrypt: procedure(P: Pointer);

procedure Load;
procedure Lock(P: Pointer);

implementation

procedure DES_ecb_encrypt_proc(P: Pointer);
begin
  PByte(P)^ := 0;
end;

procedure TIdBlockCipherIntercept.Use(ASource: TIdBlockCipherIntercept);
begin
  if ASource <> nil then Beep;
end;

procedure Load;
begin
  if not Assigned(DES_ecb_encrypt) then
    DES_ecb_encrypt := DES_ecb_encrypt_proc;
end;

procedure Lock(P: Pointer);
begin
  DES_ecb_encrypt(P);  // HIT
end;

end.
