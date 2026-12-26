unit Shop.Main;

interface

uses
  System.Classes, System.Generics.Collections, Vendor.Lists, Shared.Base;

type
  /// <summary>Sells a <see cref="TPoint3"/> from <see cref="Shared.Base.TNamed.Save"/>, not a <see cref="Shared.Base.TGone"/>;
  /// keeps <see cref="TStringList"/>, <see cref="System.Classes.TStringList.Add"/> and <see cref="TStringList.Gone"/>.</summary>
  TShop = class(TNamed)
  private
    FSecret: Integer;
    procedure Hidden;
  protected
    /// <summary>Opens the door.</summary>
    procedure Open; virtual;
  public
    procedure Save; override;
    procedure Close(pWhy: string); overload;
    procedure Close; overload;
    property Secret: Integer read FSecret;
  end;

  TBigShop = class(TShop)
  public
    Floors: Integer;
    procedure Open; override;
  end;

  TMall = class(TBigShop)
  public
    Name2: string;
  end;

  TNames = class(TStringList);
  TLines = class(TStrings);
  TPlainItems = class(TList);
  TItems = class(TList<Integer>);
  TVendorGrid = class(TVendorList);

  TReader = Shared.Base.TNamed;

  /// <summary>The name of an RTL class, declared here: <see cref="TReader"/>.</summary>
  TOwnReader = class(TReader);

  IOne = interface
    procedure First;
  end;

  ITwo = interface(IOne)
    procedure Second;
  end;

implementation

procedure TShop.Hidden;
begin
end;

procedure TShop.Open;
begin
end;

procedure TShop.Save;
begin
end;

procedure TShop.Close(pWhy: string);
begin
end;

procedure TShop.Close;
begin
end;

procedure TBigShop.Open;
begin
end;

end.