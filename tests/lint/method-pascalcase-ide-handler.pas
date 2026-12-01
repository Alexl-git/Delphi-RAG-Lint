unit mpa_handler;
interface
type
  TFrm = class
  public
    procedure btnPrintFormClick(sender: TObject);   // IDE handler: clean
    procedure edtNameChange(Sender: TObject);       // IDE handler: clean
    procedure setPAR1(val: Integer);                // not a handler: must fire
    procedure doThing;                              // must fire
  end;
implementation
procedure TFrm.btnPrintFormClick(sender: TObject); begin end;
procedure TFrm.edtNameChange(Sender: TObject); begin end;
procedure TFrm.setPAR1(val: Integer); begin end;
procedure TFrm.doThing; begin end;
procedure wrongStandalone(Sender: TObject); begin end;
end.
