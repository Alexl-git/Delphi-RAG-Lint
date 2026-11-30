unit SiteB;

{ Fixture of tests\autotest\run_v160_SITE_site.ps1: a second unit that uses the first. }

interface

uses
  SiteA;

const
  /// <summary>The largest shape count.</summary>
  FIX_MAX = 10;

type
  /// <summary>A leaf shape; inherits <see cref="TFixBase"/>.</summary>
  TFixLeaf = class(TFixBase)
  public
    /// <summary>The area of the leaf.</summary>
    /// <returns>The side squared.</returns>
    function Area: Double; override;
  end;

/// <summary>Counts the shapes of <paramref name="pList"/> &lt;= FIX_MAX.</summary>
/// <param name="pList">The shapes.</param>
/// <returns>The count.</returns>
function CountShapes(const pList: array of TFixBase): Integer;

implementation

uses
  System.Math;

type
  THidden = class(TFixLeaf)
  end;

function TFixLeaf.Area: Double;
begin
  Result:= 1;
end;

function CountShapes(const pList: array of TFixBase): Integer;
begin
  Result:= Min(Length(pList), FIX_MAX);
end;

end.
