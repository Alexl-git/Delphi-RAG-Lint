unit uClaimStyle;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

const
  FIRST_LIMIT = 1;

const //~T:double-const
  SECOND_LIMIT = 2;

type
  TOne = class
  end;

type //~T:double-type
  TTwo = class
  private
    FA: Integer;
  private //~T:double-visibility
    FB: Integer;
  protected
    procedure P1;
  protected //~V:double-visibility
    procedure P2;
  public //~N:double-visibility
    procedure P3;
  strict private //~N:double-visibility
    FC: Integer;
  end;

  TEmptyParts = class
  private //~T:empty-visibility
  protected //~V:empty-visibility
  public //~N:empty-visibility
    procedure Run;
  end;

  TEmptyForm = class(TOne)
  public
    procedure Run;
  strict private //~V:empty-visibility
  end;

  TEmptyFields = class
  private
    var //~T:empty-fields
  public
    class var //~V:empty-fields
    procedure Run;
  end;

  TFullFields = class
  private
    var //~N:empty-fields
      FA: Integer;
  public
    procedure Run;
  end;

var
  GlobalA: Integer;

var //~T:double-var
  GlobalB: Integer;

implementation

const
  THIRD_LIMIT = 3;

const //~V:double-const
  FOURTH_LIMIT = 4;

type //~N:double-type
  TThree = class
  end;

type //~V:double-type
  TFour = class
  end;

var //~N:double-var
  GlobalC: Integer;

var //~V:double-var
  GlobalD: Integer;

procedure TTwo.P1;
begin
  FA:= 1;
end;

procedure TTwo.P2;
begin
  FB:= 1;
end;

procedure TTwo.P3;
begin
  FC:= FA + FB;
end;

procedure TEmptyParts.Run;
begin
  GlobalA:= 1;
end;

procedure TEmptyForm.Run;
begin
  GlobalA:= 2;
end;

procedure TEmptyFields.Run;
begin
  GlobalA:= 3;
end;

procedure TFullFields.Run;
var
  A: Integer;
var //~V:double-var
  B: Integer;
begin
  A:= 1;
  B:= 2;
  FA:= A + B;
end;

procedure Comments;
begin
  // GlobalA:= GlobalB + 1; //~T:dead-comment
  // if GlobalA > 1 then Exit; //~G:dead-comment
  { GlobalC:= 5; //~V:dead-comment
    GlobalD:= 6; }
  // Comments; //~G:dead-comment
  // The totals are rounded to the next full unit here. //~N:dead-comment
  // for I:= 0 to 5 do Inc(GlobalA); //~G:dead-comment
  GlobalB:= 1;  //~T:trailing-space
  GlobalC:= 2;    //~V:trailing-space
  GlobalD:= FIRST_LIMIT + SECOND_LIMIT; //~N:trailing-space
	GlobalD:= THIRD_LIMIT; //~T:tab-char
  GlobalD:=	FOURTH_LIMIT; //~V:tab-char
  GlobalD:= 4; //~N:tab-char
end;

initialization
  Comments;

end.
