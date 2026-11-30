unit SiteA;

{ Fixture of tests\autotest\run_v160_SITE_site.ps1: the DocInsight shapes the site renders. }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when a shape cannot be loaded.</summary>
  EFixError = class(Exception);

  /// <summary>A shape with an area.</summary>
  IFixShape = interface
    ['{6B1E7C1A-2F4D-4C55-9E0B-3A1D2C4B5E6F}']
    /// <summary>The area of the shape.</summary>
    /// <returns>The area in square units.</returns>
    function Area: Double;
  end;

  /// <summary>The base shape every fixture shape inherits.</summary>
  /// <remarks>Ownership: the caller frees it.</remarks>
  TFixBase = class(TInterfacedObject, IFixShape)
  private
    FName: string;
  public
    /// <summary>Loads the shape named <c>pName</c> from the store.</summary>
    /// <param name="pName">The shape name; must not be empty.</param>
    /// <returns>True when the shape was found.</returns>
    /// <exception cref="EFixError">The store cannot be read.</exception>
    /// <remarks>
    /// <para>Not thread-safe; see <see cref="SiteB.TFixLeaf"/> for the leaf shape.</para>
    /// </remarks>
    function Load(const pName: string): Boolean;
    /// <summary>Saves the shape.</summary>
    procedure Save;
    /// <summary>The area of the shape.</summary>
    /// <returns>Always 0 for the base shape.</returns>
    function Area: Double; virtual;
    /// <summary>The shape name.</summary>
    property Name: string read FName;
  end;

/// <summary>Makes a base shape.</summary>
/// <returns>A new shape; the caller owns it.</returns>
function MakeBase: TFixBase;

implementation

function TFixBase.Load(const pName: string): Boolean;
begin
  if pName = '' then
    raise EFixError.Create('no name');
  FName:= pName;
  Result:= True;
end;

procedure TFixBase.Save;
begin
end;

function TFixBase.Area: Double;
begin
  Result:= 0;
end;

function MakeBase: TFixBase;
begin
  Result:= TFixBase.Create;
end;

end.
