/// <summary>Bundles of callers, for the search of the documentation site.</summary>
unit Depot.Bundles;

interface

uses
  System.Classes;

const
  /// <summary>Most callers a bundle holds.</summary>
  MAX_CALLERS = 64;

type
  /// <summary>Collects the callers of one routine.</summary>
  /// <remarks>The harvest is sorted by weight before it leaves the warehouse.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: Zanzibar.Generated</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallerBundle = class
  public
    /// <summary>Loads the bundle from a stream.</summary>
    /// <param name="pStream">Open and at its start; see <see cref="Depot.Lists.TCrateList"/>.</param>
    procedure Load(pStream: TStream);
    /// <summary>Shows a &lt;script&gt;alert("x")&lt;/script&gt; &amp; 'quotes' as text.</summary>
    procedure ShowMarkup;
    procedure Undocumented(const pFirst: string; pSecond: Integer);
  end;

/// <summary>The bundle of a caller.</summary>
function GetCallerBundle(const pName: string): TCallerBundle;

/// <summary>Counts crates; needs the caller to hold the lock.</summary>
function GridCountBuffer: Integer;

implementation

function GetCallerBundle(const pName: string): TCallerBundle;
begin
  Result:= TCallerBundle.Create;
end;

function GridCountBuffer: Integer;
begin
  Result:= MAX_CALLERS;
end;

procedure TCallerBundle.Load(pStream: TStream);
begin
  pStream.Position:= 0;
end;

procedure TCallerBundle.ShowMarkup;
begin
end;

procedure TCallerBundle.Undocumented(const pFirst: string; pSecond: Integer);
begin
end;

end.
