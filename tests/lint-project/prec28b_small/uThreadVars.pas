unit uThreadVars;

{ threadvar-managed: the next visibility ends a class threadvar section (PREC28-B). }

interface

type
  TPool = class
  protected class threadvar
    Current: Integer;
    Title: string; // HIT
  private const
    MAX_COUNT = 4;
  private var
    FName: string;
  public
    property Name: string read FName;
  end;

threadvar
  LastText: string; // HIT

implementation

end.
