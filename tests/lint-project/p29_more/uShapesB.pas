unit uShapesB;

interface

uses
  System.Classes;

type
  InjectAttribute = class(TCustomAttribute)
  end;

  TPart = class(TPanel)
  private
    [Inject]
    FModel: TObject;
    FNested: Boolean;
    FNever: Boolean; // HIT referenced-never-set
    FStart: Integer;
  public
    procedure Loaded; override;
    procedure Paint; override;
    function Ready: Boolean;
    procedure Run;
  end;

  TService = class
    function CreateParams: TObject; virtual;
  end;

  TRouteService = class(TService)
    function CreateParams: TObject; override;
  end;

implementation

procedure TPart.Loaded; // HIT missing-inherited-call
begin
  Run;
end;

function TService.CreateParams: TObject;
begin
  Result:= TObject.Create;
end;

function TRouteService.CreateParams: TObject;
begin
  Result:= TPart.Create(nil);
end;

procedure TPart.Paint;
begin
  Run;
end;

function TPart.Ready: Boolean;
begin
  Result:= (FModel <> nil) and FNested and FNever and (FStart > 0);
end;

procedure TPart.Run;

  procedure Mark;
  begin
    FNested:= True;
  end;

begin
  Mark;
end;

procedure Begins(APart: TPart);
begin
  with APart do
    FStart:= 1;
end;

function Distance(P1, P2: PAnsiChar): Integer;
begin
  Result:= Integer(P2) - Integer(P1);
  if Result = 0 then Result:= Integer(P1); // HIT win64-pointer-cast
end;

procedure Codec(const AName: string);
var
  LCodec, LOther: TPart;
begin
  LCodec:= TPart.Create;
  if not Assigned(LCodec) then
    raise EInvalidOp.Create('no codec');
  LCodec.Free;
  LOther:= TPart.Create;
  LOther.Run;
  LOther.Free; // HIT unprotected-object-free
end;

procedure Indents(APart: TPart);
begin
  if APart = nil then
    Exit;
//  if APart.Ready then
//  begin
    APart.Run;
//  end;
end;

procedure Indents2(APart: TPart);
begin
  if APart = nil then
    Exit;
    APart.Run; // HIT misleading-indentation
end;

procedure Texts(var S: string);
begin
  S:= Copy(S, 0, 3);
  Insert('x', S, 0);
  Delete(S, 0, 1); // HIT string-index-base
end;

procedure Fill(cbNames: TComboBox; lbNames: TListBox; const ANames: TArray<string>);
var
  I: Integer;
begin
  for I:= 0 to High(ANames) do
    cbNames.Items.Add(ANames[I]);
  for I:= 0 to High(ANames) do
    if ANames[I] = 'x' then
    begin
      lbNames.Items.Add(ANames[I]);
      Exit;
    end;
  for I:= 0 to High(ANames) do
    lbNames.Items.Add(ANames[I]); // HIT missing-begin-update
end;

procedure Reads(AMem: TMemoryStream; AFile: TFileStream; var ABuf: TBytes);
begin
  AMem.Read(ABuf, AMem.Size);
  AFile.Read(ABuf, 10); // HIT stream-read-result-ignored
end;

var
  GComplete: function: Integer;

procedure Keeps;
var
  M: HMODULE;
begin
  M:= LoadLibrary('shlwapi.dll');
  if M <> 0 then @GComplete:= GetProcAddress(M, 'SHAutoComplete');
end;

procedure Loses;
var
  M: HMODULE;
begin
  M:= LoadLibrary('shlwapi.dll'); // HIT handle-leak
  if M = 0 then Exit;
end;

procedure Hands(Wnd: HWND; Draw: TPainter);
var
  Rgn: HRGN;
  Pen: TPenObject;
  DC: HDC;
  Flags: Cardinal;
begin
  Flags:= DCX_WINDOW or DCX_INTERSECTRGN;
  Rgn:= CreateRectRgn(0, 0, 10, 10);
  DC:= GetDCEx(Wnd, Rgn, Flags);
  ReleaseDC(Wnd, DC);
  Pen:= CreatePen(1, 2, 3);
  try
    Draw.Line(Pen);
  finally
    Pen.Free;
  end;
end;

procedure Sums;
var
  LDiscount: Double;
  LPrice: Double; // HIT money-as-float
begin
  LDiscount:= 0;
  LPrice:= LDiscount;
end;

end.