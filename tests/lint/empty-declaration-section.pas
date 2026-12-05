unit EmptyDeclarationSection;

{ empty-declaration-section fixture (PLAN-RULES-167 F3.2 parts a and c; part b is tests\fixtures\v167\rcf3\EmptyUnit.pas) }

interface

type
  TBad = class
  private
  public
    procedure Run;
  end;

  TBad2 = class
    FA: Integer;
  strict private
  end;

  TForm1 = class(TObject)
  private
    { Private declarations }
  public
    { Public declarations }
  end;

  TForm2 = class(TObject)
  private { Private declarations }
  public
  end;

  TGood = class
  private
    FB: Integer;
  public
    procedure Run;
  end;

  IMarker = interface
    ['{8A3C9B21-5D4E-4F60-9A7B-1C2D3E4F5A6B}']
  end;

  TCond = class
  private
{$IFDEF NEVER_DEFINED_RCF3}
    FHidden: Integer;
{$ENDIF}
  public
    procedure Run;
  end;

  TVars = class
  public
    class var
  end;

  TVars2 = class
    var
  end;

implementation

procedure TBad.Run;
begin
end;

procedure TGood.Run;
begin
  FB := 1;
end;

procedure TCond.Run;
begin
end;

end.
