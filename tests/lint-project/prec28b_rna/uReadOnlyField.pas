unit uReadOnlyField;

{ read-never-assigned: a buffer filled through PChar, a cast in a var argument and a layout class (PREC28-B). }

interface

type
  IReader = interface
    ['{0C6E0A6B-1F0D-4B54-93A5-6E1E5D3A9E11}']
    procedure Read;
  end;
  IFastReader = interface(IReader)
    ['{0C6E0A6B-1F0D-4B54-93A5-6E1E5D3A9E12}']
  end;
  TLayout = class
  private
    FTexts: array [Boolean] of string;
  end;
  THost = class
  private
    FName: array [0 .. 255] of Char;
    FReader: IFastReader;
    FNeverFilled: array [0 .. 9] of Char; // HIT
    FNeverSet: IFastReader; // HIT
    FFolder: string;
    function TextOf(AObj: TObject; AValue: Boolean): string;
  public
    procedure SetReader(const AValue: IReader);
    function Describe(AObj: TObject): string;
  end;

procedure FillName(ABuffer: PChar; ASize: Integer);
procedure AssignReader(var ATarget: IReader; const AValue: IReader);
procedure Use(const AReader: IReader);

implementation

procedure FillName(ABuffer: PChar; ASize: Integer);
begin
  if ASize > 1 then
  begin
    ABuffer[0]:= 'x';
    ABuffer[1]:= #0;
  end;
end;

procedure AssignReader(var ATarget: IReader; const AValue: IReader);
begin
  ATarget:= AValue;
end;

procedure Use(const AReader: IReader);
begin
  if AReader <> nil then AReader.Read;
end;

function THost.TextOf(AObj: TObject; AValue: Boolean): string;
begin
  Result:= TLayout(AObj).FTexts[AValue];
end;

procedure THost.SetReader(const AValue: IReader);
begin
  AssignReader(IReader(FReader), AValue);
end;

function THost.Describe(AObj: TObject): string;
begin
  FillName(FName, Length(FName));
  GetDir(0, FFolder);
  Result:= FFolder + TextOf(AObj, True) + FName[0] + FNeverFilled[0];
  Use(IReader(FReader));
  Use(IReader(FNeverSet));
end;

end.