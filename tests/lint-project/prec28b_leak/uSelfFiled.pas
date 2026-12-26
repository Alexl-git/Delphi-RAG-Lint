unit uSelfFiled;

{ object-leak: an object that files itself with its owner, a collection item (PREC28-B). }

interface

uses
  System.Classes,
  System.Generics.Collections;

type
  TView = class;
  TMapping = class
  private
    FViews: TObjectList<TView>;
  public
    function Open(ASize: Integer): Integer;
    function Peek(ASize: Integer): Integer;
  end;
  TView = class
  public
    Size: Integer;
    constructor Create(AMapping: TMapping);
  end;
  TWideView = class(TView)
  end;
  TProbe = class
  public
    Size: Integer;
    constructor Create(AMapping: TMapping);
  end;
  TColumn = class(TCollectionItem)
  public
    Width: Integer;
  end;

procedure AddColumn(AColumns: TCollection; AWidth: Integer);

implementation

constructor TView.Create(AMapping: TMapping);
begin
  inherited Create;
  AMapping.FViews.Add(Self);
end;

constructor TProbe.Create(AMapping: TMapping);
begin
  inherited Create;
  Size := AMapping.FViews.Count;
end;

function TMapping.Open(ASize: Integer): Integer;
var
  View: TWideView;
begin
  View := TWideView.Create(Self);
  View.Size := ASize;
  Result := FViews.Count;
end;

function TMapping.Peek(ASize: Integer): Integer;
var
  Probe: TProbe;
begin
  Probe := TProbe.Create(Self); // HIT
  Result := Probe.Size + ASize;
end;

procedure AddColumn(AColumns: TCollection; AWidth: Integer);
var
  Column: TColumn;
begin
  Column := TColumn.Create(AColumns);
  Column.Width := AWidth;
end;

end.
