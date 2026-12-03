unit uChain;

interface

type
  TBase = class
  public
    procedure M; virtual;
    function FnP: Integer; virtual;
    procedure R(AV: Integer); virtual;
    procedure Ov(AV: Integer); overload; virtual;
    procedure Ov(const S: string); overload; virtual;
    procedure Ren(AV: Integer); overload; virtual;
    procedure Ren(const S: string); overload; virtual;
    procedure Hid(AV, BV: Integer); virtual;
    procedure Sib(AV: Integer); overload; virtual;
    procedure Sib(const S: string); overload; virtual;
  end;

  TMid = class(TBase)
  public
    procedure M; override;
    function FnP: Integer; override;
    procedure R(AV: Integer); reintroduce;
    procedure Ov(AV: Integer); overload; override;
    procedure Ren(BV: Integer); overload; override;
    procedure Hid(AV: Integer); reintroduce;
    procedure Sib(AV: Integer); override;
    procedure BareCaller;
  end;

  TLeaf = class(TMid)
  end;

  TTie = class
  public
    procedure Tie(const A: TObject); overload;
    procedure Tie(const B: IInterface); overload;
  end;

  IBaseI = interface
    procedure Q;
  end;

  IDerI = interface(IBaseI)
    procedure Q;
  end;

  IA = interface
    procedure Z;
  end;

  IB = interface
    procedure Z;
  end;

  TUnk = class(TNotIndexedAnywhere, IA, IB)
  end;

implementation

procedure TBase.M; begin end;
function TBase.FnP: Integer; begin Result:= 0; end;
procedure TBase.R(AV: Integer); begin end;
procedure TBase.Ov(AV: Integer); begin end;
procedure TBase.Ov(const S: string); begin end;
procedure TBase.Ren(AV: Integer); begin end;
procedure TBase.Ren(const S: string); begin end;
procedure TBase.Hid(AV, BV: Integer); begin end;
procedure TBase.Sib(AV: Integer); begin end;
procedure TBase.Sib(const S: string); begin end;
procedure TMid.M; begin end;
function TMid.FnP: Integer; begin Result:= 1; end;
procedure TMid.R(AV: Integer); begin end;
procedure TMid.Ov(AV: Integer); begin end;
procedure TMid.Ren(BV: Integer); begin end;
procedure TMid.Hid(AV: Integer); begin end;
procedure TMid.Sib(AV: Integer); begin end;
procedure TMid.BareCaller;
begin
  M;
end;
procedure TTie.Tie(const A: TObject); begin end;
procedure TTie.Tie(const B: IInterface); begin end;

end.
