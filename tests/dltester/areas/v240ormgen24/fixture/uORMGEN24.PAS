unit uORMGEN24;

interface

uses
  System.Classes
  , System.SysUtils
  , VCL.Graphics
  , Data.DB
  , Data.SqlTimSt
  , Data.FmtBcd
  , Spring
  , Spring.Collections
  , Spring.Container.Common
  , Spring.Services
  , Spring.Container
  , FireDAC.Comp.DataSet
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , IUMicObject
  , MStreams
  , //MscTypes,
          iORMGEN24
  , uMicObjectBase
  ;
{$M+}

type
  [ComponentPlatformsAttribute(pidWin32 or pidWin64)] TmcORMGEN24 = class(TMicObjectBase<ImcORMGEN24>, ImcORMGEN24)
    private
      {$REGION 'DB-RAD 1'}
      fAREA : string  ;
      fKIND     : string  ;
      fEXTRA     : integer ;
      fNAME  : string  ;
      {$ENDREGION 'DB-RAD 1'}
      {$REGION 'DB-RAD 1A'}
      function GetAREA : string;
      procedure SetAREA(const Value: string);
      function GetKIND : string;
      procedure SetKIND(const Value: string);
      function GetEXTRA : integer;
      procedure SetEXTRA(const Value: integer);
      function GetNAME : string;
      procedure SetNAME(const Value: string);
      {$ENDREGION 'DB-RAD 1A'}
    protected

      procedure AssignTo(Dest: TPersistent); override;
    public
      constructor Create(Owner: TComponent); override;
    published
      {$REGION 'DB-RAD 12'}
      {$ENDREGION 'DB-RAD 12'}
      destructor Destroy; override;
      procedure Assign(Source: TPersistent); override;
      procedure Initialize; override;
      function __GetClassName:string                               ;
      function Writer(AStream: TABZMemoryStream): boolean; override;
      function Reader(AStream: TABZMemoryStream): boolean; override;
      procedure AssignI(const Value: ImcORMGEN24);

      {$REGION 'DB-RAD 2'}
      {$REGION 'Documentation'}
      {$ENDREGION}
      property AREA : string read GetAREA write SetAREA;
      {$REGION 'Documentation'}
      {$ENDREGION}
      property KIND : string read GetKIND write SetKIND;
      {$REGION 'Documentation'}
      {$ENDREGION}
      property EXTRA : integer read GetEXTRA write SetEXTRA;
      {$REGION 'Documentation'}
      {$ENDREGION}
      property NAME : string read GetNAME write SetNAME;
      {$ENDREGION 'DB-RAD 2'}
  end;

procedure Register;

implementation

uses
  System.IOutils
  , System.Strutils
  , Winapi.Messages
  , Winapi.Windows
  ;

procedure Register;
begin
  RegisterComponents('Micronite', [TmcORMGEN24]);
end;

constructor TmcORMGEN24.Create(Owner: TComponent);
begin
  inherited Create(Owner);
  {$REGION 'DB-RAD 14'}
  {$ENDREGION 'DB-RAD 14'}
end;

destructor TmcORMGEN24.Destroy;
begin
  {$REGION 'DB-RAD 15'}
  {$ENDREGION 'DB-RAD 15'}
  inherited Destroy;
end;

function TmcORMGEN24.__GetClassName: string;
begin
  result:= 'TmcORMGEN24';
end;

function TmcORMGEN24.Writer(AStream:TABZMemoryStream): boolean;
begin
  result:= True;
  {$REGION 'DB-RAD 10'}
  result:= result and AStream.WriteB(fAREA);
  result:= result and AStream.WriteB(fKIND    );
  result:= result and AStream.WriteB(fEXTRA    );
  result:= result and AStream.WriteB(fNAME );
  {$ENDREGION 'DB-RAD 10'}

end;

function TmcORMGEN24.Reader(AStream:TABZMemoryStream): boolean;
var
  StreamSize: integer;
  ByteTemp  : Byte   ;
begin
  result:= True;
  {$REGION 'DB-RAD 11'}
  result:= result and AStream.read(fAREA);
  result:= result and AStream.read(fKIND    );
  result:= result and AStream.read(fEXTRA    );
  result:= result and AStream.read(fNAME );
  {$ENDREGION 'DB-RAD 11'}

end;

procedure TmcORMGEN24.Initialize;
begin
  {$REGION 'DB-RAD 3'}
  {$ENDREGION 'DB-RAD 3'}

end;

procedure TmcORMGEN24.Assign(Source: TPersistent);
begin
  if not (Source is TmcORMGEN24) then inherited
  else
    with Source as TmcORMGEN24 do
    begin
      {$REGION 'DB-RAD 4'}
      fAREA:= AREA;
      fKIND    := KIND;
      fEXTRA    := EXTRA;
      fNAME := NAME;
      {$ENDREGION 'DB-RAD 4'}
    end;

end;

procedure TmcORMGEN24.AssignI(const Value: ImcORMGEN24);
begin
  {$REGION 'DB-RAD 5'}
  fAREA:= Value.AREA;
  fKIND    := Value.KIND;
  fEXTRA    := Value.EXTRA;
  fNAME := Value.NAME;
  {$ENDREGION 'DB-RAD 5'}

end;

procedure TmcORMGEN24.AssignTo(Dest: TPersistent);
begin
  if not (Dest is TmcORMGEN24) then inherited
  else
    with Dest as TmcORMGEN24 do
    begin
      {$REGION 'DB-RAD 6'}
      AREA:= fAREA;
      KIND    := fKIND;
      EXTRA    := fEXTRA;
      NAME := fNAME;
      {$ENDREGION 'DB-RAD 6'}
    end;

end;

{$REGION 'DB-RAD 7'}
function TmcORMGEN24.GetAREA: string;
begin
  result:= fAREA;
end;

procedure TmcORMGEN24.SetAREA(const Value: string);
begin
  fAREA:= Value;
  fModified       := True;
end;

function TmcORMGEN24.GetKIND: string;
begin
  result:= fKIND;
end;

procedure TmcORMGEN24.SetKIND(const Value: string);
begin
  fKIND:= Value;
  fModified   := True;
end;

function TmcORMGEN24.GetEXTRA: integer;
begin
  result:= fEXTRA;
end;

procedure TmcORMGEN24.SetEXTRA(const Value: integer);
begin
  fEXTRA:= Value;
  fModified   := True;
end;

function TmcORMGEN24.GetNAME: string;
begin
  result:= fNAME;
end;

procedure TmcORMGEN24.SetNAME(const Value: string);
begin
  fNAME:= Value;
  fModified      := True;
end;

{$ENDREGION 'DB-RAD 7'}

{$REGION 'DB-RAD 99'}
{ hand code in a region the generator does not write: every run keeps it byte for byte }
function ORMGEN24HandTag: string;
begin
  Result:= 'hand';
end;
{$ENDREGION 'DB-RAD 99'}

end.
