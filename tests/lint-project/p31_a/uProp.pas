unit uProp;

{ property-references-itself: the index parameter of an array property may bear the name of the property. }

interface

type
  TFolder = class
  private
    FCount: Integer;
    function GetSubFolder(const AParent, AName: string): TFolder;
    procedure SetSubFolder(const AParent, AName: string; AValue: TFolder);
  public
    property SubFolder[parent: string; subFolder: string]: TFolder read GetSubFolder write SetSubFolder; // OK property-references-itself
    property Count: Integer read Count write FCount; // HIT property-references-itself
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

end.