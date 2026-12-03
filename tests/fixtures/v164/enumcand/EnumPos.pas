unit EnumPos;

{ v164 ENUMCAND positive fixture: every subject marked FIRE is only used against a closed literal set. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client, Vcl.Forms, Vcl.DBCtrls, Vcl.ExtCtrls;

type
  TEnumPosForm = class(TForm)
    Q: TFDQuery;
    QKIND: TSmallintField;
    rgStatus: TDBRadioGroup;
    DS: TDataSource;
  private
    FMode: string;
  public
    procedure Approve;
    procedure Reject;
    function IsOpen: Boolean;
    procedure ShowKind;
    procedure SetMode(const AOpen: Boolean);
    function ModeText: string;
  end;

implementation

{$R *.dfm}

procedure TEnumPosForm.Approve;
begin
  if Q.FieldByName('STATUS').AsString = 'A' then Exit; // FIRE used-as-enum
  Q.Edit;
  Q.FieldByName('STATUS').AsString := 'A';
  Q.Post;
end;

procedure TEnumPosForm.Reject;
begin
  if Q['STATUS'] <> 'R' then
    Q.FieldByName('Status').AsString := 'R';
end;

function TEnumPosForm.IsOpen: Boolean;
begin
  Result := Q.FieldByName('STATUS').AsString[1] in ['A', 'X'];
end;

procedure TEnumPosForm.ShowKind;
begin
  case QKIND.AsInteger of // FIRE used-as-enum
    1: Caption := 'one';
    2, 3: Caption := 'more';
  end;
  if QKIND.Value = 4 then Caption := 'four';
end;

procedure TEnumPosForm.SetMode(const AOpen: Boolean);
begin
  if AOpen then FMode := 'OP' else FMode := 'CL'; // FIRE used-as-enum
end;

function TEnumPosForm.ModeText: string;
begin
  if FMode = 'OP' then Result := 'open'
  else if FMode = #67'L' then Result := 'closed'
  else Result := '?';
end;

end.