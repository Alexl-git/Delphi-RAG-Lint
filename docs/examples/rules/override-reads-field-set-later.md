---
rule: override-reads-field-set-later
scope: project
also: virtual-method-in-constructor
---

# override-reads-field-set-later

TReport.Create calls Arrange, and Arrange of TWideReport runs before the constructor of TWideReport has stored the margin: the width is always 200. AfterConstruction runs when every constructor has finished.

## Wrong

```pascal
unit Reports;

interface

type
  TReport = class
  private
    FWidth: Integer;
  protected
    procedure Arrange; virtual;
  public
    constructor Create;
    property Width: Integer read FWidth write FWidth;
  end;

  TWideReport = class(TReport)
  private
    FMargin: Integer;
  protected
    procedure Arrange; override;
  public
    constructor Create(AMargin: Integer);
  end;

implementation

constructor TReport.Create;
begin
  inherited Create;
  Arrange;
end;

procedure TReport.Arrange;
begin
  Width := 100;
end;

constructor TWideReport.Create(AMargin: Integer);
begin
  inherited Create;
  FMargin := AMargin;
end;

procedure TWideReport.Arrange;
begin
  Width := 200 - 2 * FMargin;
end;

end.
```

## Right

```pascal
unit Reports;

interface

type
  TReport = class
  private
    FWidth: Integer;
  protected
    procedure Arrange; virtual;
  public
    procedure AfterConstruction; override;
    property Width: Integer read FWidth write FWidth;
  end;

  TWideReport = class(TReport)
  private
    FMargin: Integer;
  protected
    procedure Arrange; override;
  public
    constructor Create(AMargin: Integer);
  end;

implementation

procedure TReport.AfterConstruction;
begin
  inherited AfterConstruction;
  Arrange;
end;

procedure TReport.Arrange;
begin
  Width := 100;
end;

constructor TWideReport.Create(AMargin: Integer);
begin
  inherited Create;
  FMargin := AMargin;
end;

procedure TWideReport.Arrange;
begin
  Width := 200 - 2 * FMargin;
end;

end.
```
