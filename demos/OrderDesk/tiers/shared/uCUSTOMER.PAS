unit uCUSTOMER;

interface

uses
  System.Classes,
  uMicObjectBase,
  iCUSTOMER,
  Data.FmtBcd,
  uMicBinaryStream;

{$M+}

type
  /// <summary>One row of table CUSTOMER: the stored columns and their stream form.</summary>
 [ComponentPlatformsAttribute(pidWin32 or pidWin64)]
  TmcCUSTOMER = class(TMicObjectBase<ImcCUSTOMER>, ImcCUSTOMER)
  private
{$REGION 'DB-RAD 1 hash=870d87c1816dfa6a'}
    fCITY                     : string    ;
    fCREDIT_LIMIT             : TBCD      ;
    fCUSTOMER_ID              : integer   ;
    fEMAIL                    : string    ;
    fGRADE                    : integer   ;
    fNAME                     : string    ;
{$ENDREGION 'DB-RAD 1'}
{$REGION 'DB-RAD 1A hash=f49a1c5b4f45bed3'}
    function GetCITY                     : string;
    procedure SetCITY(const Value: string);
    function GetCREDIT_LIMIT             : TBCD;
    procedure SetCREDIT_LIMIT(const Value: TBCD);
    function GetCUSTOMER_ID              : integer;
    procedure SetCUSTOMER_ID(const Value: integer);
    function GetEMAIL                    : string;
    procedure SetEMAIL(const Value: string);
    function GetGRADE                    : integer;
    procedure SetGRADE(const Value: integer);
    function GetNAME                     : string;
    procedure SetNAME(const Value: string); reintroduce;
{$ENDREGION 'DB-RAD 1A'}
  protected

     procedure AssignTo(pDest: TPersistent); override;
{$REGION 'DB-RAD 16 hash=3d12c05051dcd940'}
     procedure DefineProperties(pFiler: TFiler); override;
     procedure ReadCREDITLIMITData(pStream: TStream);
     procedure WriteCREDITLIMITData(pStream: TStream);
{$ENDREGION 'DB-RAD 16'}
{$REGION 'DB-RAD 18 hash=fc6bf2c66e1fd308'}
     procedure BinWrite(AWriter: TMicBinaryWriter); override;
     procedure BinRead(AReader: TMicBinaryReader); override;
{$ENDREGION 'DB-RAD 18'}
  public
     constructor Create(Owner: TComponent); override;
  published
{$REGION 'DB-RAD 12 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 12'}
     destructor Destroy; override;
    /// <summary>Copies every column when the argument is a row of the same class; any other argument goes to the inherited Assign.</summary>
    /// <param name="pSource">The object to copy from.</param>
     procedure Assign(pSource: TPersistent); overload; override;
     procedure Initialize; override;
    /// <summary>Class name of this row object.</summary>
    /// <returns>The name.</returns>
     function __GetClassName:string;
  public
    /// <summary>Copies every column of the given row into this one; an owned list or stream is copied by content.</summary>
    /// <param name="Value">The row to copy from; must not be nil.</param>
     procedure Assign(const Value: ImcCUSTOMER); reintroduce; overload;
  published

{$REGION 'DB-RAD 2 hash=da1cf8b1eb812df3'}
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.CITY.
/// </summary>
{$ENDREGION}
    property CITY                     : string read GetCITY write SetCITY;
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.CREDIT_LIMIT.
/// </summary>
{$ENDREGION}
    property CREDIT_LIMIT             : TBCD read GetCREDIT_LIMIT write SetCREDIT_LIMIT;
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.CUSTOMER_ID, part of the primary key.
/// </summary>
{$ENDREGION}
    property CUSTOMER_ID              : integer read GetCUSTOMER_ID write SetCUSTOMER_ID;
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.EMAIL.
/// </summary>
{$ENDREGION}
    property EMAIL                    : string read GetEMAIL write SetEMAIL;
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.GRADE.
/// </summary>
{$ENDREGION}
    property GRADE                    : integer read GetGRADE write SetGRADE;
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.NAME.
/// </summary>
{$ENDREGION}
    property NAME                     : string read GetNAME write SetNAME;
{$ENDREGION 'DB-RAD 2'}
  end;

implementation

uses
  System.SysUtils;




{$REGION 'DB-RAD 7 hash=e6d0bcff063c1015'}
function TmcCUSTOMER.GetCITY: string;
begin
  result:= fCITY;
end;

procedure TmcCUSTOMER.SetCITY(const Value: string);
begin
  fCITY:= Value;
  FModified:= True;
end;

function TmcCUSTOMER.GetCREDIT_LIMIT: TBCD;
begin
  result:= fCREDIT_LIMIT;
end;

procedure TmcCUSTOMER.SetCREDIT_LIMIT(const Value: TBCD);
begin
  fCREDIT_LIMIT:= Value;
  FModified:= True;
end;

function TmcCUSTOMER.GetCUSTOMER_ID: integer;
begin
  result:= fCUSTOMER_ID;
end;

procedure TmcCUSTOMER.SetCUSTOMER_ID(const Value: integer);
begin
  fCUSTOMER_ID:= Value;
  FModified:= True;
end;

function TmcCUSTOMER.GetEMAIL: string;
begin
  result:= fEMAIL;
end;

procedure TmcCUSTOMER.SetEMAIL(const Value: string);
begin
  fEMAIL:= Value;
  FModified:= True;
end;

function TmcCUSTOMER.GetGRADE: integer;
begin
  result:= fGRADE;
end;

procedure TmcCUSTOMER.SetGRADE(const Value: integer);
begin
  fGRADE:= Value;
  FModified:= True;
end;

function TmcCUSTOMER.GetNAME: string;
begin
  result:= fNAME;
end;

procedure TmcCUSTOMER.SetNAME(const Value: string);
begin
  fNAME:= Value;
  FModified:= True;
end;

{$ENDREGION 'DB-RAD 7'}

procedure TmcCUSTOMER.AssignTo(pDest: TPersistent);
begin
  if pDest is not TmcCUSTOMER then
    inherited
  else
  begin
{$REGION 'DB-RAD 6 hash=4781228df8e126cb'}
      var LDest: TmcCUSTOMER:= TmcCUSTOMER(pDest);
      LDest.CITY                     := Self.fCITY                     ;
      LDest.CREDIT_LIMIT             := Self.fCREDIT_LIMIT             ;
      LDest.CUSTOMER_ID              := Self.fCUSTOMER_ID              ;
      LDest.EMAIL                    := Self.fEMAIL                    ;
      LDest.GRADE                    := Self.fGRADE                    ;
      LDest.NAME                     := Self.fNAME                     ;
{$ENDREGION 'DB-RAD 6'}
    end;

end;

{$REGION 'DB-RAD 17 hash=8309fe1d263d87cf'}
procedure TmcCUSTOMER.DefineProperties(pFiler: TFiler);
begin
  inherited DefineProperties(pFiler);
  pFiler.DefineBinaryProperty('CREDIT_LIMITData', ReadCREDITLIMITData, WriteCREDITLIMITData, True);
end;

procedure TmcCUSTOMER.ReadCREDITLIMITData(pStream: TStream);
begin
  pStream.ReadBuffer(fCREDIT_LIMIT, SizeOf(fCREDIT_LIMIT));
end;

procedure TmcCUSTOMER.WriteCREDITLIMITData(pStream: TStream);
begin
  pStream.WriteBuffer(fCREDIT_LIMIT, SizeOf(fCREDIT_LIMIT));
end;
{$ENDREGION 'DB-RAD 17'}

{$REGION 'DB-RAD 19 hash=6397864faa2a5dc4'}
procedure TmcCUSTOMER.BinWrite(AWriter: TMicBinaryWriter);
begin
  AWriter.WriteUStr(fCITY);
  AWriter.WriteBcd(fCREDIT_LIMIT);
  AWriter.Write(fCUSTOMER_ID);
  AWriter.WriteUStr(fEMAIL);
  AWriter.Write(fGRADE);
  AWriter.WriteUStr(fNAME);
end;

procedure TmcCUSTOMER.BinRead(AReader: TMicBinaryReader);
begin
  fCITY        := AReader.ReadUStr('CITY');
  fCREDIT_LIMIT:= AReader.ReadBcd;
  fCUSTOMER_ID := AReader.ReadInt32;
  fEMAIL       := AReader.ReadUStr('EMAIL');
  fGRADE       := AReader.ReadInt32;
  fNAME        := AReader.ReadUStr('NAME');
end;
{$ENDREGION 'DB-RAD 19'}

constructor TmcCUSTOMER.Create(Owner: TComponent);
begin
  inherited Create(Owner);
{$REGION 'DB-RAD 14 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 14'}
end;

destructor TmcCUSTOMER.Destroy;
begin
{$REGION 'DB-RAD 15 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 15'}
  inherited Destroy;
end;

procedure TmcCUSTOMER.Assign(pSource: TPersistent);
begin
  if pSource is not TmcCUSTOMER then
    inherited
  else
  begin
{$REGION 'DB-RAD 4 hash=53d2f5786e1b0a29'}
      var LSource: TmcCUSTOMER:= TmcCUSTOMER(pSource);
      Self.fCITY                     := LSource.CITY                     ;
      Self.fCREDIT_LIMIT             := LSource.CREDIT_LIMIT             ;
      Self.fCUSTOMER_ID              := LSource.CUSTOMER_ID              ;
      Self.fEMAIL                    := LSource.EMAIL                    ;
      Self.fGRADE                    := LSource.GRADE                    ;
      Self.fNAME                     := LSource.NAME                     ;
{$ENDREGION 'DB-RAD 4'}
    end;

end;

procedure TmcCUSTOMER.Initialize;
begin
{$REGION 'DB-RAD 3 hash=895e742fe32f71c3'}
    fCITY                     := '';
    fCREDIT_LIMIT             := NullBcd;
    fCUSTOMER_ID              := 0;
    fEMAIL                    := '';
    fGRADE                    := 0;
    fNAME                     := '';
{$ENDREGION 'DB-RAD 3'}

end;

function TmcCUSTOMER.__GetClassName: string;
begin
  result:= 'TmcCUSTOMER';
end;




procedure TmcCUSTOMER.Assign(const Value: ImcCUSTOMER);
begin
{$REGION 'DB-RAD 5 hash=5aebb5ea7a46eb33'}
    if not Assigned(Value) then
      raise EConvertError.Create('TmcCUSTOMER.Assign: the source row is nil');
    fCITY                     := Value.CITY                     ;
    fCREDIT_LIMIT             := Value.CREDIT_LIMIT             ;
    fCUSTOMER_ID              := Value.CUSTOMER_ID              ;
    fEMAIL                    := Value.EMAIL                    ;
    fGRADE                    := Value.GRADE                    ;
    fNAME                     := Value.NAME                     ;
{$ENDREGION 'DB-RAD 5'}

end;

end.
