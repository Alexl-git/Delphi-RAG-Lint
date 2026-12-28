unit uProp;

{ property-references-itself: the index parameter of an array property, a constant of the accessor and an overload of the
  accessor may bear or read the name of the property. }

interface

type
  TFolder = class
  private
    FCount: Integer;
    FWidth: Integer;
    function GetSubFolder(const AParent, AName: string): TFolder;
    procedure SetSubFolder(const AParent, AName: string; AValue: TFolder);
    function GetShade(ALevel: Integer): Integer;
    function GetWidth: Integer; overload;
    function GetWidth(AFactor: Integer): Integer; overload;
    function GetDepth: Integer;
  public
    property SubFolder[parent: string; subFolder: string]: TFolder read GetSubFolder write SetSubFolder; // OK property-references-itself
    property Count: Integer read Count write FCount; // HIT property-references-itself
    property Shade[ALevel: Integer]: Integer read GetShade;
    property Width: Integer read GetWidth;
    property Depth: Integer read GetDepth;
  end;

implementation

function TFolder.GetSubFolder(const AParent, AName: string): TFolder;
begin
  Result := nil;
end;

procedure TFolder.SetSubFolder(const AParent, AName: string; AValue: TFolder);
begin
  FCount := Length(AParent) + Length(AName);
end;

function TFolder.GetShade(ALevel: Integer): Integer;
const
  Shade: array [0 .. 1] of Integer = (10, 20);
begin
  Result := Shade[ALevel]; // OK property-references-itself
end;

function TFolder.GetWidth: Integer;
begin
  Result := FWidth;
end;

function TFolder.GetWidth(AFactor: Integer): Integer;
begin
  Result := AFactor * Width; // OK property-references-itself
end;

function TFolder.GetDepth: Integer;
begin
  Result := Depth; // HIT property-references-itself
end;

end.