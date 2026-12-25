unit uDefaultChild;

{ override-changes-default-param: // HIT marks the declarations the rule must report. }

interface

uses
  uDefaultBase;

const
  HANDLE_LIKE = Integer(-1);
  WRONG_LIMIT = DEFAULT_LIMIT + 1;

type
  TChild = class(TBase)
  public
    procedure Save(AForce: Boolean = True); override;                  // HIT
    procedure Limit(ACount: Integer = DEFAULT_LIMIT); override;
    procedure LimitWrong(ACount: Integer = WRONG_LIMIT); override;     // HIT
    procedure Named(const AName: string = BASE_NAME); override;
    procedure NamedCase(const AName: string = 'Base'); override;       // HIT
    procedure Mode(AMode: TMode = TMode.mdNone); override;
    procedure ModeWrong(AMode: TMode = mdFast); override;              // HIT
    procedure Two(A: Integer = 1; B: Integer = 3); override;           // HIT
    procedure Unknown(ACount: Integer = HANDLE_LIKE); override;
    procedure OnlyHere(ACount: Integer); override;
    procedure Overloaded(ACount: Integer = 1); override;
    procedure Overloaded(const AName: string = 'y'); override;         // HIT
    procedure Hidden(ACount: Integer = 2);
    procedure Real(AValue: Double = 1.0); override;
    procedure Hex(AValue: Cardinal = $FF); override;
    procedure Mask(AValue: Integer = 1 or 2); override;
    procedure Chain(ACount: Integer = 2); override;                    // HIT
  end;

  { compared with TChild, the nearest declaration: no second finding }
  TGrandChild = class(TChild)
  public
    procedure Chain(ACount: Integer = 2); override;
  end;

  TSaver = class(TInterfacedObject, ISaver)
  public
    procedure Store(ACount: Integer = 2);                              // HIT
    procedure Keep(ACount: Integer = 1);
  end;

implementation

procedure TChild.Save(AForce: Boolean); begin end;
procedure TChild.Limit(ACount: Integer); begin end;
procedure TChild.LimitWrong(ACount: Integer); begin end;
procedure TChild.Named(const AName: string); begin end;
procedure TChild.NamedCase(const AName: string); begin end;
procedure TChild.Mode(AMode: TMode); begin end;
procedure TChild.ModeWrong(AMode: TMode); begin end;
procedure TChild.Two(A, B: Integer); begin end;
procedure TChild.Unknown(ACount: Integer); begin end;
procedure TChild.OnlyHere(ACount: Integer); begin end;
procedure TChild.Overloaded(ACount: Integer); begin end;
procedure TChild.Overloaded(const AName: string); begin end;
procedure TChild.Hidden(ACount: Integer); begin end;
procedure TChild.Real(AValue: Double); begin end;
procedure TChild.Hex(AValue: Cardinal); begin end;
procedure TChild.Mask(AValue: Integer); begin end;
procedure TChild.Chain(ACount: Integer); begin end;
procedure TGrandChild.Chain(ACount: Integer); begin end;
procedure TSaver.Store(ACount: Integer); begin end;
procedure TSaver.Keep(ACount: Integer); begin end;

end.
