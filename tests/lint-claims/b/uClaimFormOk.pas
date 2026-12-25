unit uClaimFormOk;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  Vcl.Forms;

type
  TClaimFormOk = class(TForm) //~N:form-vcl
  private
    FCount: Integer;
  public
    procedure Count;
  end;

var
  ClaimFormOk: TClaimFormOk;

implementation

{$R *.dfm}

procedure TClaimFormOk.Count;
begin
  Inc(FCount);
end;

end.
