program ViewEventsLoad;

{ Loads the fixture form the way an application does (compiled unit, linked DFM), prints the handlers of the view events of
  tvOrders and runs them: OnCustomDrawCell without a cell (the code notes it), OnMouseDown at 3, 4. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, FireDAC.Stan.Def, FireDAC.Stan.Async,
  FireDAC.DApt, FireDAC.VCLUI.Wait, cxGridCustomTableView, cxGridDBTableView,
  uViewEvents in 'uViewEvents.pas';

var
  GForm: TfrmViewEvents;
  GDone: Boolean;

function HandlerName(pCode: Pointer): string;
begin
  Result := if pCode = nil then '(none)' else GForm.MethodName(pCode);
end;

begin
  try
    GForm := TfrmViewEvents.Create(nil);
    try
      Writeln('draw=', HandlerName(TMethod(GForm.tvOrders.OnCustomDrawCell).Code));
      Writeln('mouse=', HandlerName(TMethod(GForm.tvOrders.OnMouseDown).Code));
      GDone := False;
      if Assigned(GForm.tvOrders.OnCustomDrawCell) then
        GForm.tvOrders.OnCustomDrawCell(GForm.tvOrders, nil, nil, GDone);
      if Assigned(GForm.tvOrders.OnMouseDown) then
        GForm.tvOrders.OnMouseDown(GForm.tvOrders, mbLeft, [], 3, 4);
      Writeln('calls=', GForm.Calls);
      Writeln('LOADED');
    finally
      GForm.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('FAILED ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
