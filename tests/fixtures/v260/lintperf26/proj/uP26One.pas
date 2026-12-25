unit uP26One;

interface

uses
  uP26Types;

procedure PlainOne(ASrc: TP26Src; AHom: TP26HomA);
procedure HiddenOne(AHid: TP26Hid);
procedure LooseOne;

implementation

{ Fill's first parameter is var: Buf[0] is written, not read. Silent. }
procedure PlainOne(ASrc: TP26Src; AHom: TP26HomA);
var
  Buf : array[0..7] of Byte;
  Code: Integer;
begin
  Code:= 1;
  ASrc.Fill(Buf[0], 8);
  AHom.Fill(Code, 8);
end;

{ The helper's Fill takes its first argument by value and hides the class's own: Buf[0] may be read before it is written. }
procedure HiddenOne(AHid: TP26Hid);
var
  Buf: array[0..7] of Byte;
begin
  AHid.Fill(Buf[0], 8);
end;

{ The receiver's type is declared nowhere: only a unique name can say who is called. }
procedure LooseOne;
var
  U: IP26Unknown;
begin
  U.OnlyOnce(1);
  U.Load(1);
end;

end.
