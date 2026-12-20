unit DatasetEditWithoutPost;

interface

implementation

uses
  Data.DB, FireDAC.Comp.Client;

procedure BadEditAssign(tblKunde: TFDTable);
begin
  tblKunde.Edit;
  tblKunde.FieldByName('Status').AsInteger := 1;
end;

procedure BadAppendParens(Q: TFDQuery);
begin
  Q.Append();
  Q.Fields[0].AsString := 'x';
  Q.FieldByName('B').AsInteger := 2;
end;

procedure BadWith(Q: TFDQuery);
begin
  with Q do
  begin
    Edit;
    FieldByName('X').AsString := 'a';
  end;
end;

procedure BadPostOnOther(Q, R: TFDQuery);
begin
  Q.Insert;
  Q.FieldByName('A').AsInteger := 1;
  R.Edit;
  R.FieldByName('A').AsInteger := 1;
  R.Post;
end;

procedure GoodPost(Q: TFDQuery);
begin
  Q.Edit;
  Q.FieldByName('A').AsInteger := 1;
  Q.Post;
end;

procedure GoodCancel(Q: TFDQuery);
begin
  Q.Append;
  try
    Q.FieldByName('A').AsInteger := 1;
    Q.Post;
  except
    Q.Cancel;
    raise;
  end;
end;

procedure GoodWithPost(Q: TFDQuery);
begin
  with Q do
  begin
    Edit;
    FieldByName('X').AsString := 'a';
    Post;
  end;
end;

procedure GoodCheckBrowse(Q: TFDQuery);
begin
  Q.Edit;
  Q.FieldByName('A').AsInteger := 1;
  Q.CheckBrowseMode;
end;

procedure GoodEditOnly(Q: TFDQuery);
begin
  // the record is posted by the Save button's handler
  Q.Edit;
end;

procedure GoodNoFieldWrite(Q: TFDQuery);
begin
  Q.Edit;
  ShowMessage(Q.FieldByName('A').AsString);
end;

procedure GoodInsertWithArgs(L: TStringList);
begin
  L.Insert(0, 'x');
  L.Strings[0] := 'y';
end;

{ 1.71 ON5EDIT: a persistent field (named <dataset><Field> by the designer) written after Append is a field write }
procedure BadPersistentField(Frm: TForm1);
begin
  Frm.MemFtrs.Append;
  Frm.MemFtrsShift.AsFloat := 1.5;
end;

procedure GoodPersistentFieldPosted(Frm: TForm1);
begin
  Frm.MemSamples.Append;
  Frm.MemSamplesAvg.AsFloat := 1.5;
  Frm.MemSamples.Post;
end;

{ M2022 DrawingReport.pas:3744 / 3751 shape: the appended record is handed to a routine
  (AssignRecord there Edits and Posts the destination) -- not a finding }
procedure GoodAppendHandedOn(Frm: TForm1; Src: TDataSet);
begin
  Frm.MemRows.Append;
  Frm.MemRowsShift.AsFloat := 1.5;
  AssignRecord(Src, Frm.MemRows);
end;

procedure GoodPrefixNotAField(Q: TFDQuery);
begin
  Q.Edit;
  QCount.Caption := 'x';
end;

{ 1.71 ON5FOLLOW: a Post in ANOTHER routine excuses the edit only when the name denotes the same
  object there (a field / global in both routines). A parameter or local of the same name is
  another object -- unless this routine hands the dataset (or its owner) on to a routine. }
procedure BadParamPostedElsewhere(pFrm: TForm1);
begin
  pFrm.MemOut.Append;
  pFrm.MemOutShift.AsFloat := 1.5;
end;

procedure SaveOtherParam(pFrm: TForm1);
begin
  pFrm.MemOut.Post;
end;

procedure TForm1.FieldPostedViaParam;
begin
  MemLog.Edit;
  MemLog.FieldByName('A').AsInteger := 1;
end;

procedure PostItsOwnParam(MemLog: TDataSet);
begin
  MemLog.Post;
end;

procedure AssignRec(Src, Dst: TDataSet);
begin
  Dst.Edit;
  Dst.FieldByName('A').Value := Src.FieldByName('A').Value;
  Dst.Post;
end;

procedure GoodOwnerHandedOn(pFrm: TForm1);
begin
  pFrm.MemKeep.Append;
  pFrm.MemKeepShift.AsFloat := 1.5;
  SaveKeep(pFrm);
end;

procedure SaveKeep(pFrm: TForm1);
begin
  pFrm.MemKeep.Post;
end;

procedure TForm1.FieldEditedHere;
begin
  MemSync.Edit;
  MemSync.FieldByName('A').AsInteger := 1;
end;

procedure TForm1.FieldPostedThere;
begin
  MemSync.Post;
end;
end.
