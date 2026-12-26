unit LibGraphics;

interface

type
  { no component: a form never creates it }
  TPicture = class
  private
    FWidth: Integer;
  public
    property Width: Integer read FWidth;
  end;

implementation

end.
