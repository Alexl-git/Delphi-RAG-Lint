unit DxLike;

{ FP170 K4 fixture: uses the LIBRARY unit LibWin, not Eur -- TVerInfo here is LibWin.TVerInfo (dxCore against
  ESysInfo in the 1.70 measurement). }

interface

uses
  LibWin;

var
  GVer: TVerInfo;

implementation

initialization
  GVer.dwBuild:= 2;

end.