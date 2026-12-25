unit uClaimFrameBare;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  Vcl.Forms;

type
  TClaimFrameBare = class(TFrame) //~V:form-vcl
  private
    FCount: Integer;
  public
    procedure Count;
  end;

var
  ClaimFrameBare: TClaimFrameBare;

implementation

// {$R *.dfm}

procedure TClaimFrameBare.Count;
begin
  Inc(FCount);
end;

end.
