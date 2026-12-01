unit RepoDescribeJson;

{ Test helper of FR3-SDK: writes a TDLRepoTableDesc as the compact JSON of `drag-lint repo describe --json`
  (CONTRACT-describe.md): fixed key order, 7-bit ASCII, non-ASCII as \uXXXX, one line, no line break inside. }

interface

uses
  DragLint.RepoDescribe;

/// <summary>Serialises pDesc to the contract JSON (without a trailing line feed).</summary>
/// <param name="pDesc">A record from TDLRepoDescribe.Describe.</param>
/// <returns>The JSON text; "form" and "view" are null when the record has none.</returns>
function DescribeToJson(const pDesc: TDLRepoTableDesc): string;

implementation

uses
  System.SysUtils, System.Classes;

function Q(const pText: string): string;
var
  VSb: TStringBuilder;
  VCh: Char;
begin
  VSb := TStringBuilder.Create('"');
  try
    for VCh in pText do
      case VCh of
        '"': VSb.Append('\"');
        '\': VSb.Append('\\');
        #10: VSb.Append('\n');
        #13: VSb.Append('\r');
        #9: VSb.Append('\t');
      else
        if (Ord(VCh) < 32) or (Ord(VCh) > 126) then
          VSb.Append('\u').Append(LowerCase(IntToHex(Ord(VCh), 4)))
        else
          VSb.Append(VCh);
      end;
    VSb.Append('"');
    Result := VSb.ToString;
  finally
    VSb.Free;
  end;
end;

function QOrNull(const pText: string): string;
begin
  if pText = '' then
    Result := 'null'
  else
    Result := Q(pText);
end;

function FieldJson(const pField: TDLRepoFieldDesc): string;
var
  VAttrs, VSrc: string;
  VAttr: TDLRepoAttr;
  VSep: string;
begin
  VAttrs := '';
  VSrc := '';
  VSep := '';
  for VAttr in pField.Attrs do
  begin
    VAttrs := VAttrs + VSep + Q(VAttr.Name) + ':' + Q(VAttr.Value);
    VSrc := VSrc + VSep + Q(VAttr.Name) + ':' + Q(VAttr.Source);
    VSep := ',';
  end;
  Result := Format('{"field":%s,"order":%d,"kind":%s,"offer":%s,"type":%s,"size":%d,"precision":%d,"scale":%d,' +
    '"attrs":{%s},"source":{%s}}', [Q(pField.Field), pField.Order, Q(pField.Kind), Q(pField.Offer),
    Q(pField.DataType), pField.Size, pField.Precision, pField.Scale, VAttrs, VSrc]);
end;

function DescribeToJson(const pDesc: TDLRepoTableDesc): string;
var
  VFields, VRemarks, VSep: string;
  VField: TDLRepoFieldDesc;
  VRemark: string;
begin
  VFields := '';
  VSep := '';
  for VField in pDesc.Fields do
  begin
    VFields := VFields + VSep + FieldJson(VField);
    VSep := ',';
  end;
  VRemarks := '';
  VSep := '';
  for VRemark in pDesc.Remarks do
  begin
    VRemarks := VRemarks + VSep + Q(VRemark);
    VSep := ',';
  end;
  Result := Format('{"verb":"describe","repo":%s,"schema":%d,"table":%s,"form":%s,"view":%s,"fields":[%s],' +
    '"remarks":[%s]}', [Q(pDesc.Repo), pDesc.Schema, Q(pDesc.Table), QOrNull(pDesc.Form), QOrNull(pDesc.View),
    VFields, VRemarks]);
end;

end.
