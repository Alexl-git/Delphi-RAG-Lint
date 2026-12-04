unit NoHerForm;

{ EXTFIX-165: the DFM root class has NO heritage list (`class` alone, implicitly TObject). The
  same-file heritage walk split an empty heritage string and indexed [0] of the empty result:
  ERangeError, and the whole unit dropped out of the index. }

interface

type
  TfrmNoHer = class
  private
    procedure FormCreate(Sender: TObject);
    procedure Helper;
  end;

  TPlainNoHer = class
    procedure FormCreate(Sender: TObject);
  end;

implementation

procedure TfrmNoHer.FormCreate(Sender: TObject);
begin
  Helper;
end;

procedure TfrmNoHer.Helper;
begin
end;

procedure TPlainNoHer.FormCreate(Sender: TObject);
begin
end;

end.
