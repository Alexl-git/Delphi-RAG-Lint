unit Lib.Lines;

interface

type
  TStrings = class(TObject)
  public
    procedure SaveToFile(const pPath: string);
  end;

  TMemo = class(TObject)
  private
    FLines: TStrings;
  public
    property Lines: TStrings read FLines;
  end;

implementation

procedure TStrings.SaveToFile(const pPath: string);
begin
end;

end.
