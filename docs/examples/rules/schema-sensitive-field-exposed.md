---
rule: schema-sensitive-field-exposed
scope: project
---

# schema-sensitive-field-exposed

The field is marked as sensitive in the field repository. A log is copied, mailed and kept longer than the data itself, so the value ends where nobody protects it.

## Wrong

```pascal Patients.Data.pas
unit Patients.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TPatientModule = class(TDataModule)
    Patients: TFDQuery;
  public
    procedure LogPatient;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows;

{$R *.dfm}

procedure TPatientModule.LogPatient;
begin
  OutputDebugString(PChar('patient ' + Patients.FieldByName('FULL_NAME').AsString));
end;

end.
```

```dfm Patients.Data.dfm
object PatientModule: TPatientModule
  object Patients: TFDQuery
    SQL.Strings = (
      'select ID, FULL_NAME from PATIENT')
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=FULL_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, SENSITIVE=personal
```

## Right

```pascal Patients.Data.pas
unit Patients.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TPatientModule = class(TDataModule)
    Patients: TFDQuery;
  public
    procedure LogPatient;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows;

{$R *.dfm}

procedure TPatientModule.LogPatient;
begin
  OutputDebugString(PChar('patient ' + Patients.FieldByName('ID').AsString));
end;

end.
```

```dfm Patients.Data.dfm
object PatientModule: TPatientModule
  object Patients: TFDQuery
    SQL.Strings = (
      'select ID, FULL_NAME from PATIENT')
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=FULL_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, SENSITIVE=personal
```
