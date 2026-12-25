unit uBitmaps;

interface

type
  HDC = NativeUInt;
  HBITMAP = NativeUInt;
  HGDIOBJ = NativeUInt;

function CreateBitmap(pWidth, pHeight: Integer; pPlanes, pBits: Cardinal; pData: Pointer): HBITMAP; stdcall; external 'gdi32.dll';
function SelectObject(pDC: HDC; pObject: HGDIOBJ): HGDIOBJ; stdcall; external 'gdi32.dll';
function DeleteObject(pObject: HGDIOBJ): LongBool; stdcall; external 'gdi32.dll';

procedure Draws(pDC: HDC);
procedure Keeps(pDC: HDC);

implementation

procedure Draws(pDC: HDC);
var
  Mask, Old: HBITMAP;
begin
  Mask := CreateBitmap(8, 8, 1, 1, nil);
  Old := SelectObject(pDC, Mask);
  DeleteObject(SelectObject(pDC, Old));
end;

procedure Keeps(pDC: HDC);
var
  Mask, Old: HBITMAP;
begin
  Mask := CreateBitmap(8, 8, 1, 1, nil); // HIT
  Old := SelectObject(pDC, Mask);
  SelectObject(pDC, Old);
end;

end.
