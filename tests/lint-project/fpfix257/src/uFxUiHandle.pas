unit uFxUiHandle;

{ ui-access-in-thread-typed: a Handle read that is not PostMessage's first argument still fires (positive control). }

interface

uses
  uTtStubLib;

type
  TFxReader = class(TThread)
  public
    FForm: TForm;
  protected
    procedure Execute; override;
  end;

implementation

procedure TFxReader.Execute;
var
  H: NativeUInt;
begin
  H:= FForm.Handle;
end;

end.
