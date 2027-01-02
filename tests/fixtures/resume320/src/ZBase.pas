unit ZBase;

interface

uses
  ZControls;

type
  TZRec = record
    Value: Integer;
  end;

  TZBase = class
  protected
    FCount: Integer;
    FText: string;
    FCaption: string;
    /// <summary>The caption, published by a child.</summary>
    property Caption: string read FCaption write FCaption;
  public
    function Describe: string; virtual;
  end;

  TZForm = class(TWinControl)
  protected
    FTitle: string;
  public
    procedure Redraw;
    property Title: string read FTitle write FTitle;
  end;

  TZButton = class(TWinControl)
  public
    procedure Redraw;
  end;

implementation

function TZBase.Describe: string;
begin
  Result:= FText;
end;

procedure TZForm.Redraw;
begin
  FTitle:= FTitle + '.';
end;

procedure TZButton.Redraw;
begin
end;

end.
