---
rule: repo-orm-unit-drift
scope: project
---

# repo-orm-unit-drift

The table got a column, and the generated unit was not written again. The program loads and saves the row without that value, and nothing says so.

## Wrong

```pascal iORDERS.pas
unit iORDERS;

interface

type
  ImcORDERS = interface
    ['{5C7A0E6B-5E0B-4B1A-9C55-0A6A2B1D7F10}']
    {$REGION 'DB-RAD 1'}
    function GetID: Int64;
    procedure SetID(const pValue: Int64);
    {$ENDREGION 'DB-RAD 1'}
    {$REGION 'DB-RAD 2'}
    property ID : Int64 read GetID write SetID;
    {$ENDREGION 'DB-RAD 2'}
  end;

implementation

end.
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16, VAR_TYPE=Int64, FIELD_AS_TYPE=AsLargeInt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, VAR_TYPE=string, FIELD_AS_TYPE=AsString
```

## Right

```pascal iORDERS.pas
unit iORDERS;

interface

type
  ImcORDERS = interface
    ['{5C7A0E6B-5E0B-4B1A-9C55-0A6A2B1D7F10}']
    {$REGION 'DB-RAD 1'}
    function GetID: Int64;
    procedure SetID(const pValue: Int64);
    function GetSHIP_NAME: string;
    procedure SetSHIP_NAME(const pValue: string);
    {$ENDREGION 'DB-RAD 1'}
    {$REGION 'DB-RAD 2'}
    property ID : Int64 read GetID write SetID;
    property SHIP_NAME : string read GetSHIP_NAME write SetSHIP_NAME;
    {$ENDREGION 'DB-RAD 2'}
  end;

implementation

end.
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16, VAR_TYPE=Int64, FIELD_AS_TYPE=AsLargeInt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, VAR_TYPE=string, FIELD_AS_TYPE=AsString
```
