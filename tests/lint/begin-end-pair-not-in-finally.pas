unit begin_end_pair_not_in_finally;

{ begin-end-pair-not-in-finally fixture.  HIT marker = rule fires on the Begin
  call, OK marker = silent.  Known FP shape: a Begin whose End sits in a finally of
  an unrelated, later try is accepted. }

interface

implementation

uses
  System.Classes;

procedure EndInBody(AList: TStringList);
begin
  AList.BeginUpdate; {HIT}
  AList.Add('x');
  AList.EndUpdate;
end;

procedure EndMissingLocal;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    L.BeginUpdate; {HIT}
    L.Add('x');
  finally
    L.Free;
  end;
end;

procedure EndInFinally(AList: TStringList);
begin
  AList.BeginUpdate; {OK}
  try
    AList.Add('x');
  finally
    AList.EndUpdate;
  end;
end;

procedure BeginInsideTry(AList: TStringList);
begin
  try
    AList.BeginUpdate; {OK}
    AList.Add('x');
  finally
    AList.EndUpdate;
  end;
end;

procedure EndInOtherMethod(AList: TStringList);
begin
  AList.BeginUpdate; {OK}
end;


{ WID-CF widening: Acquire/Release, Enter/Leave, DisableAlign/EnableAlign, Screen.Cursor }
procedure WideAcquire(ASem: TSemaphore);
begin
  ASem.Acquire; {HIT}
  DoWork;
  ASem.Release;
end;

procedure WideAcquireOk(ASem: TSemaphore);
begin
  ASem.Acquire; {OK}
  try
    DoWork;
  finally
    ASem.Release;
  end;
end;

procedure WideEnter(ACs: TCriticalSection);
begin
  ACs.Enter; {HIT}
  DoWork;
  ACs.Leave;
end;

procedure WideAlign(APanel: TPanel);
begin
  APanel.DisableAlign; {HIT}
  DoWork;
  APanel.EnableAlign;
end;

procedure WideCursor;
begin
  Screen.Cursor := crHourGlass; {HIT}
  DoWork;
  Screen.Cursor := crDefault;
end;

procedure WideCursorOk;
begin
  Screen.Cursor := crHourGlass; {OK}
  try
    DoWork;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure WideCursorOtherMethod;
begin
  Screen.Cursor := crHourGlass; {OK}
end;

{ FIX165 item 6: any non-crDefault cursor constant is a Begin, not only crHourGlass / crSQLWait / crAppStart }

procedure WideCursorCross;
begin
  Screen.Cursor := crCross; {HIT}
  DoWork;
  Screen.Cursor := crDefault;
end;

procedure WideCursorCrossOk;
begin
  Screen.Cursor := crCross; {OK}
  try
    DoWork;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure WideCursorDefaultOnly;
begin
  Screen.Cursor := crDefault; {OK}
end;

procedure WideCursorRestoreVar;
var
  crOld: TCursor;
begin
  crOld:= SavedCursor;
  Screen.Cursor := crOld; {OK}
  DoWork;
  Screen.Cursor := crDefault;
end;

end.
