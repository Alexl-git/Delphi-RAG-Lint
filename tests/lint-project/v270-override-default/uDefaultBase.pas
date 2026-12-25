unit uDefaultBase;

{ override-changes-default-param: the base declarations; the overrides stand in uDefaultChild. }

interface

type
  TMode = (mdNone, mdFast, mdSlow);

const
  DEFAULT_LIMIT = 16;
  BASE_NAME = 'base';

type
  ISaver = interface
    ['{7B1C6E52-2C0B-4C56-8C7E-0C5A0B7C2D10}']
    procedure Store(ACount: Integer = 1);
    procedure Keep(ACount: Integer = 1);
  end;

  TBase = class(TInterfacedObject)
  public
    procedure Save(AForce: Boolean = False); virtual;
    procedure Limit(ACount: Integer = 16); virtual;
    procedure LimitWrong(ACount: Integer = 16); virtual;
    procedure Named(const AName: string = 'base'); virtual;
    procedure NamedCase(const AName: string = 'base'); virtual;
    procedure Mode(AMode: TMode = mdNone); virtual;
    procedure ModeWrong(AMode: TMode = mdNone); virtual;
    procedure Two(A: Integer = 1; B: Integer = 2); virtual;
    procedure Unknown(ACount: Integer = 16); virtual;
    procedure OnlyHere(ACount: Integer = 16); virtual;
    procedure Overloaded(ACount: Integer = 1); overload; virtual;
    procedure Overloaded(const AName: string = 'x'); overload; virtual;
    procedure Hidden(ACount: Integer = 1);
    procedure Real(AValue: Double = 1); virtual;
    procedure Hex(AValue: Cardinal = 255); virtual;
    procedure Mask(AValue: Integer = 3); virtual;
    procedure Chain(ACount: Integer = 1); virtual;
  end;

implementation

procedure TBase.Save(AForce: Boolean); begin end;
procedure TBase.Limit(ACount: Integer); begin end;
procedure TBase.LimitWrong(ACount: Integer); begin end;
procedure TBase.Named(const AName: string); begin end;
procedure TBase.NamedCase(const AName: string); begin end;
procedure TBase.Mode(AMode: TMode); begin end;
procedure TBase.ModeWrong(AMode: TMode); begin end;
procedure TBase.Two(A, B: Integer); begin end;
procedure TBase.Unknown(ACount: Integer); begin end;
procedure TBase.OnlyHere(ACount: Integer); begin end;
procedure TBase.Overloaded(ACount: Integer); begin end;
procedure TBase.Overloaded(const AName: string); begin end;
procedure TBase.Hidden(ACount: Integer); begin end;
procedure TBase.Real(AValue: Double); begin end;
procedure TBase.Hex(AValue: Cardinal); begin end;
procedure TBase.Mask(AValue: Integer); begin end;
procedure TBase.Chain(ACount: Integer); begin end;

end.
