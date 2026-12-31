unit LintBad;

{ Positive control of the DLTester twin DLT.T170at.FieldrepoOrmgenRun: every rule the generated units must be clean of
  fires here. Never compiled into the test program. }

interface

uses
  System.Classes,  // dl:ok unused-unit-in-uses@2465 -- control of review-marker-unused: TPersistent uses the unit
  System.Math,
  Data.DB;

type
  { v158 ORMGEN S7: duplicate-interface-guid }
  IBadOne = interface
    ['{6F1D3A52-0C41-4E0B-9C1A-2B7E5D8A4F10}']
  end;
  IBadTwo = interface
    ['{6F1D3A52-0C41-4E0B-9C1A-2B7E5D8A4F10}']
  end;

  TmcBad = class(TPersistent)
  private
    fCODE: string;
    QRYBad: Integer;  { field-name-prefix }
    function GetZNAME: string;
    procedure SetZNAME(const Value: string);
  public
    procedure Assign(Source: TPersistent); override;
    /// <summary>
    /// Summary here
    /// </summary>
    property CODE: string read fCODE write fCODE;
    property NAME: string read GetZNAME write SetZNAME;
    { v158 ORMGEN S7 controls: ifthen-to-if-expression, too-many-exit-points, dataset-open-without-close,
      locale-sensitive-conversion, magic-literal, review-marker-unused }
    function Pick(pFlag: Boolean): string;
    function Exits(pValue: Integer): Integer;
    procedure ReadIt(pData: TDataSet);
    procedure Take(Obj: Integer);  { param-name-prefix }
    function When: TDateTime;
    { v169 ORM-TAIL controls: param-name-prefix spares Owner (owner ruling 1), multiple-statements-per-line,
      commented-out-code }
    procedure TakeOwner(Owner: TComponent);
  end;

implementation

uses
  System.SysUtils;

procedure TmcBad.Assign(Source: TPersistent);
var
  ByteTemp: Byte;
begin
  if not (Source is TmcBad) then
    inherited
  else
    with Source as TmcBad do
    begin
      fCODE := CODE;     { copies nothing: self-assignment speaks }
      SetZNAME(fCODE);   { with-hides-outer-symbol }
    end;
end;

function TmcBad.GetZNAME: string;
begin
  Result := fCODE;
end;

procedure TmcBad.SetZNAME(const Value: string);
begin
  if Value = '' then
    raise Exception.Create('empty');
  fCODE := Value;
end;

function TmcBad.Pick(pFlag: Boolean): string;
begin
  if pFlag then
    Result := 'a'
  else
    Result := 'b';
end;

function TmcBad.Exits(pValue: Integer): Integer;
begin
  Result := 0;
  if pValue = 1 then
    Exit;
  if pValue = 2 then
    Exit;
  if pValue = 3 then
    Exit;
  if pValue = 4 then
    Exit;
  if pValue = 5 then
    Exit;
  if pValue = 6 then
    Exit;
  Result := pValue * 42;
end;

{ FPFIX24-1 P2: dataset-open-without-close judges a LOCAL dataset only (a parameter is the caller's) }
procedure TmcBad.ReadIt(pData: TDataSet);
var
  lData: TDataSet;
begin
  lData := pData;
  lData.Open;
  QRYBad := lData.RecordCount;
end;

procedure TmcBad.Take(Obj: Integer);
begin
  QRYBad := Obj;
end;

function TmcBad.When: TDateTime;
begin
  Result := StrToDateTime('01/01/2020');
end;

procedure TmcBad.TakeOwner(Owner: TComponent);
begin
  QRYBad := Owner.Tag; Inc(QRYBad);
  // QRYBad := Owner.ComponentCount;
end;

end.
