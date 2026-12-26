unit Shared.Base;

interface

type
  /// <summary>Everything that has a name.</summary>
  TNamed = class
  private
    FName: string;
  public
    /// <summary>Stores the thing.</summary>
    procedure Save; virtual;
    property Name: string read FName write FName;
  end;

  /// <summary>A list of the shared project, with the name of an RTL class.</summary>
  TStrings = class(TNamed)
  end;

  TPoint3 = record
    X, Y, Z: Integer;
  end;

implementation

procedure TNamed.Save;
begin
end;

end.