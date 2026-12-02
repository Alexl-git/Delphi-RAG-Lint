unit LrUse;

interface

uses
  LrLib;

type
  TLrHolder = class
  public
    DS: TLrDataSet;
    Comp: TLrComponent;
    GL: TLrGList<TLrField>;
  end;

procedure Run(H: TLrHolder; const AParams: TLrParams);

implementation

procedure Run(H: TLrHolder; const AParams: TLrParams);
var
  S: string;
  I: Integer;
begin
  S := H.DS.Fields[0].AsString;
  S := AParams[0].AsString;
  S := AParams.Items[1].Name;
  S := H.Comp.Components[0].Name;
  S := H.DS.Arr[0].AsString;
  S := H.DS.Fields[0].DataSet.Fields[1].AsString;
  S := H.GL[0].Name;
  S := H.DS.Fields[0].Missing;
  S := H.DS.FieldByName('A').AsString;
  I := H.GL.GetEnumerator.Index;
  S := H.GL.GetEnumerator.Current.Name;
  S := H.GL.Arr[0].Name;
  Writeln(S, I);
end;

end.
