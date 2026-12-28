unit Bde.DBTables;

{ Written for the tests of the rule editor: the names of the BDE table and query, without the BDE. }

interface

uses
  System.Classes, Data.DB;

type
  TTableType = (ttDefault, ttParadox, ttDBase, ttFoxPro, ttASCII);

  TBDEDataSet = class(TDataSet)
  private
    FCacheBlobs: Boolean;
  published
    property Active;
    property AutoCalcFields;
    property CacheBlobs: Boolean read FCacheBlobs write FCacheBlobs;
    property Filter;
    property Filtered;
    property FilterOptions;
    property BeforeOpen;
    property AfterOpen;
    property BeforePost;
    property AfterPost;
  end;

  TDBDataSet = class(TBDEDataSet)
  private
    FDatabaseName: string;
    FSessionName: string;
  published
    property DatabaseName: string read FDatabaseName write FDatabaseName;
    property SessionName: string read FSessionName write FSessionName;
  end;

  TTable = class(TDBDataSet)
  private
    FTableName: string;
    FIndexName: string;
    FIndexFieldNames: string;
    FMasterFields: string;
    FReadOnly: Boolean;
    FExclusive: Boolean;
    FTableType: TTableType;
  published
    property Exclusive: Boolean read FExclusive write FExclusive;
    property FieldDefs;
    property IndexFieldNames: string read FIndexFieldNames write FIndexFieldNames;
    property IndexName: string read FIndexName write FIndexName;
    property MasterFields: string read FMasterFields write FMasterFields;
    property ReadOnly: Boolean read FReadOnly write FReadOnly;
    property TableName: string read FTableName write FTableName;
    property TableType: TTableType read FTableType write FTableType;
  end;

  TQuery = class(TDBDataSet)
  private
    FSQL: TStrings;
    FRequestLive: Boolean;
  published
    property RequestLive: Boolean read FRequestLive write FRequestLive;
    property SQL: TStrings read FSQL write FSQL;
  end;

implementation

end.
