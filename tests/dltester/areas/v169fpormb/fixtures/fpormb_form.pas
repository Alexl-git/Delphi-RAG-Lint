unit fpormb_form;

// Fixture for lane v169 FPORM-B (FP151-2, owner ruling 2026-12-14): published form event
// handlers are exempt from missing-doc; an optional handler-notes block keeps 1-2 line notes.
//   TfrmNotes (class(TForm), implicit published section):
//     btnOKClick      -- bound by the .dfm, body has code     -> NOT flagged (was flagged since 1.52 B2)
//     FormCreate      -- bound by the .dfm, body has code     -> NOT flagged
//     edtNameChange   -- Sender: TObject, not bound           -> NOT flagged
//     Helper          -- implicit published, no Sender         -> FLAGGED (control: not a handler)
//     DoWork          -- PUBLIC, Sender: TObject               -> FLAGGED (control: public API)
//     Run             -- PUBLIC, plain                          -> FLAGGED (positive control)
//   TfrmPublished (explicit published section, no component ancestor known):
//     Notify          -- explicit published, Sender: TObject  -> NOT flagged
//   The handler-notes block sits right above `private`, the first section after the published part.
//   TfrmTail (class(TForm), published part only; owner ruling 2026-12-15):
//     btnTailClick    -- its note sits right above the class's `end;`  -> note shown
//     btnMidClick     -- a note line above a declaration (misplaced)   -> NO note (control)

interface

uses
  Classes, Forms, StdCtrls;

type
  /// <summary>Form of the fixture.</summary>
  TfrmNotes = class(TForm)
    btnOK: TButton;
    edtName: TEdit;
    procedure btnOKClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure edtNameChange(Sender: TObject);
    procedure Helper;
    // Handler notes:
    // btnOKClick: closes the dialog and saves the grid
    // FormCreate: loads the saved layout;
    //   falls back to the default layout when none is saved
  private
    FCount: Integer;
  public
    procedure DoWork(Sender: TObject);
    procedure Run;
  end;

  /// <summary>Second class: an explicit published section.</summary>
  TfrmPublished = class(TPersistent)
  published
    procedure Notify(Sender: TObject);
  end;

  /// <summary>Third class: a published part only, so its handler notes sit above `end;`.</summary>
  TfrmTail = class(TForm)
    procedure btnTailClick(Sender: TObject);
    // btnMidClick: misplaced note that must not be read
    procedure btnMidClick(Sender: TObject);
    // Handler notes:
    // btnTailClick: tail note kept above the end of the class
  end;

implementation

procedure TfrmNotes.btnOKClick(Sender: TObject);
begin
  Inc(FCount);
  Close;
end;

procedure TfrmNotes.FormCreate(Sender: TObject);
begin
  FCount := 0;
end;

procedure TfrmNotes.edtNameChange(Sender: TObject);
begin
  Inc(FCount);
end;

procedure TfrmNotes.Helper;
begin
  Inc(FCount);
end;

procedure TfrmNotes.DoWork(Sender: TObject);
begin
  Inc(FCount);
end;

procedure TfrmNotes.Run;
begin
  Inc(FCount);
end;

procedure TfrmPublished.Notify(Sender: TObject);
begin
  Writeln('notify');
end;

procedure TfrmTail.btnTailClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmTail.btnMidClick(Sender: TObject);
begin
  Close;
end;

end.
