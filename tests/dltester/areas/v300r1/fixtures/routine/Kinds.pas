unit Kinds;
interface
type
  TTri = packed record
    Red: Byte;
  end;
  PArr = ^TArr;
  TArr = array [0..9] of TTri;
implementation
end.
