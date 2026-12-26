unit uShelf;

interface

uses
  System.Classes;

type
  /// <summary>One shelf. Statements with an inline variable, and a class of a unit the example names.</summary>
  /// <example>
  /// <code checked="true">
  /// uses System.SysUtils;
  ///
  /// var Shelf := TShelf.Create; // a comment with an ' in it
  /// try
  ///   Shelf.Put('box', 2);
  ///   Writeln(Format('%d pieces', [Shelf.Count]));
  /// finally
  ///   Shelf.Free;
  /// end;
  /// </code>
  /// </example>
  TShelf = class
  private
    FCount: Integer;
  public
    /// <summary>Puts pieces on the shelf. The method was called Add before, and its example still says so.</summary>
    /// <example>
    /// <code checked="true">
    /// var Shelf := TShelf.Create;
    /// Shelf.Add('box', 2); // STALE
    /// Shelf.Free;
    /// </code>
    /// </example>
    procedure Put(const AName: string; APieces: Integer);
    /// <summary>Not marked: nobody promised that this compiles.</summary>
    /// <code>
    /// Shelf.Add('box', ...);
    /// </code>
    /// <code checked="false">
    /// Shelf.Add('box', ...);
    /// </code>
    procedure Clear;
    /// <summary>A body with a var section.</summary>
    /// <code checked="true">
    /// var
    ///   Shelf: TShelf;
    /// begin
    ///   Shelf := TShelf.Create;
    ///   Shelf.Clear;
    ///   Shelf.Free;
    /// end.
    /// </code>
    property Count: Integer read FCount;
  end;

  /// <summary>Declarations: a class of the caller and its method.</summary>
  /// <code checked="true">
  /// type
  ///   TWideShelf = class(TShelf)
  ///     procedure PutTwo;
  ///   end;
  ///
  /// procedure TWideShelf.PutTwo;
  /// begin
  ///   Put('pair', 2);
  /// end;
  /// </code>
  TShelfClass = class of TShelf;

{$IFDEF WITH_PRICES}
/// <summary>Only with the define of the project.</summary>
/// <code checked="true">Writeln(PriceOf('box'):0:2);</code>
function PriceOf(const AName: string): Double;
{$ENDIF}

{$IFDEF NEVER_SET}
/// <summary>Not part of this build, so its example is not either.</summary>
/// <code checked="true">Writeln(TaxOf('box'));</code>
function TaxOf(const AName: string): Double;
{$ENDIF}

/// <summary>The second stale example of the unit: a list where a name is asked for.</summary>
/// <code checked="true">
/// uses System.Classes;
/// var Names := TStringList.Create;
/// Show(Names); // STALE
/// Names.Free;
/// </code>
procedure Show(const AName: string);

implementation

procedure TShelf.Put(const AName: string; APieces: Integer);
begin
  if AName <> '' then Inc(FCount, APieces);
end;

procedure TShelf.Clear;
begin
  FCount := 0;
end;

{$IFDEF WITH_PRICES}
function PriceOf(const AName: string): Double;
begin
  Result := Length(AName);
end;
{$ENDIF}

procedure Show(const AName: string);
begin
  Writeln(AName);
end;

end.