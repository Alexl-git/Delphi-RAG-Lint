unit mpa_handler;
interface
type
  TFrm = class
    btnPrintForm: TObject;
    edtName: TObject;
  public
    procedure btnPrintFormClick(sender: TObject);   // component field + Sender: clean
    procedure edtNameChange(Sender: TObject);       // component field + Sender: clean
    procedure setPAR1(val: Integer);                // not a handler: must fire
    procedure doThing;                              // must fire
    procedure doThingSender(Sender: TObject);       // Sender but no component, no DFM: must fire
  end;
implementation
procedure TFrm.btnPrintFormClick(sender: TObject); begin end;
procedure TFrm.edtNameChange(Sender: TObject); begin end;
procedure TFrm.setPAR1(val: Integer); begin end;
procedure TFrm.doThing; begin end;
procedure TFrm.doThingSender(Sender: TObject); begin end;
procedure wrongStandalone(Sender: TObject); begin end;
end.
