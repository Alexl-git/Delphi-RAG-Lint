unit uCacheData171;

{ Fixture of tests\dltester\areas\v171lookupcache: the data module whose memory table another form looks up in. Never
  compiled. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client, dxmdaset;

type
  TdmCacheData171 = class(TDataModule)
    tblRegionLive: TFDTable;
    tblRegionMem: TdxMemData;
  public
    procedure RefreshRegions;
  end;

var
  dmCacheData171: TdmCacheData171;

implementation

procedure TdmCacheData171.RefreshRegions;
begin
  tblRegionMem.LoadFromDataSet(tblRegionLive);
end;

end.