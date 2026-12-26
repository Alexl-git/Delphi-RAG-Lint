unit EMain;

{ F(nil): nil goes to a pointer, a class, an interface, a routine or a dynamic array, never to a number or a text. }

interface

type
  TE = (eOne, eTwo);
  TRec = record
    X: Integer;
  end;
  TProc1 = procedure(A: Integer);
  TMy = type string;
  TBytes1 = array of Byte;

  TA = class
    function Num(A: Integer): string; overload;
    function Text(const A: string): string; overload;
    function Obj(A: TObject): string; overload;
    function Many(A: Integer): string; overload;
    function Many(A: Double): string; overload;
    function Many(A: Boolean): string; overload;
    function Many(A: TE): string; overload;
    function Many(const A: TRec): string; overload;
    function Own(A: Integer): string; overload;
    function Own(A: Pointer): string; overload;
    function Second(A: Integer; const B: string): string; overload;
    function Arr(A: Integer): string; overload;
    function Rout(A: Integer): string; overload;
    function Intf(A: Integer): string; overload;
    function Vari(const A: Variant): string; overload;
    procedure Run;
  end;

  TAHelper = class helper for TA
    function Num(A: PByte): string; overload;
    function Text(A: PByte): string; overload;
    function Obj(const A: string): string; overload;
    function Many(A: TObject): string; overload;
    function Second(A: Integer; B: TObject): string; overload;
    function Arr(A: TBytes1): string; overload;
    function Rout(A: TProc1): string; overload;
    function Intf(const A: IInterface): string; overload;
    function Vari(A: Pointer): string; overload;
  end;

implementation

function TA.Num(A: Integer): string; begin Result:= 'EMain.TA.Num'; end;
function TA.Text(const A: string): string; begin Result:= 'EMain.TA.Text'; end;
function TA.Obj(A: TObject): string; begin Result:= 'EMain.TA.Obj'; end;
function TA.Many(A: Integer): string; begin Result:= 'EMain.TA.Many'; end;
function TA.Many(A: Double): string; begin Result:= 'EMain.TA.Many'; end;
function TA.Many(A: Boolean): string; begin Result:= 'EMain.TA.Many'; end;
function TA.Many(A: TE): string; begin Result:= 'EMain.TA.Many'; end;
function TA.Many(const A: TRec): string; begin Result:= 'EMain.TA.Many'; end;
function TA.Own(A: Integer): string; begin Result:= 'EMain.TA.Own'; end;
function TA.Own(A: Pointer): string; begin Result:= 'EMain.TA.Own'; end;
function TA.Second(A: Integer; const B: string): string; begin Result:= 'EMain.TA.Second'; end;
function TA.Arr(A: Integer): string; begin Result:= 'EMain.TA.Arr'; end;
function TA.Rout(A: Integer): string; begin Result:= 'EMain.TA.Rout'; end;
function TA.Intf(A: Integer): string; begin Result:= 'EMain.TA.Intf'; end;
function TA.Vari(const A: Variant): string; begin Result:= 'EMain.TA.Vari'; end;
function TAHelper.Num(A: PByte): string; begin Result:= 'EMain.TAHelper.Num'; end;
function TAHelper.Text(A: PByte): string; begin Result:= 'EMain.TAHelper.Text'; end;
function TAHelper.Obj(const A: string): string; begin Result:= 'EMain.TAHelper.Obj'; end;
function TAHelper.Many(A: TObject): string; begin Result:= 'EMain.TAHelper.Many'; end;
function TAHelper.Second(A: Integer; B: TObject): string; begin Result:= 'EMain.TAHelper.Second'; end;
function TAHelper.Arr(A: TBytes1): string; begin Result:= 'EMain.TAHelper.Arr'; end;
function TAHelper.Rout(A: TProc1): string; begin Result:= 'EMain.TAHelper.Rout'; end;
function TAHelper.Intf(const A: IInterface): string; begin Result:= 'EMain.TAHelper.Intf'; end;
function TAHelper.Vari(A: Pointer): string; begin Result:= 'EMain.TAHelper.Vari'; end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure TA.Run;
var
  A: TA;
begin
  A:= Self;
  P('num', A.Num(nil));
  P('text', A.Text(nil));
  P('obj', A.Obj(nil));
  P('many', A.Many(nil));
  P('own', A.Own(nil));
  P('second', A.Second(1, nil));
  P('arr', A.Arr(nil));
  P('rout', A.Rout(nil));
  P('intf', A.Intf(nil));
  P('vari', A.Vari(nil));
  P('in-num', Num(nil));
  P('in-text', Text(nil));
  P('in-obj', Obj(nil));
  P('in-many', Many(nil));
  P('in-second', Second(1, nil));
end;

end.