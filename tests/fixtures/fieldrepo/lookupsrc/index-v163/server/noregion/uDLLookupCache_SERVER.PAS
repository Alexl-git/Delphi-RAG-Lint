unit uDLLookupCache_SERVER;

{ LK-PROOF fixture (K5 route proof): the table region of the ORM3 server cache unit, in the shape
  drag-lint repo gen-lookup-layer --impl orm3 writes it. Not compiled. }

interface

type
  TDLLookupTableDef = record
    TableName: string;
    KeyField: string;
  end;

implementation

const
  DL_LOOKUP_TABLES: array[0..0] of TDLLookupTableDef = (
    (TableName: 'UNITS'; KeyField: 'ID')
  );

end.
