unit uFxUiPost;

{ ui-access-in-thread-typed: PostMessage(Form.Handle, ..) reads the window handle only. }

interface

uses
  uTtStubLib;

type
  TFxPoster = class(TThread)
  public
    FForm: TForm;
  protected
    procedure Execute; override;
  end;

implementation

procedure TFxPoster.Execute;
begin
  PostMessage(FForm.Handle, 1, 0, 0);
end;

end.
